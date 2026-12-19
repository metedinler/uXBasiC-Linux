"""Exercise in-place uxmath operations against independently calculated results."""
import ctypes as c
from random import Random


def verify(path):
    lib = c.CDLL(str(path))
    ptr, integer, real = c.c_void_p, c.c_int, c.c_double

    def bind(name, result, *args):
        fn = getattr(lib, 'uxmath_' + name)
        fn.argtypes, fn.restype = args, result
        return fn

    matrix = bind('mat_create', ptr, integer, integer)
    release = bind('mat_free', None, ptr)
    put = bind('mat_set', integer, ptr, integer, integer, real)
    get = bind('mat_get', real, ptr, integer, integer)
    multiply = bind('mat_mul', integer, ptr, ptr, ptr)
    transpose = bind('mat_transpose', integer, ptr, ptr)
    vector = bind('vec_create', ptr, integer)
    free = bind('vec_free', None, ptr)
    push = bind('vec_push', integer, ptr, real)
    element = bind('vec_get', real, ptr, integer)
    count = bind('vec_count', integer, ptr)
    integrate = bind('poly_integral_coeff', integer, ptr, ptr, real)
    derive = bind('poly_derivative_coeff', integer, ptr, ptr)
    apply = bind('mat_vec_mul', integer, ptr, ptr, ptr)

    def check(actual, expected):
        if actual != expected:
            raise AssertionError((actual, expected))

    rng = Random(371)
    for n in range(1, 9):
        a, b, v = matrix(n, n), matrix(n, n), vector(n)
        try:
            x, y = [[rng.randint(-5, 5) for _ in range(n*n)] for _ in range(2)]
            product = [sum(x[r*n+k]*y[k*n+s] for k in range(n))
                       for r in range(n) for s in range(n)]
            for dest in (a, b):
                for i in range(n*n):
                    check(put(a, i//n, i%n, x[i]), 1)
                    check(put(b, i//n, i%n, y[i]), 1)
                check(multiply(a, b, dest), 1)
                check([get(dest, i//n, i%n) for i in range(n*n)], product)
                check(transpose(dest, dest), 1)
                check([get(dest, i%n, i//n) for i in range(n*n)], product)

            coeff = [(i+1)*rng.randint(-8, 8) for i in range(n)]
            for value in coeff:
                check(push(v, value), 1)
            check(integrate(v, v, 7), 1)
            check(count(v), n+1)
            check([element(v, i) for i in range(n+1)], [7]+[val/(i+1) for i, val in enumerate(coeff)])
            check(derive(v, v), 1)
            check(count(v), n)
            check([element(v, i) for i in range(n)], coeff)
            check(apply(a, v, v), 1)
            check([element(v, i) for i in range(n)],
                  [sum(x[i*n+k]*coeff[k] for k in range(n)) for i in range(n)])
        finally:
            free(v)
            release(a)
            release(b)


if __name__ == '__main__':
    import resource
    import sys

    # A broken in-place integral can append while iterating over its own output.
    soft, hard = resource.getrlimit(resource.RLIMIT_AS)
    limit = 128 * 1024 * 1024
    if soft != resource.RLIM_INFINITY:
        limit = min(limit, soft)
    resource.setrlimit(resource.RLIMIT_AS, (limit, hard))
    verify(sys.argv[1])
