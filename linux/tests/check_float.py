"""Compare ELF64 real arithmetic and output against independent precision limits."""
from pathlib import Path
import operator
import struct
import subprocess
import tempfile

VALUES = (-7.5, -0.125, 0.0, 0.25, 1.5, 3.0, 1024.5)
OPS = {"+": operator.add, "-": operator.sub, "*": operator.mul, "/": operator.truediv}


def text(value, bits):
    if bits == 32:
        value = struct.unpack("f", struct.pack("f", value))[0]
    return format(value, ".7g" if bits == 32 else ".16g") if value else "0"


def main():
    launcher = Path(__file__).resolve().parents[1] / "run_uxb.sh"
    source, expected = [], []
    for bits in (32, 64):
        a, b = f"a{bits}", f"b{bits}"
        source.extend((f"DIM {a} AS F{bits}", f"DIM {b} AS F{bits}"))
        for x in VALUES:
            source.append(f"{a} = {x}")
            for y in VALUES:
                source.append(f"{b} = {y}")
                for op, compute in OPS.items():
                    if op == "/" and not y:
                        continue
                    source.append(f"PRINT {a} {op} {b}")
                    # uXBasic real division promotes both F32 operands to F64.
                    result_bits = 64 if op == "/" else bits
                    expected.append((f"F{bits} {x} {op} {y}", text(compute(x, y), result_bits)))
                    if bits == 32 and op == "/":
                        source.append(f"PRINT CSNG({a} / {b})")
                        expected.append((f"CSNG({x} / {y})", text(x / y, 32)))
    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / "floats.uxb"
        exe = Path(tmp) / "floats"
        src.write_text("\n".join(source) + "\n", encoding="ascii")
        subprocess.run([launcher, "elf64", src, "-o", exe], check=True, timeout=90)
        actual = subprocess.check_output([exe], text=True, timeout=10).splitlines()
    if len(expected) != len(actual):
        raise SystemExit(f"Expected {len(expected)} lines, received {len(actual)}")
    for (expression, wanted), got in zip(expected, actual):
        if got != wanted:
            raise SystemExit(f"{expression} expected {wanted}, received {got}")
    print(f"PASS ELF64 {len(expected)} F32 and F64 results")


if __name__ == "__main__":
    main()
