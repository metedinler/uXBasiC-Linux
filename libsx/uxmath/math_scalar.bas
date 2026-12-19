' Scalar uxmath operations shared by native and web targets.
FUNCTION Version() AS I32
    RETURN 1001
END FUNCTION

FUNCTION ReLU(x AS F64) AS F64
    IF x > 0.0 THEN RETURN x
    RETURN 0.0
END FUNCTION

FUNCTION DReLU(x AS F64) AS F64
    IF x > 0.0 THEN RETURN 1.0
    RETURN 0.0
END FUNCTION

FUNCTION Sigmoid(x AS F64) AS F64
    DIM z AS F64
    IF x >= 0.0 THEN RETURN 1.0 / (1.0 + EXP(-x))
    z = EXP(x)
    RETURN z / (1.0 + z)
END FUNCTION

FUNCTION DSigmoidFromOutput(y AS F64) AS F64
    RETURN y * (1.0 - y)
END FUNCTION

FUNCTION Tanh(x AS F64) AS F64
    IF ABS(x) < 0.001 THEN
        DIM square AS F64 = x * x
        RETURN x * (1.0 - square * (1.0 / 3.0 - square * (2.0 / 15.0)))
    END IF
    DIM z AS F64 = EXP(-2.0 * ABS(x))
    IF x < 0.0 THEN RETURN (z - 1.0) / (z + 1.0)
    RETURN (1.0 - z) / (1.0 + z)
END FUNCTION

FUNCTION DTanhFromOutput(y AS F64) AS F64
    RETURN 1.0 - y * y
END FUNCTION

FUNCTION ODE_Euler_Logistic(y0 AS F64, rate AS F64, capacity AS F64, t0 AS F64, t1 AS F64, steps AS I32) AS F64
    IF steps < 1 OR capacity = 0.0 THEN RETURN NAN
    DIM h AS F64 = (t1 - t0) / steps
    DIM y AS F64 = y0
    DIM i AS I32
    FOR i = 0 TO steps - 1
        y = y + h * (rate * y * (1.0 - y / capacity))
    NEXT
    RETURN y
END FUNCTION

FUNCTION ODE_RK4_Logistic(y0 AS F64, rate AS F64, capacity AS F64, t0 AS F64, t1 AS F64, steps AS I32) AS F64
    IF steps < 1 OR capacity = 0.0 THEN RETURN NAN
    DIM h AS F64 = (t1 - t0) / steps
    DIM y AS F64 = y0
    DIM i AS I32
    DIM midY AS F64
    DIM k1 AS F64
    DIM k2 AS F64
    DIM k3 AS F64
    DIM k4 AS F64
    FOR i = 0 TO steps - 1
        k1 = rate * y * (1.0 - y / capacity)
        midY = y + 0.5 * h * k1
        k2 = rate * midY * (1.0 - midY / capacity)
        midY = y + 0.5 * h * k2
        k3 = rate * midY * (1.0 - midY / capacity)
        midY = y + h * k3
        k4 = rate * midY * (1.0 - midY / capacity)
        y = y + h * (k1 + 2.0 * k2 + 2.0 * k3 + k4) / 6.0
    NEXT
    RETURN y
END FUNCTION
