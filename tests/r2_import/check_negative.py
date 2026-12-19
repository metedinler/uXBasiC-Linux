"""Reject missing, cyclic, executable and invalid bare imports on every route."""
from pathlib import Path
import json
import os
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'r2_numeric_surface'))
from run_tests import COMMANDS, six

compiler, out = [Path(arg).resolve() for arg in sys.argv[1:3]]
routes = COMMANDS.copy()
if sys.argv[3:] == ['--linux']:
    routes = {key: value for key, value in routes.items() if not key.endswith('-x64')}
    routes.update(JS=['jsw'], ELF64=['elf64'])
out.mkdir(parents=True)
for stem, body in [('circlea', 'IMPORT circleb'), ('circleb', 'IMPORT circlea'), ('sidefx', 'PRINT 17')]:
    (out / (stem + '.uxbh')).write_text(body + '\n')
modules = out / 'include/modules'
modules.mkdir(parents=True)
for stem, body in [('loopa', 'IMPORT "loopb" AS innerb'), ('loopb', 'IMPORT "loopa" AS innera'),
                   ('sidefx', 'PRINT 17')]:
    (modules / (stem + '.uxbh')).write_text(body + '\n')
checks = []
for name, stmt, expected in [
    ('quoted_cycle', 'IMPORT "loopa" AS outermod', 'LEX_INCLUDE_CYCLE'),
    ('quoted_effect', 'IMPORT "sidefx" AS outermod', 'UXB_HEADER_SIDE_EFFECT_NOT_ALLOWED'),
    ('cycle', 'IMPORT circlea', 'LEX_INCLUDE_CYCLE'),
    ('missing', 'IMPORT absentmodule133', 'LEX_INCLUDE_FAILED'),
    ('effect', 'IMPORT sidefx', 'UXB_HEADER_SIDE_EFFECT_NOT_ALLOWED'),
    ('dll', 'IMPORT DLL "foo.dll"', 'IMPORT: expected syntax'),
    ('abi', 'IMPORT(DLL, "foo.dll")', 'IMPORT: unsupported language'),
]:
    src = out / (name + '.uxb')
    src.write_text(stmt + '\nPRINT 42\n')
    for engine, flags in routes.items():
        folder = out / name / engine
        folder.mkdir(parents=True)
        if engine == 'ELF64':
            log = folder / 'elf.log'
            stage = six.run([compiler, *flags, src, '-o', folder / 'unexpected'], folder, 20,
                            env=dict(os.environ, UXB_ELF64_LOG=str(log)))
            if log.exists():
                stage['stderr'] += log.read_text()
        else:
            stage = six.run([compiler, *flags, src, '--out-root', folder], folder, 20)
        ok = (stage['exitCode'] > 0 and not stage['timedOut']
              and not (folder / 'unexpected').exists() and expected in stage['stdout'] + stage['stderr'])
        checks.append(dict(name=name, engine=engine, passed=ok, stage=stage))
        if not ok:
            print(name, engine, stage['stdout'][:160])
(out / 'checks.json').write_text(json.dumps(checks, indent=2))
passed = sum(c['passed'] for c in checks)
print(f'IMPORT diagnostics {passed}/{len(checks)}')
sys.exit(int(passed != len(checks)))
