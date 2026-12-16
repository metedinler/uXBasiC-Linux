"""Check the entire slot table using different registration and trigger radices."""
from pathlib import Path
import subprocess
import tempfile


def main():
    runner = Path(__file__).resolve().with_name("run_uxb.sh")
    ids = range(256)
    expected = [str(i) for i in ids]
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder) / "slot_sweep.uxb"
        events = [f"EVENT Tick{i}\n PRINT {i}\nEND EVENT" for i in ids]
        bindings = [f" Lane{i} 0x{i:02X} ON EVENT Tick{i}" for i in ids]
        triggers = [f"TRIGGER SLOT 0b{i:b}" for i in ids]
        path.write_text("\n".join([*events, "SLOT", *bindings, "END SLOT", *triggers]) + "\n")
        for mode in ("AST", "MIR"):
            result = subprocess.run(
                [runner, "run", path, "--interpreter-backend", mode],
                cwd=folder, text=True, capture_output=True, timeout=90,
            )
            lines = [s for s in result.stdout.splitlines() if not s.startswith(("INFO:", "WARN:"))]
            if result.returncode or lines != expected:
                first = next((i for i, pair in enumerate(zip(lines, expected))
                              if pair[0] != pair[1]), min(len(lines), len(expected)))
                raise SystemExit(
                    f"{mode} rc={result.returncode}, first difference at {first}, "
                    f"got {lines[first:first+3]} ({len(lines)} lines). {result.stderr[-300:]}"
                )
            print(f"PASS {mode} 256 SLOT IDs")


if __name__ == "__main__":
    main()
