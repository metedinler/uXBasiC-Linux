"""Linux SHELL capture, process group timeout and asynchronous launch."""
import concurrent.futures
import os
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import time

suite = Path(__file__).resolve().parent
runner = Path(sys.argv[1]).resolve()


def run(mode, case, cwd, out):
    if mode == 'ELF64':
        log = cwd / (case + '.log')
        program = cwd / (case + '.elf')
        build = subprocess.run([runner, 'elf64', suite / case, '-o', program], cwd=cwd,
                               env=dict(os.environ, UXB_ELF64_LOG=str(log)),
                               capture_output=True, timeout=30)
        if build.returncode:
            if log.exists():
                build.stderr += log.read_bytes()
            return build
        result = subprocess.run([program], cwd=cwd, capture_output=True, timeout=8)
        (cwd / out).write_bytes(result.stdout)
        return result
    return subprocess.run([runner, 'run', suite / case, '--interpreter-backend', mode,
                           '--console-mode', 'CAPTURE', '--program-output-out', out],
                          cwd=cwd, capture_output=True, timeout=8)


def check(mode):
    with tempfile.TemporaryDirectory() as tmp:
        cwd = Path(tmp)
        (cwd / 'work dir').mkdir()
        (cwd / 'work dir/input.txt').write_bytes(b'ok')
        for name in ['empty.txt', 'empty.err', '.uxb_shell_stdout.tmp', '.uxb_shell_stderr.tmp']:
            (cwd / name).write_bytes(b'preserve')
        result = run(mode, 'capture.uxb', cwd, 'capture.txt')
        if result.returncode:
            raise RuntimeError((mode, result.stdout, result.stderr))
        for name, expected in {
            'capture.txt': b'First\nSecond\n23\nready\n0\n124\nok\n0\n124\n0\n',
            'out.txt': b'First', 'err.txt': b'Second',
            'empty.txt': b'', 'empty.err': b'',
            '.uxb_shell_stdout.tmp': b'preserve', '.uxb_shell_stderr.tmp': b'preserve',
        }.items():
            actual = (cwd / name).read_bytes()
            if actual != expected:
                raise AssertionError((mode, name, actual, expected))
        reuse = run(mode, 'reuse.uxb', cwd, 'reuse.txt')
        if reuse.returncode or (cwd / 'reuse.txt').read_bytes() != b'hello\n0\n0\nagain\n0\n0\nagain\n0\n0\n':
            raise AssertionError((mode, reuse.stdout, reuse.stderr))
        bad = run(mode, 'duplicate.uxb', cwd, 'bad.txt')
        if not 0 < bad.returncode < 124 or b'duplicate SHELL option: TIMEOUT' not in bad.stdout + bad.stderr:
            raise AssertionError((bad.returncode, bad.stdout, bad.stderr))
        time.sleep(0.8)
        if (cwd / 'late').exists():
            raise AssertionError('child survived SHELL timeout')
        print('PASS', mode, 'capture, paths, codes, timeout, group cleanup, duplicate')


def check_nowait(mode):
    with tempfile.TemporaryDirectory() as tmp:
        cwd = Path(tmp)
        job = cwd / 'job $HOME'
        job.mkdir()
        result = run(mode, 'nowait.uxb', cwd, 'status')
        if result.returncode or (cwd / 'status').read_bytes() != b'0\n':
            raise AssertionError((mode, result.returncode, result.stdout, result.stderr))
        # Release the child only after the compiler has returned. No timing
        # threshold can confuse a slow machine with synchronous execution.
        if (job / 'done').exists():
            raise AssertionError('NOWAIT waited for the child')
        (job / 'release').write_bytes(b'after return')
        deadline = time.monotonic() + 4
        while not (job / 'done').exists():
            if time.monotonic() > deadline:
                raise AssertionError('missing child output')
            time.sleep(0.02)
        for name, data in [('out file', b'after return'), ('err file', b'diagnostics')]:
            if (job / name).read_bytes() != data:
                raise AssertionError((mode, name))
        for case, message in [
            ('nowait_bad_dir.uxb', b'NOWAIT launch failed'),
            ('nowait_timeout.uxb', b'NOWAIT cannot use TIMEOUT'),
            ('nowait_capture.uxb', b'NOWAIT cannot use OUTVAR/ERRVAR'),
        ]:
            bad = run(mode, case, cwd, 'bad.txt')
            if not 0 < bad.returncode < 124 or message not in bad.stdout + bad.stderr:
                raise AssertionError((case, bad.returncode, bad.stdout, bad.stderr))
        print('PASS', mode, 'NOWAIT launch, literal paths, output, invalid combinations')


def identity():
    compiler = Path(os.getenv('UXB') or runner.parent / 'out/uxbasic')
    return dict(compiler=str(runner), compilerSha256=hashlib.sha256(runner.read_bytes()).hexdigest(),
                linuxCompilerSha256=hashlib.sha256(compiler.read_bytes()).hexdigest())


if __name__ == '__main__':
    report = identity()
    modes = ('AST', 'MIR', 'ELF64')
    with concurrent.futures.ThreadPoolExecutor(3) as workers:
        list(workers.map(check, modes))
        list(workers.map(check_nowait, modes))
    if report != identity():
        raise ValueError('Compiler changed')
    if len(sys.argv) > 2:
        report['checks'] = [dict(name='shell_linux/' + mode, passed=True) for mode in modes]
        with Path(sys.argv[2]).open('x') as stream:
            json.dump(report, stream, indent=2)
