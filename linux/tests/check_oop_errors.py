"""Check ELF64 diagnostics against the native expectations in oop_parity."""
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
SUITE = ROOT / "tests/oop_parity"


def check(source, needle):
    with tempfile.TemporaryDirectory() as tmp:
        exe = Path(tmp) / "case"
        log = Path(tmp) / "compiler.log"
        result = subprocess.run(
            [ROOT / "linux/run_uxb.sh", "elf64", source, "-o", exe],
            cwd=tmp, timeout=60, capture_output=True,
            env=dict(os.environ, UXB_ELF64_LOG=str(log)),
        )
        if result.returncode:
            stage = "compile"
            message = log.read_text(errors="replace")
        else:
            stage = "run"
            result = subprocess.run([exe], cwd=tmp, timeout=10, capture_output=True)
            message = result.stderr.decode(errors="replace")
        if result.returncode != 1 or needle not in message:
            raise SystemExit(f"FAIL {source.stem} {stage} rc={result.returncode} "
                             f"expected {needle!r}, got {message[-500:]!r}")
        print(f"PASS {stage} {source.stem}")


def main():
    for source in sorted(SUITE.glob("*.uxb")):
        expected = SUITE / "expected" / source.stem
        if expected.with_suffix(".txt").exists():
            continue
        lines = expected.with_suffix(".contains.txt").read_text(encoding="utf-8-sig")
        rules = dict(line.split("=", 1) for line in lines.splitlines() if "=" in line)
        needle = rules.get("ELF64") or rules.get("x64") or rules.get("MIR")
        if not needle:
            raise SystemExit(f"Missing native diagnostic expectation for {source.stem}")
        check(source, needle)


if __name__ == "__main__":
    main()
