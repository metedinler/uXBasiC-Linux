"""Check the public uxmath wrapper, native ABI and web profile diagnostics."""
import ctypes
import math
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

SUITE = Path(__file__).resolve().parent
ROOT = SUITE.parents[1]
RUNNER = Path(sys.argv[1]).resolve()
OUT = Path(sys.argv[2]).resolve()
LIB = RUNNER.parent / 'out/lib/libuxmath.so'
BINARY = Path(os.environ.get('UXB') or RUNNER.parent / 'out/uxbasic').resolve()


def identity():
    return {key: hashlib.sha256(path.read_bytes()).hexdigest() for key, path in [
        ('compilerSha256', RUNNER), ('linuxCompilerSha256', BINARY), ('librarySha256', LIB)]}


def symbols(path, mode):
    output = subprocess.check_output(['nm', '-D', mode, path], text=True)
    return sorted(line.split()[-1] for line in output.splitlines() if line.split()[-1].startswith('uxmath_'))


def check_logistic():
    lib = ctypes.CDLL(str(LIB))
    results = {}
    # These reference values also appear in the five-route math_ode.uxb test.
    for name, reference in {
        'euler': [1.375, 1.883322814004538, 0.6620768409891086],
        'rk4': [1.4186066062877103, 1.9014672858403163, 0.6727028138640496],
    }.items():
        fn = getattr(lib, 'uxmath_ode_' + name + '_logistic')
        fn.argtypes = [ctypes.c_double] * 5 + [ctypes.c_int]
        fn.restype = ctypes.c_double
        values = [fn(1, 0.5, 4, 0, end, steps) for end, steps in [(1, 1), (2, 8), (-1, 4)]]
        if not all(abs(a - b) < 1e-12 for a, b in zip(values, reference)):
            raise ValueError((name, values))
        for capacity, steps in [(0, 1), (4, 0), (4, -1)]:
            if not math.isnan(fn(1, 0.5, capacity, 0, 1, steps)):
                raise ValueError((name, capacity, steps))
        results[name] = values
    return results


def main():
    OUT.mkdir(parents=True)
    expected = {
        'math_native': json.loads((SUITE / 'cases.json').read_text())['math_native']['output'] + '\n',
        'math_alias': '\n'.join(map(str, [
            1, 1, 1, 1, 1, 3, 2, 1, 7, 15, 10, 22, 1, 1, 1, 3, 9, 2, 2,
            0, 1, 2, 1, 74, 108, 0, 0, 0, 0, 7, 1, 1, 1])) + '\n',
    }
    report = dict(compiler=str(RUNNER), **identity(), symbols=symbols(LIB, '--defined-only'), checks=[])
    if len(report['symbols']) != 42:
        raise ValueError('Review uxmath API coverage')
    subprocess.run([sys.executable, "-B", SUITE / "math_inplace.py", LIB], check=True, timeout=10)
    report["inPlaceSizes"] = list(range(1, 9))
    for case, answer in expected.items():
        source = SUITE / (case + '.uxb')
        for engine in ('AST', 'MIR', 'ELF64', 'JS', 'WASM'):
            folder = OUT / case / engine
            folder.mkdir(parents=True)
            program = folder / 'program'
            if engine == 'ELF64':
                args = ['elf64', source, '-o', program]
            elif engine in ('AST', 'MIR'):
                args = ['run', '-e', engine.lower(), source, '--out-root', folder,
                        '--console-mode', 'CAPTURE', '--program-output-out', folder / 'out.txt']
            else:
                args = ['jsw' if engine == 'JS' else 'wat', source, '--out-root', folder]
            proc = subprocess.run([RUNNER, *args], cwd=ROOT, capture_output=True, text=True, timeout=40,
                                  env=dict(os.environ, UXB=str(BINARY), UXB_ELF64_LOG=str(folder / 'elf.log')))
            log = proc.stdout + proc.stderr
            (folder / 'compiler.log').write_text(log)
            if engine in ('JS', 'WASM'):
                passed = (proc.returncode > 0 and 'NATIVE_ONLY_UNSUPPORTED_ON_' + engine in log
                          and 'CALL_DLL_STMT' in log)
                actual = None
            else:
                proc.check_returncode()
                if engine == 'ELF64':
                    if case == 'math_native' and symbols(program, '--undefined-only') != report['symbols']:
                        raise ValueError('ELF64 imports differ from uxmath exports')
                    actual = subprocess.check_output([program], cwd=folder, timeout=10, text=True)
                else:
                    actual = (folder / 'out.txt').read_text()
                passed = actual == answer
            report['checks'].append(dict(name=case + '/' + engine, passed=passed, output=actual,
                                         exitCode=proc.returncode))
            (OUT / 'results.json').write_text(json.dumps(report, indent=2))
            if not passed:
                raise ValueError(report['checks'][-1])
    if identity() != {k: report[k] for k in identity()}:
        raise ValueError('Compiler or library changed')
    print('uxmath 42 exports, 6 executions, 4 native-only diagnostics passed')


if __name__ == '__main__':
    main()
