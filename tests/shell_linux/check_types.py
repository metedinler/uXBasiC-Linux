"""Verify SHELL option diagnostics before host selection on all Linux routes."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROUTES = {'AST': ['run', '-e', 'ast'], 'MIR': ['run', '-e', 'mir'],
          'JS': ['jsw'], 'WASM': ['wat'], 'ELF64': ['elf64']}


def cases():
    for key in ('OUTVAR', 'ERRVAR'):
        yield key, f'DIM v AS I32\nSHELL "true" {key} v', 'target must be STRING'
    for key in ('RUNPATH', 'OUTPATH', 'ERRPATH'):
        yield key, f'SHELL "true" {key} 42', 'must be STRING'
    yield 'TIMEOUT', 'SHELL "true" TIMEOUT "bad"', 'must be an integer'
    yield 'CODEVAR', 'DIM v AS STRING\nSHELL "true" CODEVAR v', 'target must be integer'


def verify(compiler, output):
    results = []
    for key, source, error in cases():
        for engine, route in ROUTES.items():
            with tempfile.TemporaryDirectory() as folder:
                work = Path(folder)
                log = work / 'compiler.log'
                (work / 'bad.uxb').write_text(source + '\n')
                args = ['-o', 'unexpected'] if engine == 'ELF64' else ['--out-root', folder]
                stage = subprocess.run([compiler, *route, 'bad.uxb', *args], cwd=work, timeout=30,
                                       env=dict(os.environ, UXB_ELF64_LOG=str(log)),
                                       capture_output=True, text=True)
                text = stage.stdout + stage.stderr
                if log.exists():
                    text += log.read_text()
                passed = (stage.returncode > 0 and f'SHELL {key} {error}' in text
                          and not (work / 'unexpected').exists())
                results.append(dict(option=key, engine=engine, passed=passed, source=source,
                                    exitCode=stage.returncode, output=text))
    output.write_text(json.dumps(results, indent=2))
    failed = [r for r in results if not r['passed']]
    if failed:
        raise ValueError(failed[0])
    print(f'SHELL type diagnostics {len(results)}/{len(results)}')


if __name__ == '__main__':
    verify(Path(sys.argv[1]).resolve(), Path(sys.argv[2]))
