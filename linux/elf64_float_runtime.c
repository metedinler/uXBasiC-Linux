#include <math.h>
#include <stdio.h>

// Match UXBFloatToText, including the spelling of non-finite values.
void uxb_print_float(int digits, double value) {
    if (value == 0.0) fputs("0", stdout);
    else if (isnan(value)) fputs("NAN", stdout);
    else if (isinf(value)) fputs(signbit(value) ? "-INF" : "INF", stdout);
    else printf("%.*g", digits, value);
}
