"""Measure one interpreter invocation per process on Linux, including compilation."""
from pathlib import Path
import argparse
import resource
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('engine', choices=('AST', 'MIR'))
parser.add_argument('count', type=int)
parser.add_argument('--kind', choices=('BIGI', 'BIGF', 'BIGD'), default='BIGI')
parser.add_argument('--loop', choices=('snapshot', 'while_wend', 'do_while', 'do_until',
                                       'loop_while', 'loop_until'), default='snapshot')
args = parser.parse_args()
if args.count < 100:
    parser.error('at least 100 iterations required for the saved value')

template = (root / f'tests/big_lifetime/{args.loop}.uxb').read_text()
with tempfile.TemporaryDirectory() as folder:
    src = Path(folder) / 'loop.uxb'
    src.write_text(template.replace('1000', str(args.count)).replace('BIGI,', args.kind + ',')
                   .replace('AS BIGI', 'AS ' + args.kind))
    proc = subprocess.run([root / 'linux/run_uxb.sh', 'run', src, '--interpreter-backend',
                           args.engine, '--out-root', folder], text=True,
                          capture_output=True, timeout=120)
    lines = [line for line in proc.stdout.splitlines() if not line.startswith('INFO:')]
    if proc.returncode or lines != ['101', str(args.count + 1)]:
        raise SystemExit(f'Unexpected result {proc.returncode} {proc.stdout} {proc.stderr}')
    peak = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss
    print('PASS', args.engine, args.kind, args.count, peak, 'KiB', *lines)
