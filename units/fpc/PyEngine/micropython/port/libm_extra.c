// The few functions of <math.h> that lib/libm_dbl leaves to the system.
// Part of Python_to_Pascal (MIT, see LICENSE).

#include <math.h>

double fabs(double x) {
    return __builtin_fabs(x);
}

double copysign(double x, double y) {
    return __builtin_copysign(x, y);
}

double nan(const char *tag) {
    (void)tag;
    return __builtin_nan("");
}

double log2(double x) {
    if (!(x > 0) || isinf(x)) {
        return log(x);
    }
    int e;
    double m = frexp(x, &e);
    // exact for the powers of 2, and no cancellation close to 1
    if (m == 0.5) {
        return e - 1;
    }
    if (m < 0.70710678118654752440) {
        m *= 2;
        e--;
    }
    return e + log(m) * 1.44269504088896340736;
}
