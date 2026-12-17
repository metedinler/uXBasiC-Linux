"""Check runtime effects in isolated processes, including normal and error exits."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile


def check_runtime(probe):
    cases = dict.fromkeys(('numbers', 'strings', 'memory', 'files', 'collections',
                           'iteration', 'locks', 'tasks'), b'')
    cases['exceptions'] = b'73\n'
    cases['console'] = b'\x1b[2J\x1b[H\x1b[37;40m\x1b[2;3Hvalue=-5 1.25 2.5 2/3\n'
    cases['fatal'] = b''
    evidence = {}
    env = dict(os.environ, LC_ALL='C', LD_LIBRARY_PATH=str(probe.parent))
    env.pop('UXB_TASK_WORKERS', None)
    for mode, expected in cases.items():
        with tempfile.TemporaryDirectory() as folder:
            result = subprocess.run([str(probe), mode], cwd=folder, env=env,
                                    input=b'42X\n', capture_output=True, timeout=20)
        calls = []
        errors = []
        for line in result.stderr.splitlines():
            if re.fullmatch(rb'@(?:__)?uxb_[a-z0-9_]+', line):
                calls.append(line[1:].decode('ascii'))
            else:
                errors.append(line)
        fatal = mode == 'fatal'
        if (not calls or result.returncode != int(fatal) or result.stdout != expected
                or errors != ([b'expected error'] if fatal else [])):
            raise SystemExit(f'{mode} rc={result.returncode} stdout={result.stdout!r} '
                             f'stderr={result.stderr!r}')
        evidence[mode] = dict(exit_code=result.returncode, calls=calls,
                              stdout=result.stdout.decode('ascii'))
        print(f'PASS {mode} ({len(set(calls))} symbols)')
    return evidence


if __name__ == '__main__':
    program = Path(sys.argv[1]).resolve()
    report = check_runtime(program)
    (program.parent / 'runtime_calls.json').write_text(json.dumps(report, indent=2) + '\n')
