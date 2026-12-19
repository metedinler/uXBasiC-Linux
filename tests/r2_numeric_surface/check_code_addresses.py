"""S-076 Linux code addresses and explicit interpreter/web rejections."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
COMPILER = ROOT / 'linux/run_uxb.sh'
BINARY = Path(os.getenv('UXB') or ROOT / 'linux/out/uxbasic').resolve()


def hashes():
    return dict(compiler=str(COMPILER), compilerSha256=hashlib.sha256(COMPILER.read_bytes()).hexdigest(),
                linuxCompilerSha256=hashlib.sha256(BINARY.read_bytes()).hexdigest())


def verify(out):
    out.mkdir(parents=True)
    stages, checks = [], []
    identity = hashes()

    def run(folder, *args, error=None):
        log = folder / 'elf64.log'
        command = list(map(str, args))
        result = subprocess.run(command, cwd=folder, capture_output=True, text=True, timeout=30,
                                env=dict(os.environ, UXB=str(BINARY), UXB_ELF64_LOG=str(log)))
        text = result.stdout + result.stderr
        if 'elf64' in command and log.exists():
            text += log.read_text()
        stages.append(dict(args=command, exitCode=result.returncode, output=text))
        (out / 'stages.json').write_text(json.dumps(stages, indent=2))
        if error is None:
            if result.returncode:
                raise ValueError(stages[-1])
        elif result.returncode <= 0 or error not in text:
            raise ValueError(stages[-1])
        return result.stdout

    def native(folder, source, expected):
        artifact = folder / 'program'
        run(folder, COMPILER, 'elf64', source, '-o', artifact)
        if artifact.read_bytes()[:5] != b'\x7fELF\x02' or run(folder, artifact) != expected:
            raise ValueError(source)

    for op, stem in [('CODEPTR', 'codeptr_routines'), ('LPTR', 'lptr_label')]:
        base = ROOT / 'tests/sadd_model'
        source = base / (stem + '.uxb')
        for engine in ('AST', 'MIR', 'JS', 'WASM', 'ELF64'):
            folder = out / stem / engine
            folder.mkdir(parents=True)
            if engine in ('AST', 'MIR'):
                run(folder, COMPILER, 'run', '-e', engine.lower(), source, '--out-root', folder,
                    error='an interpreter has no code address')
            elif engine == 'JS':
                run(folder, COMPILER, 'jsw', source, '--out-root', folder, '--js-out', folder / 'program.js')
                run(folder, 'node', 'program.js', error='pointer values are not available')
            elif engine == 'WASM':
                run(folder, COMPILER, 'wat', source, '--out-root', folder, '--emit-wasm',
                    '--wat-out', folder / 'program.wat', '--wasm-out', folder / 'program.wasm',
                    '--wat2wasm=' + shutil.which('wat2wasm'), error='no WASM function or host implementation for ' + op)
            else:
                native(folder, source, (base / 'expected' / (stem + '.txt')).read_text())
                missing = folder / 'missing.uxb'
                missing.write_text(f'DIM p AS PTR = {op}(missingRoutine)\n')
                run(folder, COMPILER, 'elf64', missing, '-o', 'unexpected', error='unknown symbol: missingroutine')
                if (folder / 'unexpected').exists():
                    raise ValueError(missing)
            checks.append(dict(name=stem + '/' + engine, passed=True))

    forward = out / 'forward'
    forward.mkdir()
    native(forward, ROOT / 'tests/declare_siki/declare_codeptr_ileri.uxb', '7\n')
    if identity != hashes():
        raise ValueError('Compiler changed')
    (out / 'results.json').write_text(json.dumps(dict(**identity, checks=checks), indent=2))
    print('S-076 passed 3 ELF64 programs, 2 unknown targets and 8 profile rejections')


if __name__ == '__main__':
    verify(Path(sys.argv[1]).resolve())
