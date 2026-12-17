"""Compare generated ELF64 arithmetic with Python's exact integer results."""
from pathlib import Path
import subprocess
import tempfile

MASK = (1 << 64) - 1
VALUES = (0, 1, 2, (1 << 32) + 1, MASK >> 1, 1 << 63, MASK - 1, MASK)
OPS = {
    "+": lambda a, b: (a + b) & MASK,
    "-": lambda a, b: (a - b) & MASK,
    "*": lambda a, b: (a * b) & MASK,
    "\\": lambda a, b: a // b,
    "MOD": lambda a, b: a % b,
    ">": lambda a, b: -int(a > b),
    ">=": lambda a, b: -int(a >= b),
    "<": lambda a, b: -int(a < b),
    "<=": lambda a, b: -int(a <= b),
    "=": lambda a, b: -int(a == b),
    "<>": lambda a, b: -int(a != b),
}


def main():
    launcher = Path(__file__).resolve().parents[1] / "run_uxb.sh"
    source = ["DIM a AS U64", "DIM b AS U64"]
    expected = []
    for a in VALUES:
        source.append(f"a = {a}")
        source.append("PRINT STR(a)")
        expected.append((f"STR({a})", str(a)))
        for b in VALUES:
            source.append(f"b = {b}")
            for op, compute in OPS.items():
                if b == 0 and op in ("\\", "MOD"):
                    continue
                source.append(f"PRINT a {op} b")
                expected.append((f"{a} {op} {b}", str(compute(a, b))))
    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / "u64.uxb"
        exe = Path(tmp) / "u64"
        src.write_text("\n".join(source) + "\n", encoding="ascii")
        subprocess.run([launcher, "elf64", src, "-o", exe], check=True, timeout=90)
        actual = subprocess.check_output([exe], text=True, timeout=10).splitlines()
    if len(expected) != len(actual):
        raise SystemExit(f"Expected {len(expected)} lines, received {len(actual)}")
    for (expression, wanted), got in zip(expected, actual):
        if got != wanted:
            raise SystemExit(f"{expression} expected {wanted}, received {got}")
    print(f"PASS ELF64 U64 {len(expected)} arithmetic, comparison and STR results")


if __name__ == "__main__":
    main()
