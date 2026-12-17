"""Compare completed ctypes tests and native probes to public ELF symbols."""
import json
from pathlib import Path
import subprocess
import sys


def symbols(path, flag, kind):
    text = subprocess.check_output(['nm', '-D', flag, str(path)], text=True)
    return {row[-1] for line in text.splitlines() if len(row := line.split()) >= 2
            and row[-2] == kind and not row[-1].startswith('_Z')}


def main(root):
    calls = json.loads((root / 'checked_calls.json').read_text())
    # An import is evidence of linkage, not a per-function execution counter.
    # Also require the corresponding assertion-based executable to succeed.
    linked = {}
    for lib, binary, prefixes in [('uxclz', 'uxclz_smoke', ('uxclz_',)),
                                  ('uxb_bigfp', 'bigfp_api', ('uxb_', '__uxb_'))]:
        probe = root / binary
        subprocess.run([str(probe)], check=True)
        imports = symbols(probe, '--undefined-only', 'U')
        linked[lib] = {name for name in imports if name.startswith(prefixes)}
    runtime = json.loads((root / 'runtime_calls.json').read_text())
    traced = {symbol for case in runtime.values() for symbol in case['calls']}
    report = {}
    failed = []
    for lib in sorted({lib for lib, _ in calls} | linked.keys()):
        direct = {name for module, name in calls if module == lib}
        exercised = traced if lib == 'uxb_runtime' else set()
        checked = direct | linked.get(lib, set()) | exercised
        exported = symbols(root / f'lib{lib}.so', '--defined-only', 'T')
        missing = sorted(exported - checked)
        if not exported or checked - exported or missing:
            failed.append(lib)
        report[lib] = dict(exported=len(exported), covered=sorted(checked & exported),
                           ctypes_calls=sorted(direct), native_imports=sorted(linked.get(lib, set())),
                           runtime_calls=sorted(exercised), not_in_this_probe=missing, unknown=sorted(checked - exported))
        print(f'{lib} {len(checked & exported)}/{len(exported)}')
    (root / 'export_coverage.json').write_text(json.dumps(report, indent=2) + '\n')
    if failed:
        raise SystemExit('Check export_coverage.json for ' + ', '.join(failed))


if __name__ == '__main__':
    main(Path(sys.argv[1]).resolve())
