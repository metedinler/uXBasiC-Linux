"""Linux x86-64 .so işlevlerini gerçek çağrılarla doğrula."""
import ctypes as c
from pathlib import Path
import sys

root = Path(sys.argv[1]).resolve()
libs = {}
I, D, P, S, H = c.c_int, c.c_double, c.c_void_p, c.c_char_p, c.c_uint64


def call(lib, func, ret, types, *args):
    if lib not in libs:
        libs[lib] = c.CDLL(str(root / f"lib{lib}.so"))
    fn = getattr(libs[lib], func)
    fn.restype = ret
    fn.argtypes = types
    return fn(*args)


def check(value, expected, name):
    if value != expected:
        raise RuntimeError(f"{name} beklenen {expected!r}, alınan {value!r}")


def handle(lib, fn, *args):
    h = call(lib, fn, P, [I] * len(args), *args)
    if not h:
        raise RuntimeError(f"{fn} nesne oluşturamadı")
    return h


check(call("uxaimath", "uxaimath_sigmoid", D, [D], 0), 0.5, "sigmoid")
values = (D * 3)(3, 5, 10)
check(call("uxstats", "uxstats_mean_f64", D, [P, I], values, 3), 6, "ortalama")

for lib, prefix in [("uxmath", "uxmath"), ("uxmathcore", "uxmath"), ("uxstats2", "uxstats2")]:
    h = handle(lib, prefix + "_vec_create", 4)
    call(lib, prefix + "_vec_push", I, [P, D], h, 4.25)
    check(call(lib, prefix + "_vec_get", D, [P, I], h, 0), 4.25, lib)
    call(lib, prefix + "_vec_free", None, [P], h)

for lib, prefix, args, getter, expected in [
    ("uxdataset", "uxdataset", (4, 2, 1), "input_dim", 2),
    ("uxnn", "uxnn_network", (), "layer_count", 0),
    ("uxnn2", "uxnn2_network", (5,), "input_dim", 5),
    ("uxnn3", "uxnn3_dataset", (3, 2, 1), "rows", 3),
    ("uxgraph", "uxgraph", (7, 0), "vcount", 7),
    ("uxmatrix", "uxmatrix", (3, 4), "cols", 4),
]:
    h = handle(lib, prefix + "_create", *args)
    check(call(lib, prefix + "_" + getter, I, [P], h), expected, lib)
    call(lib, prefix + "_free", None, [P], h)

for width in [80, 128]:
    lib = f"uxb_fp{width}"
    prefix = f"uxb_f{width}_"
    a, b, total, expected = [c.c_longdouble() for _ in range(4)]
    for dest, val in [(a, b"21.5"), (b, b"20.5"), (expected, b"42")]:
        call(lib, prefix + "from_str", None, [S, P], val, c.byref(dest))
    call(lib, prefix + "add", None, [P, P, P], c.byref(a), c.byref(b), c.byref(total))
    check(call(lib, prefix + "cmp", I, [P, P], c.byref(total), c.byref(expected)), 0, lib)

rx = call("uxregex", "uxregex_compile", H, [S, c.c_uint32], b"^ux[0-9]+$", 0)
for text, expected in [(b"ux42", 1), (b"ux", 0)]:
    check(call("uxregex", "uxregex_is_match", I, [H, S], rx, text), expected, "uxregex")
call("uxregex", "uxregex_free", None, [H], rx)


def blob(h):
    ptr = call("uxcompress", "uxcompress_blob_data", P, [H], h)
    size = call("uxcompress", "uxcompress_blob_size", H, [H], h)
    if not ptr or not size:
        raise RuntimeError("Sıkıştırma arabelleği boş")
    return ptr, size


data = b"uxbasic" * 40
compressed = call("uxcompress", "uxcompress_string", H, [S, I], data, 3)
plain = call("uxcompress", "uxdecompress_buffer", H, [P, H, H], *blob(compressed), len(data))
check(c.string_at(*blob(plain)), data, "uxcompress")
for h in (compressed, plain):
    call("uxcompress", "uxcompress_blob_free", None, [H], h)

print(f"{len(libs)} C kitaplığı doğrulandı.")
