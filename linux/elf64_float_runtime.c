#include <math.h>
#include <stdio.h>

// Match UXBFloatToText, including the spelling of non-finite values.
int uxb_print_float(int digits, double value) {
    if (value == 0.0) return printf("0");
    else if (isnan(value)) return printf("NAN");
    else if (isinf(value)) return printf("%s", signbit(value) ? "-INF" : "INF");
    else return printf("%.*g", digits, value);
}
