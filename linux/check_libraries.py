"""Linux x86-64 .so işlevlerini gerçek çağrılarla doğrula."""
import ctypes as c
from pathlib import Path
import sys
import json

calls = set()

root = Path(sys.argv[1]).resolve()
libs = {}
I, D, P, S, H = c.c_int, c.c_double, c.c_void_p, c.c_char_p, c.c_uint64


def call(lib, func, ret, types, *args):
    if lib not in libs:
        libs[lib] = c.CDLL(str(root / f"lib{lib}.so"))
    fn = getattr(libs[lib], func)
    fn.restype = ret
    fn.argtypes = types
    result = fn(*args)
    calls.add((lib, func))
    return result


def check(value, expected, name):
    if value != expected:
        raise RuntimeError(f"{name} beklenen {expected!r}, alınan {value!r}")


def handle(lib, fn, *args):
    h = call(lib, fn, P, [I] * len(args), *args)
    if not h:
        raise RuntimeError(f"{fn} nesne oluşturamadı")
    return h


sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tests/support"))
from check_numeric_libraries import check_uxaimath, check_uxstats
from check_math_buffers import check_math
from check_uxstats2 import check_uxstats2
from check_text_codecs import check_codecs
from check_uxmatrix import check_matrix
from check_uxgraph import check_graph
from check_uxdataset import check_dataset
from check_uxcollections import check_collections
check_dataset(call)
from check_uxnn import check_nn
check_nn(call)
from check_uxnn2 import check_nn2
check_nn2(call)
from check_uxnn3 import check_nn3
check_nn3(call)
from check_uxtensor import check_tensor
check_tensor(call)
check_graph(call)
check_matrix(call)
check_codecs(call)
check_uxstats2(call)
check_math(call)
check_uxaimath(call)
check_uxstats(call)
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

from check_extended_fp import check_fp
check_fp(call)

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

check(call("uxffi", "uxffi_version", I, []), 131, "FFI ABI")
check(call("uxffi", "uxffi_max_args", I, []), 10, "FFI argument limit")
# ABI10 STRPTR transfers ownership of a bounded copy through a one-use token.
def backend_token():
    token, status, error = H(), D(), c.create_string_buffer(256)
    ok = call("uxffi", "uxffi_invoke10", I, [S, S, I, I, P, P, P, P, P, S, I],
              bytes(root / "libuxnn2.so"), b"uxnn2_backend", 7, 0, None, None, None,
              c.byref(token), c.byref(status), error, len(error))
    check(ok, 1, f"FFI STRPTR {error.value!r}")
    return token.value


token = backend_token()
buf = c.create_string_buffer(128)
check(call("uxffi", "uxffi_copy_string", I, [c.c_uint32, S, I], token, buf, len(buf)), 1, "FFI copy")
check(buf.value, call("uxnn2", "uxnn2_backend", S, []), "FFI text")
check(call("uxffi", "uxffi_string_length", I, [c.c_uint32], token), 0, "FFI released token")
token = backend_token()
check(call("uxffi", "uxffi_release_handle", I, [c.c_uint32], token), 1, "explicit release")
check(call("uxffi", "uxffi_release_handle", I, [c.c_uint32], token), 0, "duplicate release")
pending = [backend_token(), backend_token()]
check(pending[0] != pending[1], True, "distinct active tokens")
call("uxffi", "uxffi_clear_handles", None, [])
for token in pending:
    check(call("uxffi", "uxffi_string_length", I, [c.c_uint32], token), 0, "cleared token")
call("uxffi", "uxffi_shutdown", None, [])
big = handle("uxb_bigfp", "uxb_bigf_init", 256)
try:
    check(call("uxb_bigfp", "uxb_bigf_from_str", I, [S, P], b"12.5", big), 1, "MPFR parse")
    text = c.create_string_buffer(256)
    call("uxb_bigfp", "uxb_bigf_to_str", None, [P, S, I], big, text, len(text))
    check(float(text.value), 12.5, "MPFR output")
finally:
    call("uxb_bigfp", "uxb_bigf_free", None, [P], big)

def check_rational():
    def rat(service, a, b=0):
        return call("uxb_runtime", "__uxb_rt_rational", c.c_int64, [c.c_int64] * 3, service, a, b)

    # Public service numbers are also the WASM host contract.
    half, third = rat(171, 2, 4), rat(171, -1, -3)
    check(rat(176, rat(172, half, third), rat(171, 5, 6)), -1, "RATIONAL.ADD")
    check(rat(176, rat(173, half, third), rat(171, 1, 6)), -1, "RATIONAL.SUB")
    check(rat(176, rat(174, half, third), rat(171, 1, 6)), -1, "RATIONAL.MUL")
    check(rat(176, rat(175, half, third), rat(171, 3, 2)), -1, "RATIONAL.DIV")
    check(rat(177, rat(170, 1), half), -1, "RATIONAL.GT")
    check(rat(178, half, third), -1, "RATIONAL.NE")
    check(rat(179, half, third), 0, "RATIONAL.LT")
    check(rat(185, half, half), -1, "RATIONAL.LE")
    check(rat(186, third, half), 0, "RATIONAL.GE")


check_rational()


def check_unicode_and_negation():
    lib = "uxb_runtime"
    span = call(lib, "__uxb_rt_str_span", P, [S, H], b"a\0b", 3)
    check(call(lib, "__uxb_rt_strlen", H, [P], span), 3, "counted string")
    check(call(lib, "__uxb_rt_str_span", P, [S, H], None, 1), None, "invalid span")
    value = "e\u0301😀"
    raw = value.encode()
    for name, expected in (("graphemes", 2), ("cplen", 3), ("utf16len", 4)):
        check(call(lib, "__uxb_rt_" + name, H, [S], raw), expected, name)
    check(call(lib, "__uxb_rt_asciilen", H, [S], b"uxb"), 3, "ASCII length")
    check(call(lib, "__uxb_rt_cpwidth", H, [S, H], raw, 3), 4, "UTF-8 width")
    ptr = call(lib, "__uxb_rt_wstrptr", P, [S], raw)
    if not ptr:
        raise AssertionError("missing WSTRPTR")
    check(c.string_at(ptr, 10), value.encode("utf-16le") + bytes(2), "UTF-16")
    quad = "uxb_fp128"
    size = call(quad, "uxb_f128_storage_size", I, [])
    x, y, expected = (c.create_string_buffer(size) for _ in range(3))
    call(quad, "uxb_f128_from_str", None, [S, P], b"1.25", x)
    call(quad, "uxb_f128_from_str", None, [S, P], b"-1.25", expected)
    call(quad, "uxb_f128_neg", None, [P, P], x, y)
    check(call(quad, "uxb_f128_cmp", I, [P, P], y, expected), 0, "F128 negation")


check_unicode_and_negation()


def check_slot_runtime():
    lib = 'uxb_runtime'
    callback_type = c.CFUNCTYPE(I, I, I, c.POINTER(I), P)

    @callback_type
    def callback(slot, value, out, context):
        out[0] = value + slot + c.cast(context, c.POINTER(I))[0]
        return 1

    check(call(lib, 'uxb_rt_init', I, []), 1, 'runtime init')
    try:
        name = c.create_string_buffer(128)
        check(call(lib, 'uxb_rt_backend', I, [P, I], name, len(name)), 1, 'backend')
        check(bool(name.value), True, 'backend name')
        for invalid in (-1, 256):
            check(call(lib, 'uxb_slot_bind', I, [I, I, S], invalid, 1, b'tick'), 0, 'range')
            check(b'0..255' in call(lib, 'uxb_last_error', S, []), True, 'range diagnostic')
        context = I(7)
        result = I()
        for kind, run in enumerate(('uxb_task_trigger', 'uxb_pipe_run',
                                    'uxb_thread_start', 'uxb_parallel_run'), 1):
            slot = 255 if kind % 2 else 0
            check(call(lib, 'uxb_task_register', I, [I, I, S], slot, kind, b'tick'), 1, run)
            check(call(lib, 'uxb_slot_bind', I, [I, I, S], slot, kind, b'alias'), 1, run)
            check(call(lib, run, I, [I, I, P], slot, 5, c.byref(result)), 0, 'stale callback')
            check(call(lib, 'uxb_task_set_callback', I, [I, callback_type, P],
                       slot, callback, c.byref(context)), 1, 'callback')
            for prefix in ('uxb_slot_', 'uxb_task_'):
                check(call(lib, prefix + 'off', I, [I], slot), 1, 'off')
                check(call(lib, run, I, [I, I, P], slot, 5, c.byref(result)), 0, 'disabled')
                check(call(lib, prefix + 'on', I, [I], slot), 1, 'on')
                result.value = -1
                check(call(lib, run, I, [I, I, P], slot, 5, c.byref(result)), 1, run)
                check(result.value, 12 + slot, run)
            check(call(lib, 'uxb_slot_control', I, [I, I], slot, 0), 1, 'control')
    finally:
        check(call(lib, 'uxb_rt_shutdown', I, []), 1, 'runtime shutdown')


check_slot_runtime()

def check_shell_runtime():
    import tempfile
    import time

    with tempfile.TemporaryDirectory() as cwd:
        path = Path(cwd)
        code = I(-1)
        args = [S, S, S, S, P]
        check(call('uxb_runtime', 'uxb_shell_start', I, args, b'true',
                   bytes(path / 'missing'), None, None, c.byref(code)), 0, 'invalid RUNPATH')
        check(call('uxb_runtime', 'uxb_shell_start', I, args,
                   b'printf output; printf error >&2; touch done; exit 23',
                   bytes(path), b'out $HOME', b'err $HOME', c.byref(code)), 1, 'shell start')
        check(code.value, 0, 'launch status')
        deadline = time.monotonic() + 4
        while not (path / 'done').exists():
            if time.monotonic() > deadline:
                raise RuntimeError('NOWAIT did not finish')
            time.sleep(0.02)
        check((path / 'out $HOME').read_bytes(), b'output', 'NOWAIT OUTPATH')
        check((path / 'err $HOME').read_bytes(), b'error', 'NOWAIT ERRPATH')

    def execute(command, cwd=b'', timeout=2000, capacity=256):
        out, err = c.create_string_buffer(capacity), c.create_string_buffer(capacity)
        code = I()
        rc = call('uxb_runtime', 'uxb_shell_run', I, [S, S, I, P, I, P, I, P],
                  command, cwd, timeout, out, capacity, err, capacity, c.byref(code))
        return rc, code.value, out.value, err.value

    check(execute(b'printf one; printf two >&2; exit 23'), (1, 23, b'one', b'two'), 'shell')
    check(execute(b'exit 124'), (1, 124, b'', b''), 'shell exit 124')
    check(execute(b'printf start; sleep 3', timeout=200), (0, 124, b'start', b''), 'timeout')
    check(execute(b'printf skip', cwd=b'/dev/null/no-directory')[0], 0, 'bad RUNPATH')
    check(execute(b'printf abcdef', capacity=4), (1, 0, b'abc', b''), 'small capture')
    check(execute(b"head -c 70000 /dev/zero | tr '\\0' x", capacity=70001),
          (1, 0, b'x' * 70000, b''), 'large capture')


check_shell_runtime()


check_collections(call)

print(f"{len(libs)} C kitaplığı doğrulandı.")
if len(sys.argv) == 3:
    Path(sys.argv[2]).write_text(json.dumps(sorted(calls), indent=2) + "\n")
