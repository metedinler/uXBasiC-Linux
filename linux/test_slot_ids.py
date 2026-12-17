"""Check the entire slot table using different registration and trigger radices."""
from pathlib import Path
import subprocess
import tempfile


def sweep(shared):
    runner = Path(__file__).resolve().with_name("run_uxb.sh")
    ids = range(256)
    expected = [str(i) for i in ids]
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder) / "slot_sweep.uxb"
        events = [f"EVENT Tick{i}\n PRINT {i}\nEND EVENT" for i in ids]
        bindings = [f" Lane{i} 0x{i:02X} ON EVENT Tick{i}" for i in ids]
        triggers = [f"TRIGGER SLOT 0b{i:b}" for i in ids]
        if shared:
            events = ["EVENT Tick\n PRINT TASKIN\nEND EVENT"]
            bindings = [f" Lane{i} 0x{i:02X} {'OFF' if i % 2 else 'ON'} EVENT Tick" for i in ids]
            calls = [f"TRIGGER SLOT 0b{i:b}, {i}" for i in ids]
            invert = [f"{'ON' if i % 2 else 'OFF'} SLOT Lane{i}" for i in ids]
            triggers = calls + invert + calls
            expected = expected[::2] + expected[1::2]
        path.write_text("\n".join([*events, "SLOT", *bindings, "END SLOT", *triggers]) + "\n")
        for mode in ("AST", "MIR", "ELF64"):
            command = [runner, "run", path, "--interpreter-backend", mode]
            if mode == "ELF64":
                program = Path(folder) / "sweep"
                subprocess.run([runner, "elf64", path, "-o", program], cwd=folder,
                               check=True, timeout=90)
                command = [program]
            result = subprocess.run(
                command,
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
            print(f"PASS {mode} 256 SLOT IDs shared={shared}")


if __name__ == "__main__":
    sweep(False)
    sweep(True)
