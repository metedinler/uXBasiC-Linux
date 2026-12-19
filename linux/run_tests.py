"""AST, MIR ve JS için çıktı ve tanılama denetimleri."""
import subprocess
import sys
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
runner = root / "linux/run_uxb.sh"
log_path = root / "linux/out/tests.log"
log_path.parent.mkdir(exist_ok=True)
suites = sys.argv[1:] or ["tests/array_params", "tests/array_bounds", "tests/iterators",
                           "tests/oop_parity", "tests/memory_model", "tests/s778_regression", "tests/r2_contracts", "tests/byref_contract", "tests/r2_call_context",
                           "tests/kv_kapanis/s760_bigint_ops.uxb",
                           "tests/r2_option_result/istype_option_tmp.uxb",
                           "tests/r2_ptr_ref/ref_owner_copy.uxb",
                           "tests/r2_ptr_ref/ref_fresh.uxb",
                           "tests/r2_ptr_ref/ref_choice.uxb",
                           "tests/r2_ptr_ref/ref_param_live.uxb",
                           "tests/r2_ptr_ref/ref_param_bad.uxb",
                           "tests/r2_ptr_ref/ref_two_bad.uxb",
                           "tests/r2_ptr_ref/ref_other_live.uxb",
                           "tests/r2_ptr_ref/ref_stale_write.uxb",
                           "tests/r2_ptr_ref/ref_erase_bad.uxb",
                           "tests/r2_ptr_ref/ref_redim_bad.uxb",
                           "tests/r2_ptr_ref/ref_local_access.uxb",
                           "tests/r2_ptr_ref/ref_local_escape.uxb",
                           "tests/r2_ptr_ref/ref_copy_escape.uxb",
                           "tests/r2_ptr_ref/ref_safe_rebind.uxb",
                           "tests/r2_ptr_ref/ref_rebind_escape.uxb",
                           "tests/r2_ptr_ref/ref_branch_escape.uxb",
                           "tests/r2_ptr_ref/ref_managed_string_alias_copy.uxb",
                           "tests/r2_ptr_ref/ref_null_bad.uxb",
                           "tests/r2_recursive_type/deep_type_string_65.uxb",
                           "tests/r2_recursive_type/deep_type_cleanup_65.uxb"]


def read(path):
    return path.read_text(encoding="utf-8-sig").strip() if path.is_file() else ""


def run(cmd, cwd):
    p = subprocess.run(cmd, cwd=cwd, timeout=60, stdout=subprocess.PIPE,
                       stderr=subprocess.STDOUT, text=True, errors="replace")
    lines = [s for s in p.stdout.splitlines() if not s.startswith(("INFO:", "WARN:"))]
    return p.returncode, "\n".join(lines).strip()


def check(source, mode):
    with tempfile.TemporaryDirectory() as wd:
        if mode == "JS":
            js = Path(wd) / "program.js"
            rc, text = run([runner, "jsw", source, "--js-out", js], wd)
            if rc or not js.exists():
                return rc or 1, text
            return run(["node", js], wd)
        return run([runner, "run", source, "--interpreter-backend", mode], wd)


passed = failed = 0
with log_path.open("w") as log:
    for name in suites:
        suite = Path(name).resolve()
        if suite.is_file() and suite.suffix == ".uxb":
            cases = [suite]
            suite = suite.parent
        else:
            cases = sorted(suite.glob("*.uxb"))
        if not cases:
            print(f"Test bulunamadı {suite}", file=log)
            failed += 1
        # array_bounds requests JS by default. Other suites opt in per fixture.
        js_enabled = suite.name == "array_bounds"
        for source in cases:
            base = suite / "expected" / source.stem
            expected = Path(str(base) + ".txt")
            engines = read(Path(str(base) + ".engines.txt")).split()
            if not engines:
                engines = ["AST", "MIR"] + (["JS"] if js_enabled else [])
            substrings = dict(line.split("=", 1) for line in
                              read(Path(str(base) + ".contains.txt")).splitlines() if "=" in line)
            for mode in ("AST", "MIR", "JS"):
                if mode not in engines:
                    continue
                try:
                    status, output = check(source, mode)
                    if mode in substrings:
                        ok = status > 0 and bool(substrings[mode]) and substrings[mode] in output
                    else:
                        ok = status == 0 and expected.is_file() and output == read(expected)
                except (OSError, subprocess.TimeoutExpired) as exc:
                    ok, output, status = False, str(exc), -1
                if ok:
                    passed += 1
                else:
                    failed += 1
                    print(f"Başarısız {source} [{mode}] ({status})\n{output[:1500]}", file=log, flush=True)
print(f"PASS={passed} FAIL={failed}")
sys.exit(int(failed != 0 or passed == 0))
