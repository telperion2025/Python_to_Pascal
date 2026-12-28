// math.h for MicroPython in a Pascal program: the functions are those of
// lib/libm_dbl, so nothing here may come from the C library of the system,
// whose math.h has internal functions of the same names.
#ifndef PASMP_MATH_H
#define PASMP_MATH_H

typedef double double_t;
typedef float float_t;

#define NAN (__builtin_nanf(""))
#define INFINITY (__builtin_inff())
#define HUGE_VAL (__builtin_inf())
#define M_E 2.7182818284590452354
#define M_PI 3.14159265358979323846

#define FP_NAN 0
#define FP_INFINITE 1
#define FP_ZERO 2
#define FP_SUBNORMAL 3
#define FP_NORMAL 4
#define fpclassify(x) __builtin_fpclassify(FP_NAN, FP_INFINITE, FP_NORMAL, FP_SUBNORMAL, FP_ZERO, x)
#define isnan(x) __builtin_isnan(x)
#define isinf(x) __builtin_isinf_sign(x)
#define isfinite(x) __builtin_isfinite(x)
#define isnormal(x) __builtin_isnormal(x)
#define signbit(x) __builtin_signbit(x)

#define F1(f) double f(double);
F1(acos) F1(acosh) F1(asin) F1(asinh) F1(atan) F1(atanh) F1(ceil) F1(cos)
F1(cosh) F1(erf) F1(erfc) F1(exp) F1(expm1) F1(fabs) F1(floor) F1(lgamma)
F1(log) F1(log10) F1(log1p) F1(log2) F1(nearbyint) F1(rint) F1(round)
F1(sin) F1(sinh) F1(sqrt) F1(tan) F1(tanh) F1(tgamma) F1(trunc)
#undef F1
double atan2(double, double);
double copysign(double, double);
double fmod(double, double);
double frexp(double, int *);
double ldexp(double, int);
double modf(double, double *);
double nan(const char *);
double pow(double, double);
double scalbn(double, int);

#endif
