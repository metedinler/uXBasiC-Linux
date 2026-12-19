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
