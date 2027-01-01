{ What sympy 1.14.0 answers. Written by src/symbolicx_goldens.py. }

type
  TSymbolicGolden = record
    Op, Text, Found: string;
  end;

const
  TEXT_GOLDENS: array[0..1491] of TSymbolicGolden = (
    (Op: 'parse';
     Text: 'x + x';
     Found: '2*x'),
    (Op: 'parse';
     Text: 'x*x';
     Found: 'x**2'),
    (Op: 'parse';
     Text: 'x - x';
     Found: '0'),
    (Op: 'parse';
     Text: '2*x*3';
     Found: '6*x'),
    (Op: 'parse';
     Text: 'x/x';
     Found: '1'),
    (Op: 'parse';
     Text: 'x**2*x**3';
     Found: 'x**5'),
    (Op: 'parse';
     Text: '(x**2)**3';
     Found: 'x**6'),
    (Op: 'parse';
     Text: '(x**2)**(1/2)';
     Found: 'sqrt(x**2)'),
    (Op: 'parse';
     Text: '(x**y)**2';
     Found: 'x**(2*y)'),
    (Op: 'parse';
     Text: '(2*x)**2';
     Found: '4*x**2'),
    (Op: 'parse';
     Text: 'sqrt(8)';
     Found: '2*sqrt(2)'),
    (Op: 'parse';
     Text: 'sqrt(12)*sqrt(3)';
     Found: '6'),
    (Op: 'parse';
     Text: 'sqrt(x)*sqrt(x)';
     Found: 'x'),
    (Op: 'parse';
     Text: 'sqrt(-4)';
     Found: '2*I'),
    (Op: 'parse';
     Text: '(-8)**(1/3)';
     Found: '2*(-1)**(1/3)'),
    (Op: 'parse';
     Text: '2**(1/2)*2**(1/3)';
     Found: '2**(5/6)'),
    (Op: 'parse';
     Text: '6**(1/2)/3';
     Found: 'sqrt(6)/3'),
    (Op: 'parse';
     Text: '4**(3/2)';
     Found: '8'),
    (Op: 'parse';
     Text: '(2/3)**(-2)';
     Found: '9/4'),
    (Op: 'parse';
     Text: '0**0';
     Found: '1'),
    (Op: 'parse';
     Text: '0**x';
     Found: '0**x'),
    (Op: 'parse';
     Text: '1**x';
     Found: '1'),
    (Op: 'parse';
     Text: 'x**0';
     Found: '1'),
    (Op: 'parse';
     Text: 'x**1';
     Found: 'x'),
    (Op: 'parse';
     Text: '1/0';
     Found: 'zoo'),
    (Op: 'parse';
     Text: 'I**2';
     Found: '-1'),
    (Op: 'parse';
     Text: 'I**7';
     Found: '-I'),
    (Op: 'parse';
     Text: '(1 + I)**2';
     Found: '(1 + I)**2'),
    (Op: 'parse';
     Text: 'exp(0)';
     Found: '1'),
    (Op: 'parse';
     Text: 'exp(1)';
     Found: 'E'),
    (Op: 'parse';
     Text: 'exp(log(x))';
     Found: 'x'),
    (Op: 'parse';
     Text: 'exp(2*log(x))';
     Found: 'x**2'),
    (Op: 'parse';
     Text: 'exp(I*pi)';
     Found: '-1'),
    (Op: 'parse';
     Text: 'exp(I*pi/3)';
     Found: 'exp(I*pi/3)'),
    (Op: 'parse';
     Text: 'log(1)';
     Found: '0'),
    (Op: 'parse';
     Text: 'log(E)';
     Found: '1'),
    (Op: 'parse';
     Text: 'log(exp(3))';
     Found: '3'),
    (Op: 'parse';
     Text: 'log(-1)';
     Found: 'I*pi'),
    (Op: 'parse';
     Text: 'log(I)';
     Found: 'I*pi/2'),
    (Op: 'parse';
     Text: 'log(8)/log(2)';
     Found: 'log(8)/log(2)'),
    (Op: 'parse';
     Text: 'sin(0)';
     Found: '0'),
    (Op: 'parse';
     Text: 'sin(pi/6)';
     Found: '1/2'),
    (Op: 'parse';
     Text: 'sin(pi/12)';
     Found: '-sqrt(2)/4 + sqrt(6)/4'),
    (Op: 'parse';
     Text: 'sin(7*pi/5)';
     Found: '-sqrt(sqrt(5)/8 + 5/8)'),
    (Op: 'parse';
     Text: 'cos(pi/8)';
     Found: 'sqrt(sqrt(2)/4 + 1/2)'),
    (Op: 'parse';
     Text: 'cos(5*pi/4)';
     Found: '-sqrt(2)/2'),
    (Op: 'parse';
     Text: 'tan(pi/3)';
     Found: 'sqrt(3)'),
    (Op: 'parse';
     Text: 'tan(3*pi/8)';
     Found: '1 + sqrt(2)'),
    (Op: 'parse';
     Text: 'cot(pi/4)';
     Found: '1'),
    (Op: 'parse';
     Text: 'sec(pi/3)';
     Found: '2'),
    (Op: 'parse';
     Text: 'csc(pi/6)';
     Found: '2'),
    (Op: 'parse';
     Text: 'sin(-x)';
     Found: '-sin(x)'),
    (Op: 'parse';
     Text: 'cos(-x)';
     Found: 'cos(x)'),
    (Op: 'parse';
     Text: 'sin(x + pi)';
     Found: '-sin(x)'),
    (Op: 'parse';
     Text: 'cos(x + pi/2)';
     Found: '-sin(x)'),
    (Op: 'parse';
     Text: 'sin(pi - x)';
     Found: 'sin(x)'),
    (Op: 'parse';
     Text: 'tan(x + pi)';
     Found: 'tan(x)'),
    (Op: 'parse';
     Text: 'asin(1/2)';
     Found: 'pi/6'),
    (Op: 'parse';
     Text: 'acos(-1/2)';
     Found: '2*pi/3'),
    (Op: 'parse';
     Text: 'atan(1)';
     Found: 'pi/4'),
    (Op: 'parse';
     Text: 'atan(sqrt(3))';
     Found: 'pi/3'),
    (Op: 'parse';
     Text: 'sin(asin(x))';
     Found: 'x'),
    (Op: 'parse';
     Text: 'cos(asin(x))';
     Found: 'sqrt(1 - x**2)'),
    (Op: 'parse';
     Text: 'tan(acos(x))';
     Found: 'sqrt(1 - x**2)/x'),
    (Op: 'parse';
     Text: 'sinh(0)';
     Found: '0'),
    (Op: 'parse';
     Text: 'cosh(-x)';
     Found: 'cosh(x)'),
    (Op: 'parse';
     Text: 'sinh(I*x)';
     Found: 'I*sin(x)'),
    (Op: 'parse';
     Text: 'cosh(I*x)';
     Found: 'cos(x)'),
    (Op: 'parse';
     Text: 'tanh(0)';
     Found: '0'),
    (Op: 'parse';
     Text: 'asinh(0)';
     Found: '0'),
    (Op: 'parse';
     Text: 'acosh(1)';
     Found: '0'),
    (Op: 'parse';
     Text: 'atanh(0)';
     Found: '0'),
    (Op: 'parse';
     Text: 'sinh(asinh(x))';
     Found: 'x'),
    (Op: 'parse';
     Text: 'Abs(-3)';
     Found: '3'),
    (Op: 'parse';
     Text: 'Abs(-x)';
     Found: 'Abs(x)'),
    (Op: 'parse';
     Text: 'Abs(x*y)';
     Found: 'Abs(x*y)'),
    (Op: 'parse';
     Text: 'Abs(3 + 4*I)';
     Found: '5'),
    (Op: 'parse';
     Text: 'sign(-2)';
     Found: '-1'),
    (Op: 'parse';
     Text: 'sign(x)';
     Found: 'sign(x)'),
    (Op: 'parse';
     Text: 'erf(0)';
     Found: '0'),
    (Op: 'parse';
     Text: 'erf(-x)';
     Found: '-erf(x)'),
    (Op: 'parse';
     Text: 'oo + 1';
     Found: 'oo'),
    (Op: 'parse';
     Text: 'oo - oo';
     Found: 'nan'),
    (Op: 'parse';
     Text: '2*oo';
     Found: 'oo'),
    (Op: 'parse';
     Text: '-oo*3';
     Found: '-oo'),
    (Op: 'parse';
     Text: '1/oo';
     Found: '0'),
    (Op: 'parse';
     Text: 'oo*0';
     Found: 'nan'),
    (Op: 'parse';
     Text: 'x + oo';
     Found: 'x + oo'),
    (Op: 'parse';
     Text: '2^3';
     Found: '8'),
    (Op: 'parse';
     Text: '-x**2';
     Found: '-x**2'),
    (Op: 'parse';
     Text: '-(x + y)';
     Found: '-x - y'),
    (Op: 'parse';
     Text: '(x + y)/2';
     Found: 'x/2 + y/2'),
    (Op: 'parse';
     Text: '2*(x + y)';
     Found: '2*x + 2*y'),
    (Op: 'parse';
     Text: 'x*(y + z)';
     Found: 'x*(y + z)'),
    (Op: 'parse';
     Text: '(x + 1)*(x + 1)';
     Found: '(x + 1)**2'),
    (Op: 'parse';
     Text: '1/(x + 1) + 1/(x - 1)';
     Found: '1/(x + 1) + 1/(x - 1)'),
    (Op: 'parse';
     Text: 'x*y*z/(z*y)';
     Found: 'x'),
    (Op: 'parse';
     Text: 'x**2 + 2*x + 1';
     Found: 'x**2 + 2*x + 1'),
    (Op: 'parse';
     Text: '1 + x + x**2 + x**3';
     Found: 'x**3 + x**2 + x + 1'),
    (Op: 'parse';
     Text: 'y**2*x + x**2*y';
     Found: 'x**2*y + x*y**2'),
    (Op: 'parse';
     Text: 'b*a + a*b';
     Found: '2*a*b'),
    (Op: 'parse';
     Text: 'sin(x)**2 + cos(x)**2';
     Found: 'sin(x)**2 + cos(x)**2'),
    (Op: 'parse';
     Text: 'exp(x)*exp(2*x)';
     Found: 'exp(3*x)'),
    (Op: 'parse';
     Text: '2**x*2**y';
     Found: '2**x*2**y'),
    (Op: 'parse';
     Text: 'x**y*x**z';
     Found: 'x**y*x**z'),
    (Op: 'parse';
     Text: 'sqrt(2)*x/2';
     Found: 'sqrt(2)*x/2'),
    (Op: 'parse';
     Text: 'x/sqrt(2)';
     Found: 'sqrt(2)*x/2'),
    (Op: 'parse';
     Text: '(x**2 + 1)**(1/2)';
     Found: 'sqrt(x**2 + 1)'),
    (Op: 'parse';
     Text: '1/sqrt(x)';
     Found: '1/sqrt(x)'),
    (Op: 'parse';
     Text: 'x**(-3/2)';
     Found: 'x**(-3/2)'),
    (Op: 'parse';
     Text: 'pi*x**2/4';
     Found: 'pi*x**2/4'),
    (Op: 'parse';
     Text: '-3*x/(4*y)';
     Found: '-3*x/(4*y)'),
    (Op: 'parse';
     Text: '(-1)**x';
     Found: '(-1)**x'),
    (Op: 'parse';
     Text: '(-x)**2';
     Found: 'x**2'),
    (Op: 'parse';
     Text: '(-x)**3';
     Found: '-x**3'),
    (Op: 'parse';
     Text: '(x - y)*(y - x)';
     Found: '(-x + y)*(x - y)'),
    (Op: 'parse';
     Text: '123456789012345678901234567890*x';
     Found: '123456789012345678901234567890*x'),
    (Op: 'parse';
     Text: '2**100';
     Found: '1267650600228229401496703205376'),
    (Op: 'parse';
     Text: '3**(-50)';
     Found: '1/717897987691852588770249'),
    (Op: 'parse';
     Text: '(1/3)**x';
     Found: '(1/3)**x'),
    (Op: 'parse';
     Text: 'sin(sin(sin(x)))';
     Found: 'sin(sin(sin(x)))'),
    (Op: 'parse';
     Text: 'log(x**2)';
     Found: 'log(x**2)'),
    (Op: 'parse';
     Text: 'alpha + beta1 + x_2';
     Found: 'alpha + beta1 + x_2'),
    (Op: 'ops';
     Text: 'x + x';
     Found: '1'),
    (Op: 'ops';
     Text: 'x*x';
     Found: '1'),
    (Op: 'ops';
     Text: 'x - x';
     Found: '0'),
    (Op: 'ops';
     Text: '2*x*3';
     Found: '1'),
    (Op: 'ops';
     Text: 'x/x';
     Found: '0'),
    (Op: 'ops';
     Text: 'x**2*x**3';
     Found: '1'),
    (Op: 'ops';
     Text: '(x**2)**3';
     Found: '1'),
    (Op: 'ops';
     Text: '(x**2)**(1/2)';
     Found: '3'),
    (Op: 'ops';
     Text: '(x**y)**2';
     Found: '2'),
    (Op: 'ops';
     Text: '(2*x)**2';
     Found: '2'),
    (Op: 'ops';
     Text: 'sqrt(8)';
     Found: '3'),
    (Op: 'ops';
     Text: 'sqrt(12)*sqrt(3)';
     Found: '0'),
    (Op: 'ops';
     Text: 'sqrt(x)*sqrt(x)';
     Found: '0'),
    (Op: 'ops';
     Text: 'sqrt(-4)';
     Found: '1'),
    (Op: 'ops';
     Text: '(-8)**(1/3)';
     Found: '4'),
    (Op: 'ops';
     Text: '2**(1/2)*2**(1/3)';
     Found: '2'),
    (Op: 'ops';
     Text: '6**(1/2)/3';
     Found: '3'),
    (Op: 'ops';
     Text: '4**(3/2)';
     Found: '0'),
    (Op: 'ops';
     Text: '(2/3)**(-2)';
     Found: '1'),
    (Op: 'ops';
     Text: '0**0';
     Found: '0'),
    (Op: 'ops';
     Text: '0**x';
     Found: '1'),
    (Op: 'ops';
     Text: '1**x';
     Found: '0'),
    (Op: 'ops';
     Text: 'x**0';
     Found: '0'),
    (Op: 'ops';
     Text: 'x**1';
     Found: '0'),
    (Op: 'ops';
     Text: '1/0';
     Found: '0'),
    (Op: 'ops';
     Text: 'I**2';
     Found: '1'),
    (Op: 'ops';
     Text: 'I**7';
     Found: '1'),
    (Op: 'ops';
     Text: '(1 + I)**2';
     Found: '2'),
    (Op: 'ops';
     Text: 'exp(0)';
     Found: '0'),
    (Op: 'ops';
     Text: 'exp(1)';
     Found: '1'),
    (Op: 'ops';
     Text: 'exp(log(x))';
     Found: '0'),
    (Op: 'ops';
     Text: 'exp(2*log(x))';
     Found: '1'),
    (Op: 'ops';
     Text: 'exp(I*pi)';
     Found: '1'),
    (Op: 'ops';
     Text: 'exp(I*pi/3)';
     Found: '3'),
    (Op: 'ops';
     Text: 'log(1)';
     Found: '0'),
    (Op: 'ops';
     Text: 'log(E)';
     Found: '0'),
    (Op: 'ops';
     Text: 'log(exp(3))';
     Found: '0'),
    (Op: 'ops';
     Text: 'log(-1)';
     Found: '1'),
    (Op: 'ops';
     Text: 'log(I)';
     Found: '2'),
    (Op: 'ops';
     Text: 'log(8)/log(2)';
     Found: '3'),
    (Op: 'ops';
     Text: 'sin(0)';
     Found: '0'),
    (Op: 'ops';
     Text: 'sin(pi/6)';
     Found: '1'),
    (Op: 'ops';
     Text: 'sin(pi/12)';
     Found: '7'),
    (Op: 'ops';
     Text: 'sin(7*pi/5)';
     Found: '8'),
    (Op: 'ops';
     Text: 'cos(pi/8)';
     Found: '7'),
    (Op: 'ops';
     Text: 'cos(5*pi/4)';
     Found: '4'),
    (Op: 'ops';
     Text: 'tan(pi/3)';
     Found: '2'),
    (Op: 'ops';
     Text: 'tan(3*pi/8)';
     Found: '3'),
    (Op: 'ops';
     Text: 'cot(pi/4)';
     Found: '0'),
    (Op: 'ops';
     Text: 'sec(pi/3)';
     Found: '0'),
    (Op: 'ops';
     Text: 'csc(pi/6)';
     Found: '0'),
    (Op: 'ops';
     Text: 'sin(-x)';
     Found: '2'),
    (Op: 'ops';
     Text: 'cos(-x)';
     Found: '1'),
    (Op: 'ops';
     Text: 'sin(x + pi)';
     Found: '2'),
    (Op: 'ops';
     Text: 'cos(x + pi/2)';
     Found: '2'),
    (Op: 'ops';
     Text: 'sin(pi - x)';
     Found: '1'),
    (Op: 'ops';
     Text: 'tan(x + pi)';
     Found: '1'),
    (Op: 'ops';
     Text: 'asin(1/2)';
     Found: '1'),
    (Op: 'ops';
     Text: 'acos(-1/2)';
     Found: '2'),
    (Op: 'ops';
     Text: 'atan(1)';
     Found: '1'),
    (Op: 'diff';
     Text: 'x**5';
     Found: '5*x**4'),
    (Op: 'diff';
     Text: 'sin(x)';
     Found: 'cos(x)'),
    (Op: 'diff';
     Text: 'cos(3*x + 1)';
     Found: '-3*sin(3*x + 1)'),
    (Op: 'diff';
     Text: 'tan(x)';
     Found: 'tan(x)**2 + 1'),
    (Op: 'diff';
     Text: 'cot(x)';
     Found: '-cot(x)**2 - 1'),
    (Op: 'diff';
     Text: 'sec(x)';
     Found: 'tan(x)*sec(x)'),
    (Op: 'diff';
     Text: 'csc(x)';
     Found: '-cot(x)*csc(x)'),
    (Op: 'diff';
     Text: 'exp(-x**2)';
     Found: '-2*x*exp(-x**2)'),
    (Op: 'diff';
     Text: 'log(x**2 + 1)';
     Found: '2*x/(x**2 + 1)'),
    (Op: 'diff';
     Text: 'x**x';
     Found: 'x**x*(log(x) + 1)'),
    (Op: 'diff';
     Text: '2**x';
     Found: '2**x*log(2)'),
    (Op: 'diff';
     Text: 'x**n';
     Found: 'n*x**n/x'),
    (Op: 'diff';
     Text: 'sqrt(1 - x**2)';
     Found: '-x/sqrt(1 - x**2)'),
    (Op: 'diff';
     Text: 'asin(x)';
     Found: '1/sqrt(1 - x**2)'),
    (Op: 'diff';
     Text: 'acos(x)';
     Found: '-1/sqrt(1 - x**2)'),
    (Op: 'diff';
     Text: 'atan(x/2)';
     Found: '1/(2*(x**2/4 + 1))'),
    (Op: 'diff';
     Text: 'sinh(x)*cosh(x)';
     Found: 'sinh(x)**2 + cosh(x)**2'),
    (Op: 'diff';
     Text: 'tanh(x)';
     Found: '1 - tanh(x)**2'),
    (Op: 'diff';
     Text: 'coth(x)';
     Found: '-1/sinh(x)**2'),
    (Op: 'diff';
     Text: 'asinh(x)';
     Found: '1/sqrt(x**2 + 1)'),
    (Op: 'diff';
     Text: 'acosh(x)';
     Found: '1/(sqrt(x - 1)*sqrt(x + 1))'),
    (Op: 'diff';
     Text: 'atanh(x)';
     Found: '1/(1 - x**2)'),
    (Op: 'diff';
     Text: 'erf(x)';
     Found: '2*exp(-x**2)/sqrt(pi)'),
    (Op: 'diff';
     Text: 'x*log(x) - x';
     Found: 'log(x)'),
    (Op: 'diff';
     Text: 'sin(x)/x';
     Found: 'cos(x)/x - sin(x)/x**2'),
    (Op: 'diff';
     Text: '(x**2 + 1)/(x**2 - 1)';
     Found: '2*x/(x**2 - 1) - 2*x*(x**2 + 1)/(x**2 - 1)**2'),
    (Op: 'diff';
     Text: 'exp(x)*sin(x)*x';
     Found: 'x*exp(x)*sin(x) + x*exp(x)*cos(x) + exp(x)*sin(x)'),
    (Op: 'diff';
     Text: 'f*x';
     Found: 'f'),
    (Op: 'diff';
     Text: '7';
     Found: '0'),
    (Op: 'diff2';
     Text: 'x**5';
     Found: '20*x**3'),
    (Op: 'diff2';
     Text: 'sin(x)';
     Found: '-sin(x)'),
    (Op: 'diff2';
     Text: 'cos(3*x + 1)';
     Found: '-9*cos(3*x + 1)'),
    (Op: 'diff2';
     Text: 'tan(x)';
     Found: '(2*tan(x)**2 + 2)*tan(x)'),
    (Op: 'diff2';
     Text: 'cot(x)';
     Found: '-(-2*cot(x)**2 - 2)*cot(x)'),
    (Op: 'diff2';
     Text: 'sec(x)';
     Found: '(tan(x)**2 + 1)*sec(x) + tan(x)**2*sec(x)'),
    (Op: 'diff2';
     Text: 'csc(x)';
     Found: '-(-cot(x)**2 - 1)*csc(x) + cot(x)**2*csc(x)'),
    (Op: 'diff2';
     Text: 'exp(-x**2)';
     Found: '4*x**2*exp(-x**2) - 2*exp(-x**2)'),
    (Op: 'diff2';
     Text: 'log(x**2 + 1)';
     Found: '-4*x**2/(x**2 + 1)**2 + 2/(x**2 + 1)'),
    (Op: 'diff2';
     Text: 'x**x';
     Found: 'x**x*(log(x) + 1)**2 + x**x/x'),
    (Op: 'diff2';
     Text: '2**x';
     Found: '2**x*log(2)**2'),
    (Op: 'diff2';
     Text: 'x**n';
     Found: 'n**2*x**n/x**2 - n*x**n/x**2'),
    (Op: 'diff2';
     Text: 'sqrt(1 - x**2)';
     Found: '-x**2/(1 - x**2)**(3/2) - 1/sqrt(1 - x**2)'),
    (Op: 'diff2';
     Text: 'asin(x)';
     Found: 'x/(1 - x**2)**(3/2)'),
    (Op: 'diff2';
     Text: 'acos(x)';
     Found: '-x/(1 - x**2)**(3/2)'),
    (Op: 'diff2';
     Text: 'atan(x/2)';
     Found: '-x/(4*(x**2/4 + 1)**2)'),
    (Op: 'diff2';
     Text: 'sinh(x)*cosh(x)';
     Found: '4*sinh(x)*cosh(x)'),
    (Op: 'diff2';
     Text: 'tanh(x)';
     Found: '-(2 - 2*tanh(x)**2)*tanh(x)'),
    (Op: 'diff2';
     Text: 'coth(x)';
     Found: '2*cosh(x)/sinh(x)**3'),
    (Op: 'diff2';
     Text: 'asinh(x)';
     Found: '-x/(x**2 + 1)**(3/2)'),
    (Op: 'diff2';
     Text: 'acosh(x)';
     Found: '-1/(2*sqrt(x - 1)*(x + 1)**(3/2)) - 1/(2*(x - 1)**(3/2)*sqrt(x + 1' +
    '))'),
    (Op: 'diff2';
     Text: 'atanh(x)';
     Found: '2*x/(1 - x**2)**2'),
    (Op: 'diff2';
     Text: 'erf(x)';
     Found: '-4*x*exp(-x**2)/sqrt(pi)'),
    (Op: 'diff2';
     Text: 'x*log(x) - x';
     Found: '1/x'),
    (Op: 'diff2';
     Text: 'sin(x)/x';
     Found: '-sin(x)/x - 2*cos(x)/x**2 + 2*sin(x)/x**3'),
    (Op: 'diff2';
     Text: '(x**2 + 1)/(x**2 - 1)';
     Found: '-8*x**2/(x**2 - 1)**2 + 8*x**2*(x**2 + 1)/(x**2 - 1)**3 + 2/(x**2 ' +
    '- 1) - 2*(x**2 + 1)/(x**2 - 1)**2'),
    (Op: 'diff2';
     Text: 'exp(x)*sin(x)*x';
     Found: '2*x*exp(x)*cos(x) + 2*exp(x)*sin(x) + 2*exp(x)*cos(x)'),
    (Op: 'diff2';
     Text: 'f*x';
     Found: '0'),
    (Op: 'diff2';
     Text: '7';
     Found: '0'),
    (Op: 'factor';
     Text: 'x**2 - 1';
     Found: '(x - 1)*(x + 1)'),
    (Op: 'factor';
     Text: 'x**4 - 1';
     Found: '(x - 1)*(x + 1)*(x**2 + 1)'),
    (Op: 'factor';
     Text: 'x**4 + 4';
     Found: '(x**2 - 2*x + 2)*(x**2 + 2*x + 2)'),
    (Op: 'factor';
     Text: 'x**2 + 1';
     Found: 'x**2 + 1'),
    (Op: 'factor';
     Text: 'x**3 + 3*x**2 + 3*x + 1';
     Found: '(x + 1)**3'),
    (Op: 'factor';
     Text: 'x**5 - 1';
     Found: '(x - 1)*(x**4 + x**3 + x**2 + x + 1)'),
    (Op: 'factor';
     Text: 'x**8 - 1';
     Found: '(x - 1)*(x + 1)*(x**2 + 1)*(x**4 + 1)'),
    (Op: 'factor';
     Text: 'x**12 - 1';
     Found: '(x - 1)*(x + 1)*(x**2 + 1)*(x**2 - x + 1)*(x**2 + x + 1)*(x**4 - x' +
    '**2 + 1)'),
    (Op: 'factor';
     Text: 'x**15 + 1';
     Found: '(x + 1)*(x**2 - x + 1)*(x**4 - x**3 + x**2 - x + 1)*(x**8 + x**7 -' +
    ' x**5 - x**4 - x**3 + x + 1)'),
    (Op: 'factor';
     Text: '2*x + 4';
     Found: '2*(x + 2)'),
    (Op: 'factor';
     Text: 'x**2/2 - 2';
     Found: '(x - 2)*(x + 2)/2'),
    (Op: 'factor';
     Text: 'x**2 - y**2';
     Found: '(x - y)*(x + y)'),
    (Op: 'factor';
     Text: 'x**3 + y**3';
     Found: '(x + y)*(x**2 - x*y + y**2)'),
    (Op: 'factor';
     Text: 'x**3 - y**3';
     Found: '(x - y)*(x**2 + x*y + y**2)'),
    (Op: 'factor';
     Text: 'x**2 + 2*x*y + y**2 - z**2';
     Found: '(x + y - z)*(x + y + z)'),
    (Op: 'factor';
     Text: 'a*x + a*y + b*x + b*y';
     Found: '(a + b)*(x + y)'),
    (Op: 'factor';
     Text: 'x**2*y + x*y**2';
     Found: 'x*y*(x + y)'),
    (Op: 'factor';
     Text: '12*x**3 - 27*x';
     Found: '3*x*(2*x - 3)*(2*x + 3)'),
    (Op: 'factor';
     Text: 'x**4 + x**2 + 1';
     Found: '(x**2 - x + 1)*(x**2 + x + 1)'),
    (Op: 'factor';
     Text: 'x**6 - 9*x**4 + 27*x**2 - 27';
     Found: '(x**2 - 3)**3'),
    (Op: 'factor';
     Text: 'exp(2*x) - 1';
     Found: '(exp(x) - 1)*(exp(x) + 1)'),
    (Op: 'factor';
     Text: 'sin(x)**2 - 1';
     Found: '(sin(x) - 1)*(sin(x) + 1)'),
    (Op: 'factor';
     Text: '(x**2 - 1)/(x**2 - 4)';
     Found: '(x - 1)*(x + 1)/((x - 2)*(x + 2))'),
    (Op: 'factor';
     Text: 'x**2 - 2';
     Found: 'x**2 - 2'),
    (Op: 'factor';
     Text: 'x**4 - 10*x**2 + 1';
     Found: 'x**4 - 10*x**2 + 1'),
    (Op: 'factor';
     Text: '6*x**4 - 5*x**3 - 38*x**2 - 5*x + 6';
     Found: '(x - 3)*(x + 2)*(2*x + 1)*(3*x - 1)'),
    (Op: 'factor';
     Text: 'x**10 + x**5 + 1';
     Found: '(x**2 + x + 1)*(x**8 - x**7 + x**5 - x**4 + x**3 - x + 1)'),
    (Op: 'factor';
     Text: '(x**2 + 3*x + 1)**2*(x - 7)';
     Found: '(x - 7)*(x**2 + 3*x + 1)**2'),
    (Op: 'factor';
     Text: 'x**2 + 5*x*y + 6*y**2 + x + 2*y';
     Found: '(x + 2*y)*(x + 3*y + 1)'),
    (Op: 'factor';
     Text: '1/x + 1/x**2';
     Found: '(x + 1)/x**2'),
    (Op: 'factor';
     Text: 'x';
     Found: 'x'),
    (Op: 'expand';
     Text: '(x + 1)**2';
     Found: 'x**2 + 2*x + 1'),
    (Op: 'expand';
     Text: '(x + 1)**10';
     Found: 'x**10 + 10*x**9 + 45*x**8 + 120*x**7 + 210*x**6 + 252*x**5 + 210*x' +
    '**4 + 120*x**3 + 45*x**2 + 10*x + 1'),
    (Op: 'expand';
     Text: '(x + y)*(x - y)';
     Found: 'x**2 - y**2'),
    (Op: 'expand';
     Text: '(x + y + z)**3';
     Found: 'x**3 + 3*x**2*y + 3*x**2*z + 3*x*y**2 + 6*x*y*z + 3*x*z**2 + y**3 ' +
    '+ 3*y**2*z + 3*y*z**2 + z**3'),
    (Op: 'expand';
     Text: 'x*(x + 1)/2';
     Found: 'x**2/2 + x/2'),
    (Op: 'expand';
     Text: '(x + 1)**2/(x - 1)';
     Found: 'x**2/(x - 1) + 2*x/(x - 1) + 1/(x - 1)'),
    (Op: 'expand';
     Text: 'exp(x + y)';
     Found: 'exp(x)*exp(y)'),
    (Op: 'expand';
     Text: 'exp(2*(x + 1))';
     Found: 'exp(2)*exp(2*x)'),
    (Op: 'expand';
     Text: '(x*y)**2';
     Found: 'x**2*y**2'),
    (Op: 'expand';
     Text: 'sin((x + 1)**2)';
     Found: 'sin(x**2 + 2*x + 1)'),
    (Op: 'expand';
     Text: '(sqrt(x) + 1)**2';
     Found: '2*sqrt(x) + x + 1'),
    (Op: 'expand';
     Text: '(1 + sqrt(2))**5';
     Found: '41 + 29*sqrt(2)'),
    (Op: 'expand';
     Text: '(1 + I)**8';
     Found: '16'),
    (Op: 'expand';
     Text: '(a + b)*(c + d)*(e1 + f)';
     Found: 'a*c*e1 + a*c*f + a*d*e1 + a*d*f + b*c*e1 + b*c*f + b*d*e1 + b*d*f'),
    (Op: 'expand';
     Text: '2**(x + 1)';
     Found: '2*2**x'),
    (Op: 'expand';
     Text: 'x**(y + 2)';
     Found: 'x**(y + 2)'),
    (Op: 'expand';
     Text: '(2*x)**y';
     Found: '2**y*x**y'),
    (Op: 'expand';
     Text: '(x + 1/x)**3';
     Found: 'x**3 + 3*x + 3/x + x**(-3)'),
    (Op: 'cancel';
     Text: '(x**2 - 1)/(x - 1)';
     Found: 'x + 1'),
    (Op: 'cancel';
     Text: '(x**2 + 2*x + 1)/(x**2 + x)';
     Found: '(x + 1)/x'),
    (Op: 'cancel';
     Text: '(x**3 - y**3)/(x - y)';
     Found: 'x**2 + x*y + y**2'),
    (Op: 'cancel';
     Text: '1/x + 1/y';
     Found: '(x + y)/(x*y)'),
    (Op: 'cancel';
     Text: '(sin(x)**2 - 1)/(sin(x) + 1)';
     Found: 'sin(x) - 1'),
    (Op: 'cancel';
     Text: '(x*y + x)/(x*z)';
     Found: '(y + 1)/z'),
    (Op: 'cancel';
     Text: '(2*x + 2)/4';
     Found: 'x/2 + 1/2'),
    (Op: 'cancel';
     Text: '((x + 1)**2 - 1)/x';
     Found: 'x + 2'),
    (Op: 'cancel';
     Text: '1/(1 + 1/x)';
     Found: 'x/(x + 1)'),
    (Op: 'cancel';
     Text: '(exp(2*x) - 1)/(exp(x) - 1)';
     Found: 'exp(x) + 1'),
    (Op: 'cancel';
     Text: '(x - sqrt(2))*(x + sqrt(2))';
     Found: 'x**2 - 2'),
    (Op: 'together';
     Text: '1/x + 1/y';
     Found: '(x + y)/(x*y)'),
    (Op: 'together';
     Text: '1/x + 1/(x + 1)';
     Found: '(2*x + 1)/(x*(x + 1))'),
    (Op: 'together';
     Text: '1/(x*y) + 1/y**2';
     Found: '(x + y)/(x*y**2)'),
    (Op: 'together';
     Text: 'x/2 + 1/3';
     Found: '(3*x + 2)/6'),
    (Op: 'together';
     Text: '1/(1 + 1/x) + 1/(1 + 1/y)';
     Found: '(x*(y + 1) + y*(x + 1))/((x + 1)*(y + 1))'),
    (Op: 'together';
     Text: 'a/b + c/d';
     Found: '(a*d + b*c)/(b*d)'),
    (Op: 'together';
     Text: 'x + 1/x';
     Found: '(x**2 + 1)/x'),
    (Op: 'together';
     Text: '2*x + 4';
     Found: '2*(x + 2)'),
    (Op: 'apart';
     Text: '1/(x**2 - 1)';
     Found: '-1/(2*(x + 1)) + 1/(2*(x - 1))'),
    (Op: 'apart';
     Text: '1/(x*(x + 1)*(x + 2))';
     Found: '1/(2*(x + 2)) - 1/(x + 1) + 1/(2*x)'),
    (Op: 'apart';
     Text: 'x**3/(x**2 + 3*x + 2)';
     Found: 'x - 3 + 8/(x + 2) - 1/(x + 1)'),
    (Op: 'apart';
     Text: '1/(x**4 - 1)';
     Found: '-1/(2*(x**2 + 1)) - 1/(4*(x + 1)) + 1/(4*(x - 1))'),
    (Op: 'apart';
     Text: '(x**2 + 1)/(x - 1)**3';
     Found: '1/(x - 1) + 2/(x - 1)**2 + 2/(x - 1)**3'),
    (Op: 'apart';
     Text: '1/(x**3 + 1)';
     Found: '-(x - 2)/(3*(x**2 - x + 1)) + 1/(3*(x + 1))'),
    (Op: 'apart';
     Text: 'y/(x*(x + y))';
     Found: '-1/(x + y) + 1/x'),
    (Op: 'apart';
     Text: 'x**2 + 1';
     Found: 'x**2 + 1'),
    (Op: 'apart';
     Text: '1/(x**2 + 1)**2';
     Found: '(x**2 + 1)**(-2)'),
    (Op: 'collect';
     Text: 'x*y + x - 3 + 2*x**2 - z*x**2 + x**3';
     Found: 'x**3 + x**2*(2 - z) + x*(y + 1) - 3'),
    (Op: 'collect';
     Text: 'a*x**2 + b*x**2 + a*x - b*x + c';
     Found: 'c + x**2*(a + b) + x*(a - b)'),
    (Op: 'collect';
     Text: '(x + y)*(x + z)';
     Found: 'x**2 + x*(y + z) + y*z'),
    (Op: 'expandlog';
     Text: 'log(x*y)';
     Found: 'log(x) + log(y)'),
    (Op: 'expandlog';
     Text: 'log(x**2)';
     Found: '2*log(x)'),
    (Op: 'expandlog';
     Text: 'log(x/y)';
     Found: 'log(x) - log(y)'),
    (Op: 'expandlog';
     Text: 'log(2*x**3*y)';
     Found: '3*log(x) + log(y) + log(2)'),
    (Op: 'expandlog';
     Text: 'log(6)';
     Found: 'log(6)'),
    (Op: 'expandlog';
     Text: 'log((x + 1)*(x - 1))';
     Found: 'log(x - 1) + log(x + 1)'),
    (Op: 'expandtrig';
     Text: 'sin(x + y)';
     Found: 'sin(x)*cos(y) + sin(y)*cos(x)'),
    (Op: 'expandtrig';
     Text: 'cos(x + y)';
     Found: '-sin(x)*sin(y) + cos(x)*cos(y)'),
    (Op: 'expandtrig';
     Text: 'sin(2*x)';
     Found: '2*sin(x)*cos(x)'),
    (Op: 'expandtrig';
     Text: 'cos(3*x)';
     Found: '4*cos(x)**3 - 3*cos(x)'),
    (Op: 'expandtrig';
     Text: 'tan(x + y)';
     Found: '(tan(x) + tan(y))/(-tan(x)*tan(y) + 1)'),
    (Op: 'expandtrig';
     Text: 'sin(x - y)';
     Found: 'sin(x)*cos(y) - sin(y)*cos(x)'),
    (Op: 'expandtrig';
     Text: 'sinh(x + y)';
     Found: 'sinh(x)*cosh(y) + sinh(y)*cosh(x)'),
    (Op: 'expandtrig';
     Text: 'cosh(2*x)';
     Found: 'sinh(x)**2 + cosh(x)**2'),
    (Op: 'diff';
     Text: '(1/2)/(((I + z))*((I)**(3/2)))';
     Found: '0'),
    (Op: 'parse';
     Text: 'tan((3)*(E))';
     Found: 'tan(3*E)'),
    (Op: 'parse';
     Text: '(5/3 + z)';
     Found: 'z + 5/3'),
    (Op: 'parse';
     Text: '((2 + E))*((E + y))';
     Found: '(2 + E)*(y + E)'),
    (Op: 'diff';
     Text: '((z)**(-1/2) - tan(12))';
     Found: '0'),
    (Op: 'parse';
     Text: '((12 - -1) - (y)/(x))';
     Found: '13 - y/x'),
    (Op: 'parse';
     Text: '((-1)*(3))/((x)*(12))';
     Found: '-1/(4*x)'),
    (Op: 'parse';
     Text: 'sin((y)**(1/3))';
     Found: 'sin(y**(1/3))'),
    (Op: 'diff';
     Text: '(tan((x)*(E)) - ((I + z) + 3))';
     Found: 'E*(tan(E*x)**2 + 1)'),
    (Op: 'parse';
     Text: '((x)/(I))*((x)*(x))';
     Found: '-I*x**3'),
    (Op: 'diff';
     Text: '5/3';
     Found: '0'),
    (Op: 'diff';
     Text: '(5/3 - (x)*(x))';
     Found: '-2*x'),
    (Op: 'diff';
     Text: 'log(12)';
     Found: '0'),
    (Op: 'diff';
     Text: '(x)**(-2)';
     Found: '-2/x**3'),
    (Op: 'parse';
     Text: '(((E + y))*((5/3 + -1)))*(((E)**3)**3)';
     Found: '(2*y/3 + 2*E/3)*exp(9)'),
    (Op: 'diff';
     Text: '((-4)*(x) + (12)**(-1))';
     Found: '-4'),
    (Op: 'diff';
     Text: '(3)*(3)';
     Found: '0'),
    (Op: 'parse';
     Text: '(((z + x))/(tanh(E)) - ((x)*(y))*((E + -1)))';
     Found: '-x*y*(-1 + E) + (x + z)/tanh(E)'),
    (Op: 'parse';
     Text: '(x)*(cos(x))';
     Found: 'x*cos(x)'),
    (Op: 'diff';
     Text: 'atan((2)**(1/3))';
     Found: '0'),
    (Op: 'parse';
     Text: '(((2)*(2))**3)**y';
     Found: '64**y'),
    (Op: 'parse';
     Text: '(((x)/(12) - (x + -4)))*(((-1)/(x) + (5/3 - y)))';
     Found: '(4 - 11*x/12)*(-y + 5/3 - 1/x)'),
    (Op: 'parse';
     Text: '((12 + -1))/(asinh(z))';
     Found: '11/asinh(z)'),
    (Op: 'parse';
     Text: '(((12)**x)**(-x))*(((-1)**2)/((-1 - 3)))';
     Found: '-1/(4*(12**x)**x)'),
    (Op: 'parse';
     Text: 'z';
     Found: 'z'),
    (Op: 'parse';
     Text: '((3)*(x))/(tanh(x))';
     Found: '3*x/tanh(x)'),
    (Op: 'parse';
     Text: 'x';
     Found: 'x'),
    (Op: 'parse';
     Text: '(E)*(-4)';
     Found: '-4*E'),
    (Op: 'parse';
     Text: '((x)*(x))*((5/3 + -1))';
     Found: '2*x**2/3'),
    (Op: 'diff';
     Text: '(E)/(x)';
     Found: '-E/x**2'),
    (Op: 'diff';
     Text: 'tanh((-4 - z))';
     Found: '0'),
    (Op: 'parse';
     Text: '(((z - 5/3))*((x + E)) + ((E + 3))*((12)*(E)))';
     Found: '(x + E)*(z - 5/3) + 12*E*(E + 3)'),
    (Op: 'parse';
     Text: '(x)*(x)';
     Found: 'x**2'),
    (Op: 'diff';
     Text: '(2)*(12)';
     Found: '0'),
    (Op: 'diff';
     Text: '(sin(sec(x)))/(atan((pi)*(-4)))';
     Found: '-cos(sec(x))*tan(x)*sec(x)/atan(4*pi)'),
    (Op: 'parse';
     Text: '(((E)*(z) + (x + 5/3)) - ((z)*(I) - (2 - 1/2)))';
     Found: 'x + E*z - I*z + 19/6'),
    (Op: 'diff';
     Text: '3';
     Found: '0'),
    (Op: 'diff';
     Text: '(-4)**(1/3)';
     Found: '0'),
    (Op: 'parse';
     Text: '((x)**(3/2))*((x)*(3))';
     Found: '3*x**(5/2)'),
    (Op: 'parse';
     Text: '(2)*(y)';
     Found: '2*y'),
    (Op: 'diff';
     Text: '(sin((E)**3))*(((2)/(y))/((3)/(z)))';
     Found: '0'),
    (Op: 'diff';
     Text: 'I';
     Found: '0'),
    (Op: 'diff';
     Text: '((y)**(-1))*(5/3)';
     Found: '0'),
    (Op: 'parse';
     Text: '((2)*(2))**(-2)';
     Found: '1/16'),
    (Op: 'parse';
     Text: '(((1/2 + -1) - (-1 - z)) - (12 + (1/2 - x)))';
     Found: 'x + z - 12'),
    (Op: 'parse';
     Text: '((12)*(I) + (-1)**(3/2))';
     Found: '11*I'),
    (Op: 'parse';
     Text: 'pi';
     Found: 'pi'),
    (Op: 'parse';
     Text: '((3)*(z))/((x)*(y))';
     Found: '3*z/(x*y)'),
    (Op: 'parse';
     Text: '12';
     Found: '12'),
    (Op: 'diff';
     Text: 'y';
     Found: '0'),
    (Op: 'diff';
     Text: '((-1)**(-1))*((I + 12))';
     Found: '0'),
    (Op: 'parse';
     Text: '((1/2)/(2) - (z + x))';
     Found: '-x - z + 1/4'),
    (Op: 'diff';
     Text: '(I)**(-x)';
     Found: '-I*pi/(2*I**x)'),
    (Op: 'parse';
     Text: '((x - 3) - (-1)*(2))';
     Found: 'x - 1'),
    (Op: 'parse';
     Text: '(3)*(I)';
     Found: '3*I'),
    (Op: 'diff';
     Text: '((y + z))**(-x)';
     Found: '-log(y + z)/(y + z)**x'),
    (Op: 'parse';
     Text: '(-4 - ((x - E))*((I - y)))';
     Found: '-(x - E)*(-y + I) - 4'),
    (Op: 'diff';
     Text: '((x)*(x) + (pi - pi))';
     Found: '2*x'),
    (Op: 'parse';
     Text: '((12)/(12) + (5/3)**(-x))';
     Found: '1 + (5/3)**(-x)'),
    (Op: 'diff';
     Text: '(cos(pi))**(1/2)';
     Found: '0'),
    (Op: 'parse';
     Text: 'cosh(pi)';
     Found: 'cosh(pi)'),
    (Op: 'parse';
     Text: '((atan(x))*((3)*(-1)))*(((z - 1/2) - pi))';
     Found: '-3*(z - pi - 1/2)*atan(x)'),
    (Op: 'parse';
     Text: '((3 - I) + (E + E))';
     Found: '3 + 2*E - I'),
    (Op: 'diff';
     Text: '((asinh(pi) - (-1 - -1)) - ((z)/(-1) + (y)/(12)))';
     Found: '0'),
    (Op: 'parse';
     Text: '(z)/(z)';
     Found: '1'),
    (Op: 'parse';
     Text: '(-1 + x)';
     Found: 'x - 1'),
    (Op: 'diff';
     Text: '2';
     Found: '0'),
    (Op: 'parse';
     Text: '((x)**(-1) + tan(x))';
     Found: 'tan(x) + 1/x'),
    (Op: 'diff';
     Text: '(3)/(3)';
     Found: '0'),
    (Op: 'diff';
     Text: '(1/2)**x';
     Found: '-log(2)/2**x'),
    (Op: 'parse';
     Text: '-4';
     Found: '-4'),
    (Op: 'parse';
     Text: '(-4 - (3)*(3))';
     Found: '-13'),
    (Op: 'parse';
     Text: '((12)/((z - E)))**(1/3)';
     Found: '12**(1/3)*(1/(z - E))**(1/3)'),
    (Op: 'parse';
     Text: '(5/3 - 5/3)';
     Found: '0'),
    (Op: 'diff';
     Text: '(y)/(5/3)';
     Found: '0'),
    (Op: 'parse';
     Text: '((x)**(-1/2))**(1/2)';
     Found: 'x**(-1/4)'),
    (Op: 'parse';
     Text: 'sec((E)*(I))';
     Found: '1/cosh(E)'),
    (Op: 'diff';
     Text: 'cosh(asin((pi + 3)))';
     Found: '0'),
    (Op: 'parse';
     Text: '((5/3 - y) - (2 + 5/3))';
     Found: '-y - 2'),
    (Op: 'parse';
     Text: '(((5/3)**(-1))*((5/3 - x)))**(1/2)';
     Found: 'sqrt(1 - 3*x/5)'),
    (Op: 'diff';
     Text: '((pi)*(x))*((2)*(E))';
     Found: '2*E*pi'),
    (Op: 'parse';
     Text: '(x)*((pi)**(-1))';
     Found: 'x/pi'),
    (Op: 'diff';
     Text: '((x)**(-1) + sin(x))';
     Found: 'cos(x) - 1/x**2'),
    (Op: 'diff';
     Text: '((pi)/(12) - -1)';
     Found: '0'),
    (Op: 'parse';
     Text: '((12)/(z))*((3)**x)';
     Found: '12*3**x/z'),
    (Op: 'parse';
     Text: '((x + x))**3';
     Found: '8*x**3'),
    (Op: 'parse';
     Text: '-1';
     Found: '-1'),
    (Op: 'parse';
     Text: '((x)*(12) + (y)*(2))';
     Found: '12*x + 2*y'),
    (Op: 'parse';
     Text: '(1/2 + x)';
     Found: 'x + 1/2'),
    (Op: 'diff';
     Text: '(((3)*(x) - (E)**x) - ((-1)**(2*x))*((z)*(y)))';
     Found: '-2*(-1)**(2*x)*I*pi*y*z - exp(x) + 3'),
    (Op: 'parse';
     Text: '(((5/3 - 2))**(1/3))*(((3)*(I))*(y))';
     Found: '(-1)**(5/6)*3**(2/3)*y'),
    (Op: 'diff';
     Text: '(((2)*(E))**(-1/2))**(-1/2)';
     Found: '0'),
    (Op: 'diff';
     Text: '(-4 + (pi + z))';
     Found: '0'),
    (Op: 'parse';
     Text: '(((x - 12))*((E - x)))/((acos(z) + (E)**(-1/2)))';
     Found: '(E - x)*(x - 12)/(acos(z) + exp(-1/2))'),
    (Op: 'diff';
     Text: '-4';
     Found: '0'),
    (Op: 'parse';
     Text: '(((-1)*(x) - (-1)*(z)))/(((x - 5/3))**(1/2))';
     Found: '(-x + z)/sqrt(x - 5/3)'),
    (Op: 'diff';
     Text: 'E';
     Found: '0'),
    (Op: 'parse';
     Text: '((y)/(E))/((x)/(x))';
     Found: 'y*exp(-1)'),
    (Op: 'diff';
     Text: '((E)*(x))*(z)';
     Found: 'E*z'),
    (Op: 'parse';
     Text: '5/3';
     Found: '5/3'),
    (Op: 'diff';
     Text: '((pi)**(3/2))**(2*x)';
     Found: '3*pi**(3*x)*log(pi)'),
    (Op: 'parse';
     Text: '(x)*(3)';
     Found: '3*x'),
    (Op: 'diff';
     Text: '((E)/(y) + z)';
     Found: '0'),
    (Op: 'parse';
     Text: '(((-1)*(x))*((I + 5/3)))*(((x - -1))**(-2))';
     Found: '-x*(5/3 + I)/(x + 1)**2'),
    (Op: 'parse';
     Text: '(1/2 - I)';
     Found: '1/2 - I'),
    (Op: 'parse';
     Text: '((E + -4))*((3 - 1/2))';
     Found: '-10 + 5*E/2'),
    (Op: 'parse';
     Text: '(((pi - x))**(-1))**(-2)';
     Found: '(pi - x)**2'),
    (Op: 'parse';
     Text: '(-4)**(-1/2)';
     Found: '-I/2'),
    (Op: 'diff';
     Text: '(tan(z))**2';
     Found: '0'),
    (Op: 'diff';
     Text: '(((2)*(2) + (x - 12)) - (x)**x)';
     Found: '-x**x*(log(x) + 1) + 1'),
    (Op: 'diff';
     Text: '(((-1)**2)/(y) + ((2 + 1/2))/((-1)*(z)))';
     Found: '0'),
    (Op: 'diff';
     Text: '((pi + E))**3';
     Found: '0'),
    (Op: 'parse';
     Text: '((1/2)*(5/3))*(E)';
     Found: '5*E/6'),
    (Op: 'parse';
     Text: '((I - 12) + (1/2 - y))';
     Found: '-y - 23/2 + I'),
    (Op: 'diff';
     Text: '((x)*(z))*(2)';
     Found: '2*z'),
    (Op: 'parse';
     Text: '(tanh((-4)/(y)) - (acos(x))*((2)/(x)))';
     Found: '-tanh(4/y) - 2*acos(x)/x'),
    (Op: 'parse';
     Text: '(((12 - 5/3) + -4) + ((12)*(z))/((x)*(E)))';
     Found: '19/3 + 12*z*exp(-1)/x'),
    (Op: 'parse';
     Text: '((-4)/(x))*((-1 - x))';
     Found: '-4*(-x - 1)/x'),
    (Op: 'parse';
     Text: '((3 - 5/3))*((x - z))';
     Found: '4*x/3 - 4*z/3'),
    (Op: 'parse';
     Text: '(E)*(E)';
     Found: 'exp(2)'),
    (Op: 'parse';
     Text: '(pi + pi)';
     Found: '2*pi'),
    (Op: 'parse';
     Text: '(2 + x)';
     Found: 'x + 2'),
    (Op: 'diff';
     Text: '(2)*((I)*(x))';
     Found: '2*I'),
    (Op: 'diff';
     Text: '(acos(z) - (5/3)/(x))';
     Found: '5/(3*x**2)'),
    (Op: 'parse';
     Text: '((x - z) + (-1)*(x))';
     Found: '-z'),
    (Op: 'parse';
     Text: '(((3)/(-1) + (pi)*(E)))/(1/2)';
     Found: '-6 + 2*E*pi'),
    (Op: 'parse';
     Text: '(x + (pi - -4))';
     Found: 'x + pi + 4'),
    (Op: 'diff';
     Text: '(I)*(I)';
     Found: '0'),
    (Op: 'parse';
     Text: '(pi)**(1/2)';
     Found: 'sqrt(pi)'),
    (Op: 'parse';
     Text: 'I';
     Found: 'I'),
    (Op: 'parse';
     Text: '(((I)**(1/2))*((I)*(x)))*(((3)*(2) + (E)**(-1/2)))';
     Found: 'sqrt(I)*I*x*(exp(-1/2) + 6)'),
    (Op: 'parse';
     Text: '(((1/2)/(x))*(tanh(x)))**(-x)';
     Found: '(tanh(x)/(2*x))**(-x)'),
    (Op: 'diff';
     Text: '((x)**(-1))*((z - I))';
     Found: '-(z - I)/x**2'),
    (Op: 'parse';
     Text: '((12)**2 - (x - y))';
     Found: '-x + y + 144'),
    (Op: 'diff';
     Text: '((x)*(x) - (x)/(3))';
     Found: '2*x - 1/3'),
    (Op: 'diff';
     Text: '((z)*(x))*((12)*(-4))';
     Found: '-48*z'),
    (Op: 'parse';
     Text: '((cosh(I))*(asin(x)) + (sinh(12) + (2 + x)))';
     Found: 'x + cos(1)*asin(x) + 2 + sinh(12)'),
    (Op: 'diff';
     Text: '((5/3)*(E))*((1/2)**(2*x))';
     Found: '-10*E*log(2)/(3*2**(2*x))'),
    (Op: 'parse';
     Text: '((x)/(-4))*((12)/(2))';
     Found: '-3*x/2'),
    (Op: 'diff';
     Text: '((E)*(x) + atan(1/2))';
     Found: 'E'),
    (Op: 'diff';
     Text: '(sin(2))*((x)**2)';
     Found: '2*x*sin(2)'),
    (Op: 'parse';
     Text: '(((z + I))*(2) + ((pi - z))*((3)**(2*x)))';
     Found: '3**(2*x)*(pi - z) + 2*z + 2*I'),
    (Op: 'diff';
     Text: '(1/2)**(1/2)';
     Found: '0'),
    (Op: 'diff';
     Text: '(1/2)*(-1)';
     Found: '0'),
    (Op: 'parse';
     Text: '((x - pi))/((5/3 - z))';
     Found: '(x - pi)/(5/3 - z)'),
    (Op: 'parse';
     Text: 'tanh((12 - pi))';
     Found: 'tanh(12 - pi)'),
    (Op: 'parse';
     Text: 'cos((z)/(12))';
     Found: 'cos(z/12)'),
    (Op: 'parse';
     Text: '(((-1 + pi))**(3/2) + ((I - x))**(2*x))';
     Found: '(-x + I)**(2*x) + (-1 + pi)**(3/2)'),
    (Op: 'diff';
     Text: '((x)*(2))/((pi)*(3))';
     Found: '2/(3*pi)'),
    (Op: 'parse';
     Text: 'sec(pi)';
     Found: '-1'),
    (Op: 'parse';
     Text: '(3 + x)';
     Found: 'x + 3'),
    (Op: 'parse';
     Text: '((-4)**(-x))/(x)';
     Found: '1/((-4)**x*x)'),
    (Op: 'diff';
     Text: '(cot((x)*(3)) - ((I - 12))*(1/2))';
     Found: '-3*cot(3*x)**2 - 3'),
    (Op: 'diff';
     Text: '((2 - 2) - (x)*(-4))';
     Found: '4'),
    (Op: 'diff';
     Text: 'sqrt((pi + 3))';
     Found: '0'),
    (Op: 'diff';
     Text: '((-4)*(2))**3';
     Found: '0'),
    (Op: 'parse';
     Text: 'E';
     Found: 'E'),
    (Op: 'parse';
     Text: '((I - E))*((3)*(y))';
     Found: '3*y*(-E + I)'),
    (Op: 'diff';
     Text: '((12 - x))**(-x)';
     Found: '(x/(12 - x) - log(12 - x))/(12 - x)**x'),
    (Op: 'parse';
     Text: 'tan(((pi)**(-x) + (1/2 + x)))';
     Found: 'tan(x + 1/2 + pi**(-x))'),
    (Op: 'parse';
     Text: '((3)*((-1)/(3)) - ((3 + 12))*(x))';
     Found: '-15*x - 1'),
    (Op: 'parse';
     Text: '(12)*(-4)';
     Found: '-48'),
    (Op: 'diff';
     Text: '(((z - I))/(y) - ((2)*(z))**(-1/2))';
     Found: '0'),
    (Op: 'diff';
     Text: '((3)*((x + 1/2)))*(((y)*(E))*((-1)**2))';
     Found: '3*E*y'),
    (Op: 'diff';
     Text: 'pi';
     Found: '0'),
    (Op: 'parse';
     Text: 'cos((3)*(-1))';
     Found: 'cos(3)'),
    (Op: 'parse';
     Text: '(-1)**(-2)';
     Found: '1'),
    (Op: 'parse';
     Text: '(x)/((pi)**(1/2))';
     Found: 'x/sqrt(pi)'),
    (Op: 'parse';
     Text: 'sinh(((1/2)*(E))*((I)**(-1/2)))';
     Found: '-sinh(E*I**(3/2)/2)'),
    (Op: 'parse';
     Text: '(I + (12 - (x + pi)))';
     Found: '-x - pi + 12 + I'),
    (Op: 'parse';
     Text: '((x - z))**x';
     Found: '(x - z)**x'),
    (Op: 'parse';
     Text: '((pi)**(-2))*(atan(E))';
     Found: 'atan(E)/pi**2'),
    (Op: 'diff';
     Text: '(((5/3 + 1/2))**3)*(((-1 - -4) + (1/2)/(x)))';
     Found: '-2197/(432*x**2)'),
    (Op: 'diff';
     Text: '((-4 + x) - acos(I))';
     Found: '1'),
    (Op: 'diff';
     Text: '((E)*(z) - (x)**x)';
     Found: '-x**x*(log(x) + 1)'),
    (Op: 'parse';
     Text: 'tan(-4)';
     Found: '-tan(4)'),
    (Op: 'parse';
     Text: '(E)*(x)';
     Found: 'E*x'),
    (Op: 'diff';
     Text: '((1/2 + 5/3) - (x - z))';
     Found: '-1'),
    (Op: 'diff';
     Text: '(((5/3)*(z))*(3) + ((3)/(1/2) - (x)**(1/3)))';
     Found: '-1/(3*x**(2/3))'),
    (Op: 'diff';
     Text: '(((12 + I))**(2*x) + ((pi + I))*((E)**(-2)))';
     Found: '2*(12 + I)**(2*x)*log(12 + I)'),
    (Op: 'parse';
     Text: '(atan(3) - exp(y))';
     Found: '-exp(y) + atan(3)'),
    (Op: 'diff';
     Text: '(12)*(-4)';
     Found: '0'),
    (Op: 'parse';
     Text: 'cot(x)';
     Found: 'cot(x)'),
    (Op: 'diff';
     Text: '((2)**(2*x))**(2*x)';
     Found: '(4*x*log(2) + 2*log(2**(2*x)))*(2**(2*x))**(2*x)'),
    (Op: 'parse';
     Text: '(E)*(y)';
     Found: 'E*y'),
    (Op: 'parse';
     Text: 'exp((-4)**(3/2))';
     Found: 'exp(-8*I)'),
    (Op: 'parse';
     Text: '(sqrt(12))*((x)*(x))';
     Found: '2*sqrt(3)*x**2'),
    (Op: 'diff';
     Text: '(x)*(x)';
     Found: '2*x'),
    (Op: 'parse';
     Text: '(((z + E) - sec(-4)) - x)';
     Found: '-x + z - sec(4) + E'),
    (Op: 'parse';
     Text: '((5/3)*(-1))*((x)*(I))';
     Found: '-5*I*x/3'),
    (Op: 'diff';
     Text: '(cosh(y))*((x - 5/3))';
     Found: 'cosh(y)'),
    (Op: 'diff';
     Text: '(x)/((12 + pi))';
     Found: '1/(pi + 12)'),
    (Op: 'parse';
     Text: '(E)*(z)';
     Found: 'E*z'),
    (Op: 'diff';
     Text: '(3)*(exp(-4))';
     Found: '0'),
    (Op: 'parse';
     Text: '((I)**3)*((3)/(5/3))';
     Found: '-9*I/5'),
    (Op: 'parse';
     Text: '(((x - 1/2) - E) + (x)*((12 - -4)))';
     Found: '17*x - E - 1/2'),
    (Op: 'diff';
     Text: 'x';
     Found: '1'),
    (Op: 'parse';
     Text: '(E)*(pi)';
     Found: 'E*pi'),
    (Op: 'diff';
     Text: '(((5/3)*(E) + (-4)**(-1)))/(((12 - 2))*(atan(3)))';
     Found: '0'),
    (Op: 'diff';
     Text: '(2)*(pi)';
     Found: '0'),
    (Op: 'parse';
     Text: '((y + x))*((1/2 - x))';
     Found: '(1/2 - x)*(x + y)'),
    (Op: 'diff';
     Text: '(((2)*(2))/(asinh(x)) + ((-4 - 12) + (5/3)*(1/2)))';
     Found: '-4/(sqrt(x**2 + 1)*asinh(x)**2)'),
    (Op: 'diff';
     Text: 'atan((1/2)/(x))';
     Found: '-1/(2*x**2*(1 + 1/(4*x**2)))'),
    (Op: 'diff';
     Text: '((12 - pi) + -1)';
     Found: '0'),
    (Op: 'parse';
     Text: '(tan(x))**(-x)';
     Found: 'tan(x)**(-x)'),
    (Op: 'diff';
     Text: '((3 + 5/3) - (pi)/(E))';
     Found: '0'),
    (Op: 'diff';
     Text: '(2)*(y)';
     Found: '0'),
    (Op: 'parse';
     Text: '((y)**(1/2) - (I)*(z))';
     Found: 'sqrt(y) - I*z'),
    (Op: 'parse';
     Text: '(((1/2 + 1/2))*(12))*(((E)*(y))*((5/3 - 5/3)))';
     Found: '0'),
    (Op: 'parse';
     Text: 'asin((2 + E))';
     Found: 'asin(2 + E)'),
    (Op: 'diff';
     Text: 'sec(E)';
     Found: '0'),
    (Op: 'diff';
     Text: '((12)**x + (3 - y))';
     Found: '12**x*log(12)'),
    (Op: 'diff';
     Text: '(E)*(z)';
     Found: '0'),
    (Op: 'diff';
     Text: '(2 - z)';
     Found: '0'),
    (Op: 'parse';
     Text: 'tan(x)';
     Found: 'tan(x)'),
    (Op: 'parse';
     Text: '(z)*(-1)';
     Found: '-z'),
    (Op: 'diff';
     Text: '(x)*(-4)';
     Found: '-4'),
    (Op: 'parse';
     Text: '(3)**(1/2)';
     Found: 'sqrt(3)'),
    (Op: 'diff';
     Text: '(cosh((x)**(-x)))*(((3 - 5/3))*(log(E)))';
     Found: '4*(-log(x) - 1)*sinh(x**(-x))/(3*x**x)'),
    (Op: 'parse';
     Text: '(((12)**(1/3))*((y + 12)) - ((z - -4))/((I + y)))';
     Found: '12**(1/3)*(y + 12) - (z + 4)/(y + I)'),
    (Op: 'diff';
     Text: '((x)/(I))*((3 - y))';
     Found: '-I*(3 - y)'),
    (Op: 'diff';
     Text: '(sec(y) - (I)*(-1))';
     Found: '0'),
    (Op: 'diff';
     Text: '((2 + 12) - (12 - z))';
     Found: '0'),
    (Op: 'diff';
     Text: '(2)*(x)';
     Found: '2'),
    (Op: 'parse';
     Text: '((x - 1/2) - (3 - z))';
     Found: 'x + z - 7/2'),
    (Op: 'parse';
     Text: '(I)*(I)';
     Found: '-1'),
    (Op: 'parse';
     Text: '(2 + 12)';
     Found: '14'),
    (Op: 'diff';
     Text: '(((x - 12))*((-1 + E)) + (asinh(z))**2)';
     Found: '-1 + E'),
    (Op: 'diff';
     Text: '(((E)**(-1))*((-4)*(E)))/(asinh((5/3)*(1/2)))';
     Found: '0'),
    (Op: 'diff';
     Text: '((1/2)**(2*x) - atan((x)*(-4)))';
     Found: '4/(16*x**2 + 1) - 2*log(2)/2**(2*x)'),
    (Op: 'diff';
     Text: '((-4)/(x))*((-4)**(3/2))';
     Found: '-32*I/x**2'),
    (Op: 'parse';
     Text: '(E)**y';
     Found: 'exp(y)'),
    (Op: 'diff';
     Text: 'asin(1/2)';
     Found: '0'),
    (Op: 'diff';
     Text: 'cosh(x)';
     Found: 'sinh(x)'),
    (Op: 'diff';
     Text: '(1/2)*(x)';
     Found: '1/2'),
    (Op: 'parse';
     Text: '(I - -4)';
     Found: '4 + I'),
    (Op: 'parse';
     Text: '((-4)*(x) + (I)*(5/3))';
     Found: '-4*x + 5*I/3'),
    (Op: 'diff';
     Text: '((12)**(-2) + (x)*(x))';
     Found: '2*x'),
    (Op: 'diff';
     Text: '((E)/(12) + (1/2)*(-4))';
     Found: '0'),
    (Op: 'parse';
     Text: '(x - I)';
     Found: 'x - I'),
    (Op: 'diff';
     Text: '(((2)*(x) - (x)*(1/2)) + (sqrt(z))**(-1))';
     Found: '3/2'),
    (Op: 'parse';
     Text: '(3)*(1/2)';
     Found: '3/2'),
    (Op: 'parse';
     Text: '(z)*((5/3)*(-4))';
     Found: '-20*z/3'),
    (Op: 'parse';
     Text: '((z)**(1/3) - (3 + z))';
     Found: 'z**(1/3) - z - 3'),
    (Op: 'parse';
     Text: '(2)*(3)';
     Found: '6'),
    (Op: 'parse';
     Text: '(z)*(x)';
     Found: 'x*z'),
    (Op: 'parse';
     Text: '(x - (-4 - 12))';
     Found: 'x + 16'),
    (Op: 'diff';
     Text: '((-1)*(-1) - (12)*(I))';
     Found: '0'),
    (Op: 'parse';
     Text: '(((z)*(z))**(2*x) - ((pi)**(1/3))*(pi))';
     Found: '(z**2)**(2*x) - pi**(4/3)'),
    (Op: 'parse';
     Text: '(z + 3)';
     Found: 'z + 3'),
    (Op: 'parse';
     Text: '(((3)**(2*x) + (E)*(E)) - 12)';
     Found: '3**(2*x) - 12 + exp(2)'),
    (Op: 'diff';
     Text: 'tanh(y)';
     Found: '0'),
    (Op: 'diff';
     Text: '(z)**(1/2)';
     Found: '0'),
    (Op: 'parse';
     Text: '(3)*(((y - x))*((z)*(12)))';
     Found: '36*z*(-x + y)'),
    (Op: 'parse';
     Text: '((5/3 + 1/2))**(-1)';
     Found: '6/13'),
    (Op: 'parse';
     Text: '(2 - I)';
     Found: '2 - I'),
    (Op: 'diff';
     Text: 'tanh(-1)';
     Found: '0'),
    (Op: 'diff';
     Text: '(x + I)';
     Found: '1'),
    (Op: 'diff';
     Text: '(((-4)*(z) + (12)*(3)))/(((x - 5/3) + (z)*(2)))';
     Found: '-(36 - 4*z)/(x + 2*z - 5/3)**2'),
    (Op: 'parse';
     Text: '(I)*(cos((5/3 - 3)))';
     Found: 'I*cos(4/3)'),
    (Op: 'diff';
     Text: '(tanh(pi))*((-4)*(-4))';
     Found: '0'),
    (Op: 'diff';
     Text: '((-4)*(2))*((y + 3))';
     Found: '0'),
    (Op: 'parse';
     Text: '((12)/(-4) + (5/3 + z))';
     Found: 'z - 4/3'),
    (Op: 'diff';
     Text: '((2)/(-1))**(3/2)';
     Found: '0'),
    (Op: 'diff';
     Text: '((1/2)*(E))*((x + 2))';
     Found: 'E/2'),
    (Op: 'diff';
     Text: '((2 - 1/2))**(-1/2)';
     Found: '0'),
    (Op: 'diff';
     Text: 'cos((x)*(12))';
     Found: '-12*sin(12*x)'),
    (Op: 'diff';
     Text: '(((12)*(x) + 1/2) - ((5/3 - I))**x)';
     Found: '-(5/3 - I)**x*log(5/3 - I) + 12'),
    (Op: 'diff';
     Text: '(cot(x) - -1)';
     Found: '-cot(x)**2 - 1'),
    (Op: 'diff';
     Text: 'sqrt((x)*(x))';
     Found: 'sqrt(x**2)/x'),
    (Op: 'diff';
     Text: 'sin(asinh(exp(x)))';
     Found: 'exp(x)*cos(asinh(exp(x)))/sqrt(exp(2*x) + 1)'),
    (Op: 'parse';
     Text: '(((I)*(-4))/((12 - I)))*(((2 - x) - (E)*(1/2)))';
     Found: '-4*I*(12 + I)*(-x - E/2 + 2)/145'),
    (Op: 'parse';
     Text: '(((-1)*(12))**(-1/2) + ((x - 5/3))*((E)*(3)))';
     Found: '3*E*(x - 5/3) - sqrt(3)*I/6'),
    (Op: 'parse';
     Text: '(x - x)';
     Found: '0'),
    (Op: 'diff';
     Text: '(cosh(1/2))**y';
     Found: '0'),
    (Op: 'parse';
     Text: '(I)*(2)';
     Found: '2*I'),
    (Op: 'diff';
     Text: '(((3)*(-1) - I))/((sinh(x))**(2*x))';
     Found: '(-3 - I)*(-2*x*cosh(x)/sinh(x) - 2*log(sinh(x)))/sinh(x)**(2*x)'),
    (Op: 'diff';
     Text: '((3)**(-x) - pi)';
     Found: '-log(3)/3**x'),
    (Op: 'diff';
     Text: '(tan(y) - (3)*(I))';
     Found: '0'),
    (Op: 'parse';
     Text: 'sin(x)';
     Found: 'sin(x)'),
    (Op: 'diff';
     Text: '(((-4)*(-4))*((12 - 1/2)))**(-1/2)';
     Found: '0'),
    (Op: 'parse';
     Text: '(x)*((z)*(z))';
     Found: 'x*z**2'),
    (Op: 'diff';
     Text: '(-4)*(x)';
     Found: '-4'),
    (Op: 'parse';
     Text: '1/2';
     Found: '1/2'),
    (Op: 'diff';
     Text: '((cos(-4) - exp(5/3)) + ((2)*(1/2))*(exp(5/3)))';
     Found: '0'),
    (Op: 'parse';
     Text: '((y)**y)*(((5/3)**3 - (2)**(1/2)))';
     Found: 'y**y*(125/27 - sqrt(2))'),
    (Op: 'parse';
     Text: '3';
     Found: '3'),
    (Op: 'parse';
     Text: '(pi)**(-x)';
     Found: 'pi**(-x)'),
    (Op: 'diff';
     Text: '(x)*(asinh((pi + x)))';
     Found: 'x/sqrt((x + pi)**2 + 1) + asinh(x + pi)'),
    (Op: 'parse';
     Text: '(((y)*(E) + (x)**(-1/2)) + sec((2 - pi)))';
     Found: 'E*y - sec(2) + 1/sqrt(x)'),
    (Op: 'diff';
     Text: '(log(pi))**(-2)';
     Found: '0'),
    (Op: 'diff';
     Text: '((x)*(pi))**3';
     Found: '3*pi**3*x**2'),
    (Op: 'diff';
     Text: '(cos((y + y)))*(((1/2)**y + (1/2)*(pi)))';
     Found: '0'),
    (Op: 'diff';
     Text: '((x)*(E) - (-4 + pi))';
     Found: 'E'),
    (Op: 'diff';
     Text: '((x)*(x))**(1/3)';
     Found: '2*(x**2)**(1/3)/(3*x)'),
    (Op: 'diff';
     Text: '((2)*(E))/((x)*(12))';
     Found: '-E/(6*x**2)'),
    (Op: 'parse';
     Text: '(((x - pi))**(-1))**(2*x)';
     Found: '(1/(x - pi))**(2*x)'),
    (Op: 'parse';
     Text: '((exp(3))/((E)*(x)))/(((I)**3)*((-4)*(-4)))';
     Found: 'I*exp(2)/(16*x)'),
    (Op: 'diff';
     Text: '(((12)*(x))**x)/(3)';
     Found: '(12*x)**x*(log(12*x) + 1)/3'),
    (Op: 'diff';
     Text: 'cosh(((x + 2))**(-1/2))';
     Found: '-sinh(1/sqrt(x + 2))/(2*(x + 2)**(3/2))'),
    (Op: 'diff';
     Text: '(x - x)';
     Found: '0'),
    (Op: 'diff';
     Text: '-1';
     Found: '0'),
    (Op: 'parse';
     Text: '(((z - 12) + (3 - y)) - ((z)*(x))*((3 - x)))';
     Found: '-x*z*(3 - x) - y + z - 9'),
    (Op: 'parse';
     Text: '((x)/(2))**(-x)';
     Found: '(x/2)**(-x)'),
    (Op: 'diff';
     Text: 'asinh((x + I))';
     Found: '1/sqrt((x + I)**2 + 1)'),
    (Op: 'parse';
     Text: 'atan((y + 3))';
     Found: 'atan(y + 3)'),
    (Op: 'parse';
     Text: '(2 + 1/2)';
     Found: '5/2'),
    (Op: 'parse';
     Text: '((z - pi) + (5/3)*(pi))';
     Found: 'z + 2*pi/3'),
    (Op: 'diff';
     Text: '(pi + acos(x))';
     Found: '-1/sqrt(1 - x**2)'),
    (Op: 'parse';
     Text: 'cot((1/2)*(x))';
     Found: 'cot(x/2)'),
    (Op: 'parse';
     Text: '((-1)*(pi) - (-1)/(3))';
     Found: '1/3 - pi'),
    (Op: 'parse';
     Text: '(2)/(12)';
     Found: '1/6'),
    (Op: 'parse';
     Text: '((-4)*(12) - (2)*(z))';
     Found: '-2*z - 48'),
    (Op: 'parse';
     Text: '((-1 - 2))*((12 - y))';
     Found: '3*y - 36'),
    (Op: 'diff';
     Text: '(((pi + pi))*((y)**(1/3)))*(((5/3)*(1/2) + (1/2)/(z)))';
     Found: '0'),
    (Op: 'parse';
     Text: '((1/2)/(y) - (E)**3)';
     Found: '-exp(3) + 1/(2*y)'),
    (Op: 'parse';
     Text: '(I)*((1/2)*(E))';
     Found: 'E*I/2'),
    (Op: 'diff';
     Text: '(-1 + y)';
     Found: '0'),
    (Op: 'parse';
     Text: 'cot((x)*(1/2))';
     Found: 'cot(x/2)'),
    (Op: 'parse';
     Text: '(z + 12)';
     Found: 'z + 12'),
    (Op: 'parse';
     Text: 'asin((x - 2))';
     Found: 'asin(x - 2)'),
    (Op: 'parse';
     Text: '(((I)*(2) - (1/2)*(1/2)) + (sin(x))*((x + 5/3)))';
     Found: '(x + 5/3)*sin(x) - 1/4 + 2*I'),
    (Op: 'diff';
     Text: '(E)**(1/3)';
     Found: '0'),
    (Op: 'diff';
     Text: 'asinh((2)**(-1))';
     Found: '0'),
    (Op: 'diff';
     Text: '(asinh((x + I)))*(((-4)*(I) - (-1 - -1)))';
     Found: '-4*I/sqrt((x + I)**2 + 1)'),
    (Op: 'parse';
     Text: '((x - z) - 1/2)';
     Found: 'x - z - 1/2'),
    (Op: 'parse';
     Text: '(((x)*(z) + (-4)*(E)) + 2)';
     Found: 'x*z - 4*E + 2'),
    (Op: 'diff';
     Text: '((z)*(-1))*((5/3 - pi))';
     Found: '0'),
    (Op: 'diff';
     Text: '(E)*(pi)';
     Found: '0'),
    (Op: 'diff';
     Text: '((x - 12))*(2)';
     Found: '2'),
    (Op: 'parse';
     Text: '(((I)*(3) - (-1 - 3)))*((sqrt(I) + -4))';
     Found: '(-4 + sqrt(I))*(4 + 3*I)'),
    (Op: 'parse';
     Text: '(y - z)';
     Found: 'y - z'),
    (Op: 'parse';
     Text: '(((5/3)*(12) - (5/3 + x)))/(((x - -1))*(pi))';
     Found: '(55/3 - x)/(pi*(x + 1))'),
    (Op: 'diff';
     Text: 'atan((x)*(5/3))';
     Found: '5/(3*(25*x**2/9 + 1))'),
    (Op: 'parse';
     Text: '(1/2)*(E)';
     Found: 'E/2'),
    (Op: 'parse';
     Text: '(acos((3 + x)) - sqrt((3 - z)))';
     Found: '-sqrt(3 - z) + acos(x + 3)'),
    (Op: 'diff';
     Text: '(12)*(x)';
     Found: '12'),
    (Op: 'parse';
     Text: '(-1 + 5/3)';
     Found: '2/3'),
    (Op: 'diff';
     Text: '(acos(x))**y';
     Found: '-y*acos(x)**y/(sqrt(1 - x**2)*acos(x))'),
    (Op: 'parse';
     Text: '((z)*(12) - (5/3)**3)';
     Found: '12*z - 125/27'),
    (Op: 'diff';
     Text: '(acos(5/3) + (z + 3))';
     Found: '0'),
    (Op: 'parse';
     Text: 'asinh((-4)*(2))';
     Found: '-asinh(8)'),
    (Op: 'diff';
     Text: 'cosh(((x)**(-1))*(asin(-4)))';
     Found: '-sinh(asin(4)/x)*asin(4)/x**2'),
    (Op: 'diff';
     Text: '(5/3)**2';
     Found: '0'),
    (Op: 'diff';
     Text: '(tanh(E) + (1/2)**(1/3))';
     Found: '0'),
    (Op: 'diff';
     Text: '(1/2)*(((y)/(I))**3)';
     Found: '0'),
    (Op: 'parse';
     Text: '(1/2)**(3/2)';
     Found: 'sqrt(2)/4'),
    (Op: 'parse';
     Text: '2';
     Found: '2'),
    (Op: 'parse';
     Text: '((pi)*(I) - (-4 + y))';
     Found: '-y + 4 + I*pi'),
    (Op: 'diff';
     Text: '((x)**(-x))**y';
     Found: 'y*(-log(x) - 1)*(x**(-x))**y'),
    (Op: 'diff';
     Text: '((I - 1/2))**(1/2)';
     Found: '0'),
    (Op: 'parse';
     Text: '(sin((z)*(E)) - ((12)**y - (y)**(-1)))';
     Found: '-12**y + sin(E*z) + 1/y'),
    (Op: 'diff';
     Text: '(1/2)/(I)';
     Found: '0'),
    (Op: 'diff';
     Text: '((x + pi))/((2)/(x))';
     Found: 'x + pi/2'),
    (Op: 'parse';
     Text: '(x)**3';
     Found: 'x**3'),
    (Op: 'diff';
     Text: 'asinh(3)';
     Found: '0'),
    (Op: 'parse';
     Text: '(3 + ((5/3)/(z) + (-4)**(3/2)))';
     Found: '3 - 8*I + 5/(3*z)'),
    (Op: 'diff';
     Text: '(-1)**2';
     Found: '0'),
    (Op: 'diff';
     Text: 'log(-1)';
     Found: '0'),
    (Op: 'diff';
     Text: '((z)**(-x))**(2*x)';
     Found: '(-2*x*log(z) + 2*log(z**(-x)))*(z**(-x))**(2*x)'),
    (Op: 'parse';
     Text: '(((x + 3) + -4) - ((z - -1) + cosh(x)))';
     Found: 'x - z - cosh(x) - 2'),
    (Op: 'parse';
     Text: 'y';
     Found: 'y'),
    (Op: 'diff';
     Text: '(5/3 + z)';
     Found: '0'),
    (Op: 'diff';
     Text: '(((x + x))*(12))/((sin(2))*((I)**x))';
     Found: '-12*I*pi*x/(I**x*sin(2)) + 24/(I**x*sin(2))'),
    (Op: 'parse';
     Text: '(-1 + (12)/(1/2))';
     Found: '23'),
    (Op: 'parse';
     Text: '((I + x))*((12)*(3))';
     Found: '36*x + 36*I'),
    (Op: 'parse';
     Text: '(-1)*((5/3)*(2))';
     Found: '-10/3'),
    (Op: 'parse';
     Text: '(cos((x)*(E)) - ((z)/(z))**(-1/2))';
     Found: 'cos(E*x) - 1'),
    (Op: 'diff';
     Text: '((x)**(1/3))*((x)*(2))';
     Found: '8*x**(1/3)/3'),
    (Op: 'diff';
     Text: '(-4)*(y)';
     Found: '0'),
    (Op: 'parse';
     Text: '(2)/((-4)**(2*x))';
     Found: '2/(-4)**(2*x)'),
    (Op: 'diff';
     Text: 'sinh((E)*(x))';
     Found: 'E*cosh(E*x)'),
    (Op: 'diff';
     Text: '(((x)/(pi))*((y - -4)))/(y)';
     Found: '(y + 4)/(pi*y)'),
    (Op: 'diff';
     Text: 'log((y - 1/2))';
     Found: '0'),
    (Op: 'diff';
     Text: '(z)*(1/2)';
     Found: '0'),
    (Op: 'diff';
     Text: '((2)*(x) + (2 + x))';
     Found: '3'),
    (Op: 'parse';
     Text: '(-4)*((E + 12))';
     Found: '-48 - 4*E'),
    (Op: 'diff';
     Text: '((2)*(x) + (12)**3)';
     Found: '2'),
    (Op: 'parse';
     Text: '(((y)*(E))/((1/2)**y) - x)';
     Found: '2**y*E*y - x'),
    (Op: 'diff';
     Text: '((pi)/(12))**x';
     Found: '(pi/12)**x*log(pi/12)'),
    (Op: 'parse';
     Text: 'sin((1/2)/(2))';
     Found: 'sin(1/4)'),
    (Op: 'diff';
     Text: '((-1)**(1/3))*((y)*(y))';
     Found: '0'),
    (Op: 'diff';
     Text: '(pi)*(E)';
     Found: '0'),
    (Op: 'parse';
     Text: 'sinh((-4)/(I))';
     Found: 'I*sin(4)'),
    (Op: 'parse';
     Text: '(x)**(-2)';
     Found: 'x**(-2)'),
    (Op: 'diff';
     Text: 'tan(((1/2)/(3))**2)';
     Found: '0'),
    (Op: 'diff';
     Text: '((1/2)*(2))*(tan(y))';
     Found: '0'),
    (Op: 'parse';
     Text: '(asinh(2))**(2*x)';
     Found: 'asinh(2)**(2*x)'),
    (Op: 'diff';
     Text: '((x)*(E))*((E)**(2*x))';
     Found: '2*E*x*exp(2*x) + E*exp(2*x)'),
    (Op: 'parse';
     Text: '((x)*(I))**(-1/2)';
     Found: '1/sqrt(I*x)'),
    (Op: 'diff';
     Text: '(sqrt(2))**y';
     Found: '0'),
    (Op: 'parse';
     Text: 'tan(E)';
     Found: 'tan(E)'),
    (Op: 'parse';
     Text: 'sec(3)';
     Found: 'sec(3)'),
    (Op: 'diff';
     Text: '((x)/((x - I)))*((-1)*((12 + pi)))';
     Found: '-x*(-12 - pi)/(x - I)**2 + (-12 - pi)/(x - I)'),
    (Op: 'diff';
     Text: '(x - (asin(-4))*(3))';
     Found: '1'),
    (Op: 'parse';
     Text: '((2 - E))*((1/2)*(I))';
     Found: 'I*(2 - E)/2'),
    (Op: 'parse';
     Text: '((5/3)*((pi)*(-4)))**(3/2)';
     Found: '-40*sqrt(15)*I*pi**(3/2)/9'),
    (Op: 'diff';
     Text: '(I)*(2)';
     Found: '0'),
    (Op: 'parse';
     Text: '(((5/3 + E))/((x)*(x)) + ((x)**y)*((x + I)))';
     Found: 'x**y*(x + I) + (5/3 + E)/x**2'),
    (Op: 'diff';
     Text: '((12)*(x))*((12 - x))';
     Found: '144 - 24*x'),
    (Op: 'diff';
     Text: '(((pi)*(x) - (-1)*(2)))*(((2 - pi))*((5/3)*(x)))';
     Found: '5*pi*x*(2 - pi)/3 + 5*(2 - pi)*(pi*x + 2)/3'),
    (Op: 'diff';
     Text: '((z)/(x))*((5/3)*(x))';
     Found: '0'),
    (Op: 'parse';
     Text: '(5/3 + pi)';
     Found: '5/3 + pi'),
    (Op: 'diff';
     Text: '(1/2 - pi)';
     Found: '0'),
    (Op: 'parse';
     Text: '(((I)/(E))/(asinh(-1)))**(2*x)';
     Found: '(I*exp(-1)/log(-1 + sqrt(2)))**(2*x)'),
    (Op: 'parse';
     Text: '((1/2)*(x))/((pi)*(pi))';
     Found: 'x/(2*pi**2)'),
    (Op: 'parse';
     Text: '((y)*(x) - (pi + 1/2))';
     Found: 'x*y - pi - 1/2'),
    (Op: 'parse';
     Text: 'sec((y - x))';
     Found: 'sec(x - y)'),
    (Op: 'diff';
     Text: '(((pi)/(I))*(exp(I)))**(-1)';
     Found: '0'),
    (Op: 'diff';
     Text: '(2 - (x - x))';
     Found: '0'),
    (Op: 'parse';
     Text: '(x)*(5/3)';
     Found: '5*x/3'),
    (Op: 'parse';
     Text: '(acos(z) - (x)*(-1))';
     Found: 'x + acos(z)'),
    (Op: 'diff';
     Text: '(1/2)**(-2)';
     Found: '0'),
    (Op: 'parse';
     Text: 'sec((1/2 + E))';
     Found: 'sec(1/2 + E)'),
    (Op: 'parse';
     Text: '(sinh(x))*((y)**x)';
     Found: 'y**x*sinh(x)'),
    (Op: 'diff';
     Text: '((-1 - 12))*((-1 - 2))';
     Found: '0'),
    (Op: 'parse';
     Text: '((z)*((-4 - z)))**(2*x)';
     Found: '(z*(-z - 4))**(2*x)'),
    (Op: 'parse';
     Text: 'atan(pi)';
     Found: 'atan(pi)'),
    (Op: 'diff';
     Text: '(((I)**2)*(cot(x)) - (3 + (2 + pi)))';
     Found: 'cot(x)**2 + 1'),
    (Op: 'parse';
     Text: '(((-1)**(2*x) + (E + -1)))**(1/2)';
     Found: 'sqrt((-1)**(2*x) - 1 + E)'),
    (Op: 'parse';
     Text: '((y - atan(2)))*(((y + -1))/(2))';
     Found: '(y/2 - 1/2)*(y - atan(2))'),
    (Op: 'parse';
     Text: '((y)**(1/3))*(exp(2))';
     Found: 'y**(1/3)*exp(2)'),
    (Op: 'diff';
     Text: '((2)*(x) - (x)**(-1))';
     Found: '2 + x**(-2)'),
    (Op: 'diff';
     Text: '((y)*(1/2))*((3)*(z))';
     Found: '0'),
    (Op: 'parse';
     Text: '(x)**(-1/2)';
     Found: '1/sqrt(x)'),
    (Op: 'parse';
     Text: '((x + 1/2))**x';
     Found: '(x + 1/2)**x'),
    (Op: 'parse';
     Text: '(-1)*(x)';
     Found: '-x'),
    (Op: 'parse';
     Text: 'acos(E)';
     Found: 'acos(E)'),
    (Op: 'diff';
     Text: '(x)/(1/2)';
     Found: '2'),
    (Op: 'diff';
     Text: 'cos((log(3))*((3)*(y)))';
     Found: '0'),
    (Op: 'diff';
     Text: 'exp((12)*(1/2))';
     Found: '0'),
    (Op: 'parse';
     Text: 'sinh((asin(-1))*((12)**x))';
     Found: '-sinh(12**x*pi/2)'),
    (Op: 'diff';
     Text: '(y + (5/3)/(x))';
     Found: '-5/(3*x**2)'),
    (Op: 'diff';
     Text: '(x)/(12)';
     Found: '1/12'),
    (Op: 'parse';
     Text: '((z)*(2))*((y)*(-1))';
     Found: '-2*y*z'),
    (Op: 'parse';
     Text: '(1/2)*(y)';
     Found: 'y/2'),
    (Op: 'diff';
     Text: '(E)/(-4)';
     Found: '0'),
    (Op: 'parse';
     Text: '(((E + y) - 1/2))*((exp(2))/((5/3)*(-1)))';
     Found: '-3*(y - 1/2 + E)*exp(2)/5'),
    (Op: 'parse';
     Text: '(((1/2 + pi))**(1/3))*((acos(x) - (E)*(pi)))';
     Found: '(1/2 + pi)**(1/3)*(acos(x) - E*pi)'),
    (Op: 'parse';
     Text: '(acos(x))/((y)*(x))';
     Found: 'acos(x)/(x*y)'),
    (Op: 'parse';
     Text: '(asin(-4))*(tan(-4))';
     Found: 'tan(4)*asin(4)'),
    (Op: 'diff';
     Text: '(12)*(1/2)';
     Found: '0'),
    (Op: 'diff';
     Text: '(-1)/(x)';
     Found: 'x**(-2)'),
    (Op: 'diff';
     Text: '((tan(12))*(acos(y)))**(3/2)';
     Found: '0'),
    (Op: 'diff';
     Text: 'log(I)';
     Found: '0'),
    (Op: 'diff';
     Text: '(((I + 2) + (E)**3))*((sqrt(x))*((-1)*(z)))';
     Found: '-z*(2 + exp(3) + I)/(2*sqrt(x))'),
    (Op: 'parse';
     Text: 'log((3)**(-2))';
     Found: '-log(9)'),
    (Op: 'parse';
     Text: '((z)*(1/2))*((E)*(pi))';
     Found: 'E*pi*z/2'),
    (Op: 'diff';
     Text: '((12)*(x) + (x)*(z))';
     Found: 'z + 12'),
    (Op: 'diff';
     Text: '(z - x)';
     Found: '-1'),
    (Op: 'parse';
     Text: '((y)*(-1))*((E)*(x))';
     Found: '-E*x*y'),
    (Op: 'diff';
     Text: '12';
     Found: '0'),
    (Op: 'parse';
     Text: '((x)**(-1))*((-1 + I))';
     Found: '(-1 + I)/x'),
    (Op: 'parse';
     Text: 'sec((y)*(x))';
     Found: 'sec(x*y)'),
    (Op: 'diff';
     Text: '((-1)**3)*((3 - z))';
     Found: '0'),
    (Op: 'diff';
     Text: '(sqrt(-4))*((x)*(-4))';
     Found: '-8*I'),
    (Op: 'parse';
     Text: '((3)*(y) - -4)';
     Found: '3*y + 4'),
    (Op: 'parse';
     Text: 'exp(z)';
     Found: 'exp(z)'),
    (Op: 'parse';
     Text: '(1/2)*(12)';
     Found: '6'),
    (Op: 'diff';
     Text: 'sqrt(z)';
     Found: '0'),
    (Op: 'diff';
     Text: '((-1)/(I))*(tanh(5/3))';
     Found: '0'),
    (Op: 'parse';
     Text: '(((-1 + 12))**(-1) - ((-1 - y) + cosh(x)))';
     Found: 'y - cosh(x) + 12/11'),
    (Op: 'diff';
     Text: 'sec((y + I))';
     Found: '0'),
    (Op: 'diff';
     Text: '(((x + I))*(cosh(2)))*(((x - 12))**(-1/2))';
     Found: 'cosh(2)/sqrt(x - 12) - (x + I)*cosh(2)/(2*(x - 12)**(3/2))'),
    (Op: 'parse';
     Text: '((z)*(-4) - (pi + pi))';
     Found: '-4*z - 2*pi'),
    (Op: 'parse';
     Text: '(acos(x))*((x - y))';
     Found: '(x - y)*acos(x)'),
    (Op: 'diff';
     Text: 'cos(2)';
     Found: '0'),
    (Op: 'parse';
     Text: '((y + x) - (2)*(2))';
     Found: 'x + y - 4'),
    (Op: 'diff';
     Text: '(((5/3)*(5/3))/((x)/(x)))*(((z - pi))*((2 + -1)))';
     Found: '0'),
    (Op: 'diff';
     Text: '(((1/2)/(y))**2 - ((pi)*(x))*((E)**(1/2)))';
     Found: '-pi*exp(1/2)'),
    (Op: 'diff';
     Text: '(((-4 + E))*(12) + ((x + x))**(-2))';
     Found: '-1/(2*x**3)'),
    (Op: 'diff';
     Text: '(x + 5/3)';
     Found: '1'),
    (Op: 'diff';
     Text: '((pi - x))*((12 - x))';
     Found: '2*x - 12 - pi'),
    (Op: 'parse';
     Text: '(-1)**(-x)';
     Found: '(-1)**(-x)'),
    (Op: 'diff';
     Text: '(log(x))*((3)*(x))';
     Found: '3*log(x) + 3'),
    (Op: 'diff';
     Text: 'exp(asin(x))';
     Found: 'exp(asin(x))/sqrt(1 - x**2)'),
    (Op: 'diff';
     Text: 'sinh(x)';
     Found: 'cosh(x)'),
    (Op: 'parse';
     Text: '((12 + 2))/((2 - x))';
     Found: '14/(2 - x)'),
    (Op: 'diff';
     Text: 'tanh(E)';
     Found: '0'),
    (Op: 'parse';
     Text: '((5/3 - y) + sqrt(12))';
     Found: '-y + 5/3 + 2*sqrt(3)'),
    (Op: 'diff';
     Text: '(((3)**(2*x))/(12) - ((-1 + E) + sin(3)))';
     Found: '3**(2*x)*log(3)/6'),
    (Op: 'parse';
     Text: '(I)/(3)';
     Found: 'I/3'),
    (Op: 'diff';
     Text: '((y)*(I) + E)';
     Found: '0'),
    (Op: 'diff';
     Text: '(((pi + 1/2))**2 + ((I)*(pi))/(sin(pi)))';
     Found: '0'),
    (Op: 'diff';
     Text: '(z)*(pi)';
     Found: '0'),
    (Op: 'parse';
     Text: '(E - (3)*(x))';
     Found: 'E - 3*x'),
    (Op: 'diff';
     Text: 'cot((12)/(pi))';
     Found: '0'),
    (Op: 'parse';
     Text: '((x)*(3) - (z)*(x))';
     Found: '-x*z + 3*x'),
    (Op: 'diff';
     Text: '(3)*(y)';
     Found: '0'),
    (Op: 'diff';
     Text: '(3)/((12 + I))';
     Found: '0'),
    (Op: 'parse';
     Text: '((z)*(x) + (-1)*(-4))';
     Found: 'x*z + 4'),
    (Op: 'diff';
     Text: '((x + z) - (1/2)*(-4))';
     Found: '1'),
    (Op: 'parse';
     Text: 'cot((z)*(3))';
     Found: 'cot(3*z)'),
    (Op: 'diff';
     Text: 'sqrt(3)';
     Found: '0'),
    (Op: 'parse';
     Text: 'asinh((y - x))';
     Found: '-asinh(x - y)'),
    (Op: 'diff';
     Text: '(sin((12 + 12)))/(x)';
     Found: '-sin(24)/x**2'),
    (Op: 'diff';
     Text: '((x)/(E))*(x)';
     Found: '2*x*exp(-1)'),
    (Op: 'parse';
     Text: '((E)*(3) - -1)';
     Found: '1 + 3*E'),
    (Op: 'diff';
     Text: '((x)*(pi))*((12)/(-1))';
     Found: '-12*pi'),
    (Op: 'parse';
     Text: 'sqrt(z)';
     Found: 'sqrt(z)'),
    (Op: 'diff';
     Text: '(1/2 - atan(y))';
     Found: '0'),
    (Op: 'diff';
     Text: '(I + x)';
     Found: '1'),
    (Op: 'diff';
     Text: '(x)*((x + -1))';
     Found: '2*x - 1'),
    (Op: 'parse';
     Text: '((x - 12))**(1/3)';
     Found: '(x - 12)**(1/3)'),
    (Op: 'parse';
     Text: '((I)**(1/3))*((-1)*(2))';
     Found: '-2*I**(1/3)'),
    (Op: 'diff';
     Text: '(y)*((12)*(I))';
     Found: '0'),
    (Op: 'parse';
     Text: '(((x - I))*((x + z)) + ((y)**(-1/2))**(2*x))';
     Found: '(x - I)*(x + z) + y**(-x)'),
    (Op: 'parse';
     Text: '((1/2 + 2))**3';
     Found: '125/8'),
    (Op: 'parse';
     Text: '((-4)*(1/2) + (E)/(I))';
     Found: '-2 - E*I'),
    (Op: 'diff';
     Text: '(z - 12)';
     Found: '0'),
    (Op: 'diff';
     Text: 'sinh(5/3)';
     Found: '0'),
    (Op: 'diff';
     Text: '(3)*(x)';
     Found: '3'),
    (Op: 'diff';
     Text: '(z)*(5/3)';
     Found: '0'),
    (Op: 'diff';
     Text: '(asinh(z))/(sec(-1))';
     Found: '0'),
    (Op: 'parse';
     Text: '((z - x))*((pi)*(pi))';
     Found: 'pi**2*(-x + z)'),
    (Op: 'diff';
     Text: '(5/3)*(E)';
     Found: '0'),
    (Op: 'parse';
     Text: '((tanh(2) - (E - y)) - x)';
     Found: '-x + y - E + tanh(2)'),
    (Op: 'parse';
     Text: '((x)*(2))*((-1 - I))';
     Found: '2*x*(-1 - I)'),
    (Op: 'parse';
     Text: '(x)/((12)*(2))';
     Found: 'x/24'),
    (Op: 'diff';
     Text: '(x + -1)';
     Found: '1'),
    (Op: 'diff';
     Text: '((y - z))*((x + x))';
     Found: '2*y - 2*z'),
    (Op: 'parse';
     Text: '(E)*(1/2)';
     Found: 'E/2'),
    (Op: 'parse';
     Text: 'acos((5/3)*(x))';
     Found: 'acos(5*x/3)'),
    (Op: 'diff';
     Text: '(1/2)*(12)';
     Found: '0'),
    (Op: 'parse';
     Text: '(x + (-1)**2)';
     Found: 'x + 1'),
    (Op: 'diff';
     Text: '((-4)*(12) + (x)*(x))';
     Found: '2*x'),
    (Op: 'parse';
     Text: '((2)*(I))/((12 + 12))';
     Found: 'I/12'),
    (Op: 'diff';
     Text: '(pi)**(3/2)';
     Found: '0'),
    (Op: 'parse';
     Text: '(1/2)*(-1)';
     Found: '-1/2'),
    (Op: 'parse';
     Text: '((I + (I + 3)))/(((1/2)*(5/3) + cos(z)))';
     Found: '(3 + 2*I)/(cos(z) + 5/6)'),
    (Op: 'parse';
     Text: '((-1)/(pi))*((pi)*(12))';
     Found: '-12'),
    (Op: 'parse';
     Text: 'tan(1/2)';
     Found: 'tan(1/2)'),
    (Op: 'diff';
     Text: '((I - I))*((I + I))';
     Found: '0'),
    (Op: 'parse';
     Text: '((12 + -1))*((z)*(1/2))';
     Found: '11*z/2'),
    (Op: 'diff';
     Text: '(-1)*(I)';
     Found: '0'),
    (Op: 'diff';
     Text: '(12 + -1)';
     Found: '0'),
    (Op: 'diff';
     Text: '(((E - x))**x - ((x - 5/3))/((5/3 + x)))';
     Found: '(E - x)**x*(-x/(E - x) + log(E - x)) + (x - 5/3)/(x + 5/3)**2 - 1/' +
    '(x + 5/3)'),
    (Op: 'diff';
     Text: '((-4)**(2*x) - (I - y))';
     Found: '(-4)**(2*x)*(2*log(4) + 2*I*pi)'),
    (Op: 'parse';
     Text: 'tan((5/3 + 1/2))';
     Found: 'tan(13/6)'),
    (Op: 'parse';
     Text: '((2)*(5/3))/((x)*(x))';
     Found: '10/(3*x**2)'),
    (Op: 'diff';
     Text: '((2)*(5/3))*((5/3)**x)';
     Found: '10*(5/3)**x*log(5/3)/3'),
    (Op: 'parse';
     Text: '((-1)/(z))**(-1)';
     Found: '-z'),
    (Op: 'parse';
     Text: '(E)/((y)/(x))';
     Found: 'E*x/y'),
    (Op: 'parse';
     Text: '((x)*(I))**2';
     Found: '-x**2'),
    (Op: 'diff';
     Text: '((x)/(y) + (1/2)*(-1))';
     Found: '1/y'),
    (Op: 'parse';
     Text: 'cos((E)/(x))';
     Found: 'cos(E/x)'),
    (Op: 'diff';
     Text: '(I)**(1/2)';
     Found: '0'),
    (Op: 'diff';
     Text: '(1/2)*((y)*(z))';
     Found: '0'),
    (Op: 'parse';
     Text: '(12)/(5/3)';
     Found: '36/5'),
    (Op: 'diff';
     Text: '(3)*(E)';
     Found: '0'),
    (Op: 'diff';
     Text: '((-1 + -1))**y';
     Found: '0'),
    (Op: 'parse';
     Text: 'asinh(((I)*(-4))*((3 + y)))';
     Found: '-I*asin(4*y + 12)'),
    (Op: 'diff';
     Text: '((5/3)*((3)*(5/3)))*(((1/2 - x))**(-x))';
     Found: '25*(x/(1/2 - x) - log(1/2 - x))/(3*(1/2 - x)**x)'),
    (Op: 'diff';
     Text: '((y + 1/2))*((x - y))';
     Found: 'y + 1/2'),
    (Op: 'parse';
     Text: 'acos(((1/2)*(z) + (x)*(2)))';
     Found: 'acos(2*x + z/2)'),
    (Op: 'parse';
     Text: '(E)**(-1/2)';
     Found: 'exp(-1/2)'),
    (Op: 'diff';
     Text: '((E - 1/2))*((I + x))';
     Found: '-1/2 + E'),
    (Op: 'parse';
     Text: 'sqrt((z)**(3/2))';
     Found: 'sqrt(z**(3/2))'),
    (Op: 'diff';
     Text: '((z)*(12))*((pi)*(1/2))';
     Found: '0'),
    (Op: 'parse';
     Text: '(2 + (I + -4))';
     Found: '-2 + I'),
    (Op: 'parse';
     Text: '(asinh(12))**(-2)';
     Found: 'asinh(12)**(-2)'),
    (Op: 'diff';
     Text: '(((2)*(-4))*((pi + 12)))*(((5/3 - I) - (1/2)*(5/3)))';
     Found: '0'),
    (Op: 'parse';
     Text: '(I)**(-x)';
     Found: 'I**(-x)'),
    (Op: 'diff';
     Text: '((x)*(12) - (5/3 + 12))';
     Found: '12'),
    (Op: 'parse';
     Text: '(pi - asinh((z)**x))';
     Found: 'pi - asinh(z**x)'),
    (Op: 'parse';
     Text: '(((pi)**(-2))/((x - x)))**(2*x)';
     Found: 'zoo**(2*x)'),
    (Op: 'diff';
     Text: '(((-4 + 1/2) + (12)*(E)))*(((-4)*(E))/((-4)**(1/3)))';
     Found: '0'),
    (Op: 'parse';
     Text: '(-1)/((x - x))';
     Found: 'zoo'),
    (Op: 'diff';
     Text: '(x)**3';
     Found: '3*x**2'),
    (Op: 'diff';
     Text: '(((1/2)/(x))**2)*(((3 - z))*((pi)*(-4)))';
     Found: '2*pi*(3 - z)/x**3'),
    (Op: 'diff';
     Text: '((pi)*(12) - (x - y))';
     Found: '-1'),
    (Op: 'diff';
     Text: '((x)*(x))**(1/2)';
     Found: 'sqrt(x**2)/x'),
    (Op: 'diff';
     Text: '(asinh(x) - (2 + E))';
     Found: '1/sqrt(x**2 + 1)'),
    (Op: 'parse';
     Text: '(((y)*(x))*(acos(z)))/(z)';
     Found: 'x*y*acos(z)/z'),
    (Op: 'parse';
     Text: '((cot(E))*((x + z)))*(((E)/(x) + cosh(12)))';
     Found: '(x + z)*(cosh(12) + E/x)*cot(E)'),
    (Op: 'parse';
     Text: '(cot((12 - pi)))*(((3 - I))*((y + 3)))';
     Found: '(3 - I)*(y + 3)*cot(12)'),
    (Op: 'parse';
     Text: '(pi + 12)';
     Found: 'pi + 12'),
    (Op: 'diff';
     Text: '(x)*(pi)';
     Found: 'pi'),
    (Op: 'diff';
     Text: '((x - x) - atan(x))';
     Found: '-1/(x**2 + 1)'),
    (Op: 'diff';
     Text: '((2 + 2))/((x)*(x))';
     Found: '-8/x**3'),
    (Op: 'diff';
     Text: '(cos(x))**(1/2)';
     Found: '-sin(x)/(2*sqrt(cos(x)))'),
    (Op: 'diff';
     Text: '((-4 + -1))*(tan(x))';
     Found: '-5*tan(x)**2 - 5'),
    (Op: 'parse';
     Text: '(tanh(x) - (3)*(x))';
     Found: '-3*x + tanh(x)'),
    (Op: 'parse';
     Text: '(((y)**(3/2))*((I)*(1/2)))*(((-4 + E))*((-1)**(-1/2)))';
     Found: 'y**(3/2)*(-4 + E)/2'),
    (Op: 'diff';
     Text: '(((3)**(1/3) - (E - 5/3)))*(((5/3)**(-2))**(1/3))';
     Found: '0'),
    (Op: 'diff';
     Text: '(x)/(z)';
     Found: '1/z'),
    (Op: 'diff';
     Text: '((12)**(2*x) - E)';
     Found: '2*12**(2*x)*log(12)'),
    (Op: 'diff';
     Text: '(((E)**y - 5/3) - ((12 - 5/3) + (E - 2)))';
     Found: '0'),
    (Op: 'parse';
     Text: '((x - x) + asin(12))';
     Found: 'asin(12)'),
    (Op: 'parse';
     Text: '(((I - -4) + (2)*(1/2)) + ((I)/(12))**(2*x))';
     Found: '(I/12)**(2*x) + 5 + I'),
    (Op: 'parse';
     Text: '(5/3)**(-1/2)';
     Found: 'sqrt(15)/5'),
    (Op: 'parse';
     Text: '((x)*(I))**3';
     Found: '-I*x**3'),
    (Op: 'parse';
     Text: 'sin((x)*(I))';
     Found: 'I*sinh(x)'),
    (Op: 'parse';
     Text: '((x - 5/3))/((x)**(3/2))';
     Found: '(x - 5/3)/x**(3/2)'),
    (Op: 'diff';
     Text: '(12 + ((x)/(x) + (pi)*(-4)))';
     Found: '0'),
    (Op: 'diff';
     Text: '(((y)**y)**(-2))*(((y)*(12))*((-1 - 2)))';
     Found: '0'),
    (Op: 'diff';
     Text: '((3)*(y) + cosh(x))';
     Found: 'sinh(x)'),
    (Op: 'parse';
     Text: 'log((12 + -4))';
     Found: 'log(8)'),
    (Op: 'diff';
     Text: '((-1)*((1/2 - 12)))*(((pi + E) - (E + x)))';
     Found: '-23/2'),
    (Op: 'parse';
     Text: '(((I)*(y))*((x)*(-4)) - ((12 - pi))**(2*x))';
     Found: '-4*I*x*y - (12 - pi)**(2*x)'),
    (Op: 'parse';
     Text: '(x - -1)';
     Found: 'x + 1'),
    (Op: 'diff';
     Text: '(x + pi)';
     Found: '1'),
    (Op: 'parse';
     Text: '(2)**(1/3)';
     Found: '2**(1/3)'),
    (Op: 'diff';
     Text: '(E)*(x)';
     Found: 'E'),
    (Op: 'diff';
     Text: '(sin(pi) + (5/3 + I))';
     Found: '0'),
    (Op: 'diff';
     Text: '(x - -1)';
     Found: '1'),
    (Op: 'diff';
     Text: 'sec(((x)*(z) + (y)*(3)))';
     Found: 'z*tan(x*z + 3*y)*sec(x*z + 3*y)'),
    (Op: 'parse';
     Text: 'sec(cot(5/3))';
     Found: 'sec(cot(5/3))'),
    (Op: 'diff';
     Text: '((1/2)*(3))/((pi)*(3))';
     Found: '0'),
    (Op: 'parse';
     Text: '((x)**(3/2))**(2*x)';
     Found: '(x**(3/2))**(2*x)'),
    (Op: 'parse';
     Text: '(-1)**(3/2)';
     Found: '-I'),
    (Op: 'parse';
     Text: '((tan(2))**(2*x) + ((-1)**(1/3))*((2)/(z)))';
     Found: 'tan(2)**(2*x) + 2*(-1)**(1/3)/z'),
    (Op: 'diff';
     Text: '((y)*(y) + acos(I))';
     Found: '0'),
    (Op: 'parse';
     Text: '((y)*(3))/((E)*(5/3))';
     Found: '9*y*exp(-1)/5'),
    (Op: 'parse';
     Text: '(atan(12))*((x + I))';
     Found: '(x + I)*atan(12)'),
    (Op: 'diff';
     Text: '((12 - 3) - (1/2)*(y))';
     Found: '0'),
    (Op: 'diff';
     Text: '((-1)*(pi))**x';
     Found: '(-pi)**x*(log(pi) + I*pi)'),
    (Op: 'diff';
     Text: 'tanh(2)';
     Found: '0'),
    (Op: 'parse';
     Text: '(5/3)*(((1/2)/(x))/((pi + 2)))';
     Found: '5/(6*x*(2 + pi))'),
    (Op: 'diff';
     Text: '((12)*(5/3))**(3/2)';
     Found: '0'),
    (Op: 'expand';
     Text: '((-1)*x**1 + (5)*x**0 + (-2)*x**0)';
     Found: '3 - x'),
    (Op: 'factor';
     Text: '((-1)*x**1*y**0 + (1)*x**1*y**0 + (1)*x**1*y**1)';
     Found: 'x*y'),
    (Op: 'cancel';
     Text: '((5)*x**1*y**1*z**2 + (-1)*x**0*y**1*z**0)*((1)*x**1*y**1*z**0)*((' +
    '-1)*x**2)';
     Found: '-5*x**4*y**2*z**2 + x**3*y**2'),
    (Op: 'factor';
     Text: '((3)*x**1*y**2*z**2)**2*((-2)*x**2*y**2 + (5)*x**1*y**1 + (-7)*x**' +
    '1*y**1)**2';
     Found: '36*x**4*y**6*z**4*(x*y + 1)**2'),
    (Op: 'factor';
     Text: '((-2)*x**1*y**0 + (-7)*x**0*y**0)*((1)*x**3)*((3)*x**0)**2';
     Found: '-9*x**3*(2*x + 7)'),
    (Op: 'collect';
     Text: '((1)*x**2 + (1)*x**0)*((3)*x**0 + (5)*x**1)';
     Found: '5*x**3 + 3*x**2 + 5*x + 3'),
    (Op: 'expand';
     Text: '((-7)*x**2*y**0 + (1)*x**3*y**1)*((1)*x**1)';
     Found: 'x**4*y - 7*x**3'),
    (Op: 'collect';
     Text: '((1)*x**0*y**0 + (2)*x**0*y**0 + (1)*x**1*y**1)**2';
     Found: 'x**2*y**2 + 6*x*y + 9'),
    (Op: 'cancel';
     Text: '((1)*x**0)*((5)*x**2*y**0 + (-7)*x**3*y**1)**2*((-1)*x**2 + (3)*x*' +
    '*0 + (3)*x**0)';
     Found: '-49*x**8*y**2 + 70*x**7*y + 294*x**6*y**2 - 25*x**6 - 420*x**5*y +' +
    ' 150*x**4'),
    (Op: 'factor';
     Text: '((-1)*x**1 + (1)*x**2 + (-7)*x**0)**2*((2)*x**1 + (3)*x**0)';
     Found: '(2*x + 3)*(x**2 - x - 7)**2'),
    (Op: 'factor';
     Text: '((1)*x**0 + (3)*x**1 + (2)*x**1)*((5)*x**0)';
     Found: '5*(5*x + 1)'),
    (Op: 'cancel';
     Text: '((1)*x**1 + (1)*x**1)*((1)*x**2)**2';
     Found: '2*x**5'),
    (Op: 'factor';
     Text: '((1)*x**0*y**0)';
     Found: '1'),
    (Op: 'expand';
     Text: '((1)*x**0)**2*((5)*x**1)*((-7)*x**0*y**0*z**0 + (1)*x**0*y**1*z**1' +
    ')';
     Found: '5*x*y*z - 35*x'),
    (Op: 'factor';
     Text: '((3)*x**1*y**0*z**1)**2*((1)*x**1 + (-1)*x**0 + (2)*x**1)**2*((1)*' +
    'x**0*y**0)**2';
     Found: '9*x**2*z**2*(3*x - 1)**2'),
    (Op: 'collect';
     Text: '((2)*x**1)*((-1)*x**1)*((2)*x**1 + (-2)*x**1)';
     Found: '0'),
    (Op: 'cancel';
     Text: '((1)*x**0)*((1)*x**1 + (5)*x**1)';
     Found: '6*x'),
    (Op: 'factor';
     Text: '((5)*x**2*y**0*z**0 + (-7)*x**0*y**1*z**1 + (2)*x**2*y**0*z**2)*((' +
    '-7)*x**1)**2*((-2)*x**1 + (-7)*x**2 + (1)*x**0)**2';
     Found: '49*x**2*(7*x**2 + 2*x - 1)**2*(2*x**2*z**2 + 5*x**2 - 7*y*z)'),
    (Op: 'collect';
     Text: '((5)*x**1)*((-7)*x**0 + (3)*x**0 + (-7)*x**1)*((1)*x**3*y**0*z**3)' +
    '**2';
     Found: '-35*x**8*z**6 - 20*x**7*z**6'),
    (Op: 'expand';
     Text: '((2)*x**2*y**2 + (1)*x**1*y**1)*((5)*x**1*y**2*z**1)*((5)*x**0)';
     Found: '50*x**3*y**4*z + 25*x**2*y**3*z'),
    (Op: 'expand';
     Text: '((-1)*x**2 + (-2)*x**2 + (5)*x**2)**2*((1)*x**2*y**2 + (3)*x**0*y*' +
    '*1)';
     Found: '4*x**6*y**2 + 12*x**4*y'),
    (Op: 'factor';
     Text: '((1)*x**0 + (-2)*x**2)';
     Found: '1 - 2*x**2'),
    (Op: 'expand';
     Text: '((5)*x**2*y**1 + (5)*x**2*y**3 + (5)*x**2*y**3)*((1)*x**0*y**0*z**' +
    '0)**2';
     Found: '10*x**2*y**3 + 5*x**2*y'),
    (Op: 'factor';
     Text: '((-7)*x**1*y**1*z**1)*((-7)*x**1*y**0)**2';
     Found: '-343*x**3*y*z'),
    (Op: 'collect';
     Text: '((1)*x**0)**2';
     Found: '1'),
    (Op: 'collect';
     Text: '((1)*x**0 + (1)*x**2 + (1)*x**2)';
     Found: '2*x**2 + 1'),
    (Op: 'collect';
     Text: '((1)*x**1 + (5)*x**0 + (3)*x**0)';
     Found: 'x + 8'),
    (Op: 'cancel';
     Text: '((-7)*x**0*y**1 + (3)*x**3*y**0)**2*((1)*x**1)*((3)*x**0*y**0*z**2' +
    ' + (-1)*x**0*y**2*z**0)';
     Found: '-9*x**7*y**2 + 27*x**7*z**2 + 42*x**4*y**3 - 126*x**4*y*z**2 - 49*' +
    'x*y**4 + 147*x*y**2*z**2'),
    (Op: 'expand';
     Text: '((1)*x**0*y**0*z**1)*((-1)*x**0*y**0 + (-1)*x**1*y**0 + (3)*x**1*y' +
    '**1)*((2)*x**0*y**1)**2';
     Found: '12*x*y**3*z - 4*x*y**2*z - 4*y**2*z'),
    (Op: 'cancel';
     Text: '((2)*x**0*y**1 + (-2)*x**2*y**1)*((-2)*x**0*y**0 + (3)*x**0*y**1)*' +
    '((-2)*x**1*y**0 + (-7)*x**0*y**1 + (2)*x**1*y**1)';
     Found: '-12*x**3*y**3 + 20*x**3*y**2 - 8*x**3*y + 42*x**2*y**3 - 28*x**2*y' +
    '**2 + 12*x*y**3 - 20*x*y**2 + 8*x*y - 42*y**3 + 28*y**2'),
    (Op: 'factor';
     Text: '((2)*x**0*y**0*z**1)*((1)*x**1)*((-2)*x**1 + (1)*x**1 + (2)*x**2)';
     Found: '2*x**2*z*(2*x - 1)'),
    (Op: 'cancel';
     Text: '((5)*x**2)**2*((3)*x**1*y**0 + (5)*x**0*y**0 + (-7)*x**1*y**0)';
     Found: '-100*x**5 + 125*x**4'),
    (Op: 'expand';
     Text: '((1)*x**1*y**1 + (3)*x**1*y**0 + (1)*x**1*y**1)*((5)*x**0*y**1)';
     Found: '10*x*y**2 + 15*x*y'),
    (Op: 'factor';
     Text: '((1)*x**1*y**0)*((5)*x**0)*((1)*x**0*y**0 + (-1)*x**0*y**2 + (5)*x' +
    '**1*y**0)';
     Found: '5*x*(5*x - y**2 + 1)'),
    (Op: 'collect';
     Text: '((1)*x**1 + (5)*x**0 + (-2)*x**0)*((3)*x**0*y**0 + (3)*x**0*y**0)*' +
    '*2';
     Found: '36*x + 108'),
    (Op: 'factor';
     Text: '((1)*x**0 + (1)*x**0)';
     Found: '2'),
    (Op: 'expand';
     Text: '((1)*x**1*y**1*z**1)*((-7)*x**1 + (-1)*x**1 + (1)*x**1)';
     Found: '-7*x**2*y*z'),
    (Op: 'factor';
     Text: '((-1)*x**0 + (5)*x**2)*((3)*x**1*y**1*z**0 + (2)*x**1*y**0*z**1 + ' +
    '(5)*x**0*y**0*z**0)';
     Found: '(5*x**2 - 1)*(3*x*y + 2*x*z + 5)'),
    (Op: 'cancel';
     Text: '((-1)*x**1)*((1)*x**0*y**1*z**1 + (3)*x**1*y**0*z**1)**2';
     Found: '-9*x**3*z**2 - 6*x**2*y*z**2 - x*y**2*z**2'),
    (Op: 'expand';
     Text: '((1)*x**2)*((2)*x**1 + (1)*x**0 + (3)*x**1)';
     Found: '5*x**3 + x**2'),
    (Op: 'expand';
     Text: '((1)*x**3 + (2)*x**0)**2';
     Found: 'x**6 + 4*x**3 + 4'),
    (Op: 'cancel';
     Text: '((-2)*x**1*y**2 + (3)*x**0*y**1)**2';
     Found: '4*x**2*y**4 - 12*x*y**3 + 9*y**2'),
    (Op: 'expand';
     Text: '((1)*x**0 + (1)*x**1)**2*((3)*x**1 + (1)*x**0)';
     Found: '3*x**3 + 7*x**2 + 5*x + 1'),
    (Op: 'cancel';
     Text: '((5)*x**1 + (-2)*x**0)*((-1)*x**1*y**1 + (-7)*x**1*y**0)';
     Found: '-5*x**2*y - 35*x**2 + 2*x*y + 14*x'),
    (Op: 'collect';
     Text: '((3)*x**1*y**0*z**1 + (1)*x**2*y**0*z**0)';
     Found: 'x**2 + 3*x*z'),
    (Op: 'collect';
     Text: '((5)*x**0)**2*((3)*x**1)**2';
     Found: '225*x**2'),
    (Op: 'factor';
     Text: '((-7)*x**0 + (1)*x**0 + (-2)*x**1)**2*((-1)*x**3*y**3*z**3 + (1)*x' +
    '**3*y**1*z**3 + (2)*x**0*y**1*z**1)';
     Found: '-4*y*z*(x + 3)**2*(x**3*y**2*z**2 - x**3*z**2 - 2)'),
    (Op: 'cancel';
     Text: '((1)*x**1 + (1)*x**2)';
     Found: 'x**2 + x'),
    (Op: 'cancel';
     Text: '((-1)*x**1*y**1*z**0)';
     Found: '-x*y'),
    (Op: 'expand';
     Text: '((-7)*x**0 + (-1)*x**0)*((-2)*x**1)**2*((1)*x**1 + (5)*x**1)';
     Found: '-192*x**3'),
    (Op: 'cancel';
     Text: '((-2)*x**1)**2*((1)*x**0)';
     Found: '4*x**2'),
    (Op: 'expand';
     Text: '((1)*x**0 + (3)*x**0)**2*((2)*x**0*y**1*z**2 + (-1)*x**1*y**2*z**1' +
    ')**2';
     Found: '16*x**2*y**4*z**2 - 64*x*y**3*z**3 + 64*y**2*z**4'),
    (Op: 'factor';
     Text: '((-7)*x**2 + (1)*x**0 + (-7)*x**3)*((-7)*x**2 + (-7)*x**1 + (3)*x*' +
    '*1)**2*((-1)*x**0)';
     Found: 'x**2*(7*x + 4)**2*(7*x**3 + 7*x**2 - 1)'),
    (Op: 'cancel';
     Text: '((-7)*x**0*y**0*z**0)';
     Found: '-7'),
    (Op: 'collect';
     Text: '((3)*x**0*y**2 + (2)*x**0*y**2)';
     Found: '5*y**2'),
    (Op: 'factor';
     Text: '((5)*x**0)*((1)*x**0 + (-7)*x**0 + (-1)*x**0)';
     Found: '-35'),
    (Op: 'factor';
     Text: '((-7)*x**0*y**0)**2';
     Found: '49'),
    (Op: 'factor';
     Text: '((1)*x**3 + (1)*x**0)*((2)*x**1*y**0*z**2)*((3)*x**1*y**3)**2';
     Found: '18*x**3*y**6*z**2*(x + 1)*(x**2 - x + 1)'),
    (Op: 'factor';
     Text: '((-7)*x**1*y**0 + (2)*x**1*y**0 + (3)*x**1*y**1)';
     Found: 'x*(3*y - 5)'),
    (Op: 'factor';
     Text: '((1)*x**0 + (1)*x**0 + (5)*x**0)**2';
     Found: '49'),
    (Op: 'collect';
     Text: '((3)*x**2 + (-2)*x**1)*((-7)*x**1*y**0*z**1 + (-7)*x**1*y**1*z**1)';
     Found: 'x**3*(-21*y*z - 21*z) + x**2*(14*y*z + 14*z)'),
    (Op: 'collect';
     Text: '((5)*x**1*y**0)*((2)*x**1*y**0*z**0 + (5)*x**0*y**0*z**1)';
     Found: '10*x**2 + 25*x*z'),
    (Op: 'factor';
     Text: '((5)*x**1*y**0 + (1)*x**1*y**1 + (2)*x**0*y**1)**2*((2)*x**0*y**1)' +
    '*((1)*x**2*y**2 + (-7)*x**2*y**2 + (5)*x**0*y**0)**2';
     Found: '2*y*(6*x**2*y**2 - 5)**2*(x*y + 5*x + 2*y)**2'),
    (Op: 'factor';
     Text: '((-1)*x**2 + (1)*x**0 + (5)*x**0)*((-1)*x**1 + (-1)*x**1 + (-1)*x*' +
    '*1)**2*((-7)*x**0)';
     Found: '63*x**2*(x**2 - 6)'),
    (Op: 'cancel';
     Text: '((1)*x**1 + (-1)*x**2)**2*((5)*x**2*y**1 + (5)*x**2*y**3)**2*((1)*' +
    'x**0*y**1*z**0)**2';
     Found: '25*x**8*y**8 + 50*x**8*y**6 + 25*x**8*y**4 - 50*x**7*y**8 - 100*x*' +
    '*7*y**6 - 50*x**7*y**4 + 25*x**6*y**8 + 50*x**6*y**6 + 25*x**6*y**' +
    '4'),
    (Op: 'cancel';
     Text: '((2)*x**0)*((5)*x**0*y**1 + (-1)*x**1*y**1 + (-2)*x**0*y**1)**2*((' +
    '-2)*x**0 + (-7)*x**0)';
     Found: '-18*x**2*y**2 + 108*x*y**2 - 162*y**2'),
    (Op: 'collect';
     Text: '((-7)*x**0*y**0 + (-2)*x**0*y**0)';
     Found: '-9'),
    (Op: 'collect';
     Text: '((-2)*x**1 + (-2)*x**1 + (5)*x**1)*((1)*x**1*y**0 + (-2)*x**1*y**0' +
    ' + (-2)*x**0*y**1)**2';
     Found: 'x**3 + 4*x**2*y + 4*x*y**2'),
    (Op: 'expand';
     Text: '((1)*x**2 + (3)*x**0)';
     Found: 'x**2 + 3'),
    (Op: 'cancel';
     Text: '((1)*x**1*y**0*z**1 + (2)*x**0*y**0*z**1 + (-2)*x**0*y**0*z**0)';
     Found: 'x*z + 2*z - 2'),
    (Op: 'cancel';
     Text: '((1)*x**1 + (1)*x**0 + (3)*x**1)';
     Found: '4*x + 1'),
    (Op: 'factor';
     Text: '((-2)*x**3*y**2 + (3)*x**3*y**2 + (-2)*x**3*y**0)*((2)*x**0*y**0)*' +
    '((5)*x**1*y**1 + (-7)*x**2*y**1)**2';
     Found: '2*x**5*y**2*(7*x - 5)**2*(y**2 - 2)'),
    (Op: 'factor';
     Text: '((1)*x**0)';
     Found: '1'),
    (Op: 'cancel';
     Text: '((2)*x**0*y**2 + (1)*x**0*y**0 + (1)*x**0*y**0)*((1)*x**1*y**1 + (' +
    '-1)*x**0*y**0 + (-7)*x**1*y**0)';
     Found: '2*x*y**3 - 14*x*y**2 + 2*x*y - 14*x - 2*y**2 - 2'),
    (Op: 'collect';
     Text: '((1)*x**2 + (5)*x**2 + (1)*x**3)*((-2)*x**0)*((-2)*x**0*y**0*z**1 ' +
    '+ (1)*x**1*y**1*z**0)**2';
     Found: '-2*x**5*y**2 + x**4*(-12*y**2 + 8*y*z) + x**3*(48*y*z - 8*z**2) - ' +
    '48*x**2*z**2'),
    (Op: 'cancel';
     Text: '((2)*x**2*y**2)';
     Found: '2*x**2*y**2'),
    (Op: 'cancel';
     Text: '((-7)*x**0 + (1)*x**0)*((-2)*x**1*y**1 + (-1)*x**1*y**0)**2';
     Found: '-24*x**2*y**2 - 24*x**2*y - 6*x**2'),
    (Op: 'factor';
     Text: '((1)*x**2 + (-7)*x**1)**2*((1)*x**0*y**0*z**0)*((5)*x**0*y**0 + (-' +
    '2)*x**1*y**0)';
     Found: '-x**2*(x - 7)**2*(2*x - 5)'),
    (Op: 'factor';
     Text: '((3)*x**1*y**1)';
     Found: '3*x*y'),
    (Op: 'factor';
     Text: '((2)*x**0 + (-7)*x**0 + (-1)*x**0)**2*((-7)*x**1 + (-2)*x**0 + (3)' +
    '*x**0)**2*((-1)*x**0*y**1*z**1)';
     Found: '-36*y*z*(7*x - 1)**2'),
    (Op: 'factor';
     Text: '((1)*x**3*y**1*z**0 + (5)*x**2*y**2*z**0)*((3)*x**0*y**0*z**3 + (-' +
    '2)*x**2*y**3*z**1 + (-1)*x**1*y**2*z**0)';
     Found: '-x**2*y*(x + 5*y)*(2*x**2*y**3*z + x*y**2 - 3*z**3)'),
    (Op: 'expand';
     Text: '((1)*x**0*y**1*z**0 + (2)*x**2*y**1*z**0 + (1)*x**1*y**0*z**0)*((1' +
    ')*x**1)*((1)*x**1*y**1*z**0 + (-1)*x**0*y**0*z**1)**2';
     Found: '2*x**5*y**3 - 4*x**4*y**2*z + x**4*y**2 + x**3*y**3 + 2*x**3*y*z**' +
    '2 - 2*x**3*y*z - 2*x**2*y**2*z + x**2*z**2 + x*y*z**2'),
    (Op: 'factor';
     Text: '((1)*x**2 + (1)*x**1)**2*((2)*x**0*y**2*z**0 + (-2)*x**0*y**2*z**0' +
    ' + (3)*x**2*y**1*z**2)';
     Found: '3*x**4*y*z**2*(x + 1)**2'),
    (Op: 'collect';
     Text: '((-7)*x**1*y**0*z**0 + (1)*x**1*y**0*z**0 + (1)*x**1*y**1*z**0)*((' +
    '-1)*x**3 + (3)*x**2)';
     Found: 'x**4*(6 - y) + x**3*(3*y - 18)'),
    (Op: 'collect';
     Text: '((-1)*x**1*y**1 + (1)*x**1*y**1 + (1)*x**0*y**1)';
     Found: 'y'),
    (Op: 'expand';
     Text: '((3)*x**1 + (5)*x**2)*((1)*x**0*y**0 + (3)*x**0*y**0 + (1)*x**1*y*' +
    '*1)';
     Found: '5*x**3*y + 3*x**2*y + 20*x**2 + 12*x'),
    (Op: 'expand';
     Text: '((5)*x**1)*((-1)*x**2*y**2 + (1)*x**3*y**0 + (-2)*x**1*y**3)**2*((' +
    '5)*x**2 + (2)*x**2 + (5)*x**2)';
     Found: '60*x**9 - 120*x**8*y**2 + 60*x**7*y**4 - 240*x**7*y**3 + 240*x**6*' +
    'y**5 + 240*x**5*y**6'),
    (Op: 'factor';
     Text: '((3)*x**0)*((2)*x**1*y**2)*((1)*x**2*y**3 + (1)*x**2*y**1 + (1)*x*' +
    '*2*y**2)';
     Found: '6*x**3*y**3*(y**2 + y + 1)'),
    (Op: 'collect';
     Text: '((1)*x**1*y**1 + (-1)*x**1*y**1 + (1)*x**1*y**1)';
     Found: 'x*y'),
    (Op: 'factor';
     Text: '((3)*x**3*y**2)*((2)*x**1 + (5)*x**1)*((2)*x**1*y**1 + (1)*x**1*y*' +
    '*1)';
     Found: '63*x**5*y**3'),
    (Op: 'cancel';
     Text: '((2)*x**0*y**0)**2';
     Found: '4'),
    (Op: 'collect';
     Text: '((1)*x**1*y**2*z**0 + (-1)*x**3*y**2*z**0)';
     Found: '-x**3*y**2 + x*y**2'),
    (Op: 'cancel';
     Text: '((2)*x**1*y**0*z**0 + (-2)*x**1*y**0*z**0 + (1)*x**0*y**1*z**1)';
     Found: 'y*z'),
    (Op: 'expand';
     Text: '((1)*x**0*y**0*z**1 + (2)*x**1*y**1*z**0 + (-2)*x**1*y**1*z**0)**2' +
    '*((-1)*x**1 + (1)*x**0 + (-2)*x**1)*((2)*x**2*y**0)';
     Found: '-6*x**3*z**2 + 2*x**2*z**2'),
    (Op: 'collect';
     Text: '((1)*x**1*y**0*z**3)*((5)*x**1)';
     Found: '5*x**2*z**3'),
    (Op: 'factor';
     Text: '((2)*x**0*y**1)**2*((-1)*x**0 + (2)*x**0 + (1)*x**0)*((-2)*x**0*y*' +
    '*1)';
     Found: '-16*y**3'),
    (Op: 'cancel';
     Text: '((-1)*x**0 + (-2)*x**0 + (5)*x**0)**2';
     Found: '4'),
    (Op: 'cancel';
     Text: '((3)*x**0*y**1*z**1 + (1)*x**0*y**1*z**1)*((1)*x**0*y**0*z**1 + (-' +
    '2)*x**2*y**2*z**3)';
     Found: '-8*x**2*y**3*z**4 + 4*y*z**2'),
    (Op: 'collect';
     Text: '((2)*x**0*y**1*z**1 + (2)*x**0*y**0*z**2 + (2)*x**1*y**0*z**0)*((3' +
    ')*x**0 + (1)*x**0 + (1)*x**0)';
     Found: '10*x + 10*y*z + 10*z**2'),
    (Op: 'cancel';
     Text: '((3)*x**0 + (5)*x**0 + (-1)*x**0)';
     Found: '7'),
    (Op: 'collect';
     Text: '((-1)*x**0*y**2*z**1 + (1)*x**1*y**1*z**0 + (-7)*x**0*y**2*z**0)*(' +
    '(1)*x**0*y**1*z**1)**2';
     Found: 'x*y**3*z**2 - y**4*z**3 - 7*y**4*z**2'),
    (Op: 'factor';
     Text: '((2)*x**0 + (3)*x**1 + (5)*x**2)**2*((-2)*x**1*y**1 + (3)*x**1*y**' +
    '0 + (1)*x**0*y**0)';
     Found: '-(5*x**2 + 3*x + 2)**2*(2*x*y - 3*x - 1)'),
    (Op: 'expand';
     Text: '((2)*x**0*y**0*z**1 + (-1)*x**2*y**2*z**0)';
     Found: '-x**2*y**2 + 2*z'),
    (Op: 'collect';
     Text: '((5)*x**0 + (-7)*x**0 + (-2)*x**0)**2';
     Found: '16'),
    (Op: 'factor';
     Text: '((-2)*x**0 + (1)*x**1 + (3)*x**0)';
     Found: 'x + 1'),
    (Op: 'collect';
     Text: '((1)*x**2 + (-7)*x**1 + (-1)*x**1)*((5)*x**1*y**0 + (-7)*x**1*y**1' +
    ' + (2)*x**0*y**0)**2';
     Found: 'x**4*(49*y**2 - 70*y + 25) + x**3*(-392*y**2 + 532*y - 180) + x**2' +
    '*(224*y - 156) - 32*x'),
    (Op: 'expand';
     Text: '((1)*x**2*y**2*z**1)*((-2)*x**1 + (5)*x**0 + (2)*x**1)**2';
     Found: '25*x**2*y**2*z'),
    (Op: 'expand';
     Text: '((1)*x**1*y**1 + (1)*x**0*y**0 + (3)*x**1*y**1)';
     Found: '4*x*y + 1'),
    (Op: 'expand';
     Text: '((5)*x**2)*((1)*x**1 + (1)*x**1 + (2)*x**1)*((2)*x**1*y**1)';
     Found: '40*x**4*y'),
    (Op: 'factor';
     Text: '((1)*x**1*y**1 + (-1)*x**1*y**0)**2*((-1)*x**0*y**1)';
     Found: '-x**2*y*(y - 1)**2'),
    (Op: 'factor';
     Text: '((3)*x**0 + (-1)*x**1)';
     Found: '3 - x'),
    (Op: 'factor';
     Text: '((1)*x**1*y**1)*((5)*x**1*y**0 + (1)*x**0*y**0 + (-2)*x**0*y**0)';
     Found: 'x*y*(5*x - 1)'),
    (Op: 'factor';
     Text: '((1)*x**1)';
     Found: 'x'),
    (Op: 'factor';
     Text: '((-2)*x**1*y**1 + (1)*x**1*y**1 + (5)*x**0*y**1)**2*((-1)*x**0)**2' +
    '*((1)*x**2*y**1*z**0 + (-7)*x**2*y**1*z**3)';
     Found: '-x**2*y**3*(x - 5)**2*(7*z**3 - 1)'),
    (Op: 'expand';
     Text: '((-2)*x**1*y**1*z**0 + (1)*x**1*y**1*z**1)**2';
     Found: 'x**2*y**2*z**2 - 4*x**2*y**2*z + 4*x**2*y**2'),
    (Op: 'factor';
     Text: '((1)*x**2*y**1 + (2)*x**2*y**1)*((1)*x**1 + (1)*x**1)*((-1)*x**1*y' +
    '**0*z**3 + (2)*x**1*y**1*z**2)**2';
     Found: '6*x**5*y*z**4*(2*y - z)**2'),
    (Op: 'collect';
     Text: '((-7)*x**0)';
     Found: '-7'),
    (Op: 'factor';
     Text: '((-7)*x**1 + (1)*x**0)*((-2)*x**3*y**0 + (5)*x**2*y**3)**2';
     Found: '-x**4*(2*x - 5*y**3)**2*(7*x - 1)'),
    (Op: 'collect';
     Text: '((-2)*x**2 + (-1)*x**0)*((5)*x**0*y**2 + (1)*x**0*y**0 + (-7)*x**1' +
    '*y**1)';
     Found: '14*x**3*y + x**2*(-10*y**2 - 2) + 7*x*y - 5*y**2 - 1'),
    (Op: 'factor';
     Text: '((1)*x**0*y**1*z**0 + (5)*x**0*y**0*z**1 + (2)*x**0*y**1*z**0)**2*' +
    '((-7)*x**2*y**1 + (1)*x**0*y**0 + (-2)*x**2*y**2)';
     Found: '-(3*y + 5*z)**2*(2*x**2*y**2 + 7*x**2*y - 1)'),
    (Op: 'cancel';
     Text: '((-2)*x**0*y**0 + (3)*x**0*y**0)**2*((2)*x**0)';
     Found: '2'),
    (Op: 'expand';
     Text: '((-1)*x**3)*((1)*x**2*y**1)*((1)*x**1 + (2)*x**0)';
     Found: '-x**6*y - 2*x**5*y'),
    (Op: 'expand';
     Text: '((-7)*x**1*y**2)*((1)*x**3*y**3*z**2 + (2)*x**1*y**2*z**3)';
     Found: '-7*x**4*y**5*z**2 - 14*x**2*y**4*z**3'),
    (Op: 'expand';
     Text: '((-2)*x**1*y**1 + (3)*x**0*y**0 + (2)*x**0*y**0)*((5)*x**0*y**3*z*' +
    '*2 + (-1)*x**0*y**2*z**1)*((1)*x**0 + (3)*x**1 + (-1)*x**1)';
     Found: '-20*x**2*y**4*z**2 + 4*x**2*y**3*z - 10*x*y**4*z**2 + 50*x*y**3*z*' +
    '*2 + 2*x*y**3*z - 10*x*y**2*z + 25*y**3*z**2 - 5*y**2*z'),
    (Op: 'collect';
     Text: '((2)*x**0 + (5)*x**1)**2';
     Found: '25*x**2 + 20*x + 4'),
    (Op: 'expand';
     Text: '((1)*x**2*y**0 + (5)*x**0*y**1 + (-1)*x**2*y**1)**2*((2)*x**1*y**0' +
    ' + (-1)*x**0*y**2)*((-2)*x**0*y**1*z**2 + (1)*x**0*y**2*z**1 + (1)' +
    '*x**2*y**2*z**0)**2';
     Found: '2*x**9*y**6 - 4*x**9*y**5 + 2*x**9*y**4 - x**8*y**8 + 2*x**8*y**7 ' +
    '- x**8*y**6 + 4*x**7*y**6*z - 20*x**7*y**6 - 8*x**7*y**5*z**2 - 8*' +
    'x**7*y**5*z + 20*x**7*y**5 + 16*x**7*y**4*z**2 + 4*x**7*y**4*z - 8' +
    '*x**7*y**3*z**2 - 2*x**6*y**8*z + 10*x**6*y**8 + 4*x**6*y**7*z**2 ' +
    '+ 4*x**6*y**7*z - 10*x**6*y**7 - 8*x**6*y**6*z**2 - 2*x**6*y**6*z ' +
    '+ 4*x**6*y**5*z**2 + 2*x**5*y**6*z**2 - 40*x**5*y**6*z + 50*x**5*y' +
    '**6 - 8*x**5*y**5*z**3 + 76*x**5*y**5*z**2 + 40*x**5*y**5*z + 8*x*' +
    '*5*y**4*z**4 + 16*x**5*y**4*z**3 - 78*x**5*y**4*z**2 - 16*x**5*y**' +
    '3*z**4 - 8*x**5*y**3*z**3 + 8*x**5*y**2*z**4 - x**4*y**8*z**2 + 20' +
    '*x**4*y**8*z - 25*x**4*y**8 + 4*x**4*y**7*z**3 - 38*x**4*y**7*z**2' +
    ' - 20*x**4*y**7*z - 4*x**4*y**6*z**4 - 8*x**4*y**6*z**3 + 39*x**4*' +
    'y**6*z**2 + 8*x**4*y**5*z**4 + 4*x**4*y**5*z**3 - 4*x**4*y**4*z**4' +
    ' - 20*x**3*y**6*z**2 + 100*x**3*y**6*z + 80*x**3*y**5*z**3 - 180*x' +
    '**3*y**5*z**2 - 80*x**3*y**4*z**4 - 80*x**3*y**4*z**3 + 80*x**3*y*' +
    '*3*z**4 + 10*x**2*y**8*z**2 - 50*x**2*y**8*z - 40*x**2*y**7*z**3 +' +
    ' 90*x**2*y**7*z**2 + 40*x**2*y**6*z**4 + 40*x**2*y**6*z**3 - 40*x*' +
    '*2*y**5*z**4 + 50*x*y**6*z**2 - 200*x*y**5*z**3 + 200*x*y**4*z**4 ' +
    '- 25*y**8*z**2 + 100*y**7*z**3 - 100*y**6*z**4'),
    (Op: 'factor';
     Text: '((1)*x**1*y**1*z**0)*((-7)*x**1*y**1*z**0)';
     Found: '-7*x**2*y**2'),
    (Op: 'factor';
     Text: '((1)*x**0 + (-1)*x**1)*((-1)*x**0*y**1 + (-7)*x**1*y**0)**2';
     Found: '-(x - 1)*(7*x + y)**2'),
    (Op: 'expand';
     Text: '((-7)*x**3*y**0*z**3)**2*((3)*x**2*y**0 + (5)*x**3*y**1)*((2)*x**1' +
    '*y**1 + (3)*x**0*y**0 + (3)*x**0*y**1)';
     Found: '490*x**10*y**2*z**6 + 735*x**9*y**2*z**6 + 1029*x**9*y*z**6 + 441*' +
    'x**8*y*z**6 + 441*x**8*z**6'),
    (Op: 'collect';
     Text: '((-7)*x**1 + (1)*x**0)';
     Found: '1 - 7*x'),
    (Op: 'factor';
     Text: '((2)*x**0*y**0 + (-2)*x**0*y**1)*((1)*x**0*y**2*z**2)';
     Found: '-2*y**2*z**2*(y - 1)'),
    (Op: 'expand';
     Text: '((5)*x**1*y**1)**2';
     Found: '25*x**2*y**2'),
    (Op: 'factor';
     Text: '((-7)*x**1*y**1 + (2)*x**0*y**1 + (1)*x**0*y**3)*((1)*x**0)*((-7)*' +
    'x**1 + (2)*x**1)**2';
     Found: '-25*x**2*y*(7*x - y**2 - 2)'),
    (Op: 'expand';
     Text: '((3)*x**0*y**2 + (3)*x**1*y**0)*((1)*x**1 + (-2)*x**0 + (-2)*x**1)' +
    '*((5)*x**1 + (1)*x**0)**2';
     Found: '-75*x**4 - 75*x**3*y**2 - 180*x**3 - 180*x**2*y**2 - 63*x**2 - 63*' +
    'x*y**2 - 6*x - 6*y**2'),
    (Op: 'collect';
     Text: '((1)*x**0*y**0 + (1)*x**2*y**2)*((1)*x**0 + (-1)*x**1)**2*((1)*x**' +
    '0*y**1 + (-7)*x**0*y**0)';
     Found: 'x**4*(y**3 - 7*y**2) + x**3*(-2*y**3 + 14*y**2) + x**2*(y**3 - 7*y' +
    '**2 + y - 7) + x*(14 - 2*y) + y - 7'),
    (Op: 'expand';
     Text: '((-1)*x**1 + (5)*x**0 + (3)*x**0)';
     Found: '8 - x'),
    (Op: 'collect';
     Text: '((1)*x**1 + (2)*x**1 + (-1)*x**0)*((-1)*x**1*y**0 + (5)*x**0*y**1)' +
    '**2*((1)*x**0*y**0 + (2)*x**0*y**1 + (1)*x**0*y**0)**2';
     Found: 'x**3*(12*y**2 + 24*y + 12) + x**2*(-120*y**3 - 244*y**2 - 128*y - ' +
    '4) + x*(300*y**4 + 640*y**3 + 380*y**2 + 40*y) - 100*y**4 - 200*y*' +
    '*3 - 100*y**2'),
    (Op: 'expand';
     Text: '((1)*x**2 + (2)*x**2 + (-2)*x**0)**2*((1)*x**2)';
     Found: '9*x**6 - 12*x**4 + 4*x**2'),
    (Op: 'cancel';
     Text: '((1)*x**0*y**0*z**1 + (1)*x**1*y**0*z**1 + (-7)*x**0*y**1*z**1)**2';
     Found: 'x**2*z**2 - 14*x*y*z**2 + 2*x*z**2 + 49*y**2*z**2 - 14*y*z**2 + z*' +
    '*2'),
    (Op: 'cancel';
     Text: '((1)*x**0*y**2 + (5)*x**0*y**2 + (2)*x**1*y**0)*((-1)*x**0*y**3)*(' +
    '(-2)*x**3 + (2)*x**1)';
     Found: '4*x**4*y**3 + 12*x**3*y**5 - 4*x**2*y**3 - 12*x*y**5'),
    (Op: 'cancel';
     Text: '((1)*x**1 + (2)*x**0 + (1)*x**3)*((-2)*x**0*y**1)**2*((-7)*x**0)';
     Found: '-28*x**3*y**2 - 28*x*y**2 - 56*y**2'),
    (Op: 'collect';
     Text: '((2)*x**1)';
     Found: '2*x'),
    (Op: 'collect';
     Text: '((3)*x**1 + (-2)*x**1)*((3)*x**1*y**0*z**2 + (-2)*x**0*y**2*z**3 +' +
    ' (-7)*x**1*y**0*z**2)*((2)*x**1*y**1*z**2 + (1)*x**1*y**0*z**1)';
     Found: 'x**3*(-8*y*z**4 - 4*z**3) + x**2*(-4*y**3*z**5 - 2*y**2*z**4)'),
    (Op: 'factor';
     Text: '((2)*x**1*y**0)*((1)*x**1 + (1)*x**1 + (5)*x**1)**2*((1)*x**1*y**0' +
    '*z**0 + (1)*x**0*y**2*z**1)**2';
     Found: '98*x**3*(x + y**2*z)**2'),
    (Op: 'factor';
     Text: '((3)*x**0*y**1 + (1)*x**1*y**1 + (-2)*x**0*y**1)*((5)*x**1*y**1 + ' +
    '(-2)*x**0*y**1 + (1)*x**1*y**0)';
     Found: 'y*(x + 1)*(5*x*y + x - 2*y)'),
    (Op: 'factor';
     Text: '((1)*x**1 + (3)*x**0)*((-2)*x**2 + (3)*x**0)*((3)*x**0*y**0*z**1)';
     Found: '-3*z*(x + 3)*(2*x**2 - 3)'),
    (Op: 'factor';
     Text: '((1)*x**3)';
     Found: 'x**3'),
    (Op: 'cancel';
     Text: '((2)*x**0 + (-2)*x**1)*((1)*x**2*y**2*z**1)';
     Found: '-2*x**3*y**2*z + 2*x**2*y**2*z'),
    (Op: 'cancel';
     Text: '((-7)*x**0 + (5)*x**0 + (5)*x**0)';
     Found: '3'),
    (Op: 'expand';
     Text: '((3)*x**2 + (1)*x**0 + (-1)*x**0)*((-7)*x**3*y**0 + (3)*x**1*y**3)' +
    '*((1)*x**1*y**1)';
     Found: '-21*x**6*y + 9*x**4*y**4'),
    (Op: 'cancel';
     Text: '((2)*x**1*y**1 + (1)*x**1*y**0 + (1)*x**1*y**1)**2*((2)*x**2)';
     Found: '18*x**4*y**2 + 12*x**4*y + 2*x**4'),
    (Op: 'cancel';
     Text: '((1)*x**2*y**0 + (-7)*x**2*y**0)*((1)*x**2*y**1*z**2 + (3)*x**1*y*' +
    '*0*z**1)*((1)*x**0)';
     Found: '-6*x**4*y*z**2 - 18*x**3*z'),
    (Op: 'expand';
     Text: '((-1)*x**2 + (-1)*x**0)**2';
     Found: 'x**4 + 2*x**2 + 1'),
    (Op: 'expand';
     Text: '((1)*x**0*y**1 + (1)*x**0*y**2)**2*((-1)*x**2*y**1*z**0 + (5)*x**2' +
    '*y**2*z**2)';
     Found: '5*x**2*y**6*z**2 + 10*x**2*y**5*z**2 - x**2*y**5 + 5*x**2*y**4*z**' +
    '2 - 2*x**2*y**4 - x**2*y**3'),
    (Op: 'cancel';
     Text: '((1)*x**0 + (2)*x**1)**2';
     Found: '4*x**2 + 4*x + 1'),
    (Op: 'collect';
     Text: '((3)*x**2*y**0*z**1 + (1)*x**1*y**0*z**1)**2';
     Found: '9*x**4*z**2 + 6*x**3*z**2 + x**2*z**2'),
    (Op: 'cancel';
     Text: '((1)*x**0*y**1*z**1)**2*((1)*x**0 + (-2)*x**1 + (1)*x**0)*((-2)*x*' +
    '*1)**2';
     Found: '-8*x**3*y**2*z**2 + 8*x**2*y**2*z**2'),
    (Op: 'factor';
     Text: '((-7)*x**0 + (1)*x**0 + (5)*x**0)**2*((1)*x**2*y**3)**2';
     Found: 'x**4*y**6'),
    (Op: 'factor';
     Text: '((1)*x**0)**2*((-7)*x**1 + (1)*x**0)';
     Found: '1 - 7*x'),
    (Op: 'factor';
     Text: '((3)*x**0 + (1)*x**2 + (-1)*x**2)**2*((5)*x**1*y**0)**2';
     Found: '225*x**2'),
    (Op: 'collect';
     Text: '((1)*x**0 + (3)*x**1 + (1)*x**2)**2*((2)*x**2)*((-7)*x**0*y**0)';
     Found: '-14*x**6 - 84*x**5 - 154*x**4 - 84*x**3 - 14*x**2'),
    (Op: 'factor';
     Text: '((-7)*x**1*y**0)*((-7)*x**0*y**0*z**0)';
     Found: '49*x'),
    (Op: 'factor';
     Text: '((-1)*x**1)*((-7)*x**1*y**0)**2*((-7)*x**1)';
     Found: '343*x**4'),
    (Op: 'expand';
     Text: '((3)*x**1 + (1)*x**1)*((-7)*x**0*y**0 + (1)*x**0*y**1)';
     Found: '4*x*y - 28*x'),
    (Op: 'cancel';
     Text: '((-7)*x**1*y**1*z**0 + (-2)*x**0*y**1*z**1 + (5)*x**0*y**1*z**0)**' +
    '2*((-1)*x**0)*((1)*x**0)';
     Found: '-49*x**2*y**2 - 28*x*y**2*z + 70*x*y**2 - 4*y**2*z**2 + 20*y**2*z ' +
    '- 25*y**2'),
    (Op: 'factor';
     Text: '((3)*x**1*y**1 + (5)*x**1*y**1 + (-1)*x**1*y**0)';
     Found: 'x*(8*y - 1)'),
    (Op: 'collect';
     Text: '((1)*x**2*y**1*z**2 + (1)*x**0*y**2*z**2)*((1)*x**1*y**3)**2*((-1)' +
    '*x**0 + (2)*x**0 + (-7)*x**0)';
     Found: '-6*x**4*y**7*z**2 - 6*x**2*y**8*z**2'),
    (Op: 'expand';
     Text: '((-7)*x**3)*((1)*x**2*y**0)**2*((2)*x**0 + (1)*x**1 + (-7)*x**2)';
     Found: '49*x**9 - 7*x**8 - 14*x**7'),
    (Op: 'collect';
     Text: '((2)*x**1*y**0 + (-7)*x**1*y**1)*((1)*x**0*y**0 + (5)*x**1*y**1 + ' +
    '(-1)*x**1*y**1)*((-1)*x**1*y**1 + (1)*x**1*y**0 + (1)*x**1*y**1)**' +
    '2';
     Found: 'x**4*(-28*y**2 + 8*y) + x**3*(2 - 7*y)'),
    (Op: 'cancel';
     Text: '((1)*x**1*y**0 + (-2)*x**0*y**1 + (-1)*x**0*y**1)*((1)*x**0*y**1)';
     Found: 'x*y - 3*y**2'),
    (Op: 'cancel';
     Text: '((-1)*x**0*y**0*z**1 + (5)*x**0*y**1*z**0 + (2)*x**0*y**0*z**0)**2' +
    '*((1)*x**2*y**0)*((-1)*x**1 + (1)*x**1)';
     Found: '0'),
    (Op: 'cancel';
     Text: '((1)*x**3*y**1*z**2 + (1)*x**3*y**1*z**0)*((1)*x**0*y**1 + (1)*x**' +
    '1*y**0)**2*((-1)*x**1)**2';
     Found: 'x**7*y*z**2 + x**7*y + 2*x**6*y**2*z**2 + 2*x**6*y**2 + x**5*y**3*' +
    'z**2 + x**5*y**3'),
    (Op: 'factor';
     Text: '((1)*x**1 + (1)*x**0 + (5)*x**1)';
     Found: '6*x + 1'),
    (Op: 'cancel';
     Text: '((-1)*x**2 + (1)*x**2)*((-7)*x**1*y**0)';
     Found: '0'),
    (Op: 'cancel';
     Text: '((1)*x**1 + (1)*x**0 + (3)*x**1)*((-7)*x**0 + (-1)*x**0 + (3)*x**0' +
    ')';
     Found: '-20*x - 5'),
    (Op: 'expand';
     Text: '((1)*x**1*y**0*z**0)**2';
     Found: 'x**2'),
    (Op: 'expand';
     Text: '((2)*x**3 + (3)*x**0 + (2)*x**3)*((3)*x**1*y**1*z**1 + (1)*x**0*y*' +
    '*0*z**0 + (1)*x**1*y**1*z**0)**2*((1)*x**0*y**1*z**1 + (-7)*x**2*y' +
    '**1*z**2 + (-2)*x**1*y**0*z**1)**2';
     Found: '1764*x**9*y**4*z**6 + 1176*x**9*y**4*z**5 + 196*x**9*y**4*z**4 + 2' +
    '184*x**8*y**3*z**5 + 1064*x**8*y**3*z**4 + 112*x**8*y**3*z**3 - 50' +
    '4*x**7*y**4*z**5 - 336*x**7*y**4*z**4 - 56*x**7*y**4*z**3 + 1012*x' +
    '**7*y**2*z**4 + 320*x**7*y**2*z**3 + 16*x**7*y**2*z**2 + 1323*x**6' +
    '*y**4*z**6 + 882*x**6*y**4*z**5 + 147*x**6*y**4*z**4 - 480*x**6*y*' +
    '*3*z**4 - 208*x**6*y**3*z**3 - 16*x**6*y**3*z**2 + 208*x**6*y*z**3' +
    ' + 32*x**6*y*z**2 + 36*x**5*y**4*z**4 + 24*x**5*y**4*z**3 + 4*x**5' +
    '*y**4*z**2 + 1638*x**5*y**3*z**5 + 798*x**5*y**3*z**4 + 84*x**5*y*' +
    '*3*z**3 - 152*x**5*y**2*z**3 - 32*x**5*y**2*z**2 + 16*x**5*z**2 - ' +
    '378*x**4*y**4*z**5 - 252*x**4*y**4*z**4 - 42*x**4*y**4*z**3 + 24*x' +
    '**4*y**3*z**3 + 8*x**4*y**3*z**2 + 759*x**4*y**2*z**4 + 240*x**4*y' +
    '**2*z**3 + 12*x**4*y**2*z**2 - 16*x**4*y*z**2 - 360*x**3*y**3*z**4' +
    ' - 156*x**3*y**3*z**3 - 12*x**3*y**3*z**2 + 4*x**3*y**2*z**2 + 156' +
    '*x**3*y*z**3 + 24*x**3*y*z**2 + 27*x**2*y**4*z**4 + 18*x**2*y**4*z' +
    '**3 + 3*x**2*y**4*z**2 - 114*x**2*y**2*z**3 - 24*x**2*y**2*z**2 + ' +
    '12*x**2*z**2 + 18*x*y**3*z**3 + 6*x*y**3*z**2 - 12*x*y*z**2 + 3*y*' +
    '*2*z**2'),
    (Op: 'cancel';
     Text: '((-1)*x**0*y**1 + (1)*x**0*y**1 + (1)*x**0*y**0)*((1)*x**1)';
     Found: 'x'),
    (Op: 'expand';
     Text: '((2)*x**0*y**1*z**0)*((1)*x**0*y**2*z**3)**2';
     Found: '2*y**5*z**6'),
    (Op: 'factor';
     Text: '((1)*x**2*y**1*z**1)**2*((-1)*x**1 + (-2)*x**1 + (5)*x**1)*((5)*x*' +
    '*0 + (-2)*x**1 + (1)*x**1)**2';
     Found: '2*x**5*y**2*z**2*(x - 5)**2'),
    (Op: 'factor';
     Text: '((1)*x**1*y**2*z**1 + (1)*x**2*y**1*z**1)*((1)*x**1*y**1)**2';
     Found: 'x**3*y**3*z*(x + y)'),
    (Op: 'factor';
     Text: '((-1)*x**0)*((3)*x**2*y**0*z**3)*((-1)*x**0*y**0 + (1)*x**2*y**0)';
     Found: '-3*x**2*z**3*(x - 1)*(x + 1)'),
    (Op: 'expand';
     Text: '((5)*x**1 + (-2)*x**0 + (-7)*x**0)*((3)*x**3*y**2)';
     Found: '15*x**4*y**2 - 27*x**3*y**2'),
    (Op: 'cancel';
     Text: '((3)*x**0 + (2)*x**0 + (1)*x**0)**2*((2)*x**1*y**1*z**0)**2*((1)*x' +
    '**0 + (1)*x**2 + (1)*x**1)';
     Found: '144*x**4*y**2 + 144*x**3*y**2 + 144*x**2*y**2'),
    (Op: 'collect';
     Text: '((2)*x**1)**2*((3)*x**0*y**3*z**0)**2';
     Found: '36*x**2*y**6'),
    (Op: 'collect';
     Text: '((1)*x**0*y**1*z**0 + (5)*x**1*y**0*z**0 + (-2)*x**1*y**0*z**0)*((' +
    '-7)*x**0*y**0*z**1)';
     Found: '-21*x*z - 7*y*z'),
    (Op: 'factor';
     Text: '((2)*x**1 + (-1)*x**0 + (-7)*x**1)*((1)*x**1*y**0*z**1 + (5)*x**0*' +
    'y**1*z**0 + (2)*x**0*y**1*z**0)*((1)*x**1*y**1 + (-2)*x**1*y**0)';
     Found: '-x*(5*x + 1)*(y - 2)*(x*z + 7*y)'),
    (Op: 'cancel';
     Text: '((1)*x**0 + (1)*x**1 + (-1)*x**1)**2';
     Found: '1'),
    (Op: 'collect';
     Text: '((-1)*x**0)*((-7)*x**1*y**1)*((-7)*x**0*y**1*z**1)';
     Found: '-49*x*y**2*z'),
    (Op: 'factor';
     Text: '((2)*x**0*y**0)*((1)*x**1 + (3)*x**0 + (-7)*x**1)**2*((2)*x**0)**2';
     Found: '72*(2*x - 1)**2'),
    (Op: 'cancel';
     Text: '((3)*x**2 + (-1)*x**3)*((3)*x**1*y**1 + (2)*x**0*y**0)*((-2)*x**0*' +
    'y**0*z**0 + (5)*x**1*y**2*z**1)';
     Found: '-15*x**5*y**3*z + 45*x**4*y**3*z - 10*x**4*y**2*z + 6*x**4*y + 30*' +
    'x**3*y**2*z - 18*x**3*y + 4*x**3 - 12*x**2'),
    (Op: 'factor';
     Text: '((-1)*x**1 + (-1)*x**0 + (-7)*x**0)*((2)*x**1*y**1 + (-2)*x**1*y**' +
    '1)*((3)*x**0 + (2)*x**0)';
     Found: '0'),
    (Op: 'cancel';
     Text: '((5)*x**0)**2';
     Found: '25'),
    (Op: 'cancel';
     Text: '((-2)*x**0*y**2)**2*((-1)*x**0 + (1)*x**1 + (-1)*x**2)**2';
     Found: '4*x**4*y**4 - 8*x**3*y**4 + 12*x**2*y**4 - 8*x*y**4 + 4*y**4'),
    (Op: 'expand';
     Text: '((1)*x**1*y**0 + (-2)*x**1*y**1)**2';
     Found: '4*x**2*y**2 - 4*x**2*y + x**2'),
    (Op: 'collect';
     Text: '((-1)*x**0 + (5)*x**0 + (-2)*x**1)*((2)*x**0 + (-2)*x**0 + (-1)*x*' +
    '*1)';
     Found: '2*x**2 - 4*x'),
    (Op: 'cancel';
     Text: '((3)*x**2 + (3)*x**1 + (-1)*x**0)*((-2)*x**2)**2*((1)*x**1*y**0*z*' +
    '*0 + (3)*x**1*y**0*z**0 + (1)*x**0*y**0*z**0)';
     Found: '48*x**7 + 60*x**6 - 4*x**5 - 4*x**4'),
    (Op: 'collect';
     Text: '((-7)*x**0 + (2)*x**0 + (1)*x**0)*((2)*x**1)**2';
     Found: '-16*x**2'),
    (Op: 'factor';
     Text: '((1)*x**0 + (1)*x**0 + (1)*x**1)';
     Found: 'x + 2'),
    (Op: 'expand';
     Text: '((-1)*x**0 + (1)*x**1 + (1)*x**0)*((5)*x**1*y**0)';
     Found: '5*x**2'),
    (Op: 'factor';
     Text: '((2)*x**2*y**1)';
     Found: '2*x**2*y'),
    (Op: 'expand';
     Text: '((1)*x**0)';
     Found: '1'),
    (Op: 'collect';
     Text: '((-7)*x**1*y**1*z**0 + (-7)*x**0*y**2*z**2)**2';
     Found: '49*x**2*y**2 + 98*x*y**3*z**2 + 49*y**4*z**4'),
    (Op: 'expand';
     Text: '((-2)*x**1*y**0 + (-1)*x**2*y**2)**2*((1)*x**2 + (3)*x**2 + (1)*x*' +
    '*1)*((1)*x**0*y**1*z**0)';
     Found: '4*x**6*y**5 + x**5*y**5 + 16*x**5*y**3 + 4*x**4*y**3 + 16*x**4*y +' +
    ' 4*x**3*y'),
    (Op: 'cancel';
     Text: '((-7)*x**1 + (5)*x**0 + (5)*x**2)**2*((-1)*x**1 + (5)*x**0 + (1)*x' +
    '**0)*((1)*x**2*y**1*z**0)';
     Found: '-25*x**7*y + 220*x**6*y - 519*x**5*y + 664*x**4*y - 445*x**3*y + 1' +
    '50*x**2*y'),
    (Op: 'cancel';
     Text: '((1)*x**2*y**1*z**3 + (3)*x**2*y**3*z**1)*((-2)*x**0 + (1)*x**1 + ' +
    '(-1)*x**0)**2';
     Found: '3*x**4*y**3*z + x**4*y*z**3 - 18*x**3*y**3*z - 6*x**3*y*z**3 + 27*' +
    'x**2*y**3*z + 9*x**2*y*z**3'),
    (Op: 'collect';
     Text: '((3)*x**1*y**1)';
     Found: '3*x*y'),
    (Op: 'expand';
     Text: '((3)*x**1*y**0*z**1 + (2)*x**1*y**1*z**0)*((1)*x**1*y**2*z**2 + (1' +
    ')*x**0*y**1*z**0 + (5)*x**1*y**1*z**1)';
     Found: '2*x**2*y**3*z**2 + 3*x**2*y**2*z**3 + 10*x**2*y**2*z + 15*x**2*y*z' +
    '**2 + 2*x*y**2 + 3*x*y*z'),
    (Op: 'expand';
     Text: '((1)*x**2)*((1)*x**1)';
     Found: 'x**3'),
    (Op: 'cancel';
     Text: '((2)*x**0*y**3)*((-7)*x**1*y**2 + (1)*x**0*y**2 + (-7)*x**1*y**2)';
     Found: '-28*x*y**5 + 2*y**5'),
    (Op: 'expand';
     Text: '((-1)*x**1*y**1*z**2)*((-1)*x**0 + (-7)*x**1 + (1)*x**0)**2';
     Found: '-49*x**3*y*z**2'),
    (Op: 'expand';
     Text: '((1)*x**2*y**1 + (3)*x**2*y**2)*((5)*x**1*y**1*z**1)';
     Found: '15*x**3*y**3*z + 5*x**3*y**2*z'),
    (Op: 'collect';
     Text: '((-1)*x**0 + (1)*x**1 + (-7)*x**1)*((3)*x**1)';
     Found: '-18*x**2 - 3*x'),
    (Op: 'cancel';
     Text: '((1)*x**3*y**2*z**0 + (1)*x**2*y**3*z**3 + (-7)*x**3*y**0*z**0)**2' +
    '*((-1)*x**1*y**1*z**0 + (1)*x**1*y**0*z**0 + (1)*x**2*y**2*z**2)*(' +
    '(-7)*x**0)**2';
     Found: '49*x**8*y**6*z**2 - 686*x**8*y**4*z**2 + 2401*x**8*y**2*z**2 + 98*' +
    'x**7*y**7*z**5 - 686*x**7*y**5*z**5 - 49*x**7*y**5 + 49*x**7*y**4 ' +
    '+ 686*x**7*y**3 - 686*x**7*y**2 - 2401*x**7*y + 2401*x**7 + 49*x**' +
    '6*y**8*z**8 - 98*x**6*y**6*z**3 + 98*x**6*y**5*z**3 + 686*x**6*y**' +
    '4*z**3 - 686*x**6*y**3*z**3 - 49*x**5*y**7*z**6 + 49*x**5*y**6*z**' +
    '6'),
    (Op: 'collect';
     Text: '((1)*x**0 + (3)*x**1)*((3)*x**1 + (-2)*x**1 + (1)*x**2)**2';
     Found: '3*x**5 + 7*x**4 + 5*x**3 + x**2'),
    (Op: 'factor';
     Text: '((2)*x**1 + (1)*x**1 + (-1)*x**1)*((1)*x**1*y**1)';
     Found: '2*x**2*y'),
    (Op: 'factor';
     Text: '((2)*x**0*y**1 + (-2)*x**0*y**0)**2';
     Found: '4*(y - 1)**2'),
    (Op: 'cancel';
     Text: '((2)*x**0*y**0*z**0 + (5)*x**0*y**1*z**1 + (1)*x**0*y**1*z**1)*((1' +
    ')*x**1*y**0*z**1 + (1)*x**0*y**0*z**0)*((1)*x**1*y**0 + (-2)*x**0*' +
    'y**1)';
     Found: '6*x**2*y*z**2 + 2*x**2*z - 12*x*y**2*z**2 + 2*x*y*z + 2*x - 12*y**' +
    '2*z - 4*y'),
    (Op: 'collect';
     Text: '((1)*x**0 + (1)*x**3)*((3)*x**1)';
     Found: '3*x**4 + 3*x'),
    (Op: 'collect';
     Text: '((-7)*x**0*y**1 + (1)*x**0*y**0)*((1)*x**0 + (1)*x**0 + (2)*x**1)';
     Found: 'x*(2 - 14*y) - 14*y + 2'),
    (Op: 'factor';
     Text: '((1)*x**1*y**0*z**1 + (-2)*x**0*y**1*z**1 + (-2)*x**1*y**0*z**0)';
     Found: 'x*z - 2*x - 2*y*z'),
    (Op: 'collect';
     Text: '((1)*x**2 + (1)*x**0)*((-1)*x**1 + (-7)*x**0 + (5)*x**1)';
     Found: '4*x**3 - 7*x**2 + 4*x - 7'),
    (Op: 'cancel';
     Text: '((-2)*x**1)*((-7)*x**2*y**1*z**2 + (1)*x**1*y**0*z**0 + (5)*x**2*y' +
    '**2*z**2)*((-1)*x**0)';
     Found: '10*x**3*y**2*z**2 - 14*x**3*y*z**2 + 2*x**2'),
    (Op: 'factor';
     Text: '((-1)*x**1 + (5)*x**3)*((1)*x**0)*((1)*x**0*y**1 + (-2)*x**1*y**3 ' +
    '+ (1)*x**0*y**1)';
     Found: '-2*x*y*(5*x**2 - 1)*(x*y**2 - 1)'),
    (Op: 'collect';
     Text: '((3)*x**1*y**2)*((1)*x**1*y**0*z**0 + (3)*x**0*y**0*z**1 + (1)*x**' +
    '1*y**0*z**1)*((5)*x**1*y**0*z**0)**2';
     Found: 'x**4*(75*y**2*z + 75*y**2) + 225*x**3*y**2*z'),
    (Op: 'collect';
     Text: '((1)*x**1*y**1*z**0 + (1)*x**1*y**1*z**0 + (-7)*x**1*y**0*z**0)**2' +
    '*((1)*x**0*y**0 + (5)*x**1*y**1 + (-7)*x**1*y**1)**2';
     Found: 'x**4*(16*y**4 - 112*y**3 + 196*y**2) + x**3*(-16*y**3 + 112*y**2 -' +
    ' 196*y) + x**2*(4*y**2 - 28*y + 49)'),
    (Op: 'collect';
     Text: '((1)*x**0*y**2 + (3)*x**3*y**0)*((1)*x**1)**2*((2)*x**1*y**2 + (2)' +
    '*x**2*y**0 + (1)*x**0*y**2)**2';
     Found: '12*x**9 + 24*x**8*y**2 + x**7*(12*y**4 + 12*y**2) + x**6*(12*y**4 ' +
    '+ 4*y**2) + 11*x**5*y**4 + x**4*(4*y**6 + 4*y**4) + 4*x**3*y**6 + ' +
    'x**2*y**6'),
    (Op: 'expand';
     Text: '((2)*x**3*y**3 + (-2)*x**3*y**2)**2*((1)*x**3*y**2*z**2 + (-7)*x**' +
    '1*y**0*z**0 + (1)*x**3*y**3*z**1)*((2)*x**2 + (1)*x**1 + (2)*x**1)';
     Found: '8*x**11*y**9*z + 8*x**11*y**8*z**2 - 16*x**11*y**8*z - 16*x**11*y*' +
    '*7*z**2 + 8*x**11*y**7*z + 8*x**11*y**6*z**2 + 12*x**10*y**9*z + 1' +
    '2*x**10*y**8*z**2 - 24*x**10*y**8*z - 24*x**10*y**7*z**2 + 12*x**1' +
    '0*y**7*z + 12*x**10*y**6*z**2 - 56*x**9*y**6 + 112*x**9*y**5 - 56*' +
    'x**9*y**4 - 84*x**8*y**6 + 168*x**8*y**5 - 84*x**8*y**4'),
    (Op: 'collect';
     Text: '((3)*x**0*y**1)**2';
     Found: '9*y**2'),
    (Op: 'factor';
     Text: '((1)*x**1)**2';
     Found: 'x**2'),
    (Op: 'cancel';
     Text: '((3)*x**0 + (2)*x**0)*((5)*x**0*y**1*z**1 + (2)*x**2*y**0*z**0)*((' +
    '2)*x**0*y**1 + (-1)*x**1*y**1)**2';
     Found: '10*x**4*y**2 - 40*x**3*y**2 + 25*x**2*y**3*z + 40*x**2*y**2 - 100*' +
    'x*y**3*z + 100*y**3*z'),
    (Op: 'factor';
     Text: '((-1)*x**0*y**0 + (3)*x**0*y**0)**2*((-1)*x**0*y**1)';
     Found: '-4*y'),
    (Op: 'expand';
     Text: '((1)*x**1*y**1 + (5)*x**1*y**1)**2*((5)*x**0 + (1)*x**2 + (3)*x**1' +
    ')**2*((1)*x**1*y**1*z**0 + (-7)*x**0*y**1*z**1)**2';
     Found: '36*x**8*y**4 - 504*x**7*y**4*z + 216*x**7*y**4 + 1764*x**6*y**4*z*' +
    '*2 - 3024*x**6*y**4*z + 684*x**6*y**4 + 10584*x**5*y**4*z**2 - 957' +
    '6*x**5*y**4*z + 1080*x**5*y**4 + 33516*x**4*y**4*z**2 - 15120*x**4' +
    '*y**4*z + 900*x**4*y**4 + 52920*x**3*y**4*z**2 - 12600*x**3*y**4*z' +
    ' + 44100*x**2*y**4*z**2'),
    (Op: 'expand';
     Text: '((2)*x**1 + (2)*x**0)**2*((2)*x**2*y**1*z**3 + (-1)*x**2*y**2*z**3' +
    ')*((1)*x**1)**2';
     Found: '-4*x**6*y**2*z**3 + 8*x**6*y*z**3 - 8*x**5*y**2*z**3 + 16*x**5*y*z' +
    '**3 - 4*x**4*y**2*z**3 + 8*x**4*y*z**3'),
    (Op: 'cancel';
     Text: '((3)*x**2 + (1)*x**2)*((1)*x**1*y**1*z**0 + (1)*x**1*y**2*z**0 + (' +
    '-2)*x**1*y**0*z**2)';
     Found: '4*x**3*y**2 + 4*x**3*y - 8*x**3*z**2'),
    (Op: 'collect';
     Text: '((-7)*x**1)**2';
     Found: '49*x**2'),
    (Op: 'cancel';
     Text: '((-2)*x**0)*((-1)*x**0*y**1*z**0 + (5)*x**1*y**1*z**0)';
     Found: '-10*x*y + 2*y'),
    (Op: 'collect';
     Text: '((1)*x**0 + (1)*x**3 + (1)*x**1)**2';
     Found: 'x**6 + 2*x**4 + 2*x**3 + x**2 + 2*x + 1'),
    (Op: 'collect';
     Text: '((2)*x**1 + (1)*x**0)**2';
     Found: '4*x**2 + 4*x + 1'),
    (Op: 'cancel';
     Text: '((-2)*x**1)*((1)*x**1*y**0)*((1)*x**2*y**0 + (-2)*x**1*y**1 + (2)*' +
    'x**0*y**1)';
     Found: '-2*x**4 + 4*x**3*y - 4*x**2*y'),
    (Op: 'collect';
     Text: '((1)*x**0*y**0 + (3)*x**3*y**2 + (5)*x**0*y**2)**2';
     Found: '9*x**6*y**4 + x**3*(30*y**4 + 6*y**2) + 25*y**4 + 10*y**2 + 1'),
    (Op: 'collect';
     Text: '((-1)*x**2*y**2 + (1)*x**0*y**3)*((3)*x**1 + (3)*x**0 + (1)*x**0)*' +
    '*2*((-7)*x**1*y**0*z**1)';
     Found: '63*x**5*y**2*z + 168*x**4*y**2*z + x**3*(-63*y**3*z + 112*y**2*z) ' +
    '- 168*x**2*y**3*z - 112*x*y**3*z'),
    (Op: 'cancel';
     Text: '((-7)*x**2*y**0)**2';
     Found: '49*x**4'),
    (Op: 'factor';
     Text: '((5)*x**1*y**1)**2';
     Found: '25*x**2*y**2'),
    (Op: 'collect';
     Text: '((2)*x**1 + (1)*x**3)';
     Found: 'x**3 + 2*x'),
    (Op: 'expand';
     Text: '((-7)*x**1 + (5)*x**2 + (3)*x**0)**2';
     Found: '25*x**4 - 70*x**3 + 79*x**2 - 42*x + 9'),
    (Op: 'factor';
     Text: '((2)*x**1*y**1*z**0 + (1)*x**0*y**0*z**1 + (5)*x**2*y**2*z**0)**2*' +
    '((3)*x**2 + (1)*x**2)*((1)*x**0*y**1)';
     Found: '4*x**2*y*(5*x**2*y**2 + 2*x*y + z)**2'),
    (Op: 'cancel';
     Text: '((2)*x**0)';
     Found: '2'),
    (Op: 'factor';
     Text: '((1)*x**1)*((1)*x**1 + (-1)*x**0)*((5)*x**0)**2';
     Found: '25*x*(x - 1)'),
    (Op: 'cancel';
     Text: '((-7)*x**0)';
     Found: '-7'),
    (Op: 'factor';
     Text: '((-2)*x**1*y**1*z**0 + (5)*x**1*y**1*z**1)';
     Found: 'x*y*(5*z - 2)'),
    (Op: 'cancel';
     Text: '((-1)*x**2*y**2*z**0)**2*((-7)*x**0 + (-7)*x**0)*((-7)*x**2*y**0*z' +
    '**0)**2';
     Found: '-686*x**8*y**4'),
    (Op: 'expand';
     Text: '((2)*x**1 + (1)*x**0)**2';
     Found: '4*x**2 + 4*x + 1'),
    (Op: 'factor';
     Text: '((-7)*x**0*y**1*z**0 + (1)*x**1*y**1*z**1)*((-2)*x**0 + (1)*x**0)';
     Found: '-y*(x*z - 7)'),
    (Op: 'factor';
     Text: '((2)*x**1 + (5)*x**0)*((3)*x**0*y**1 + (-2)*x**1*y**1)*((-2)*x**2*' +
    'y**0 + (-2)*x**3*y**3 + (1)*x**1*y**3)';
     Found: 'x*y*(2*x - 3)*(2*x + 5)*(2*x**2*y**3 + 2*x - y**3)'),
    (Op: 'cancel';
     Text: '((1)*x**2 + (-1)*x**1)';
     Found: 'x**2 - x'),
    (Op: 'factor';
     Text: '((1)*x**0*y**1)*((3)*x**1 + (1)*x**1 + (3)*x**0)*((-1)*x**2*y**2*z' +
    '**2 + (-1)*x**1*y**2*z**2)';
     Found: '-x*y**3*z**2*(x + 1)*(4*x + 3)'),
    (Op: 'factor';
     Text: '((5)*x**2*y**2)*((5)*x**1*y**0*z**0)**2';
     Found: '125*x**4*y**2'),
    (Op: 'cancel';
     Text: '((2)*x**1*y**3 + (-1)*x**0*y**2 + (5)*x**0*y**2)*((-1)*x**1*y**1 +' +
    ' (1)*x**1*y**0 + (-2)*x**0*y**1)*((1)*x**0*y**0 + (1)*x**1*y**0 + ' +
    '(-7)*x**2*y**0)';
     Found: '14*x**4*y**4 - 14*x**4*y**3 + 26*x**3*y**4 + 30*x**3*y**3 - 28*x**' +
    '3*y**2 - 6*x**2*y**4 + 54*x**2*y**3 + 4*x**2*y**2 - 4*x*y**4 - 12*' +
    'x*y**3 + 4*x*y**2 - 8*y**3'),
    (Op: 'factor';
     Text: '((1)*x**1*y**1 + (2)*x**0*y**1 + (2)*x**1*y**0)';
     Found: 'x*y + 2*x + 2*y'),
    (Op: 'collect';
     Text: '((-2)*x**1 + (3)*x**0)*((3)*x**2 + (-7)*x**0 + (-2)*x**0)';
     Found: '-6*x**3 + 9*x**2 + 18*x - 27'),
    (Op: 'cancel';
     Text: '((5)*x**1)*((1)*x**3*y**0*z**3)';
     Found: '5*x**4*z**3'),
    (Op: 'factor';
     Text: '((-7)*x**0*y**0)*((-1)*x**3 + (-7)*x**2 + (-1)*x**1)';
     Found: '7*x*(x**2 + 7*x + 1)'),
    (Op: 'collect';
     Text: '((5)*x**3*y**1)**2*((-1)*x**2)';
     Found: '-25*x**8*y**2'),
    (Op: 'expand';
     Text: '((1)*x**0)**2';
     Found: '1'),
    (Op: 'factor';
     Text: '((5)*x**1*y**0 + (3)*x**0*y**0)**2*((2)*x**1 + (3)*x**1 + (1)*x**1' +
    ')*((1)*x**0)';
     Found: '6*x*(5*x + 3)**2'),
    (Op: 'collect';
     Text: '((-1)*x**0 + (-7)*x**0)**2*((1)*x**0*y**0*z**0)*((-7)*x**0*y**0 + ' +
    '(5)*x**0*y**1 + (1)*x**1*y**0)';
     Found: '64*x + 320*y - 448'),
    (Op: 'collect';
     Text: '((2)*x**1*y**0*z**1)**2';
     Found: '4*x**2*z**2'),
    (Op: 'factor';
     Text: '((-2)*x**1)*((5)*x**0*y**0)*((5)*x**0 + (-7)*x**0 + (-2)*x**3)';
     Found: '20*x*(x + 1)*(x**2 - x + 1)'),
    (Op: 'cancel';
     Text: '((2)*x**0 + (-2)*x**1 + (1)*x**1)';
     Found: '2 - x'),
    (Op: 'factor';
     Text: '((3)*x**0)*((3)*x**1)*((1)*x**0*y**0*z**1 + (-7)*x**0*y**1*z**1)';
     Found: '-9*x*z*(7*y - 1)'),
    (Op: 'factor';
     Text: '((2)*x**0 + (-2)*x**1 + (-2)*x**0)**2';
     Found: '4*x**2'),
    (Op: 'expand';
     Text: '((1)*x**0)**2*((-7)*x**1)';
     Found: '-7*x'),
    (Op: 'factor';
     Text: '((1)*x**0 + (5)*x**1 + (-1)*x**1)';
     Found: '4*x + 1'),
    (Op: 'factor';
     Text: '((3)*x**1)**2';
     Found: '9*x**2'),
    (Op: 'cancel';
     Text: '((-7)*x**1*y**1)';
     Found: '-7*x*y'),
    (Op: 'collect';
     Text: '((5)*x**0)**2*((5)*x**1 + (5)*x**0 + (2)*x**0)*((1)*x**2*y**1 + (1' +
    ')*x**0*y**1)';
     Found: '125*x**3*y + 175*x**2*y + 125*x*y + 175*y'),
    (Op: 'collect';
     Text: '((1)*x**0*y**0)**2*((3)*x**0*y**0)*((-1)*x**1 + (5)*x**1)**2';
     Found: '48*x**2'),
    (Op: 'factor';
     Text: '((2)*x**0*y**0 + (-1)*x**0*y**0)**2*((2)*x**0 + (1)*x**1 + (-7)*x*' +
    '*1)*((-2)*x**2 + (-1)*x**2)';
     Found: '6*x**2*(3*x - 1)'),
    (Op: 'cancel';
     Text: '((1)*x**1*y**1*z**0)**2';
     Found: 'x**2*y**2'),
    (Op: 'factor';
     Text: '((-2)*x**2*y**2 + (-2)*x**0*y**1 + (5)*x**2*y**2)**2*((2)*x**1*y**' +
    '1*z**1)';
     Found: '2*x*y**3*z*(3*x**2*y - 2)**2'),
    (Op: 'cancel';
     Text: '((1)*x**2*y**2*z**0 + (1)*x**0*y**1*z**2)*((5)*x**0)';
     Found: '5*x**2*y**2 + 5*y*z**2'),
    (Op: 'collect';
     Text: '((2)*x**0 + (1)*x**1)**2';
     Found: 'x**2 + 4*x + 4'),
    (Op: 'collect';
     Text: '((1)*x**1 + (5)*x**0)';
     Found: 'x + 5'),
    (Op: 'expand';
     Text: '((1)*x**1*y**1)*((1)*x**0*y**1)*((3)*x**0 + (3)*x**1)';
     Found: '3*x**2*y**2 + 3*x*y**2'),
    (Op: 'factor';
     Text: '((-7)*x**0*y**1*z**0 + (5)*x**1*y**1*z**1)**2*((-2)*x**0*y**1 + (3' +
    ')*x**0*y**0)';
     Found: '-y**2*(2*y - 3)*(5*x*z - 7)**2'),
    (Op: 'expand';
     Text: '((1)*x**2)*((1)*x**2 + (1)*x**2)*((-1)*x**1 + (2)*x**0)**2';
     Found: '2*x**6 - 8*x**5 + 8*x**4'),
    (Op: 'cancel';
     Text: '((1)*x**2 + (1)*x**0)**2';
     Found: 'x**4 + 2*x**2 + 1'),
    (Op: 'expand';
     Text: '((1)*x**0 + (3)*x**0 + (-2)*x**0)**2*((1)*x**2*y**0*z**0)**2*((2)*' +
    'x**1*y**1)';
     Found: '8*x**5*y'),
    (Op: 'collect';
     Text: '((1)*x**0*y**0)**2*((-1)*x**1*y**0*z**0 + (2)*x**1*y**1*z**1 + (1)' +
    '*x**0*y**1*z**0)**2*((1)*x**1 + (3)*x**1 + (3)*x**1)';
     Found: 'x**3*(28*y**2*z**2 - 28*y*z + 7) + x**2*(28*y**2*z - 14*y) + 7*x*y' +
    '**2'),
    (Op: 'cancel';
     Text: '((-7)*x**0)*((3)*x**0 + (-7)*x**0 + (1)*x**0)*((-1)*x**2*y**0)';
     Found: '-21*x**2'),
    (Op: 'factor';
     Text: '((-2)*x**2 + (2)*x**3)*((5)*x**0)**2';
     Found: '50*x**2*(x - 1)'),
    (Op: 'factor';
     Text: '((-1)*x**1 + (2)*x**0)*((-7)*x**1)*((2)*x**0)';
     Found: '14*x*(x - 2)'),
    (Op: 'collect';
     Text: '((5)*x**0 + (1)*x**3)**2*((-2)*x**2 + (3)*x**0)';
     Found: '-2*x**8 + 3*x**6 - 20*x**5 + 30*x**3 - 50*x**2 + 75'),
    (Op: 'collect';
     Text: '((2)*x**0)';
     Found: '2'),
    (Op: 'factor';
     Text: '((-1)*x**0*y**1 + (1)*x**1*y**0 + (1)*x**1*y**1)*((3)*x**0 + (-1)*' +
    'x**1)';
     Found: '-(x - 3)*(x*y + x - y)'),
    (Op: 'cancel';
     Text: '((-7)*x**1*y**0*z**1)*((1)*x**3 + (3)*x**2 + (2)*x**1)**2/(((1)*x*' +
    '*1*y**0 + (1)*x**1*y**0 + (3)*x**0*y**1))';
     Found: '(-7*x**7*z - 42*x**6*z - 91*x**5*z - 84*x**4*z - 28*x**3*z)/(2*x +' +
    ' 3*y)'),
    (Op: 'factor';
     Text: '((2)*x**1)*((2)*x**1 + (2)*x**1)**2/(((1)*x**1*y**0*z**1)*((3)*x**' +
    '1*y**2*z**0 + (-2)*x**1*y**2*z**2 + (1)*x**0*y**1*z**0)) + ((-2)*x' +
    '**0*y**1*z**2 + (-2)*x**0*y**0*z**1)/((-7)*x**1 + (1)*x**1)';
     Found: '-(96*x**3 - 2*x*y**3*z**5 + 3*x*y**3*z**3 - 2*x*y**2*z**4 + 3*x*y*' +
    '*2*z**2 + y**2*z**3 + y*z**2)/(3*x*y*z*(2*x*y*z**2 - 3*x*y - 1))'),
    (Op: 'cancel';
     Text: '((-7)*x**1*y**0 + (1)*x**0*y**0 + (1)*x**0*y**0)**2*((2)*x**1*y**1' +
    ' + (5)*x**1*y**2 + (3)*x**1*y**2)/(((1)*x**0 + (2)*x**1 + (1)*x**3' +
    ')*((3)*x**2*y**0)) + ((3)*x**0 + (-1)*x**1)/((1)*x**2*y**2 + (-1)*' +
    'x**1*y**1)';
     Found: '(-3*x**4 + 392*x**3*y**4 + 98*x**3*y**3 + 9*x**3 - 224*x**2*y**4 -' +
    ' 448*x**2*y**3 - 98*x**2*y**2 - 6*x**2 + 32*x*y**4 + 232*x*y**3 + ' +
    '56*x*y**2 + 15*x - 32*y**3 - 8*y**2 + 9)/(3*x**5*y**2 - 3*x**4*y +' +
    ' 6*x**3*y**2 + 3*x**2*y**2 - 6*x**2*y - 3*x*y)'),
    (Op: 'cancel';
     Text: '((5)*x**2*y**0*z**0 + (5)*x**2*y**0*z**0)/(((-1)*x**1)*((3)*x**2))' +
    ' + ((-2)*x**0 + (-2)*x**1 + (3)*x**1)/((5)*x**0*y**0*z**0 + (1)*x*' +
    '*0*y**1*z**0)';
     Found: '(3*x**2 - 6*x - 10*y - 50)/(3*x*y + 15*x)'),
    (Op: 'factor';
     Text: '((-1)*x**1*y**1)*((-2)*x**1)**2*((1)*x**0)/(((3)*x**1 + (1)*x**1))';
     Found: '-x**2*y'),
    (Op: 'factor';
     Text: '((1)*x**1)/(((1)*x**2)*((2)*x**0*y**0 + (-2)*x**0*y**1))';
     Found: '-1/(2*x*(y - 1))'),
    (Op: 'factor';
     Text: '((1)*x**1 + (-7)*x**0)*((5)*x**0)**2*((-7)*x**1*y**2*z**1 + (1)*x*' +
    '*0*y**2*z**3 + (3)*x**1*y**3*z**3)/(((-2)*x**0*y**1*z**1 + (-1)*x*' +
    '*1*y**1*z**1)*((1)*x**2))';
     Found: '-25*y*(x - 7)*(3*x*y*z**2 - 7*x + z**2)/(x**2*(x + 2))'),
    (Op: 'factor';
     Text: '((1)*x**2 + (5)*x**1 + (3)*x**2)*((3)*x**0*y**1*z**2 + (2)*x**2*y*' +
    '*2*z**0 + (3)*x**1*y**3*z**0)/(((1)*x**0 + (-1)*x**1)*((-1)*x**0*y' +
    '**2*z**2 + (-7)*x**2*y**1*z**3)) + ((3)*x**1)/((1)*x**1)';
     Found: '(8*x**4*y + 12*x**3*y**2 + 10*x**3*y + 21*x**3*z**3 + 15*x**2*y**2' +
    ' - 21*x**2*z**3 + 12*x**2*z**2 + 3*x*y*z**2 + 15*x*z**2 - 3*y*z**2' +
    ')/(z**2*(x - 1)*(7*x**2*z + y))'),
    (Op: 'together';
     Text: '((1)*x**1*y**1)/(((2)*x**1*y**0*z**2)*((-1)*x**2 + (1)*x**1))';
     Found: 'y/(2*x*z**2*(1 - x))'),
    (Op: 'together';
     Text: '((3)*x**1 + (-7)*x**1)/(((5)*x**0*y**0 + (-1)*x**1*y**0 + (3)*x**0' +
    '*y**1)) + ((2)*x**0*y**2*z**0)/((-7)*x**3*y**0*z**2 + (-7)*x**1*y*' +
    '*1*z**1 + (3)*x**0*y**1*z**1)';
     Found: '2*(-2*x*z*(-7*x**3*z - 7*x*y + 3*y) + y**2*(-x + 3*y + 5))/(z*(-x ' +
    '+ 3*y + 5)*(-7*x**3*z - 7*x*y + 3*y))'),
    (Op: 'factor';
     Text: '((2)*x**0 + (1)*x**3)**2*((1)*x**0*y**0*z**0 + (3)*x**1*y**0*z**0 ' +
    '+ (-2)*x**1*y**0*z**1)/(((5)*x**2*y**2 + (1)*x**3*y**1)*((1)*x**3 ' +
    '+ (3)*x**0 + (1)*x**2))';
     Found: '-(x**3 + 2)**2*(2*x*z - 3*x - 1)/(x**2*y*(x + 5*y)*(x**3 + x**2 + ' +
    '3))'),
    (Op: 'together';
     Text: '((-2)*x**2*y**0)/(((1)*x**0*y**0 + (-2)*x**0*y**0)) + ((1)*x**0*y*' +
    '*3)/((2)*x**0*y**0 + (-2)*x**1*y**0)';
     Found: '(4*x**2*(1 - x) + y**3)/(2*(1 - x))'),
    (Op: 'cancel';
     Text: '((1)*x**0*y**1*z**0 + (5)*x**0*y**0*z**1 + (-7)*x**0*y**1*z**1)*((' +
    '-2)*x**0 + (1)*x**2 + (1)*x**0)/(((1)*x**2*y**2*z**2 + (-2)*x**1*y' +
    '**3*z**3 + (2)*x**3*y**0*z**1)*((5)*x**1 + (1)*x**1 + (1)*x**1))';
     Found: '(-7*x**2*y*z + x**2*y + 5*x**2*z + 7*y*z - y - 5*z)/(14*x**4*z + 7' +
    '*x**3*y**2*z**2 - 14*x**2*y**3*z**3)'),
    (Op: 'factor';
     Text: '((1)*x**0 + (-2)*x**0 + (2)*x**1)*((1)*x**0*y**1 + (1)*x**2*y**1 +' +
    ' (-7)*x**2*y**3)/(((3)*x**0 + (-2)*x**0)*((1)*x**0*y**1 + (3)*x**0' +
    '*y**1 + (1)*x**2*y**2)) + ((5)*x**0 + (2)*x**0 + (3)*x**0)/((-7)*x' +
    '**0*y**1)';
     Found: '-(98*x**3*y**3 - 14*x**3*y - 49*x**2*y**3 + 17*x**2*y - 14*x*y + 7' +
    '*y + 40)/(7*y*(x**2*y + 4))'),
    (Op: 'factor';
     Text: '((-1)*x**1*y**0*z**0 + (1)*x**1*y**1*z**1)**2*((1)*x**0*y**1 + (1)' +
    '*x**0*y**2)/(((-1)*x**1*y**1 + (1)*x**0*y**0 + (2)*x**1*y**0)*((-2' +
    ')*x**2 + (-7)*x**1 + (1)*x**2))';
     Found: 'x*y*(y + 1)*(y*z - 1)**2/((x + 7)*(x*y - 2*x - 1))'),
    (Op: 'factor';
     Text: '((-1)*x**1*y**0)*((-7)*x**1*y**0*z**0)*((2)*x**0*y**1)/(((2)*x**0 ' +
    '+ (1)*x**1)) + ((-7)*x**0*y**0*z**1 + (-1)*x**1*y**0*z**1)/((-7)*x' +
    '**0 + (5)*x**1)';
     Found: '(70*x**3*y - 98*x**2*y - x**2*z - 9*x*z - 14*z)/((x + 2)*(5*x - 7)' +
    ')'),
    (Op: 'together';
     Text: '((-2)*x**0 + (3)*x**1)/(((5)*x**0*y**0*z**1 + (5)*x**0*y**0*z**1))' +
    ' + ((1)*x**1 + (5)*x**1 + (1)*x**1)/((1)*x**2 + (1)*x**3 + (5)*x**' +
    '3)';
     Found: '(x*(3*x - 2)*(6*x + 1) + 70*z)/(10*x*z*(6*x + 1))'),
    (Op: 'factor';
     Text: '((-1)*x**0)**2/(((1)*x**3*y**3 + (3)*x**1*y**0 + (3)*x**2*y**2)*((' +
    '1)*x**2 + (2)*x**0 + (1)*x**2)) + ((-7)*x**0*y**0 + (1)*x**1*y**0)' +
    '/((-7)*x**0*y**3 + (-7)*x**1*y**2 + (-2)*x**3*y**0)';
     Found: '-(2*x**6*y**3 - 14*x**5*y**3 + 6*x**5*y**2 + 2*x**4*y**3 - 42*x**4' +
    '*y**2 + 6*x**4 - 14*x**3*y**3 + 6*x**3*y**2 - 44*x**3 - 42*x**2*y*' +
    '*2 + 6*x**2 - 7*x*y**2 - 42*x - 7*y**3)/(2*x*(x**2 + 1)*(2*x**3 + ' +
    '7*x*y**2 + 7*y**3)*(x**2*y**3 + 3*x*y**2 + 3))'),
    (Op: 'factor';
     Text: '((-7)*x**0*y**1*z**1 + (2)*x**1*y**1*z**1 + (1)*x**1*y**1*z**0)*((' +
    '1)*x**0 + (1)*x**1 + (-2)*x**1)**2*((1)*x**3*y**0*z**0 + (-7)*x**3' +
    '*y**0*z**2)/(((-7)*x**0*y**0*z**0)*((1)*x**0*y**1)) + ((2)*x**0*y*' +
    '*2 + (2)*x**1*y**2)/((1)*x**1 + (3)*x**2 + (1)*x**0)';
     Found: '(42*x**8*z**3 + 21*x**8*z**2 - 6*x**8*z - 3*x**8 - 217*x**7*z**3 -' +
    ' 35*x**7*z**2 + 31*x**7*z + 5*x**7 + 273*x**6*z**3 + 14*x**6*z**2 ' +
    '- 39*x**6*z - 2*x**6 - 112*x**5*z**3 - 7*x**5*z**2 + 16*x**5*z + x' +
    '**5 + 63*x**4*z**3 + 7*x**4*z**2 - 9*x**4*z - x**4 - 49*x**3*z**3 ' +
    '+ 7*x**3*z + 14*x*y**2 + 14*y**2)/(7*(3*x**2 + x + 1))'),
    (Op: 'cancel';
     Text: '((1)*x**3 + (5)*x**2 + (2)*x**3)*((1)*x**1)/(((-1)*x**2*y**0))';
     Found: '-3*x**2 - 5*x'),
    (Op: 'together';
     Text: '((-7)*x**1*y**0 + (1)*x**1*y**1)*((2)*x**1*y**1*z**1 + (1)*x**0*y*' +
    '*0*z**2 + (-2)*x**0*y**1*z**1)**2*((1)*x**0 + (-7)*x**1 + (-1)*x**' +
    '3)/(((3)*x**3 + (1)*x**2 + (3)*x**2))';
     Found: 'z**2*(y - 7)*(-x**3 - 7*x + 1)*(2*x*y - 2*y + z)**2/(x*(3*x + 4))'),
    (Op: 'together';
     Text: '((1)*x**1 + (5)*x**2)/(((5)*x**1*y**1*z**1 + (5)*x**0*y**1*z**0 + ' +
    '(-2)*x**0*y**1*z**1)*((1)*x**1)) + ((1)*x**1*y**1*z**1 + (2)*x**0*' +
    'y**1*z**1)/((1)*x**1*y**0*z**1 + (2)*x**1*y**1*z**0 + (-7)*x**1*y*' +
    '*0*z**1)';
     Found: '(2*x*(5*x + 1)*(y - 3*z) + y**2*z*(x + 2)*(5*x*z - 2*z + 5))/(2*x*' +
    'y*(y - 3*z)*(5*x*z - 2*z + 5))'),
    (Op: 'factor';
     Text: '((-2)*x**1*y**0 + (1)*x**0*y**1)/(((5)*x**0 + (1)*x**1)) + ((-2)*x' +
    '**1*y**1)/((1)*x**0 + (1)*x**0)';
     Found: '-(x**2*y + 5*x*y + 2*x - y)/(x + 5)'),
    (Op: 'together';
     Text: '((-2)*x**1 + (1)*x**0 + (2)*x**2)*((5)*x**1 + (1)*x**0 + (3)*x**0)' +
    '/(((2)*x**1*y**1 + (1)*x**0*y**0 + (-7)*x**1*y**1)) + ((1)*x**1 + ' +
    '(-2)*x**1)/((1)*x**0*y**0 + (5)*x**0*y**1 + (-7)*x**0*y**0)';
     Found: '(-x*(-5*x*y + 1) + (5*x + 4)*(5*y - 6)*(2*x**2 - 2*x + 1))/((5*y -' +
    ' 6)*(-5*x*y + 1))'),
    (Op: 'factor';
     Text: '((3)*x**1*y**0*z**1 + (3)*x**0*y**1*z**0 + (-2)*x**0*y**0*z**1)*((' +
    '1)*x**1 + (1)*x**0)/(((1)*x**1*y**1 + (2)*x**1*y**0 + (1)*x**1*y**' +
    '0))';
     Found: '(x + 1)*(3*x*z + 3*y - 2*z)/(x*(y + 3))'),
    (Op: 'cancel';
     Text: '((3)*x**2 + (-7)*x**1 + (-2)*x**0)/(((1)*x**0))';
     Found: '3*x**2 - 7*x - 2'),
    (Op: 'factor';
     Text: '((-1)*x**2*y**0 + (1)*x**0*y**3)*((2)*x**0*y**1*z**0)*((-2)*x**3 +' +
    ' (5)*x**3 + (-2)*x**2)/(((2)*x**0 + (3)*x**0)*((1)*x**0*y**1 + (1)' +
    '*x**1*y**1 + (2)*x**1*y**0))';
     Found: '-2*x**2*y*(3*x - 2)*(x**2 - y**3)/(5*(x*y + 2*x + y))'),
    (Op: 'together';
     Text: '((3)*x**1)/(((1)*x**2 + (-1)*x**1)*((-1)*x**1 + (3)*x**2 + (-2)*x*' +
    '*2)) + ((-7)*x**1)/((1)*x**0 + (-2)*x**1 + (-7)*x**0)';
     Found: '(-7*x**2*(x - 1)**2 - 6*x - 18)/(2*x*(-x - 3)*(x - 1)**2)'),
    (Op: 'cancel';
     Text: '((-7)*x**1)*((1)*x**0*y**0*z**2 + (-2)*x**2*y**1*z**0)**2/(((-1)*x' +
    '**0 + (2)*x**0 + (5)*x**0))';
     Found: '-14*x**5*y**2/3 + 14*x**3*y*z**2/3 - 7*x*z**4/6'),
    (Op: 'together';
     Text: '((-1)*x**1*y**0*z**1)/(((-7)*x**0 + (5)*x**1 + (1)*x**1)*((3)*x**0' +
    '*y**0 + (-1)*x**2*y**0 + (-2)*x**1*y**2))';
     Found: '-x*z/((6*x - 7)*(-x**2 - 2*x*y**2 + 3))'),
    (Op: 'factor';
     Text: '((3)*x**0*y**0 + (2)*x**0*y**1 + (-7)*x**1*y**1)*((2)*x**2 + (1)*x' +
    '**0)**2/(((1)*x**1 + (2)*x**0 + (1)*x**0))';
     Found: '-(2*x**2 + 1)**2*(7*x*y - 2*y - 3)/(x + 3)'),
    (Op: 'cancel';
     Text: '((-7)*x**1 + (5)*x**3)*((2)*x**2 + (-7)*x**0 + (3)*x**2)*((1)*x**3' +
    ' + (1)*x**1 + (1)*x**3)**2/(((-2)*x**1*y**0 + (1)*x**0*y**0)) + ((' +
    '-2)*x**3 + (-1)*x**1)/((-7)*x**1*y**0*z**1 + (5)*x**1*y**1*z**1)';
     Found: '(-500*x**11*y*z + 700*x**11*z + 900*x**9*y*z - 1260*x**9*z + 295*x' +
    '**7*y*z - 413*x**7*z - 630*x**5*y*z + 882*x**5*z - 245*x**3*y*z + ' +
    '343*x**3*z - 4*x**3 + 2*x**2 - 2*x + 1)/(10*x*y*z - 14*x*z - 5*y*z' +
    ' + 7*z)'),
    (Op: 'together';
     Text: '((-7)*x**0 + (-1)*x**0 + (-7)*x**1)**2/(((1)*x**0*y**0)*((5)*x**1*' +
    'y**0 + (5)*x**3*y**1))';
     Found: '(-7*x - 8)**2/(5*x*(x**2*y + 1))'),
    (Op: 'together';
     Text: '((-1)*x**1*y**1 + (1)*x**0*y**1 + (1)*x**1*y**1)**2*((1)*x**2 + (5' +
    ')*x**1)**2/(((1)*x**1*y**0*z**1 + (-2)*x**0*y**1*z**0)) + ((1)*x**' +
    '0 + (3)*x**0 + (2)*x**0)/((1)*x**2)';
     Found: '(x**4*y**2*(x + 5)**2 + 6*x*z - 12*y)/(x**2*(x*z - 2*y))'),
    (Op: 'together';
     Text: '((2)*x**2*y**2 + (1)*x**0*y**2)/(((1)*x**0*y**0*z**0)) + ((1)*x**0' +
    '*y**1*z**1 + (1)*x**0*y**0*z**0 + (1)*x**2*y**0*z**2)/((2)*x**2)';
     Found: '(4*x**4*y**2 + 2*x**2*y**2 + x**2*z**2 + y*z + 1)/(2*x**2)'),
    (Op: 'factor';
     Text: '((3)*x**1 + (1)*x**0 + (-2)*x**1)*((-7)*x**0*y**1*z**3 + (5)*x**0*' +
    'y**0*z**1 + (-1)*x**0*y**0*z**0)/(((-1)*x**1)*((2)*x**0*y**2 + (1)' +
    '*x**3*y**3))';
     Found: '(x + 1)*(7*y*z**3 - 5*z + 1)/(x*y**2*(x**3*y + 2))'),
    (Op: 'cancel';
     Text: '((1)*x**1*y**0)*((2)*x**0*y**0 + (-2)*x**1*y**0)*((1)*x**1)/(((5)*' +
    'x**1*y**0 + (-1)*x**1*y**1))';
     Found: '(2*x**2 - 2*x)/(y - 5)'),
    (Op: 'cancel';
     Text: '((-1)*x**1)*((3)*x**0 + (1)*x**1 + (1)*x**1)/(((-1)*x**2*y**1*z**2' +
    ' + (1)*x**2*y**0*z**2)) + ((5)*x**0*y**1*z**0)/((-2)*x**2 + (1)*x*' +
    '*1)';
     Found: '(4*x**2 + 4*x - 5*y**2*z**2 + 5*y*z**2 - 3)/(2*x**2*y*z**2 - 2*x**' +
    '2*z**2 - x*y*z**2 + x*z**2)'),
    (Op: 'cancel';
     Text: '((-1)*x**0 + (2)*x**1)*((-1)*x**2 + (1)*x**0)/(((5)*x**0*y**1 + (1' +
    ')*x**0*y**0)*((2)*x**1))';
     Found: '(-2*x**3 + x**2 + 2*x - 1)/(10*x*y + 2*x)'),
    (Op: 'cancel';
     Text: '((3)*x**1*y**0 + (-1)*x**1*y**1)/(((2)*x**1*y**0 + (-2)*x**0*y**1)' +
    ')';
     Found: '(-x*y + 3*x)/(2*x - 2*y)'),
    (Op: 'factor';
     Text: '((5)*x**0)**2*((5)*x**2 + (1)*x**1)/(((3)*x**0*y**1 + (1)*x**1*y**' +
    '1 + (-1)*x**0*y**1)*((2)*x**1 + (5)*x**1))';
     Found: '25*(5*x + 1)/(7*y*(x + 2))'),
    (Op: 'factor';
     Text: '((3)*x**1 + (2)*x**1 + (-7)*x**0)**2*((1)*x**1*y**0*z**1 + (2)*x**' +
    '1*y**1*z**0 + (1)*x**0*y**0*z**0)/(((3)*x**1 + (-2)*x**0 + (1)*x**' +
    '0)) + ((1)*x**0*y**1)/((3)*x**3*y**0*z**1 + (1)*x**0*y**0*z**1 + (' +
    '3)*x**2*y**3*z**1)';
     Found: '(150*x**6*y*z + 75*x**6*z**2 + 150*x**5*y**4*z + 75*x**5*y**3*z**2' +
    ' - 420*x**5*y*z - 210*x**5*z**2 + 75*x**5*z - 420*x**4*y**4*z - 21' +
    '0*x**4*y**3*z**2 + 75*x**4*y**3*z + 294*x**4*y*z + 147*x**4*z**2 -' +
    ' 210*x**4*z + 294*x**3*y**4*z + 147*x**3*y**3*z**2 - 210*x**3*y**3' +
    '*z + 50*x**3*y*z + 25*x**3*z**2 + 147*x**3*z + 147*x**2*y**3*z - 1' +
    '40*x**2*y*z - 70*x**2*z**2 + 25*x**2*z + 98*x*y*z + 3*x*y + 49*x*z' +
    '**2 - 70*x*z - y + 49*z)/(z*(3*x - 1)*(3*x**3 + 3*x**2*y**3 + 1))'),
    (Op: 'cancel';
     Text: '((1)*x**1*y**0*z**2)/(((1)*x**0 + (5)*x**0)) + ((1)*x**1*y**1)/((2' +
    ')*x**1)';
     Found: 'x*z**2/6 + y/2'),
    (Op: 'cancel';
     Text: '((-1)*x**1 + (1)*x**0 + (2)*x**1)*((1)*x**2 + (-1)*x**3 + (3)*x**0' +
    ')*((3)*x**1 + (5)*x**0 + (1)*x**1)/(((5)*x**2*y**2*z**1 + (2)*x**1' +
    '*y**0*z**3 + (-7)*x**3*y**2*z**3)*((-1)*x**1))';
     Found: '(-4*x**5 - 5*x**4 + 4*x**3 + 17*x**2 + 27*x + 15)/(7*x**4*y**2*z**' +
    '3 - 5*x**3*y**2*z - 2*x**2*z**3)'),
    (Op: 'together';
     Text: '((-1)*x**1*y**2*z**2)*((-1)*x**1 + (3)*x**2)**2*((5)*x**1*y**1 + (' +
    '-1)*x**1*y**0)/(((2)*x**0 + (3)*x**1 + (-7)*x**3)*((-2)*x**2*y**3*' +
    'z**1 + (-2)*x**1*y**0*z**1 + (3)*x**2*y**1*z**1)) + ((1)*x**0*y**0' +
    '*z**1 + (-7)*x**1*y**0*z**1 + (5)*x**0*y**1*z**1)/((2)*x**0*y**0*z' +
    '**1)';
     Found: '(-2*x**3*y**2*z*(3*x - 1)**2*(5*y - 1) + (-7*x + 5*y + 1)*(-7*x**3' +
    ' + 3*x + 2)*(-2*x*y**3 + 3*x*y - 2))/(2*(-7*x**3 + 3*x + 2)*(-2*x*' +
    'y**3 + 3*x*y - 2))'),
    (Op: 'factor';
     Text: '((1)*x**0*y**3*z**0 + (-7)*x**1*y**1*z**3 + (2)*x**1*y**3*z**1)*((' +
    '-7)*x**1)*((3)*x**1*y**1)/(((1)*x**3))';
     Found: '-21*y**2*(2*x*y**2*z - 7*x*z**3 + y**2)/x'),
    (Op: 'cancel';
     Text: '((-7)*x**1*y**0*z**0)*((-7)*x**0*y**1*z**0 + (5)*x**0*y**0*z**0)*(' +
    '(1)*x**1 + (1)*x**1)**2/(((-7)*x**2*y**0*z**0 + (3)*x**1*y**2*z**0' +
    ' + (-1)*x**2*y**2*z**2)*((1)*x**0*y**2*z**2 + (-2)*x**2*y**2*z**3 ' +
    '+ (1)*x**3*y**1*z**1))';
     Found: '(-196*x**2*y + 140*x**2)/(x**4*y**3*z**3 + 7*x**4*y*z - 2*x**3*y**' +
    '4*z**5 - 3*x**3*y**3*z - 14*x**3*y**2*z**3 + 6*x**2*y**4*z**3 + x*' +
    'y**4*z**4 + 7*x*y**2*z**2 - 3*y**4*z**2)'),
    (Op: 'factor';
     Text: '((-1)*x**2 + (-1)*x**0 + (1)*x**2)*((5)*x**2*y**0*z**2 + (-7)*x**2' +
    '*y**1*z**0 + (3)*x**0*y**1*z**0)/(((-1)*x**0 + (2)*x**1))';
     Found: '(7*x**2*y - 5*x**2*z**2 - 3*y)/(2*x - 1)'),
    (Op: 'cancel';
     Text: '((3)*x**2)**2*((-1)*x**0*y**0*z**1)*((5)*x**1*y**0 + (1)*x**0*y**0' +
    ')/(((1)*x**0*y**0 + (1)*x**0*y**3))';
     Found: '(-45*x**5*z - 9*x**4*z)/(y**3 + 1)'),
    (Op: 'together';
     Text: '((1)*x**2*y**2 + (1)*x**0*y**0)*((1)*x**0*y**0*z**1 + (1)*x**1*y**' +
    '1*z**0)**2/(((1)*x**0*y**0*z**0)*((-2)*x**3*y**1 + (-1)*x**2*y**1)' +
    ') + ((1)*x**0 + (1)*x**1 + (2)*x**1)/((-2)*x**2*y**0 + (-1)*x**0*y' +
    '**1 + (3)*x**1*y**2)';
     Found: '(x**2*y*(-2*x - 1)*(3*x + 1) + (x*y + z)**2*(x**2*y**2 + 1)*(-2*x*' +
    '*2 + 3*x*y**2 - y))/(x**2*y*(-2*x - 1)*(-2*x**2 + 3*x*y**2 - y))'),
    (Op: 'factor';
     Text: '((1)*x**0 + (-1)*x**0 + (-1)*x**1)/(((-1)*x**0 + (-7)*x**1 + (1)*x' +
    '**0)*((-7)*x**1*y**1*z**0 + (1)*x**1*y**1*z**1 + (1)*x**0*y**1*z**' +
    '1))';
     Found: '1/(7*y*(x*z - 7*x + z))'),
    (Op: 'cancel';
     Text: '((3)*x**0*y**2*z**0 + (2)*x**1*y**0*z**1 + (-7)*x**1*y**2*z**1)**2' +
    '*((-7)*x**1*y**2 + (1)*x**1*y**3)/(((-1)*x**0*y**1 + (2)*x**2*y**1' +
    '))';
     Found: '(49*x**3*y**6*z**2 - 343*x**3*y**5*z**2 - 28*x**3*y**4*z**2 + 196*' +
    'x**3*y**3*z**2 + 4*x**3*y**2*z**2 - 28*x**3*y*z**2 - 42*x**2*y**6*' +
    'z + 294*x**2*y**5*z + 12*x**2*y**4*z - 84*x**2*y**3*z + 9*x*y**6 -' +
    ' 63*x*y**5)/(2*x**2 - 1)'),
    (Op: 'cancel';
     Text: '((1)*x**0 + (3)*x**1)*((1)*x**0*y**3*z**0 + (-7)*x**0*y**1*z**0)*(' +
    '(1)*x**3*y**2 + (-7)*x**1*y**1)/(((5)*x**2 + (1)*x**0 + (1)*x**1)*' +
    '((-7)*x**0 + (-7)*x**3)) + ((2)*x**1*y**0 + (-7)*x**0*y**1)/((1)*x' +
    '**1*y**1*z**2 + (-2)*x**1*y**1*z**2)';
     Found: '(-70*x**6 - 3*x**5*y**6*z**2 + 21*x**5*y**4*z**2 + 245*x**5*y - 14' +
    '*x**5 - x**4*y**6*z**2 + 7*x**4*y**4*z**2 + 49*x**4*y - 14*x**4 + ' +
    '21*x**3*y**5*z**2 - 147*x**3*y**3*z**2 + 49*x**3*y - 70*x**3 + 7*x' +
    '**2*y**5*z**2 - 49*x**2*y**3*z**2 + 245*x**2*y - 14*x**2 + 49*x*y ' +
    '- 14*x + 49*y)/(35*x**6*y*z**2 + 7*x**5*y*z**2 + 7*x**4*y*z**2 + 3' +
    '5*x**3*y*z**2 + 7*x**2*y*z**2 + 7*x*y*z**2)'),
    (Op: 'cancel';
     Text: '((-7)*x**0)*((1)*x**0 + (-2)*x**2 + (2)*x**0)**2*((2)*x**1*y**2*z*' +
    '*2 + (1)*x**2*y**1*z**1)/(((3)*x**2 + (1)*x**2 + (-1)*x**2)) + ((-' +
    '7)*x**1*y**1 + (2)*x**1*y**0 + (3)*x**0*y**0)/((1)*x**1*y**0 + (5)' +
    '*x**0*y**1)';
     Found: '(-28*x**6*y*z - 56*x**5*y**2*z**2 - 140*x**5*y**2*z - 280*x**4*y**' +
    '3*z**2 + 84*x**4*y*z + 168*x**3*y**2*z**2 + 420*x**3*y**2*z + 840*' +
    'x**2*y**3*z**2 - 63*x**2*y*z - 21*x**2*y + 6*x**2 - 126*x*y**2*z**' +
    '2 - 315*x*y**2*z + 9*x - 630*y**3*z**2)/(3*x**2 + 15*x*y)'),
    (Op: 'factor';
     Text: '((1)*x**1 + (2)*x**0 + (1)*x**0)**2/(((2)*x**3*y**1 + (-1)*x**0*y*' +
    '*3 + (1)*x**0*y**0)*((5)*x**1 + (1)*x**1 + (-2)*x**1)) + ((5)*x**0' +
    '*y**1*z**1 + (-2)*x**1*y**1*z**0 + (1)*x**0*y**0*z**0)/((1)*x**1*y' +
    '**0 + (1)*x**0*y**1)';
     Found: '-(16*x**5*y**2 - 40*x**4*y**2*z - 8*x**4*y - x**3 - 8*x**2*y**4 + ' +
    '7*x**2*y - 6*x**2 + 20*x*y**4*z + 4*x*y**3 - 20*x*y*z - 6*x*y - 13' +
    '*x - 9*y)/(4*x*(x + y)*(2*x**3*y - y**3 + 1))'),
    (Op: 'factor';
     Text: '((1)*x**0*y**0*z**1 + (2)*x**1*y**1*z**0 + (5)*x**1*y**1*z**0)**2*' +
    '((1)*x**0 + (1)*x**1 + (1)*x**1)*((-1)*x**1)**2/(((-2)*x**1*y**0 +' +
    ' (1)*x**1*y**0))';
     Found: '-x*(2*x + 1)*(7*x*y + z)**2'),
    (Op: 'cancel';
     Text: '((5)*x**0 + (2)*x**2)/(((2)*x**1)*((1)*x**2*y**1))';
     Found: '(2*x**2 + 5)/(2*x**3*y)'),
    (Op: 'factor';
     Text: '((-7)*x**1)*((-2)*x**1*y**1)**2*((5)*x**1)**2/(((5)*x**2*y**1 + (-' +
    '1)*x**2*y**2 + (2)*x**1*y**1)*((1)*x**1))';
     Found: '700*x**3*y/(x*y - 5*x - 2)'),
    (Op: 'factor';
     Text: '((1)*x**1*y**1 + (-7)*x**0*y**0)**2*((-2)*x**1*y**1)*((1)*x**0*y**' +
    '2*z**0 + (-2)*x**1*y**0*z**1 + (-2)*x**1*y**2*z**0)/(((-2)*x**0 + ' +
    '(1)*x**0 + (1)*x**1)*((-7)*x**0 + (1)*x**1 + (-1)*x**0))';
     Found: '2*x*y*(x*y - 7)**2*(2*x*y**2 + 2*x*z - y**2)/((x - 8)*(x - 1))'),
    (Op: 'cancel';
     Text: '((1)*x**0*y**1*z**0)**2/(((5)*x**3*y**1 + (3)*x**1*y**3 + (1)*x**1' +
    '*y**0))';
     Found: 'y**2/(5*x**3*y + 3*x*y**3 + x)'),
    (Op: 'factor';
     Text: '((1)*x**0*y**1 + (1)*x**1*y**1 + (2)*x**0*y**1)**2*((-1)*x**0 + (-' +
    '2)*x**0 + (1)*x**1)/(((5)*x**1 + (-7)*x**1)*((-1)*x**2 + (-1)*x**1' +
    ' + (2)*x**0)) + ((-1)*x**2 + (-7)*x**2 + (-7)*x**0)/((1)*x**1 + (1' +
    ')*x**0)';
     Found: '-(16*x**5 - x**4*y**2 + 16*x**4 - 4*x**3*y**2 - 18*x**3 + 6*x**2*y' +
    '**2 + 14*x**2 + 36*x*y**2 - 28*x + 27*y**2)/(2*x*(x - 1)*(x + 1)*(' +
    'x + 2))'),
    (Op: 'cancel';
     Text: '((-2)*x**1 + (1)*x**1 + (3)*x**1)/(((-1)*x**1)) + ((-2)*x**1*y**0*' +
    'z**0 + (1)*x**1*y**1*z**0)/((-2)*x**0*y**0*z**1 + (3)*x**1*y**1*z*' +
    '*0 + (1)*x**0*y**0*z**0)';
     Found: '(-5*x*y - 2*x + 4*z - 2)/(3*x*y - 2*z + 1)'),
    (Op: 'factor';
     Text: '((2)*x**1*y**1*z**0)**2/(((1)*x**1 + (5)*x**1))';
     Found: '2*x*y**2/3'),
    (Op: 'together';
     Text: '((1)*x**1 + (-7)*x**0)/(((1)*x**1 + (2)*x**2)) + ((5)*x**1*y**0 + ' +
    '(-2)*x**0*y**0 + (-7)*x**1*y**0)/((-1)*x**0 + (2)*x**0)';
     Found: '(-2*x**2*(2*x + 1) - 2*x*(2*x + 1) + x - 7)/(x*(2*x + 1))'),
    (Op: 'together';
     Text: '((5)*x**0 + (1)*x**1 + (-2)*x**2)**2*((5)*x**0*y**0 + (2)*x**0*y**' +
    '1 + (-7)*x**1*y**1)*((1)*x**0 + (5)*x**1)/(((-1)*x**1*y**1)*((-1)*' +
    'x**1))';
     Found: '(5*x + 1)*(-2*x**2 + x + 5)**2*(-7*x*y + 2*y + 5)/(x**2*y)'),
    (Op: 'factor';
     Text: '((1)*x**1*y**0 + (1)*x**0*y**1)/(((5)*x**0)*((5)*x**1*y**1 + (1)*x' +
    '**0*y**1)) + ((1)*x**0)/((-1)*x**0*y**1*z**3)';
     Found: '(x*z**3 - 25*x + y*z**3 - 5)/(5*y*z**3*(5*x + 1))'),
    (Op: 'cancel';
     Text: '((5)*x**0 + (1)*x**1 + (3)*x**0)/(((1)*x**1 + (1)*x**0 + (2)*x**0)' +
    ')';
     Found: '(x + 8)/(x + 3)'),
    (Op: 'factor';
     Text: '((-7)*x**1*y**2*z**3)**2/(((-1)*x**2 + (-1)*x**0 + (2)*x**0))';
     Found: '-49*x**2*y**4*z**6/((x - 1)*(x + 1))'),
    (Op: 'together';
     Text: '((-1)*x**0*y**0)/(((-2)*x**1*y**1 + (5)*x**1*y**0))';
     Found: '-1/(x*(5 - 2*y))'),
    (Op: 'factor';
     Text: '((-2)*x**2)**2*((3)*x**1*y**1 + (1)*x**1*y**2)/(((-7)*x**0*y**2*z*' +
    '*1 + (1)*x**1*y**1*z**0 + (5)*x**0*y**1*z**2)*((-2)*x**2*y**0*z**2' +
    ' + (1)*x**2*y**0*z**2 + (1)*x**1*y**0*z**1))';
     Found: '-4*x**4*(y + 3)/(z*(x*z - 1)*(x - 7*y*z + 5*z**2))'),
    (Op: 'factor';
     Text: '((1)*x**0*y**3*z**0)/(((2)*x**0 + (1)*x**0))';
     Found: 'y**3/3'),
    (Op: 'together';
     Text: '((-1)*x**1*y**1*z**3 + (5)*x**3*y**2*z**2 + (5)*x**1*y**1*z**1)*((' +
    '-2)*x**2*y**0*z**0)**2/(((-2)*x**0*y**1 + (1)*x**1*y**1)*((-2)*x**' +
    '0*y**1 + (1)*x**1*y**1)) + ((3)*x**0)/((1)*x**0*y**0 + (5)*x**1*y*' +
    '*1)';
     Found: '(4*x**5*z*(5*x*y + 1)*(5*x**2*y*z - z**2 + 5) + 3*y*(x - 2)**2)/(y' +
    '*(x - 2)**2*(5*x*y + 1))'),
    (Op: 'together';
     Text: '((-2)*x**1)*((-1)*x**2 + (1)*x**2)/(((1)*x**1*y**0*z**1 + (1)*x**0' +
    '*y**1*z**0)) + ((5)*x**2)/((5)*x**1*y**0)';
     Found: 'x'),
    (Op: 'factor';
     Text: '((3)*x**1 + (3)*x**1)*((3)*x**2*y**2 + (3)*x**2*y**0)/(((1)*x**2*y' +
    '**0))';
     Found: '18*x*(y**2 + 1)'),
    (Op: 'cancel';
     Text: '((-7)*x**0*y**0 + (1)*x**0*y**1 + (-7)*x**1*y**0)*((2)*x**0 + (1)*' +
    'x**2)**2/(((3)*x**1*y**1 + (1)*x**0*y**0 + (-7)*x**1*y**1))';
     Found: '(7*x**5 - x**4*y + 7*x**4 + 28*x**3 - 4*x**2*y + 28*x**2 + 28*x - ' +
    '4*y + 28)/(4*x*y - 1)'),
    (Op: 'together';
     Text: '((-1)*x**2 + (5)*x**2 + (-2)*x**3)/(((5)*x**2)*((1)*x**1 + (1)*x**' +
    '1))';
     Found: '(2 - x)/(5*x)'),
    (Op: 'cancel';
     Text: '((3)*x**1)*((-7)*x**1*y**1*z**2 + (5)*x**0*y**0*z**2 + (3)*x**2*y*' +
    '*2*z**0)*((1)*x**1*y**0*z**0 + (3)*x**1*y**1*z**1)/(((1)*x**0*y**0' +
    '*z**0))';
     Found: '27*x**4*y**3*z + 9*x**4*y**2 - 63*x**3*y**2*z**3 - 21*x**3*y*z**2 ' +
    '+ 45*x**2*y*z**3 + 15*x**2*z**2'),
    (Op: 'cancel';
     Text: '((2)*x**0 + (-7)*x**1)**2*((3)*x**1*y**0*z**0 + (-1)*x**1*y**1*z**' +
    '0 + (-7)*x**0*y**0*z**1)**2/(((-2)*x**1 + (1)*x**0 + (-2)*x**1)*((' +
    '-2)*x**1*y**2*z**1 + (3)*x**0*y**0*z**2)) + ((1)*x**0*y**2*z**0)/(' +
    '(1)*x**2*y**0 + (-2)*x**3*y**2 + (-7)*x**0*y**1)';
     Found: '(98*x**7*y**4 - 588*x**7*y**3 + 882*x**7*y**2 - 56*x**6*y**4 + 137' +
    '2*x**6*y**3*z + 336*x**6*y**3 - 4116*x**6*y**2*z - 553*x**6*y**2 +' +
    ' 294*x**6*y - 441*x**6 + 8*x**5*y**4 - 784*x**5*y**3*z - 48*x**5*y' +
    '**3 + 4802*x**5*y**2*z**2 + 2352*x**5*y**2*z + 100*x**5*y**2 - 686' +
    '*x**5*y*z - 168*x**5*y + 2058*x**5*z + 252*x**5 + 112*x**4*y**3*z ' +
    '+ 343*x**4*y**3 - 2744*x**4*y**2*z**2 - 336*x**4*y**2*z - 2062*x**' +
    '4*y**2 + 392*x**4*y*z + 3111*x**4*y - 2401*x**4*z**2 - 1176*x**4*z' +
    ' - 36*x**4 - 196*x**3*y**3 + 392*x**3*y**2*z**2 + 4802*x**3*y**2*z' +
    ' + 1176*x**3*y**2 - 14462*x**3*y*z - 1764*x**3*y + 1372*x**3*z**2 ' +
    '+ 168*x**3*z - 8*x**2*y**4*z + 28*x**2*y**3 - 2744*x**2*y**2*z - 1' +
    '68*x**2*y**2 + 16807*x**2*y*z**2 + 8232*x**2*y*z + 252*x**2*y - 19' +
    '6*x**2*z**2 + 2*x*y**4*z + 12*x*y**2*z**2 + 392*x*y**2*z - 9604*x*' +
    'y*z**2 - 1176*x*y*z - 3*y**2*z**2 + 1372*y*z**2)/(16*x**5*y**4*z -' +
    ' 4*x**4*y**4*z - 24*x**4*y**2*z**2 - 8*x**4*y**2*z + 6*x**3*y**2*z' +
    '**2 + 2*x**3*y**2*z + 12*x**3*z**2 + 56*x**2*y**3*z - 3*x**2*z**2 ' +
    '- 14*x*y**3*z - 84*x*y*z**2 + 21*y*z**2)'),
    (Op: 'factor';
     Text: '((1)*x**1*y**1 + (1)*x**0*y**1 + (2)*x**0*y**1)*((-1)*x**3*y**1*z*' +
    '*0)**2*((2)*x**1)/(((-7)*x**2*y**0*z**0 + (-1)*x**2*y**1*z**2 + (5' +
    ')*x**2*y**0*z**2))';
     Found: '-2*x**5*y**3*(x + 3)/(y*z**2 - 5*z**2 + 7)'),
    (Op: 'factor';
     Text: '((1)*x**0*y**0*z**0)*((1)*x**0)**2*((-7)*x**1 + (1)*x**2)/(((-1)*x' +
    '**0*y**0*z**1))';
     Found: '-x*(x - 7)/z'),
    (Op: 'factor';
     Text: '((2)*x**0*y**2*z**0 + (-7)*x**1*y**0*z**0)*((5)*x**1 + (2)*x**1 + ' +
    '(-1)*x**0)*((1)*x**0)/(((1)*x**1*y**0 + (1)*x**1*y**0)) + ((1)*x**' +
    '1*y**0 + (2)*x**1*y**0)/((1)*x**0*y**0)';
     Found: '-(43*x**2 - 14*x*y**2 - 7*x + 2*y**2)/(2*x)'),
    (Op: 'together';
     Text: '((-2)*x**2*y**1*z**0 + (1)*x**0*y**0*z**3)**2*((1)*x**2 + (1)*x**2' +
    ' + (-7)*x**2)/(((2)*x**0*y**3*z**3 + (1)*x**3*y**3*z**1 + (-2)*x**' +
    '2*y**1*z**3)) + ((1)*x**0*y**1)/((-2)*x**0 + (1)*x**0 + (3)*x**0)';
     Found: '(-10*x**2*(-2*x**2*y + z**3)**2 + y**2*z*(x**3*y**2 - 2*x**2*z**2 ' +
    '+ 2*y**2*z**2))/(2*y*z*(x**3*y**2 - 2*x**2*z**2 + 2*y**2*z**2))'),
    (Op: 'together';
     Text: '((2)*x**0)**2*((1)*x**0*y**1*z**0 + (-7)*x**0*y**0*z**0)**2*((-2)*' +
    'x**1*y**3*z**2 + (3)*x**1*y**3*z**1)/(((-2)*x**2*y**2*z**3 + (-2)*' +
    'x**3*y**2*z**2 + (3)*x**0*y**2*z**0)*((-2)*x**0*y**0*z**1)) + ((5)' +
    '*x**1)/((-2)*x**1*y**0 + (3)*x**1*y**1)';
     Found: '(-10*x**3*z**2 - 10*x**2*z**3 - 2*x*y*(3 - 2*z)*(y - 7)**2*(3*y - ' +
    '2) + 15)/((3*y - 2)*(-2*x**3*z**2 - 2*x**2*z**3 + 3))'),
    (Op: 'factor';
     Text: '((5)*x**0*y**0*z**2)**2*((-1)*x**1*y**1)*((5)*x**0*y**0 + (-7)*x**' +
    '0*y**1)/(((-2)*x**0*y**1*z**0 + (3)*x**1*y**0*z**1 + (1)*x**0*y**1' +
    '*z**0)*((1)*x**2*y**0*z**1 + (-7)*x**1*y**2*z**2))';
     Found: '25*y*z**3*(7*y - 5)/((x - 7*y**2*z)*(3*x*z - y))'),
    (Op: 'factor';
     Text: '((-1)*x**1 + (3)*x**0)**2*((2)*x**1*y**1*z**1)**2*((1)*x**0 + (-7)' +
    '*x**0 + (-1)*x**0)/(((2)*x**0)*((-2)*x**1*y**1)) + ((2)*x**0*y**1*' +
    'z**1 + (-1)*x**0*y**2*z**2 + (1)*x**1*y**0*z**1)/((1)*x**0)';
     Found: 'z*(7*x**3*y*z - 42*x**2*y*z + 63*x*y*z + x - y**2*z + 2*y)'),
    (Op: 'together';
     Text: '((1)*x**1*y**1*z**0 + (1)*x**0*y**0*z**0 + (2)*x**0*y**0*z**0)**2/' +
    '(((2)*x**0 + (1)*x**0)*((-2)*x**1*y**2 + (1)*x**2*y**1 + (5)*x**2*' +
    'y**0)) + ((2)*x**1*y**0*z**0 + (3)*x**1*y**0*z**0)/((1)*x**2*y**0*' +
    'z**0)';
     Found: '(15*x*y + 75*x - 30*y**2 + (x*y + 3)**2)/(3*x*(x*y + 5*x - 2*y**2)' +
    ')'),
    (Op: 'factor';
     Text: '((3)*x**1*y**2 + (3)*x**2*y**2 + (2)*x**2*y**2)*((-1)*x**1*y**0)**' +
    '2*((-7)*x**2*y**2 + (-2)*x**1*y**1)**2/(((3)*x**0*y**0 + (1)*x**2*' +
    'y**0)*((2)*x**1 + (-2)*x**2 + (-1)*x**1))';
     Found: '-x**4*y**4*(5*x + 3)*(7*x*y + 2)**2/((2*x - 1)*(x**2 + 3))'),
    (Op: 'factor';
     Text: '((-2)*x**0*y**2)**2*((2)*x**0*y**0*z**0 + (-2)*x**1*y**0*z**0)*((-' +
    '7)*x**0 + (-1)*x**0)**2/(((-1)*x**1*y**1)*((-1)*x**0*y**0))';
     Found: '-512*y**3*(x - 1)/x'),
    (Op: 'cancel';
     Text: '((5)*x**0*y**0 + (1)*x**0*y**0 + (1)*x**1*y**1)*((-7)*x**1*y**0*z*' +
    '*1 + (1)*x**1*y**0*z**0)*((2)*x**1)/(((3)*x**3*y**1 + (1)*x**0*y**' +
    '0 + (1)*x**2*y**0)*((2)*x**2*y**0*z**2 + (-2)*x**0*y**1*z**2 + (-1' +
    ')*x**1*y**1*z**2)) + ((1)*x**1 + (-1)*x**1)/((-2)*x**1*y**1*z**1)';
     Found: '(-14*x**3*y*z + 2*x**3*y - 84*x**2*z + 12*x**2)/(6*x**5*y*z**2 - 3' +
    '*x**4*y**2*z**2 + 2*x**4*z**2 - 6*x**3*y**2*z**2 - x**3*y*z**2 - 2' +
    '*x**2*y*z**2 + 2*x**2*z**2 - x*y*z**2 - 2*y*z**2)'),
    (Op: 'together';
     Text: '((-7)*x**1)**2*((-7)*x**1 + (1)*x**1)*((2)*x**2*y**0*z**1)**2/(((1' +
    ')*x**0 + (5)*x**1)*((5)*x**0 + (1)*x**2 + (1)*x**0)) + ((1)*x**2 +' +
    ' (1)*x**1 + (3)*x**2)/((1)*x**1)';
     Found: '(-1176*x**7*z**2 + (4*x + 1)*(5*x + 1)*(x**2 + 6))/((5*x + 1)*(x**' +
    '2 + 6))'),
    (Op: 'cancel';
     Text: '((5)*x**1)*((-7)*x**0)**2/(((-2)*x**0*y**1))';
     Found: '-245*x/(2*y)'),
    (Op: 'together';
     Text: '((1)*x**1 + (1)*x**0 + (2)*x**0)**2*((2)*x**0*y**1*z**0 + (1)*x**1' +
    '*y**0*z**1)**2/(((3)*x**1*y**0))';
     Found: '(x + 3)**2*(x*z + 2*y)**2/(3*x)'),
    (Op: 'together';
     Text: '((1)*x**1*y**0*z**0)**2*((1)*x**1 + (-1)*x**1 + (-2)*x**0)*((3)*x*' +
    '*0*y**0 + (2)*x**1*y**1 + (3)*x**1*y**0)**2/(((-7)*x**0*y**0)) + (' +
    '(-7)*x**3*y**3)/((-7)*x**1 + (5)*x**1)';
     Found: 'x**2*(49*y**3 + 4*(2*x*y + 3*x + 3)**2)/14'),
    (Op: 'factor';
     Text: '((-7)*x**1*y**1)**2/(((1)*x**1)*((-7)*x**0 + (1)*x**2 + (1)*x**1))' +
    ' + ((-1)*x**1*y**1*z**0 + (1)*x**1*y**0*z**0)/((-1)*x**1)';
     Found: '(x**2*y - x**2 + 49*x*y**2 + x*y - x - 7*y + 7)/(x**2 + x - 7)'),
    (Op: 'cancel';
     Text: '((5)*x**1*y**2 + (1)*x**2*y**2)/(((1)*x**0*y**1 + (2)*x**0*y**1 + ' +
    '(2)*x**1*y**1))';
     Found: '(x**2*y + 5*x*y)/(2*x + 3)'),
    (Op: 'factor';
     Text: '((3)*x**1*y**0 + (-1)*x**0*y**0)*((1)*x**2*y**0*z**1)**2*((-7)*x**' +
    '0*y**1 + (-1)*x**0*y**1 + (2)*x**0*y**0)/(((5)*x**0 + (5)*x**0 + (' +
    '3)*x**0)*((-1)*x**1 + (3)*x**0)) + ((-2)*x**2*y**3 + (5)*x**1*y**0' +
    ' + (5)*x**2*y**0)/((5)*x**0 + (1)*x**0)';
     Found: 'x*(144*x**4*y*z**2 - 36*x**4*z**2 - 48*x**3*y*z**2 + 12*x**3*z**2 ' +
    '- 26*x**2*y**3 + 65*x**2 + 78*x*y**3 - 130*x - 195)/(78*(x - 3))'),
    (Op: 'together';
     Text: '((3)*x**2 + (3)*x**2)/(((2)*x**1 + (1)*x**0 + (1)*x**1)*((2)*x**2*' +
    'y**0*z**2 + (3)*x**2*y**0*z**0)) + ((2)*x**0*y**0*z**1 + (2)*x**0*' +
    'y**0*z**0 + (-2)*x**1*y**1*z**0)/((1)*x**1)';
     Found: '2*(3*x + (3*x + 1)*(2*z**2 + 3)*(-x*y + z + 1))/(x*(3*x + 1)*(2*z*' +
    '*2 + 3))'),
    (Op: 'factor';
     Text: '((1)*x**1 + (-1)*x**2 + (-1)*x**2)*((2)*x**0 + (-1)*x**0)/(((-7)*x' +
    '**1*y**3 + (1)*x**2*y**0 + (-2)*x**1*y**1))';
     Found: '-(2*x - 1)/(x - 7*y**3 - 2*y)'),
    (Op: 'cancel';
     Text: '((1)*x**0*y**0*z**0 + (-1)*x**1*y**1*z**0 + (-2)*x**0*y**0*z**0)/(' +
    '((-1)*x**1*y**0*z**1))';
     Found: '(x*y + 1)/(x*z)'),
    (Op: 'factor';
     Text: '((1)*x**2*y**0 + (1)*x**2*y**2 + (1)*x**2*y**0)*((-1)*x**1*y**0 + ' +
    '(5)*x**1*y**1)**2*((-1)*x**1 + (5)*x**0)**2/(((5)*x**2*y**1*z**0 +' +
    ' (1)*x**1*y**0*z**2))';
     Found: 'x**3*(x - 5)**2*(5*y - 1)**2*(y**2 + 2)/(5*x*y + z**2)'),
    (Op: 'together';
     Text: '((3)*x**3)/(((1)*x**0*y**2*z**0)) + ((1)*x**0*y**0*z**1 + (-2)*x**' +
    '0*y**0*z**1 + (2)*x**1*y**1*z**0)/((-1)*x**3 + (-7)*x**1 + (-1)*x*' +
    '*0)';
     Found: '(3*x**3*(-x**3 - 7*x - 1) + y**2*(2*x*y - z))/(y**2*(-x**3 - 7*x -' +
    ' 1))'),
    (Op: 'factor';
     Text: '((1)*x**0*y**1 + (2)*x**1*y**0)*((-1)*x**1 + (5)*x**2 + (5)*x**0)*' +
    '*2/(((-7)*x**1*y**0 + (-1)*x**1*y**1 + (-1)*x**1*y**0)*((5)*x**2*y' +
    '**1 + (-1)*x**2*y**1))';
     Found: '-(2*x + y)*(5*x**2 - x + 5)**2/(4*x**3*y*(y + 8))'),
    (Op: 'together';
     Text: '((-7)*x**1)*((-7)*x**1)**2*((1)*x**1)/(((1)*x**1 + (2)*x**0)*((2)*' +
    'x**1*y**2*z**3 + (1)*x**0*y**2*z**2 + (-7)*x**2*y**3*z**0)) + ((5)' +
    '*x**0)/((3)*x**0*y**1*z**0 + (5)*x**1*y**1*z**0 + (2)*x**0*y**1*z*' +
    '*0)';
     Found: '(-343*x**4*(x + 1) + y*(x + 2)*(-7*x**2*y + 2*x*z**3 + z**2))/(y**' +
    '2*(x + 1)*(x + 2)*(-7*x**2*y + 2*x*z**3 + z**2))'),
    (Op: 'cancel';
     Text: '((3)*x**2*y**2*z**2 + (-1)*x**3*y**1*z**2 + (5)*x**2*y**1*z**2)**2' +
    '/(((1)*x**0*y**1 + (1)*x**1*y**0))';
     Found: '(x**6*y**2*z**4 - 6*x**5*y**3*z**4 - 10*x**5*y**2*z**4 + 9*x**4*y*' +
    '*4*z**4 + 30*x**4*y**3*z**4 + 25*x**4*y**2*z**4)/(x + y)'),
    (Op: 'cancel';
     Text: '((-1)*x**2*y**1*z**0)*((-2)*x**0 + (3)*x**1)*((1)*x**0 + (-2)*x**1' +
    ')/(((1)*x**0*y**2*z**2 + (3)*x**1*y**0*z**0)*((-2)*x**0 + (2)*x**1' +
    '))';
     Found: '(6*x**4*y - 7*x**3*y + 2*x**2*y)/(6*x**2 + 2*x*y**2*z**2 - 6*x - 2' +
    '*y**2*z**2)'),
    (Op: 'factor';
     Text: '((5)*x**0 + (1)*x**1)*((1)*x**2*y**2 + (1)*x**1*y**1)/(((-1)*x**0*' +
    'y**1 + (2)*x**1*y**0)*((3)*x**1*y**2 + (-1)*x**1*y**0))';
     Found: 'y*(x + 5)*(x*y + 1)/((2*x - y)*(3*y**2 - 1))'),
    (Op: 'cancel';
     Text: '((1)*x**1)*((-1)*x**1*y**1)*((5)*x**1*y**0*z**0 + (-1)*x**0*y**0*z' +
    '**1 + (2)*x**1*y**0*z**1)/(((1)*x**1*y**0 + (-7)*x**0*y**1)*((1)*x' +
    '**0*y**1)) + ((-1)*x**1)/((5)*x**3)';
     Found: '(-10*x**5*z - 25*x**5 + 5*x**4*z - x + 7*y)/(5*x**3 - 35*x**2*y)'),
    (Op: 'cancel';
     Text: '((-2)*x**0*y**0*z**1)*((3)*x**1*y**2)/(((2)*x**2 + (-2)*x**1))';
     Found: '-3*y**2*z/(x - 1)'),
    (Op: 'factor';
     Text: '((-1)*x**2*y**2*z**1)*((5)*x**3 + (3)*x**0)*((-7)*x**1)/(((1)*x**1' +
    '*y**1))';
     Found: '7*x**2*y*z*(5*x**3 + 3)'),
    (Op: 'together';
     Text: '((3)*x**2 + (1)*x**3)/(((-7)*x**1*y**0*z**1)*((2)*x**2 + (1)*x**1 ' +
    '+ (-2)*x**1))';
     Found: '-(x + 3)/(7*z*(2*x - 1))'),
    (Op: 'cancel';
     Text: '((1)*x**0 + (-2)*x**1)**2/(((3)*x**3*y**2*z**2 + (1)*x**2*y**0*z**' +
    '2)*((2)*x**1 + (1)*x**0))';
     Found: '(4*x**2 - 4*x + 1)/(6*x**4*y**2*z**2 + 3*x**3*y**2*z**2 + 2*x**3*z' +
    '**2 + x**2*z**2)'),
    (Op: 'factor';
     Text: '((-7)*x**1)/(((-2)*x**1*y**1 + (5)*x**0*y**1 + (-2)*x**1*y**0))';
     Found: '7*x/(2*x*y + 2*x - 5*y)'),
    (Op: 'cancel';
     Text: '((1)*x**2*y**2)*((-1)*x**0*y**0 + (2)*x**1*y**0)**2/(((5)*x**2))';
     Found: '4*x**2*y**2/5 - 4*x*y**2/5 + y**2/5'),
    (Op: 'factor';
     Text: '((-1)*x**1 + (1)*x**1)*((3)*x**1*y**1*z**1 + (-2)*x**1*y**1*z**0)/' +
    '(((-1)*x**0*y**0*z**1)*((1)*x**1*y**0))';
     Found: '0'),
    (Op: 'factor';
     Text: '((1)*x**1*y**2*z**1 + (-7)*x**0*y**1*z**0 + (5)*x**0*y**3*z**3)*((' +
    '-7)*x**1 + (1)*x**1 + (2)*x**0)**2/(((1)*x**1 + (3)*x**0)) + ((1)*' +
    'x**1*y**1*z**1 + (1)*x**0*y**1*z**1)/((-2)*x**0 + (3)*x**1 + (5)*x' +
    '**0)';
     Found: 'y*(108*x**3*y*z + 540*x**2*y**2*z**3 - 72*x**2*y*z - 756*x**2 - 36' +
    '0*x*y**2*z**3 + 12*x*y*z + x*z + 504*x + 60*y**2*z**3 + 3*z - 84)/' +
    '(3*(x + 3))'),
    (Op: 'factor';
     Text: '((1)*x**1 + (-1)*x**1)**2*((1)*x**0 + (-2)*x**2 + (-1)*x**0)*((3)*' +
    'x**0*y**0*z**0 + (2)*x**1*y**0*z**0)**2/(((5)*x**1 + (3)*x**2 + (2' +
    ')*x**0))';
     Found: '0'),
    (Op: 'cancel';
     Text: '((2)*x**0 + (5)*x**2 + (3)*x**0)*((5)*x**3 + (1)*x**2)*((1)*x**0)*' +
    '*2/(((3)*x**1)*((1)*x**3 + (1)*x**1))';
     Found: '25*x/3 + 5/3'),
    (Op: 'together';
     Text: '((3)*x**1 + (2)*x**1)*((-2)*x**0*y**0*z**1 + (3)*x**1*y**0*z**2)*(' +
    '(5)*x**1*y**2*z**3 + (1)*x**3*y**2*z**0)/(((1)*x**0 + (3)*x**2 + (' +
    '-2)*x**0))';
     Found: '5*x**2*y**2*z*(x**2 + 5*z**3)*(3*x*z - 2)/(3*x**2 - 1)'),
    (Op: 'together';
     Text: '((-1)*x**0 + (-7)*x**1)**2*((-2)*x**0*y**0*z**1)/(((1)*x**0 + (-7)' +
    '*x**2 + (-2)*x**1)*((2)*x**2 + (1)*x**2 + (3)*x**0))';
     Found: '-2*z*(-7*x - 1)**2/(3*(x**2 + 1)*(-7*x**2 - 2*x + 1))'),
    (Op: 'cancel';
     Text: '((5)*x**0 + (-2)*x**1 + (-1)*x**0)/(((1)*x**0*y**1)*((1)*x**1*y**1' +
    ')) + ((1)*x**0 + (5)*x**3)/((3)*x**1 + (1)*x**0 + (2)*x**0)';
     Found: '(5*x**4*y**2 - 6*x**2 + x*y**2 + 6*x + 12)/(3*x**2*y**2 + 3*x*y**2' +
    ')'),
    (Op: 'together';
     Text: '((-1)*x**3)**2/(((1)*x**0*y**0 + (-2)*x**2*y**2 + (5)*x**0*y**2))';
     Found: 'x**6/(-2*x**2*y**2 + 5*y**2 + 1)'),
    (Op: 'factor';
     Text: '((-1)*x**0 + (1)*x**1 + (-2)*x**0)/(((5)*x**1 + (-1)*x**1)*((-2)*x' +
    '**1*y**0 + (-2)*x**1*y**0)) + ((1)*x**1*y**1 + (5)*x**1*y**1 + (-1' +
    ')*x**0*y**0)/((-2)*x**2*y**0*z**1)';
     Found: '-(48*x*y + x*z - 3*z - 8)/(16*x**2*z)'),
    (Op: 'together';
     Text: '((-7)*x**1 + (1)*x**0 + (5)*x**1)**2*((-1)*x**0 + (2)*x**1 + (2)*x' +
    '**0)**2/(((5)*x**1*y**0 + (-7)*x**0*y**0)*((-2)*x**1 + (-2)*x**1))';
     Found: '-(1 - 2*x)**2*(2*x + 1)**2/(4*x*(5*x - 7))'),
    (Op: 'together';
     Text: '((-2)*x**0*y**1*z**0 + (1)*x**1*y**1*z**1)*((-7)*x**0*y**0 + (3)*x' +
    '**0*y**0)*((3)*x**0*y**2*z**0)/(((1)*x**1*y**1*z**1 + (2)*x**3*y**' +
    '0*z**1))';
     Found: '12*y**3*(-x*z + 2)/(x*z*(2*x**2 + y))'),
    (Op: 'cancel';
     Text: '((-2)*x**1*y**1*z**1)/(((5)*x**0*y**0 + (-2)*x**0*y**0 + (1)*x**0*' +
    'y**0)*((1)*x**2 + (3)*x**2))';
     Found: '-y*z/(8*x)'),
    (Op: 'factor';
     Text: '((2)*x**3)**2/(((1)*x**1*y**1*z**1)) + ((1)*x**0*y**0*z**0)/((3)*x' +
    '**2*y**0 + (-7)*x**2*y**1 + (1)*x**2*y**0)';
     Found: '(28*x**7*y - 16*x**7 - y*z)/(x**2*y*z*(7*y - 4))'),
    (Op: 'together';
     Text: '((2)*x**3*y**0 + (2)*x**2*y**0 + (1)*x**0*y**3)/(((-7)*x**2*y**0*z' +
    '**2 + (-2)*x**3*y**3*z**2 + (3)*x**1*y**3*z**0)*((1)*x**0))';
     Found: '(2*x**3 + 2*x**2 + y**3)/(x*(-2*x**2*y**3*z**2 - 7*x*z**2 + 3*y**3' +
    '))'),
    (Op: 'cancel';
     Text: '((3)*x**2)*((-1)*x**0 + (-1)*x**1 + (1)*x**0)**2/(((3)*x**0*y**0 +' +
    ' (1)*x**1*y**1)*((-7)*x**0*y**1*z**0 + (5)*x**1*y**0*z**0 + (3)*x*' +
    '*2*y**2*z**1)) + ((-7)*x**0*y**0*z**1 + (1)*x**0*y**1*z**1)/((5)*x' +
    '**3*y**3*z**3 + (-2)*x**1*y**3*z**0)';
     Found: '(15*x**7*y**3*z**3 - 6*x**5*y**3 + 3*x**3*y**4*z**2 - 21*x**3*y**3' +
    '*z**2 + 9*x**2*y**3*z**2 - 63*x**2*y**2*z**2 + 5*x**2*y**2*z - 35*' +
    'x**2*y*z - 7*x*y**3*z + 49*x*y**2*z + 15*x*y*z - 105*x*z - 21*y**2' +
    '*z + 147*y*z)/(15*x**6*y**6*z**4 + 45*x**5*y**5*z**4 + 25*x**5*y**' +
    '4*z**3 - 6*x**4*y**6*z - 35*x**4*y**5*z**3 + 75*x**4*y**3*z**3 - 1' +
    '8*x**3*y**5*z - 105*x**3*y**4*z**3 - 10*x**3*y**4 + 14*x**2*y**5 -' +
    ' 30*x**2*y**3 + 42*x*y**4)'),
    (Op: 'together';
     Text: '((2)*x**1)/(((1)*x**0*y**0*z**0 + (-2)*x**1*y**1*z**0 + (2)*x**1*y' +
    '**1*z**1)*((-7)*x**0*y**0 + (3)*x**3*y**2))';
     Found: '2*x/((3*x**3*y**2 - 7)*(2*x*y*z - 2*x*y + 1))'),
    (Op: 'cancel';
     Text: '((3)*x**1 + (-1)*x**0 + (-2)*x**0)*((5)*x**1*y**0*z**0 + (2)*x**1*' +
    'y**1*z**0)**2/(((-2)*x**1 + (1)*x**0 + (3)*x**1)*((1)*x**0*y**1*z*' +
    '*1)) + ((1)*x**0*y**1*z**1 + (1)*x**2*y**0*z**2 + (-1)*x**1*y**2*z' +
    '**2)/((1)*x**1*y**1 + (3)*x**1*y**1)';
     Found: '(48*x**4*y**2 + 240*x**4*y + 300*x**4 - 48*x**3*y**2 - 240*x**3*y ' +
    '+ x**3*z**3 - 300*x**3 - x**2*y**2*z**3 + x**2*z**3 - x*y**2*z**3 ' +
    '+ x*y*z**2 + y*z**2)/(4*x**2*y*z + 4*x*y*z)'),
    (Op: 'together';
     Text: '((2)*x**0)**2/(((-2)*x**1*y**1*z**1 + (1)*x**0*y**0*z**1))';
     Found: '4/(z*(-2*x*y + 1))'),
    (Op: 'together';
     Text: '((5)*x**0*y**1*z**0)**2*((1)*x**0)*((1)*x**3*y**1*z**1 + (1)*x**0*' +
    'y**3*z**0)/(((5)*x**0*y**1*z**1 + (1)*x**1*y**1*z**0 + (3)*x**1*y*' +
    '*1*z**0))';
     Found: '25*y**2*(x**3*z + y**2)/(4*x + 5*z)'),
    (Op: 'cancel';
     Text: '((1)*x**0*y**1 + (3)*x**0*y**1)*((2)*x**2 + (-2)*x**0 + (-7)*x**2)' +
    '**2/(((-1)*x**0*y**1 + (3)*x**1*y**1))';
     Found: '(100*x**4 + 80*x**2 + 16)/(3*x - 1)'),
    (Op: 'factor';
     Text: '((1)*x**1)*((5)*x**0 + (1)*x**0)**2*((-1)*x**3*y**0 + (-2)*x**0*y*' +
    '*2)**2/(((-1)*x**2 + (1)*x**1 + (-1)*x**0)*((5)*x**1*y**1*z**1 + (' +
    '1)*x**1*y**0*z**0 + (-7)*x**1*y**1*z**1)) + ((5)*x**2 + (-7)*x**1 ' +
    '+ (1)*x**2)/((-2)*x**0 + (1)*x**0)';
     Found: '(36*x**6 - 12*x**4*y*z + 6*x**4 + 144*x**3*y**2 + 26*x**3*y*z - 13' +
    '*x**3 - 26*x**2*y*z + 13*x**2 + 14*x*y*z - 7*x + 144*y**4)/((2*y*z' +
    ' - 1)*(x**2 - x + 1))'),
    (Op: 'factor';
     Text: '((3)*x**0)*((5)*x**2*y**3*z**3 + (-7)*x**2*y**0*z**0 + (1)*x**1*y*' +
    '*0*z**1)**2*((2)*x**2*y**2*z**0 + (-7)*x**2*y**2*z**2)/(((3)*x**2*' +
    'y**0))';
     Found: '-x**2*y**2*(7*z**2 - 2)*(5*x*y**3*z**3 - 7*x + z)**2'),
    (Op: 'cancel';
     Text: '((1)*x**1)*((2)*x**3 + (1)*x**0 + (-1)*x**1)**2/(((-7)*x**1)*((1)*' +
    'x**0)) + ((1)*x**1 + (-7)*x**0 + (2)*x**0)/((1)*x**0*y**1*z**0 + (' +
    '1)*x**1*y**0*z**0)';
     Found: '(-4*x**7 - 4*x**6*y + 4*x**5 + 4*x**4*y - 4*x**4 - 4*x**3*y - x**3' +
    ' - x**2*y + 2*x**2 + 2*x*y + 6*x - y - 35)/(7*x + 7*y)'),
    (Op: 'factor';
     Text: '((-7)*x**1*y**0 + (1)*x**0*y**0)*((1)*x**0 + (-7)*x**1)**2*((-1)*x' +
    '**1)/(((-2)*x**1)*((1)*x**0 + (1)*x**0 + (-7)*x**1)) + ((1)*x**1*y' +
    '**2)/((1)*x**1*y**0)';
     Found: '(343*x**3 - 147*x**2 + 14*x*y**2 + 21*x - 4*y**2 - 1)/(2*(7*x - 2)' +
    ')'),
    (Op: 'together';
     Text: '((-7)*x**2 + (1)*x**2 + (3)*x**1)*((1)*x**0*y**0 + (1)*x**0*y**1)/' +
    '(((-7)*x**1 + (2)*x**0 + (5)*x**1))';
     Found: '3*x*(1 - 2*x)*(y + 1)/(2*(1 - x))'),
    (Op: 'cancel';
     Text: '((1)*x**0*y**0 + (-7)*x**1*y**0)/(((-2)*x**0*y**1*z**0 + (2)*x**2*' +
    'y**1*z**2)*((3)*x**0 + (1)*x**1))';
     Found: '(1 - 7*x)/(2*x**3*y*z**2 + 6*x**2*y*z**2 - 2*x*y - 6*y)'),
    (Op: 'factor';
     Text: '((2)*x**0*y**1 + (3)*x**1*y**0 + (1)*x**2*y**0)*((1)*x**0*y**0*z**' +
    '1 + (-2)*x**1*y**1*z**0 + (2)*x**0*y**1*z**0)/(((1)*x**1*y**0*z**0' +
    ')*((-7)*x**0 + (1)*x**1))';
     Found: '-(x**2 + 3*x + 2*y)*(2*x*y - 2*y - z)/(x*(x - 7))'),
    (Op: 'factor';
     Text: '((-1)*x**3 + (-7)*x**2 + (1)*x**0)/(((1)*x**1)) + ((1)*x**3*y**0*z' +
    '**1)/((-1)*x**1*y**2)';
     Found: '-(x**3*y**2 + x**3*z + 7*x**2*y**2 - y**2)/(x*y**2)'),
    (Op: 'together';
     Text: '((-1)*x**1 + (1)*x**0)**2/(((2)*x**1 + (-7)*x**2)) + ((2)*x**1 + (' +
    '1)*x**2 + (1)*x**0)/((-2)*x**2*y**3*z**0 + (1)*x**2*y**3*z**0)';
     Found: '(x*y**3*(1 - x)**2 - (2 - 7*x)*(x**2 + 2*x + 1))/(x**2*y**3*(2 - 7' +
    '*x))'),
    (Op: 'cancel';
     Text: '((1)*x**0*y**0 + (2)*x**0*y**1)*((-7)*x**0)/(((5)*x**1*y**1*z**0))';
     Found: '(-14*y - 7)/(5*x*y)'),
    (Op: 'factor';
     Text: '((3)*x**2*y**2*z**1)/(((-7)*x**1)*((1)*x**1*y**0))';
     Found: '-3*y**2*z/7'),
    (Op: 'cancel';
     Text: '((2)*x**1*y**0*z**0 + (-2)*x**1*y**1*z**1)/(((-1)*x**1))';
     Found: '2*y*z - 2'),
    (Op: 'together';
     Text: '((1)*x**1)**2*((2)*x**0*y**1)/(((5)*x**0*y**1*z**0 + (1)*x**1*y**0' +
    '*z**1)*((3)*x**0 + (-2)*x**0 + (-1)*x**1)) + ((2)*x**1*y**1 + (1)*' +
    'x**2*y**0)/((-1)*x**0)';
     Found: 'x*(2*x*y - x*(1 - x)*(x*z + 5*y) - 2*y*(1 - x)*(x*z + 5*y))/((1 - ' +
    'x)*(x*z + 5*y))'),
    (Op: 'together';
     Text: '((-7)*x**1*y**0*z**2 + (2)*x**0*y**2*z**0)*((1)*x**0 + (1)*x**1 + ' +
    '(3)*x**0)**2/(((-1)*x**3*y**3*z**3 + (5)*x**0*y**2*z**0)*((1)*x**0' +
    '*y**1 + (1)*x**0*y**1 + (5)*x**1*y**0))';
     Found: '(x + 4)**2*(-7*x*z**2 + 2*y**2)/(y**2*(5*x + 2*y)*(-x**3*y*z**3 + ' +
    '5))'),
    (Op: 'cancel';
     Text: '((1)*x**1*y**1*z**1 + (1)*x**1*y**1*z**1)/(((-7)*x**0 + (-1)*x**0 ' +
    '+ (3)*x**0)) + ((-2)*x**2*y**0*z**0 + (1)*x**2*y**0*z**2)/((-2)*x*' +
    '*2*y**3*z**3)';
     Found: '(-4*x*y**4*z**4 - 5*z**2 + 10)/(10*y**3*z**3)'),
    (Op: 'factor';
     Text: '((2)*x**2*y**2)*((5)*x**0 + (-7)*x**0 + (1)*x**1)/(((1)*x**0*y**1 ' +
    '+ (1)*x**1*y**0 + (5)*x**1*y**0)*((5)*x**0 + (-1)*x**1))';
     Found: '-2*x**2*y**2*(x - 2)/((x - 5)*(6*x + y))'),
    (Op: 'factor';
     Text: '((5)*x**0 + (1)*x**1)*((2)*x**1*y**2*z**2 + (1)*x**1*y**0*z**2)**2' +
    '*((-1)*x**1 + (1)*x**1)/(((-7)*x**1 + (1)*x**0)*((2)*x**1))';
     Found: '0'),
    (Op: 'factor';
     Text: '((1)*x**0*y**1 + (5)*x**0*y**0)/(((3)*x**0*y**0 + (-2)*x**1*y**1 +' +
    ' (1)*x**0*y**1))';
     Found: '-(y + 5)/(2*x*y - y - 3)'),
    (Op: 'together';
     Text: '((-1)*x**0 + (1)*x**0)/(((-7)*x**2 + (3)*x**0)) + ((3)*x**1 + (-1)' +
    '*x**1 + (-1)*x**0)/((1)*x**1*y**0*z**1 + (2)*x**1*y**1*z**1 + (1)*' +
    'x**1*y**0*z**1)';
     Found: '(2*x - 1)/(2*x*z*(y + 1))'),
    (Op: 'factor';
     Text: '((3)*x**1*y**0*z**0 + (2)*x**1*y**1*z**1)**2/(((1)*x**1)) + ((-7)*' +
    'x**1*y**0 + (2)*x**0*y**1)/((-7)*x**1 + (3)*x**0 + (3)*x**1)';
     Found: '2*(8*x**2*y**2*z**2 + 24*x**2*y*z + 18*x**2 - 6*x*y**2*z**2 - 18*x' +
    '*y*z - 10*x - y)/(4*x - 3)'),
    (Op: 'factor';
     Text: '((2)*x**0 + (-7)*x**1)/(((-7)*x**2)*((1)*x**1 + (3)*x**0))';
     Found: '(7*x - 2)/(7*x**2*(x + 3))'),
    (Op: 'cancel';
     Text: '((1)*x**0 + (1)*x**0)/(((-2)*x**0 + (1)*x**1 + (5)*x**1))';
     Found: '1/(3*x - 1)'),
    (Op: 'cancel';
     Text: '((1)*x**2 + (1)*x**2)**2/(((1)*x**1 + (1)*x**1 + (5)*x**0))';
     Found: '4*x**4/(2*x + 5)'),
    (Op: 'together';
     Text: '((1)*x**1)*((-1)*x**1 + (3)*x**0 + (5)*x**0)/(((5)*x**0))';
     Found: 'x*(8 - x)/5'),
    (Op: 'together';
     Text: '((1)*x**1*y**1 + (3)*x**0*y**1)*((1)*x**0*y**1 + (1)*x**0*y**0)**2' +
    '*((3)*x**1*y**2*z**3 + (2)*x**2*y**1*z**0)/(((-2)*x**0*y**1*z**0 +' +
    ' (-1)*x**0*y**1*z**0))';
     Found: '-x*y*(x + 3)*(2*x + 3*y*z**3)*(y + 1)**2/3'),
    (Op: 'factor';
     Text: '((3)*x**0 + (1)*x**1 + (1)*x**1)*((-7)*x**0 + (1)*x**0)/(((1)*x**0' +
    '*y**1*z**0 + (-7)*x**0*y**1*z**1 + (-1)*x**0*y**1*z**0)*((-2)*x**0' +
    '*y**0*z**1 + (-2)*x**0*y**0*z**1))';
     Found: '-3*(2*x + 3)/(14*y*z**2)'),
    (Op: 'factor';
     Text: '((2)*x**2*y**1*z**2 + (1)*x**2*y**2*z**2)*((-1)*x**0 + (5)*x**1)/(' +
    '((1)*x**0))';
     Found: 'x**2*y*z**2*(5*x - 1)*(y + 2)'),
    (Op: 'cancel';
     Text: '((-7)*x**2 + (1)*x**1 + (-1)*x**1)**2*((-7)*x**1*y**1)*((1)*x**1*y' +
    '**1 + (1)*x**1*y**0 + (-1)*x**1*y**2)/(((2)*x**1)*((1)*x**0 + (-2)' +
    '*x**0)) + ((1)*x**0*y**0*z**0)/((3)*x**1*y**0 + (2)*x**1*y**0)';
     Found: '(-1715*x**6*y**3 + 1715*x**6*y**2 + 1715*x**6*y + 2)/(10*x)'),
    (Op: 'together';
     Text: '((1)*x**0)/(((1)*x**2)*((1)*x**0 + (1)*x**3))';
     Found: '1/(x**2*(x**3 + 1))'),
    (Op: 'together';
     Text: '((1)*x**0*y**1 + (1)*x**0*y**0)/(((5)*x**1*y**0*z**1)*((3)*x**3*y*' +
    '*2*z**3))';
     Found: '(y + 1)/(15*x**4*y**2*z**4)'),
    (Op: 'together';
     Text: '((1)*x**1*y**3*z**1 + (1)*x**3*y**2*z**1)**2*((-1)*x**1*y**3*z**0 ' +
    '+ (1)*x**0*y**1*z**3)/(((2)*x**1*y**0*z**0 + (-7)*x**1*y**1*z**1))';
     Found: 'x*y**5*z**2*(x**2 + y)**2*(-x*y**2 + z**3)/(-7*y*z + 2)'),
    (Op: 'together';
     Text: '((3)*x**0)**2*((5)*x**1*y**0)*((-7)*x**0*y**0*z**0 + (1)*x**1*y**0' +
    '*z**0 + (2)*x**1*y**2*z**0)/(((3)*x**1 + (1)*x**1)*((1)*x**0 + (-7' +
    ')*x**1 + (3)*x**1)) + ((-2)*x**1 + (1)*x**0)/((1)*x**1)';
     Found: '(45*x*(2*x*y**2 + x - 7) + 4*(1 - 4*x)*(1 - 2*x))/(4*x*(1 - 4*x))'),
    (Op: 'factor';
     Text: '((5)*x**1)**2*((-7)*x**1 + (3)*x**1 + (3)*x**1)/(((-1)*x**1 + (3)*' +
    'x**1)) + ((-7)*x**0 + (3)*x**0 + (3)*x**0)/((5)*x**2)';
     Found: '-(125*x**4 + 2)/(10*x**2)'),
    (Op: 'factor';
     Text: '((5)*x**1*y**1*z**0 + (-2)*x**0*y**0*z**1)*((1)*x**2*y**0*z**0 + (' +
    '1)*x**1*y**2*z**0 + (-7)*x**0*y**0*z**2)**2*((-1)*x**1 + (5)*x**1 ' +
    '+ (-7)*x**0)**2/(((-7)*x**1)*((5)*x**0 + (2)*x**0 + (1)*x**1))';
     Found: '-(4*x - 7)**2*(5*x*y - 2*z)*(x**2 + x*y**2 - 7*z**2)**2/(7*x*(x + ' +
    '7))'),
    (Op: 'together';
     Text: '((-2)*x**0 + (-7)*x**0)**2*((2)*x**2)**2/(((-2)*x**1)*((5)*x**0))';
     Found: '-162*x**3/5'),
    (Op: 'factor';
     Text: '((3)*x**0*y**0 + (3)*x**1*y**0 + (-1)*x**0*y**1)*((3)*x**0)/(((3)*' +
    'x**2*y**0)*((5)*x**1*y**0 + (-2)*x**0*y**1 + (1)*x**1*y**1)) + ((-' +
    '1)*x**3*y**0*z**3)/((-1)*x**1 + (2)*x**1 + (2)*x**1)';
     Found: '-(x**5*y*z**3 + 5*x**5*z**3 - 2*x**4*y*z**3 - 9*x + 3*y - 9)/(3*x*' +
    '*2*(x*y + 5*x - 2*y))'),
    (Op: 'factor';
     Text: '((1)*x**1 + (1)*x**0)*((-1)*x**1 + (-7)*x**0)/(((-1)*x**2 + (-2)*x' +
    '**2 + (5)*x**0)*((1)*x**0*y**1*z**3)) + ((3)*x**0)/((1)*x**0*y**1 ' +
    '+ (1)*x**1*y**1 + (3)*x**1*y**1)';
     Found: '(4*x**3 + 9*x**2*z**3 + 33*x**2 + 36*x - 15*z**3 + 7)/(y*z**3*(4*x' +
    ' + 1)*(3*x**2 - 5))'),
    (Op: 'together';
     Text: '((1)*x**0*y**1*z**1 + (-7)*x**0*y**1*z**0)**2*((-2)*x**0 + (1)*x**' +
    '0 + (1)*x**2)*((5)*x**0 + (5)*x**1)**2/(((1)*x**0 + (-1)*x**0 + (1' +
    ')*x**1)*((2)*x**1)) + ((-1)*x**0*y**0*z**2 + (2)*x**2*y**2*z**0)/(' +
    '(1)*x**1 + (1)*x**2)';
     Found: '(2*x*(2*x**2*y**2 - z**2) + 25*y**2*(x + 1)**3*(x**2 - 1)*(z - 7)*' +
    '*2)/(2*x**2*(x + 1))'),
    (Op: 'together';
     Text: '((-1)*x**0 + (-2)*x**0 + (2)*x**0)*((1)*x**1 + (5)*x**1)/(((-2)*x*' +
    '*1))';
     Found: '3'),
    (Op: 'together';
     Text: '((-2)*x**2)/(((2)*x**1*y**0*z**0 + (-2)*x**0*y**1*z**0))';
     Found: '-x**2/(x - y)'),
    (Op: 'cancel';
     Text: '((1)*x**0*y**1 + (2)*x**1*y**0)**2/(((1)*x**0*y**1*z**1))';
     Found: '(4*x**2 + 4*x*y + y**2)/(y*z)'),
    (Op: 'factor';
     Text: '((-1)*x**1*y**0*z**1)/(((1)*x**0 + (3)*x**1 + (1)*x**0)*((2)*x**1*' +
    'y**0)) + ((1)*x**0)/((-1)*x**1*y**0*z**0)';
     Found: '-(x*z + 6*x + 4)/(2*x*(3*x + 2))'),
    (Op: 'cancel';
     Text: '((-7)*x**1*y**1*z**1)/(((-1)*x**1*y**1*z**3 + (1)*x**0*y**2*z**1 +' +
    ' (3)*x**0*y**0*z**0)*((5)*x**0 + (1)*x**1)) + ((3)*x**0*y**1*z**1 ' +
    '+ (5)*x**0*y**1*z**1 + (5)*x**1*y**1*z**0)/((1)*x**1*y**1)';
     Found: '(5*x**3*y*z**3 - 5*x**2*y**2*z + 8*x**2*y*z**4 + 25*x**2*y*z**3 + ' +
    '7*x**2*y*z - 15*x**2 - 8*x*y**2*z**2 - 25*x*y**2*z + 40*x*y*z**4 -' +
    ' 24*x*z - 75*x - 40*y**2*z**2 - 120*z)/(x**3*y*z**3 - x**2*y**2*z ' +
    '+ 5*x**2*y*z**3 - 3*x**2 - 5*x*y**2*z - 15*x)'),
    (Op: 'together';
     Text: '((5)*x**1 + (1)*x**0)**2*((1)*x**1*y**0 + (5)*x**0*y**0 + (1)*x**0' +
    '*y**0)/(((5)*x**0*y**1*z**0 + (5)*x**0*y**0*z**0 + (5)*x**0*y**0*z' +
    '**0)*((3)*x**0*y**1 + (-1)*x**0*y**1 + (5)*x**0*y**0)) + ((1)*x**0' +
    ')/((2)*x**2 + (3)*x**0 + (1)*x**0)';
     Found: '(2*(x + 6)*(5*x + 1)**2*(x**2 + 2) + 5*(y + 2)*(2*y + 5))/(10*(x**' +
    '2 + 2)*(y + 2)*(2*y + 5))'),
    (Op: 'together';
     Text: '((-2)*x**0 + (-7)*x**0)/(((1)*x**0*y**1)*((1)*x**1 + (-7)*x**0 + (' +
    '1)*x**0))';
     Found: '-9/(y*(x - 6))'),
    (Op: 'factor';
     Text: '((2)*x**2 + (5)*x**0 + (5)*x**0)/(((-2)*x**1)*((1)*x**0))';
     Found: '-(x**2 + 5)/x'),
    (Op: 'together';
     Text: '((-1)*x**0 + (5)*x**0)*((-1)*x**1*y**2 + (1)*x**1*y**1 + (-1)*x**3' +
    '*y**0)**2*((1)*x**0 + (-1)*x**0)**2/(((-2)*x**1)*((3)*x**3 + (-1)*' +
    'x**0 + (1)*x**3)) + ((1)*x**0*y**1 + (3)*x**0*y**0)/((-2)*x**2*y**' +
    '0*z**0)';
     Found: '-(y + 3)/(2*x**2)'),
    (Op: 'cancel';
     Text: '((-7)*x**1 + (-7)*x**3 + (-7)*x**2)/(((2)*x**0*y**1))';
     Found: '(-7*x**3 - 7*x**2 - 7*x)/(2*y)'),
    (Op: 'factor';
     Text: '((-7)*x**2*y**0*z**0 + (-1)*x**1*y**3*z**3 + (-1)*x**1*y**3*z**1)*' +
    '*2*((-7)*x**2 + (1)*x**3 + (-7)*x**2)*((-7)*x**1*y**1 + (3)*x**0*y' +
    '**0)/(((3)*x**0)*((1)*x**1 + (2)*x**2)) + ((-1)*x**1*y**2 + (3)*x*' +
    '*2*y**2 + (1)*x**1*y**1)/((1)*x**0*y**2*z**2 + (-7)*x**0*y**3*z**1' +
    ' + (-7)*x**3*y**0*z**1)';
     Found: '-x*(2401*x**9*y*z + 686*x**8*y**4*z**4 + 686*x**8*y**4*z**2 - 3361' +
    '4*x**8*y*z - 1029*x**8*z + 49*x**7*y**7*z**7 + 98*x**7*y**7*z**5 +' +
    ' 49*x**7*y**7*z**3 - 9604*x**7*y**4*z**4 - 9604*x**7*y**4*z**2 - 2' +
    '94*x**7*y**3*z**4 - 294*x**7*y**3*z**2 + 14406*x**7*z - 686*x**6*y' +
    '**7*z**7 - 1372*x**6*y**7*z**5 - 686*x**6*y**7*z**3 - 21*x**6*y**6' +
    '*z**7 - 42*x**6*y**6*z**5 - 21*x**6*y**6*z**3 + 2401*x**6*y**4*z +' +
    ' 4116*x**6*y**3*z**4 + 3773*x**6*y**3*z**2 + 686*x**5*y**7*z**4 + ' +
    '686*x**5*y**7*z**2 + 294*x**5*y**6*z**7 + 490*x**5*y**6*z**5 + 196' +
    '*x**5*y**6*z**3 - 33614*x**5*y**4*z + 4802*x**5*y**3*z**2 - 1029*x' +
    '**5*y**3*z + 147*x**5*y**2*z**2 + 49*x**4*y**10*z**7 + 98*x**4*y**' +
    '10*z**5 + 49*x**4*y**10*z**3 - 7*x**4*y**9*z**8 - 14*x**4*y**9*z**' +
    '6 - 7*x**4*y**9*z**4 - 9604*x**4*y**7*z**4 - 9604*x**4*y**7*z**2 +' +
    ' 1372*x**4*y**6*z**5 - 294*x**4*y**6*z**4 + 1372*x**4*y**6*z**3 - ' +
    '294*x**4*y**6*z**2 + 42*x**4*y**5*z**5 + 42*x**4*y**5*z**3 + 14406' +
    '*x**4*y**3*z - 2058*x**4*y**2*z**2 - 686*x**3*y**10*z**7 - 1372*x*' +
    '*3*y**10*z**5 - 686*x**3*y**10*z**3 + 98*x**3*y**9*z**8 - 21*x**3*' +
    'y**9*z**7 + 196*x**3*y**9*z**6 - 42*x**3*y**9*z**5 + 98*x**3*y**9*' +
    'z**4 - 21*x**3*y**9*z**3 + 3*x**3*y**8*z**8 + 6*x**3*y**8*z**6 + 3' +
    '*x**3*y**8*z**4 + 4116*x**3*y**6*z**4 + 4116*x**3*y**6*z**2 - 588*' +
    'x**3*y**5*z**5 - 588*x**3*y**5*z**3 + 294*x**2*y**9*z**7 + 588*x**' +
    '2*y**9*z**5 + 294*x**2*y**9*z**3 - 42*x**2*y**8*z**8 - 84*x**2*y**' +
    '8*z**6 - 42*x**2*y**8*z**4 + 18*x**2*y**2 + 3*x*y**2 + 6*x*y - 3*y' +
    '**2 + 3*y)/(3*z*(2*x + 1)*(7*x**3 + 7*y**3 - y**2*z))'),
    (Op: 'factor';
     Text: '((1)*x**2*y**2)*((3)*x**1 + (1)*x**1)**2*((1)*x**3*y**3 + (-7)*x**' +
    '2*y**0 + (3)*x**3*y**2)/(((1)*x**1*y**0*z**1 + (-2)*x**0*y**0*z**0' +
    ' + (5)*x**1*y**1*z**0)*((5)*x**0))';
     Found: '16*x**6*y**2*(x*y**3 + 3*x*y**2 - 7)/(5*(5*x*y + x*z - 2))'),
    (Op: 'together';
     Text: '((1)*x**0)*((-1)*x**3*y**3*z**2)/(((-2)*x**0*y**0 + (1)*x**1*y**1)' +
    ')';
     Found: '-x**3*y**3*z**2/(x*y - 2)'),
    (Op: 'together';
     Text: '((1)*x**2 + (-7)*x**3 + (-7)*x**3)/(((-7)*x**0*y**1))';
     Found: '-x**2*(1 - 14*x)/(7*y)'),
    (Op: 'cancel';
     Text: '((-1)*x**0*y**0 + (-7)*x**1*y**1 + (1)*x**1*y**1)**2/(((1)*x**0 + ' +
    '(-7)*x**1)*((1)*x**0))';
     Found: '(-36*x**2*y**2 - 12*x*y - 1)/(7*x - 1)'),
    (Op: 'factor';
     Text: '((-1)*x**0 + (5)*x**3 + (-7)*x**1)**2/(((2)*x**1*y**0*z**1 + (-7)*' +
    'x**1*y**0*z**1 + (1)*x**1*y**0*z**0))';
     Found: '-(5*x**3 - 7*x - 1)**2/(x*(5*z - 1))'),
    (Op: 'factor';
     Text: '((-7)*x**3*y**0*z**1 + (1)*x**2*y**0*z**0 + (-7)*x**1*y**2*z**0)**' +
    '2*((-1)*x**1*y**3 + (2)*x**3*y**3 + (-2)*x**0*y**0)*((2)*x**2)/(((' +
    '1)*x**0*y**3*z**0)) + ((1)*x**0)/((-2)*x**1)';
     Found: '(392*x**12*y**3*z**2 - 112*x**11*y**3*z + 784*x**10*y**5*z - 196*x' +
    '**10*y**3*z**2 + 8*x**10*y**3 - 112*x**9*y**5 + 56*x**9*y**3*z - 3' +
    '92*x**9*z**2 + 392*x**8*y**7 - 392*x**8*y**5*z - 4*x**8*y**3 + 112' +
    '*x**8*z + 56*x**7*y**5 - 784*x**7*y**2*z - 8*x**7 - 196*x**6*y**7 ' +
    '+ 112*x**6*y**2 - 392*x**5*y**4 - y**3)/(2*x*y**3)'),
    (Op: 'together';
     Text: '((-1)*x**0*y**2)**2*((5)*x**0 + (3)*x**2 + (-2)*x**2)**2*((1)*x**0' +
    '*y**1 + (-7)*x**0*y**0)**2/(((-1)*x**1 + (1)*x**2 + (2)*x**1)*((-7' +
    ')*x**0 + (-7)*x**0 + (1)*x**1))';
     Found: 'y**4*(x**2 + 5)**2*(y - 7)**2/(x*(x - 14)*(x + 1))'),
    (Op: 'factor';
     Text: '((3)*x**0)/(((5)*x**2 + (2)*x**2 + (-1)*x**2)*((-1)*x**1 + (-7)*x*' +
    '*2 + (1)*x**1)) + ((1)*x**1)/((2)*x**1*y**1*z**0 + (1)*x**0*y**0*z' +
    '**1 + (5)*x**1*y**0*z**0)';
     Found: '(14*x**5 - 2*x*y - 5*x - z)/(14*x**4*(2*x*y + 5*x + z))'),
    (Op: 'cancel';
     Text: '((1)*x**2*y**1*z**0 + (3)*x**3*y**2*z**3)**2/(((2)*x**1*y**1)*((1)' +
    '*x**2 + (1)*x**3)) + ((2)*x**2 + (1)*x**0 + (3)*x**1)/((-7)*x**0*y' +
    '**0 + (5)*x**2*y**3 + (-1)*x**2*y**1)';
     Found: '(45*x**5*y**6*z**6 - 9*x**5*y**4*z**6 + 30*x**4*y**5*z**3 - 6*x**4' +
    '*y**3*z**3 + 5*x**3*y**4 - 63*x**3*y**3*z**6 - x**3*y**2 + 4*x**3 ' +
    '- 42*x**2*y**2*z**3 + 10*x**2 - 7*x*y + 8*x + 2)/(10*x**3*y**3 - 2' +
    '*x**3*y + 10*x**2*y**3 - 2*x**2*y - 14*x - 14)'),
    (Op: 'cancel';
     Text: '((1)*x**0*y**0*z**2 + (1)*x**1*y**0*z**2 + (-7)*x**1*y**3*z**2)**2' +
    '*((1)*x**3*y**3*z**3 + (2)*x**0*y**0*z**0 + (5)*x**2*y**0*z**0)**2' +
    '*((2)*x**1*y**2)/(((1)*x**1*y**1*z**0)*((-2)*x**1*y**0*z**1 + (3)*' +
    'x**0*y**1*z**0 + (1)*x**1*y**0*z**0))';
     Found: '(-98*x**8*y**13*z**10 + 28*x**8*y**10*z**10 - 2*x**8*y**7*z**10 + ' +
    '28*x**7*y**10*z**10 - 980*x**7*y**10*z**7 - 4*x**7*y**7*z**10 + 28' +
    '0*x**7*y**7*z**7 - 20*x**7*y**4*z**7 - 2*x**6*y**7*z**10 + 280*x**' +
    '6*y**7*z**7 - 2450*x**6*y**7*z**4 - 40*x**6*y**4*z**7 + 700*x**6*y' +
    '**4*z**4 - 50*x**6*y*z**4 - 392*x**5*y**10*z**7 + 112*x**5*y**7*z*' +
    '*7 - 28*x**5*y**4*z**7 + 700*x**5*y**4*z**4 - 100*x**5*y*z**4 + 11' +
    '2*x**4*y**7*z**7 - 1960*x**4*y**7*z**4 - 16*x**4*y**4*z**7 + 560*x' +
    '**4*y**4*z**4 - 90*x**4*y*z**4 - 8*x**3*y**4*z**7 + 560*x**3*y**4*' +
    'z**4 - 80*x**3*y*z**4 - 392*x**2*y**7*z**4 + 112*x**2*y**4*z**4 - ' +
    '48*x**2*y*z**4 + 112*x*y**4*z**4 - 16*x*y*z**4 - 8*y*z**4)/(2*x*z ' +
    '- x - 3*y)'),
    (Op: 'cancel';
     Text: '((2)*x**0 + (-1)*x**1 + (-7)*x**0)**2*((2)*x**2 + (-7)*x**2)*((-1)' +
    '*x**2*y**1*z**1)/(((3)*x**3*y**0*z**3 + (-1)*x**3*y**0*z**0)*((5)*' +
    'x**1 + (1)*x**0 + (-2)*x**1))';
     Found: '(5*x**3*y*z + 50*x**2*y*z + 125*x*y*z)/(9*x*z**3 - 3*x + 3*z**3 - ' +
    '1)'),
    (Op: 'cancel';
     Text: '((-2)*x**0)/(((3)*x**3 + (-2)*x**3)*((5)*x**1*y**1 + (-2)*x**0*y**' +
    '1))';
     Found: '-2/(5*x**4*y - 2*x**3*y)'),
    (Op: 'factor';
     Text: '((5)*x**0*y**0*z**1)*((-2)*x**1*y**0 + (5)*x**0*y**1)*((1)*x**2 + ' +
    '(-2)*x**2)/(((-1)*x**0 + (-7)*x**0 + (5)*x**1)) + ((5)*x**1 + (-1)' +
    '*x**0 + (-1)*x**0)/((5)*x**1*y**0*z**1)';
     Found: '(50*x**4*z**2 - 125*x**3*y*z**2 + 25*x**2 - 50*x + 16)/(5*x*z*(5*x' +
    ' - 8))'),
    (Op: 'cancel';
     Text: '((1)*x**2 + (2)*x**0)**2/(((2)*x**0*y**2)) + ((2)*x**1 + (-7)*x**1' +
    ')/((-2)*x**0 + (1)*x**0 + (-7)*x**0)';
     Found: '(4*x**4 + 16*x**2 + 5*x*y**2 + 16)/(8*y**2)'),
    (Op: 'factor';
     Text: '((2)*x**2 + (-1)*x**3 + (-2)*x**0)*((1)*x**0*y**1*z**0)/(((3)*x**1' +
    '*y**0*z**0 + (5)*x**0*y**0*z**1 + (-1)*x**0*y**1*z**0)) + ((2)*x**' +
    '1*y**1*z**0 + (2)*x**0*y**1*z**1 + (1)*x**1*y**0*z**0)/((-7)*x**1)';
     Found: '-(7*x**4*y - 14*x**3*y + 6*x**2*y + 3*x**2 - 2*x*y**2 + 16*x*y*z +' +
    ' 13*x*y + 5*x*z - 2*y**2*z + 10*y*z**2)/(7*x*(3*x - y + 5*z))'),
    (Op: 'factor';
     Text: '((1)*x**3)**2/(((1)*x**0 + (2)*x**2)) + ((-2)*x**1*y**1*z**0 + (3)' +
    '*x**0*y**1*z**0)/((2)*x**1*y**0)';
     Found: '(2*x**7 - 4*x**3*y + 6*x**2*y - 2*x*y + 3*y)/(2*x*(2*x**2 + 1))'),
    (Op: 'cancel';
     Text: '((1)*x**2)*((5)*x**2)**2/(((1)*x**0*y**0*z**0 + (2)*x**1*y**0*z**0' +
    ' + (1)*x**1*y**1*z**0)*((2)*x**0*y**1))';
     Found: '25*x**6/(2*x*y**2 + 4*x*y + 2*y)'),
    (Op: 'factor';
     Text: '((-2)*x**1*y**0 + (-2)*x**1*y**1)**2*((1)*x**1 + (-1)*x**2 + (-7)*' +
    'x**0)*((-2)*x**0)/(((1)*x**1*y**0)*((-1)*x**0*y**1*z**1)) + ((-2)*' +
    'x**1)/((-2)*x**0 + (-1)*x**1 + (-1)*x**1)';
     Found: '-x*(8*x**3*y**2 + 16*x**3*y + 8*x**3 + 48*x*y**2 + 96*x*y + 48*x +' +
    ' 56*y**2 - y*z + 112*y + 56)/(y*z*(x + 1))'),
    (Op: 'cancel';
     Text: '((3)*x**2*y**3)*((-7)*x**1*y**1)*((1)*x**3*y**2 + (2)*x**3*y**0)/(' +
    '((5)*x**1 + (-1)*x**1)*((1)*x**0 + (2)*x**1 + (-7)*x**0))';
     Found: '(-21*x**5*y**6 - 42*x**5*y**4)/(8*x - 24)'),
    (Op: 'together';
     Text: '((3)*x**0*y**2*z**0 + (3)*x**1*y**0*z**0)**2*((2)*x**1)/(((5)*x**0' +
    ' + (-7)*x**0)*((-7)*x**1)) + ((1)*x**0*y**1 + (5)*x**0*y**1 + (5)*' +
    'x**1*y**0)/((3)*x**1*y**0)';
     Found: '(27*x*(x + y**2)**2 + 35*x + 42*y)/(21*x)'),
    (Op: 'cancel';
     Text: '((1)*x**2)*((-1)*x**1*y**3*z**3 + (1)*x**1*y**3*z**1)/(((3)*x**0 +' +
    ' (-7)*x**1 + (-1)*x**0))';
     Found: '(x**3*y**3*z**3 - x**3*y**3*z)/(7*x - 2)'),
    (Op: 'together';
     Text: '((1)*x**0*y**0*z**0 + (1)*x**1*y**0*z**0 + (1)*x**1*y**1*z**1)*((-' +
    '2)*x**0 + (-7)*x**0)*((1)*x**3 + (1)*x**3)**2/(((-1)*x**0 + (1)*x*' +
    '*0 + (3)*x**0))';
     Found: '12*x**6*(-x*y*z - x - 1)'),
    (Op: 'together';
     Text: '((-7)*x**1)*((2)*x**1 + (-1)*x**1)/(((1)*x**1)*((1)*x**0*y**1*z**0' +
    ' + (1)*x**1*y**1*z**1 + (-2)*x**1*y**1*z**0))';
     Found: '-7*x/(y*(x*z - 2*x + 1))'),
    (Op: 'cancel';
     Text: '((-7)*x**0 + (-2)*x**1)**2*((3)*x**0 + (1)*x**2)*((1)*x**0)**2/(((' +
    '-7)*x**1)*((-7)*x**0 + (1)*x**2 + (-2)*x**0)) + ((1)*x**0*y**1*z**' +
    '1 + (3)*x**0*y**0*z**0)/((2)*x**0 + (-7)*x**0)';
     Found: '(-20*x**4 - 7*x**3*y*z - 161*x**3 - 305*x**2 + 63*x*y*z - 231*x - ' +
    '735)/(35*x**3 - 315*x)'),
    (Op: 'together';
     Text: '((1)*x**0 + (1)*x**0)*((-7)*x**0*y**1*z**0)**2*((-1)*x**1 + (2)*x*' +
    '*0)/(((-1)*x**1))';
     Found: '-98*y**2*(2 - x)/x'),
    (Op: 'cancel';
     Text: '((2)*x**1*y**1 + (-7)*x**0*y**2)*((-2)*x**1*y**0*z**0 + (1)*x**1*y' +
    '**3*z**2)**2*((-1)*x**2)/(((1)*x**1))';
     Found: '-2*x**4*y**7*z**4 + 8*x**4*y**4*z**2 - 8*x**4*y + 7*x**3*y**8*z**4' +
    ' - 28*x**3*y**5*z**2 + 28*x**3*y**2'),
    (Op: 'cancel';
     Text: '((2)*x**1*y**1)*((3)*x**1*y**0*z**0 + (-1)*x**0*y**1*z**1 + (-7)*x' +
    '**0*y**0*z**1)**2/(((2)*x**2 + (1)*x**3 + (-2)*x**0)) + ((-1)*x**0' +
    '*y**1 + (-1)*x**1*y**0)/((3)*x**1 + (5)*x**0 + (1)*x**1)';
     Found: '(72*x**4*y - x**4 - 48*x**3*y**2*z - 336*x**3*y*z + 89*x**3*y - 2*' +
    'x**3 + 8*x**2*y**3*z**2 + 112*x**2*y**2*z**2 - 60*x**2*y**2*z + 39' +
    '2*x**2*y*z**2 - 420*x**2*y*z - 2*x**2*y + 10*x*y**3*z**2 + 140*x*y' +
    '**2*z**2 + 490*x*y*z**2 + 2*x + 2*y)/(4*x**4 + 13*x**3 + 10*x**2 -' +
    ' 8*x - 10)'),
    (Op: 'cancel';
     Text: '((1)*x**2 + (1)*x**0 + (1)*x**2)**2/(((3)*x**0*y**1*z**0)*((1)*x**' +
    '2*y**1*z**0 + (3)*x**2*y**2*z**0))';
     Found: '(4*x**4 + 4*x**2 + 1)/(9*x**2*y**3 + 3*x**2*y**2)'),
    (Op: 'together';
     Text: '((-7)*x**1)**2*((-2)*x**1*y**0*z**1 + (2)*x**0*y**0*z**0 + (-2)*x*' +
    '*1*y**1*z**0)**2/(((1)*x**0*y**1*z**1))';
     Found: '196*x**2*(-x*y - x*z + 1)**2/(y*z)'),
    (Op: 'factor';
     Text: '((1)*x**1 + (1)*x**1 + (1)*x**0)*((2)*x**3*y**0 + (1)*x**2*y**1 + ' +
    '(1)*x**3*y**1)*((1)*x**0*y**1 + (2)*x**1*y**0)**2/(((1)*x**0*y**1*' +
    'z**0)*((-1)*x**1 + (1)*x**1 + (5)*x**0))';
     Found: 'x**2*(2*x + 1)*(2*x + y)**2*(x*y + 2*x + y)/(5*y)'),
    (Op: 'factor';
     Text: '((5)*x**1*y**0)**2/(((5)*x**2*y**1*z**0))';
     Found: '5/y'),
    (Op: 'factor';
     Text: '((-7)*x**2)**2*((-2)*x**0*y**2*z**1)/(((-7)*x**2 + (3)*x**0 + (1)*' +
    'x**0)*((1)*x**2*y**1*z**2))';
     Found: '98*x**2*y/(z*(7*x**2 - 4))'),
    (Op: 'cancel';
     Text: '((-1)*x**0*y**0 + (1)*x**1*y**1 + (3)*x**0*y**0)*((1)*x**1*y**0*z*' +
    '*1 + (3)*x**0*y**0*z**1 + (2)*x**0*y**1*z**0)**2*((1)*x**0 + (-1)*' +
    'x**1 + (-1)*x**0)/(((1)*x**0*y**0*z**0 + (5)*x**0*y**1*z**0 + (2)*' +
    'x**0*y**0*z**1))';
     Found: '(-x**4*y*z**2 - 4*x**3*y**2*z - 6*x**3*y*z**2 - 2*x**3*z**2 - 4*x*' +
    '*2*y**3 - 12*x**2*y**2*z - 9*x**2*y*z**2 - 8*x**2*y*z - 12*x**2*z*' +
    '*2 - 8*x*y**2 - 24*x*y*z - 18*x*z**2)/(5*y + 2*z + 1)'),
    (Op: 'factor';
     Text: '((1)*x**0*y**0*z**1)*((3)*x**0*y**2*z**2)**2/(((1)*x**0*y**0*z**1 ' +
    '+ (1)*x**0*y**0*z**0 + (2)*x**0*y**1*z**0)*((-2)*x**1 + (-7)*x**0 ' +
    '+ (5)*x**1)) + ((-2)*x**1 + (5)*x**0 + (-2)*x**1)/((2)*x**0 + (5)*' +
    'x**0 + (2)*x**1)';
     Found: '-(24*x**2*y + 12*x**2*z + 12*x**2 - 18*x*y**4*z**5 - 86*x*y - 43*x' +
    '*z - 43*x - 63*y**4*z**5 + 70*y + 35*z + 35)/((2*x + 7)*(3*x - 7)*' +
    '(2*y + z + 1))'),
    (Op: 'cancel';
     Text: '((1)*x**2 + (1)*x**1 + (-1)*x**3)/(((1)*x**1 + (-1)*x**0)) + ((1)*' +
    'x**0)/((1)*x**0 + (1)*x**1 + (-7)*x**1)';
     Found: '(-6*x**4 + 7*x**3 + 5*x**2 - 2*x + 1)/(6*x**2 - 7*x + 1)'),
    (Op: 'factor';
     Text: '((-1)*x**1 + (-7)*x**0)/(((1)*x**1*y**0 + (1)*x**2*y**0)*((-2)*x**' +
    '1*y**2 + (1)*x**2*y**1 + (-2)*x**2*y**0))';
     Found: '-(x + 7)/(x**2*(x + 1)*(x*y - 2*x - 2*y**2))'),
    (Op: 'together';
     Text: '((-7)*x**0 + (-1)*x**0 + (-2)*x**1)**2/(((1)*x**1 + (5)*x**1 + (1)' +
    '*x**0))';
     Found: '4*(-x - 4)**2/(6*x + 1)'),
    (Op: 'cancel';
     Text: '((-7)*x**0*y**0*z**0 + (5)*x**1*y**1*z**0 + (1)*x**1*y**0*z**0)*((' +
    '1)*x**0*y**0 + (-7)*x**1*y**1)/(((1)*x**0 + (2)*x**1)*((1)*x**1*y*' +
    '*1))';
     Found: '(-35*x**2*y**2 - 7*x**2*y + 54*x*y + x - 7)/(2*x**2*y + x*y)'),
    (Op: 'together';
     Text: '((1)*x**1 + (1)*x**0)*((3)*x**1*y**3 + (-1)*x**1*y**2 + (-7)*x**3*' +
    'y**0)**2/(((-1)*x**2))';
     Found: '-(x + 1)*(-7*x**2 + 3*y**3 - y**2)**2'),
    (Op: 'together';
     Text: '((1)*x**0*y**1)*((2)*x**1*y**0*z**0)**2*((5)*x**1*y**3*z**1)/(((1)' +
    '*x**1*y**1 + (1)*x**1*y**2))';
     Found: '20*x**2*y**3*z/(y + 1)'),
    (Op: 'cancel';
     Text: '((1)*x**0 + (2)*x**1)*((1)*x**1*y**0 + (1)*x**0*y**0)**2*((2)*x**1' +
    '*y**1 + (-2)*x**0*y**1 + (5)*x**0*y**0)**2/(((3)*x**2*y**2 + (-2)*' +
    'x**1*y**2)) + ((-2)*x**0)/((2)*x**0*y**0*z**0 + (1)*x**0*y**0*z**1' +
    ')';
     Found: '(8*x**5*y**2*z + 16*x**5*y**2 + 4*x**4*y**2*z + 8*x**4*y**2 + 40*x' +
    '**4*y*z + 80*x**4*y - 16*x**3*y**2*z - 32*x**3*y**2 + 60*x**3*y*z ' +
    '+ 120*x**3*y + 50*x**3*z + 100*x**3 - 8*x**2*y**2*z - 22*x**2*y**2' +
    ' - 20*x**2*y*z - 40*x**2*y + 125*x**2*z + 250*x**2 + 8*x*y**2*z + ' +
    '20*x*y**2 - 60*x*y*z - 120*x*y + 100*x*z + 200*x + 4*y**2*z + 8*y*' +
    '*2 - 20*y*z - 40*y + 25*z + 50)/(3*x**2*y**2*z + 6*x**2*y**2 - 2*x' +
    '*y**2*z - 4*x*y**2)'),
    (Op: 'cancel';
     Text: '((3)*x**2*y**3)*((5)*x**1*y**3*z**1)*((-2)*x**0*y**2 + (1)*x**0*y*' +
    '*0)/(((-1)*x**0*y**1))';
     Found: '30*x**3*y**7*z - 15*x**3*y**5*z'),
    (Op: 'cancel';
     Text: '((1)*x**0*y**0 + (5)*x**1*y**0)/(((1)*x**1*y**1*z**0 + (1)*x**1*y*' +
    '*0*z**0))';
     Found: '(5*x + 1)/(x*y + x)'),
    (Op: 'cancel';
     Text: '((3)*x**0 + (-2)*x**1)*((5)*x**0)/(((1)*x**0))';
     Found: '15 - 10*x'),
    (Op: 'factor';
     Text: '((1)*x**2*y**2)*((1)*x**0*y**2 + (-2)*x**2*y**0 + (1)*x**2*y**2)**' +
    '2*((-2)*x**1 + (-1)*x**2)**2/(((3)*x**1 + (-1)*x**0 + (-1)*x**0)*(' +
    '(1)*x**0 + (-1)*x**1 + (1)*x**1)) + ((5)*x**1 + (1)*x**3 + (1)*x**' +
    '1)/((-2)*x**0*y**1 + (5)*x**0*y**0 + (-7)*x**0*y**1)';
     Found: 'x*(9*x**9*y**7 - 5*x**9*y**6 - 36*x**9*y**5 + 20*x**9*y**4 + 36*x*' +
    '*9*y**3 - 20*x**9*y**2 + 36*x**8*y**7 - 20*x**8*y**6 - 144*x**8*y*' +
    '*5 + 80*x**8*y**4 + 144*x**8*y**3 - 80*x**8*y**2 + 54*x**7*y**7 - ' +
    '30*x**7*y**6 - 180*x**7*y**5 + 100*x**7*y**4 + 144*x**7*y**3 - 80*' +
    'x**7*y**2 + 72*x**6*y**7 - 40*x**6*y**6 - 144*x**6*y**5 + 80*x**6*' +
    'y**4 + 81*x**5*y**7 - 45*x**5*y**6 - 144*x**5*y**5 + 80*x**5*y**4 ' +
    '+ 36*x**4*y**7 - 20*x**4*y**6 + 36*x**3*y**7 - 20*x**3*y**6 - 3*x*' +
    '*3 + 2*x**2 - 18*x + 12)/((3*x - 2)*(9*y - 5))'),
    (Op: 'together';
     Text: '((2)*x**3)**2*((3)*x**1)/(((-1)*x**0*y**0)*((3)*x**2*y**3*z**2 + (' +
    '2)*x**3*y**3*z**2))';
     Found: '12*x**5/(y**3*z**2*(-2*x - 3))'),
    (Op: 'factor';
     Text: '((1)*x**0*y**1*z**0 + (5)*x**0*y**0*z**1)/(((-1)*x**3*y**2*z**2))';
     Found: '-(y + 5*z)/(x**3*y**2*z**2)'),
    (Op: 'together';
     Text: '((2)*x**2*y**2 + (3)*x**1*y**0 + (5)*x**2*y**2)**2/(((-2)*x**2 + (' +
    '-7)*x**2 + (1)*x**2)*((1)*x**1))';
     Found: '-(7*x*y**2 + 3)**2/(8*x)'),
    (Op: 'factor';
     Text: '((-2)*x**1*y**0 + (1)*x**1*y**1)**2/(((-2)*x**0))';
     Found: '-x**2*(y - 2)**2/2'),
    (Op: 'factor';
     Text: '((1)*x**0)/(((1)*x**0 + (2)*x**3))';
     Found: '1/(2*x**3 + 1)'),
    (Op: 'cancel';
     Text: '((1)*x**0 + (1)*x**1 + (-1)*x**0)*((2)*x**1*y**2*z**1 + (-1)*x**0*' +
    'y**0*z**2 + (-1)*x**1*y**0*z**2)**2/(((-2)*x**1)*((-2)*x**0*y**1 +' +
    ' (1)*x**1*y**0))';
     Found: '(-4*x**2*y**4*z**2 + 4*x**2*y**2*z**3 - x**2*z**4 + 4*x*y**2*z**3 ' +
    '- 2*x*z**4 - z**4)/(2*x - 4*y)'),
    (Op: 'together';
     Text: '((-1)*x**1)*((-1)*x**2*y**1 + (-7)*x**2*y**0 + (1)*x**1*y**2)*((-7' +
    ')*x**0 + (1)*x**1)/(((3)*x**0 + (-1)*x**3 + (1)*x**2)) + ((1)*x**0' +
    ' + (2)*x**0 + (2)*x**0)/((2)*x**0*y**3*z**3 + (2)*x**2*y**2*z**3 +' +
    ' (3)*x**0*y**3*z**3)';
     Found: '(-5*x**3 - x**2*y**2*z**3*(x - 7)*(2*x**2 + 5*y)*(-x*y - 7*x + y**' +
    '2) + 5*x**2 + 15)/(y**2*z**3*(2*x**2 + 5*y)*(-x**3 + x**2 + 3))'),
    (Op: 'cancel';
     Text: '((3)*x**1 + (1)*x**1)**2*((1)*x**0)*((3)*x**0 + (3)*x**1 + (1)*x**' +
    '1)/(((-7)*x**1*y**0*z**1)*((-1)*x**1)) + ((-7)*x**1*y**1*z**1 + (1' +
    ')*x**1*y**0*z**0)/((-7)*x**1 + (3)*x**0 + (5)*x**1)';
     Found: '(128*x**2 + 49*x*y*z**2 - 7*x*z - 96*x - 144)/(14*x*z - 21*z)'),
    (Op: 'cancel';
     Text: '((-7)*x**1 + (-2)*x**2)/(((1)*x**3)*((-1)*x**0))';
     Found: '(2*x + 7)/x**2'),
    (Op: 'together';
     Text: '((2)*x**0)*((-1)*x**0 + (5)*x**0 + (1)*x**0)*((-7)*x**0)**2/(((3)*' +
    'x**0*y**1)*((-1)*x**3*y**1*z**1 + (3)*x**2*y**2*z**2 + (1)*x**3*y*' +
    '*3*z**0))';
     Found: '490/(3*x**2*y**2*(x*y**2 - x*z + 3*y*z**2))'),
    (Op: 'factor';
     Text: '((-2)*x**0*y**0)/(((-2)*x**3 + (1)*x**1 + (1)*x**1)*((5)*x**0))';
     Found: '1/(5*x*(x - 1)*(x + 1))'),
    (Op: 'cancel';
     Text: '((1)*x**1 + (3)*x**1)*((1)*x**1 + (3)*x**1)**2/(((5)*x**0))';
     Found: '64*x**3/5'),
    (Op: 'cancel';
     Text: '((2)*x**0*y**2*z**0 + (3)*x**2*y**0*z**1)**2/(((-1)*x**0*y**1*z**1' +
    ' + (2)*x**1*y**1*z**1)) + ((2)*x**1*y**1 + (3)*x**1*y**1 + (1)*x**' +
    '1*y**1)/((5)*x**1)';
     Found: '(45*x**4*z**2 + 60*x**2*y**2*z + 12*x*y**2*z + 20*y**4 - 6*y**2*z)' +
    '/(10*x*y*z - 5*y*z)'),
    (Op: 'together';
     Text: '((3)*x**0*y**0*z**1 + (-1)*x**1*y**1*z**0 + (-7)*x**1*y**1*z**1)**' +
    '2*((-2)*x**3)*((1)*x**2*y**0*z**2 + (2)*x**1*y**0*z**2 + (5)*x**2*' +
    'y**1*z**0)/(((-1)*x**1 + (1)*x**2)*((3)*x**1*y**2 + (1)*x**1*y**1 ' +
    '+ (1)*x**1*y**2)) + ((1)*x**0*y**1*z**1)/((-7)*x**0 + (3)*x**1 + (' +
    '1)*x**0)';
     Found: '(-6*x**2*(x - 2)*(5*x*y + x*z**2 + 2*z**2)*(-7*x*y*z - x*y + 3*z)*' +
    '*2 + y**2*z*(x - 1)*(4*y + 1))/(3*y*(x - 2)*(x - 1)*(4*y + 1))'));

  VALUE_GOLDENS: array[0..353] of TSymbolicGolden = (
    (Op: 'simplify';
     Text: 'sin(x)**2 + cos(x)**2';
     Found: '1'),
    (Op: 'simplify';
     Text: '(x**2 - 1)/(x - 1)';
     Found: 'x + 1'),
    (Op: 'simplify';
     Text: '(x**3 + x**2 - x - 1)/(x**2 + 2*x + 1)';
     Found: 'x - 1'),
    (Op: 'simplify';
     Text: 'sin(x)*cos(x)';
     Found: 'sin(2*x)/2'),
    (Op: 'simplify';
     Text: '1/x + 1/y';
     Found: '(x + y)/(x*y)'),
    (Op: 'simplify';
     Text: 'tan(x)*cos(x)';
     Found: 'sin(x)'),
    (Op: 'simplify';
     Text: 'tan(x)**2 + 1';
     Found: 'cos(x)**(-2)'),
    (Op: 'simplify';
     Text: '1 - sin(x)**2';
     Found: 'cos(x)**2'),
    (Op: 'simplify';
     Text: 'cos(x)**2 - sin(x)**2';
     Found: 'cos(2*x)'),
    (Op: 'simplify';
     Text: 'sin(x)**4 - 2*cos(x)**2*sin(x)**2 + cos(x)**4';
     Found: 'cos(4*x)/2 + 1/2'),
    (Op: 'simplify';
     Text: 'cosh(x)**2 - sinh(x)**2';
     Found: '1'),
    (Op: 'simplify';
     Text: 'exp(x) + exp(-x)';
     Found: '2*cosh(x)'),
    (Op: 'simplify';
     Text: 'sinh(x) + cosh(x)';
     Found: 'exp(x)'),
    (Op: 'simplify';
     Text: '(exp(x) - exp(-x))/(exp(x) + exp(-x))';
     Found: 'tanh(x)'),
    (Op: 'simplify';
     Text: 'exp(x)*exp(y)';
     Found: 'exp(x + y)'),
    (Op: 'simplify';
     Text: 'sqrt(8) + sqrt(2)';
     Found: '3*sqrt(2)'),
    (Op: 'simplify';
     Text: '1/(1 + sqrt(2))';
     Found: '-1 + sqrt(2)'),
    (Op: 'simplify';
     Text: 'x*(y + z)/(y + z)';
     Found: 'x'),
    (Op: 'simplify';
     Text: 'log(6) - log(2)';
     Found: 'log(3)'),
    (Op: 'simplify';
     Text: '(x + y)**2 - x**2 - 2*x*y';
     Found: 'y**2'),
    (Op: 'simplify';
     Text: '(x - y)/(y - x)';
     Found: '-1'),
    (Op: 'simplify';
     Text: 'x/(x + 1) + 1/(x + 1)';
     Found: '1'),
    (Op: 'simplify';
     Text: 'sin(x)*cos(y) + cos(x)*sin(y)';
     Found: 'sin(x + y)'),
    (Op: 'simplify';
     Text: 'sin(x)/(1 + cos(x)) + (1 + cos(x))/sin(x)';
     Found: '2/sin(x)'),
    (Op: 'simplify';
     Text: '(1 - cos(x)**2)/sin(x)';
     Found: 'sin(x)'),
    (Op: 'simplify';
     Text: 'exp(log(x) + y)';
     Found: 'x*exp(y)'),
    (Op: 'simplify';
     Text: 'a*x**2 + b*x**2';
     Found: 'x**2*(a + b)'),
    (Op: 'simplify';
     Text: '(2*x + 2)/4';
     Found: 'x/2 + 1/2'),
    (Op: 'simplify';
     Text: '1/(sqrt(3) - sqrt(2))';
     Found: '-1/(-sqrt(3) + sqrt(2))'),
    (Op: 'simplify';
     Text: 'cot(x)*sin(x)';
     Found: 'cos(x)'),
    (Op: 'simplify';
     Text: '1/(x - 1) - 1/(x + 1)';
     Found: '2/(x**2 - 1)'),
    (Op: 'simplify';
     Text: 'sin(2*x)/(2*sin(x))';
     Found: 'cos(x)'),
    (Op: 'simplify';
     Text: 'x*exp(-x) + exp(-x)';
     Found: '(x + 1)*exp(-x)'),
    (Op: 'simplify';
     Text: '(a + b)*c - a*c - b*c';
     Found: '0'),
    (Op: 'simplify';
     Text: '1/(1/x + 1/y)';
     Found: 'x*y/(x + y)'),
    (Op: 'simplify';
     Text: '2**x*3**x';
     Found: '6**x'),
    (Op: 'simplify';
     Text: 'x*sin(x)**2 + x*cos(x)**2 + y';
     Found: 'x + y'),
    (Op: 'simplify';
     Text: 'sqrt(1 - sin(x)**2)';
     Found: 'sqrt(cos(x)**2)'),
    (Op: 'simplify';
     Text: 'exp(sin(x)**2 + cos(x)**2)';
     Found: 'E'),
    (Op: 'simplify';
     Text: 'sin(3*x) - 3*sin(x) + 4*sin(x)**3';
     Found: '0'),
    (Op: 'trigsimp';
     Text: '2*sin(x)**2 + 3*cos(x)**2';
     Found: 'cos(x)**2 + 2'),
    (Op: 'trigsimp';
     Text: 'sin(x)**2*cos(x)**2';
     Found: '1/8 - cos(4*x)/8'),
    (Op: 'trigsimp';
     Text: 'cos(x)/sin(x)';
     Found: '1/tan(x)'),
    (Op: 'trigsimp';
     Text: '2*sinh(x)*cosh(x)';
     Found: 'sinh(2*x)'),
    (Op: 'trigsimp';
     Text: 'cosh(x)**2 + sinh(x)**2';
     Found: 'cosh(2*x)'),
    (Op: 'trigsimp';
     Text: 'sin(x)*sin(y) + cos(x)*cos(y)';
     Found: 'cos(x - y)'),
    (Op: 'powsimp';
     Text: 'x**y*x**z*y**z';
     Found: 'x**(y + z)*y**z'),
    (Op: 'powsimp';
     Text: 'exp(x)*exp(y)*x';
     Found: 'x*exp(x + y)'),
    (Op: 'powsimp';
     Text: '2**x*4';
     Found: '2**(x + 2)'),
    (Op: 'powsimp';
     Text: 'x**2*x**y';
     Found: 'x**(y + 2)'),
    (Op: 'logcombine';
     Text: 'a*log(2) + log(3)';
     Found: 'a*log(2) + log(3)'),
    (Op: 'logcombine';
     Text: '2*log(3) - log(5)';
     Found: 'log(9/5)'),
    (Op: 'logcombine';
     Text: 'log(x) + log(2)';
     Found: 'log(2*x)'),
    (Op: 'radsimp';
     Text: '1/(1 + sqrt(2))';
     Found: '-1 + sqrt(2)'),
    (Op: 'radsimp';
     Text: '1/(sqrt(5) - sqrt(3))';
     Found: '(sqrt(3) + sqrt(5))/2'),
    (Op: 'radsimp';
     Text: '1/(x + sqrt(2))';
     Found: '(x - sqrt(2))/(x**2 - 2)'),
    (Op: 'radsimp';
     Text: '(2 + sqrt(2))/(3 + sqrt(2))';
     Found: '(sqrt(2) + 4)/7'),
    (Op: 'radsimp';
     Text: '1/(1 + sqrt(2) + sqrt(3))';
     Found: '(-sqrt(6) + sqrt(2) + 2)/4'),
    (Op: 'radsimp';
     Text: '1/(x + sqrt(y))';
     Found: '(x - sqrt(y))/(x**2 - y)'),
    (Op: 'radsimp';
     Text: '1/(1 + I)';
     Found: '(1 - I)/2'),
    (Op: 'sqrtdenest';
     Text: 'sqrt(3 + 2*sqrt(2))';
     Found: '1 + sqrt(2)'),
    (Op: 'sqrtdenest';
     Text: 'sqrt(5 - 2*sqrt(6))';
     Found: '-sqrt(2) + sqrt(3)'),
    (Op: 'sqrtdenest';
     Text: 'sqrt(3 + sqrt(2))';
     Found: 'sqrt(sqrt(2) + 3)'),
    (Op: 'solve';
     Text: 'x**2 - 2';
     Found: '-sqrt(2);sqrt(2)'),
    (Op: 'solve';
     Text: 'x**2 + 1';
     Found: '-I;I'),
    (Op: 'solve';
     Text: 'a*x + b';
     Found: '-b/a'),
    (Op: 'solve';
     Text: 'a*x**2 + b*x + c';
     Found: '(-b - sqrt(-4*a*c + b**2))/(2*a);(-b + sqrt(-4*a*c + b**2))/(2*a)'),
    (Op: 'solve';
     Text: 'x**2 - 5*x + 6';
     Found: '2;3'),
    (Op: 'solve';
     Text: 'x**3 - 1';
     Found: '1;-1/2 - sqrt(3)*I/2;-1/2 + sqrt(3)*I/2'),
    (Op: 'solve';
     Text: 'x**3 + x + 1';
     Found: '1/((-1/2 - sqrt(3)*I/2)*(27/2 + 3*sqrt(93)/2)**(1/3)) - (-1/2 - sq' +
    'rt(3)*I/2)*(27/2 + 3*sqrt(93)/2)**(1/3)/3;-(-1/2 + sqrt(3)*I/2)*(2' +
    '7/2 + 3*sqrt(93)/2)**(1/3)/3 + 1/((-1/2 + sqrt(3)*I/2)*(27/2 + 3*s' +
    'qrt(93)/2)**(1/3));-(27/2 + 3*sqrt(93)/2)**(1/3)/3 + (27/2 + 3*sqr' +
    't(93)/2)**(-1/3)'),
    (Op: 'solve';
     Text: 'x**3 - 3*x + 1';
     Found: '-3/((-1/2 - sqrt(3)*I/2)*(27/2 + 27*sqrt(3)*I/2)**(1/3)) - (-1/2 -' +
    ' sqrt(3)*I/2)*(27/2 + 27*sqrt(3)*I/2)**(1/3)/3;-(-1/2 + sqrt(3)*I/' +
    '2)*(27/2 + 27*sqrt(3)*I/2)**(1/3)/3 - 3/((-1/2 + sqrt(3)*I/2)*(27/' +
    '2 + 27*sqrt(3)*I/2)**(1/3));-(27/2 + 27*sqrt(3)*I/2)**(1/3)/3 - 3/' +
    '(27/2 + 27*sqrt(3)*I/2)**(1/3)'),
    (Op: 'solve';
     Text: 'x**3 - 6*x**2 + 11*x - 6';
     Found: '1;2;3'),
    (Op: 'solve';
     Text: 'x**4 - 1';
     Found: '-1;1;-I;I'),
    (Op: 'solve';
     Text: 'x**4 - 5*x**2 + 6';
     Found: '-sqrt(2);sqrt(2);-sqrt(3);sqrt(3)'),
    (Op: 'solve';
     Text: 'x**4 + x**3 + x**2 + x + 1';
     Found: '-1/4 + sqrt(5)/4 - I*sqrt(sqrt(5)/8 + 5/8);-1/4 + sqrt(5)/4 + I*sq' +
    'rt(sqrt(5)/8 + 5/8);-sqrt(5)/4 - 1/4 - I*sqrt(5/8 - sqrt(5)/8);-sq' +
    'rt(5)/4 - 1/4 + I*sqrt(5/8 - sqrt(5)/8)'),
    (Op: 'solve';
     Text: 'x**4 - 10*x**2 + 1';
     Found: '-sqrt(5 - 2*sqrt(6));sqrt(5 - 2*sqrt(6));-sqrt(2*sqrt(6) + 5);sqrt' +
    '(2*sqrt(6) + 5)'),
    (Op: 'solve';
     Text: 'x**4 + 4*x + 1';
     Found: '-sqrt(2/(3*(sqrt(78)/9 + 1)**(1/3)) + 2*(sqrt(78)/9 + 1)**(1/3))/2' +
    ' - sqrt(-2*(sqrt(78)/9 + 1)**(1/3) - 2/(3*(sqrt(78)/9 + 1)**(1/3))' +
    ' + 8/sqrt(2/(3*(sqrt(78)/9 + 1)**(1/3)) + 2*(sqrt(78)/9 + 1)**(1/3' +
    ')))/2;-sqrt(2/(3*(sqrt(78)/9 + 1)**(1/3)) + 2*(sqrt(78)/9 + 1)**(1' +
    '/3))/2 + sqrt(-2*(sqrt(78)/9 + 1)**(1/3) - 2/(3*(sqrt(78)/9 + 1)**' +
    '(1/3)) + 8/sqrt(2/(3*(sqrt(78)/9 + 1)**(1/3)) + 2*(sqrt(78)/9 + 1)' +
    '**(1/3)))/2;sqrt(2/(3*(sqrt(78)/9 + 1)**(1/3)) + 2*(sqrt(78)/9 + 1' +
    ')**(1/3))/2 - sqrt(-8/sqrt(2/(3*(sqrt(78)/9 + 1)**(1/3)) + 2*(sqrt' +
    '(78)/9 + 1)**(1/3)) - 2*(sqrt(78)/9 + 1)**(1/3) - 2/(3*(sqrt(78)/9' +
    ' + 1)**(1/3)))/2;sqrt(2/(3*(sqrt(78)/9 + 1)**(1/3)) + 2*(sqrt(78)/' +
    '9 + 1)**(1/3))/2 + sqrt(-8/sqrt(2/(3*(sqrt(78)/9 + 1)**(1/3)) + 2*' +
    '(sqrt(78)/9 + 1)**(1/3)) - 2*(sqrt(78)/9 + 1)**(1/3) - 2/(3*(sqrt(' +
    '78)/9 + 1)**(1/3)))/2'),
    (Op: 'solve';
     Text: 'x**4 + x + 1';
     Found: '-sqrt(2/(3*(1/16 + sqrt(687)*I/144)**(1/3)) + 2*(1/16 + sqrt(687)*' +
    'I/144)**(1/3))/2 - sqrt(-2*(1/16 + sqrt(687)*I/144)**(1/3) + 2/sqr' +
    't(2/(3*(1/16 + sqrt(687)*I/144)**(1/3)) + 2*(1/16 + sqrt(687)*I/14' +
    '4)**(1/3)) - 2/(3*(1/16 + sqrt(687)*I/144)**(1/3)))/2;sqrt(2/(3*(1' +
    '/16 + sqrt(687)*I/144)**(1/3)) + 2*(1/16 + sqrt(687)*I/144)**(1/3)' +
    ')/2 - sqrt(-2*(1/16 + sqrt(687)*I/144)**(1/3) - 2/sqrt(2/(3*(1/16 ' +
    '+ sqrt(687)*I/144)**(1/3)) + 2*(1/16 + sqrt(687)*I/144)**(1/3)) - ' +
    '2/(3*(1/16 + sqrt(687)*I/144)**(1/3)))/2;sqrt(-2*(1/16 + sqrt(687)' +
    '*I/144)**(1/3) - 2/sqrt(2/(3*(1/16 + sqrt(687)*I/144)**(1/3)) + 2*' +
    '(1/16 + sqrt(687)*I/144)**(1/3)) - 2/(3*(1/16 + sqrt(687)*I/144)**' +
    '(1/3)))/2 + sqrt(2/(3*(1/16 + sqrt(687)*I/144)**(1/3)) + 2*(1/16 +' +
    ' sqrt(687)*I/144)**(1/3))/2;sqrt(-2*(1/16 + sqrt(687)*I/144)**(1/3' +
    ') + 2/sqrt(2/(3*(1/16 + sqrt(687)*I/144)**(1/3)) + 2*(1/16 + sqrt(' +
    '687)*I/144)**(1/3)) - 2/(3*(1/16 + sqrt(687)*I/144)**(1/3)))/2 - s' +
    'qrt(2/(3*(1/16 + sqrt(687)*I/144)**(1/3)) + 2*(1/16 + sqrt(687)*I/' +
    '144)**(1/3))/2'),
    (Op: 'solve';
     Text: 'x**5 - 1';
     Found: '1;-1/4 + sqrt(5)/4 - I*sqrt(sqrt(5)/8 + 5/8);-1/4 + sqrt(5)/4 + I*' +
    'sqrt(sqrt(5)/8 + 5/8);-sqrt(5)/4 - 1/4 - I*sqrt(5/8 - sqrt(5)/8);-' +
    'sqrt(5)/4 - 1/4 + I*sqrt(5/8 - sqrt(5)/8)'),
    (Op: 'solve';
     Text: 'x**6 - 7*x**3 - 8';
     Found: '-1;2;-1 - sqrt(3)*I;-1 + sqrt(3)*I;1/2 - sqrt(3)*I/2;1/2 + sqrt(3)' +
    '*I/2'),
    (Op: 'solve';
     Text: 'x**8 - 1';
     Found: '-1;1;-I;I;-sqrt(2)/2 - sqrt(2)*I/2;-sqrt(2)/2 + sqrt(2)*I/2;sqrt(2' +
    ')/2 - sqrt(2)*I/2;sqrt(2)/2 + sqrt(2)*I/2'),
    (Op: 'solve';
     Text: 'x**6 + x**5 + x**4 + x**3 + x**2 + x + 1';
     Found: '-cos(pi/7) - I*sin(pi/7);-cos(pi/7) + I*sin(pi/7);cos(2*pi/7) - I*' +
    'sin(2*pi/7);cos(2*pi/7) + I*sin(2*pi/7);-cos(3*pi/7) - I*sin(3*pi/' +
    '7);-cos(3*pi/7) + I*sin(3*pi/7)'),
    (Op: 'solve';
     Text: '(x + 1)**5 - 2';
     Found: '-1 + 2**(1/5);-1 + 2**(1/5)*(-1/4 + sqrt(5)/4 - I*sqrt(sqrt(5)/8 +' +
    ' 5/8));-1 + 2**(1/5)*(-1/4 + sqrt(5)/4 + I*sqrt(sqrt(5)/8 + 5/8));' +
    '-1 + 2**(1/5)*(-sqrt(5)/4 - 1/4 - I*sqrt(5/8 - sqrt(5)/8));-1 + 2*' +
    '*(1/5)*(-sqrt(5)/4 - 1/4 + I*sqrt(5/8 - sqrt(5)/8))'),
    (Op: 'solve';
     Text: '1/x - 2';
     Found: '1/2'),
    (Op: 'solve';
     Text: '1/x';
     Found: ''),
    (Op: 'solve';
     Text: '(x**2 - 1)/(x - 1)';
     Found: '-1'),
    (Op: 'solve';
     Text: 'x/(x - 1) - 1/(x - 1)';
     Found: ''),
    (Op: 'solve';
     Text: 'sqrt(x) - 2';
     Found: '4'),
    (Op: 'solve';
     Text: 'sqrt(x) + 2';
     Found: ''),
    (Op: 'solve';
     Text: 'sqrt(x + 1) - x + 1';
     Found: '3'),
    (Op: 'solve';
     Text: 'sqrt(x) + sqrt(x + 1) - 3';
     Found: '16/9'),
    (Op: 'solve';
     Text: 'x - sqrt(x) - 6';
     Found: '9'),
    (Op: 'solve';
     Text: '(x - 1)**(1/3) - 2';
     Found: '9'),
    (Op: 'solve';
     Text: 'exp(x) - 2';
     Found: 'log(2)'),
    (Op: 'solve';
     Text: 'exp(2*x) - 3*exp(x) + 2';
     Found: '0;log(2)'),
    (Op: 'solve';
     Text: 'exp(x) + exp(-x) - 4';
     Found: 'log(2 - sqrt(3));log(sqrt(3) + 2)'),
    (Op: 'solve';
     Text: 'exp(x)';
     Found: ''),
    (Op: 'solve';
     Text: '2**x - 3';
     Found: 'log(3)/log(2)'),
    (Op: 'solve';
     Text: '2**x - 5*3**x';
     Found: 'log(5)/(-log(3) + log(2))'),
    (Op: 'solve';
     Text: '4**x - 2**x - 2';
     Found: '1;I*pi/log(2)'),
    (Op: 'solve';
     Text: 'log(x) - 1';
     Found: 'E'),
    (Op: 'solve';
     Text: 'log(x) + log(x - 1) - 1';
     Found: '1/2 + sqrt(1 + 4*E)/2'),
    (Op: 'solve';
     Text: 'log(x)**2 - 1';
     Found: 'E;exp(-1)'),
    (Op: 'solve';
     Text: 'log(x) - log(2*x + 1) - 3';
     Found: 'exp(3)/(1 - 2*exp(3))'),
    (Op: 'solve';
     Text: 'sin(x)';
     Found: '0;pi'),
    (Op: 'solve';
     Text: 'sin(x) - 1/2';
     Found: 'pi/6;5*pi/6'),
    (Op: 'solve';
     Text: '2*cos(x) - 1';
     Found: 'pi/3;5*pi/3'),
    (Op: 'solve';
     Text: 'tan(x) - 1';
     Found: 'pi/4'),
    (Op: 'solve';
     Text: 'sin(x) - cos(x)';
     Found: 'pi/4'),
    (Op: 'solve';
     Text: 'sin(x) + cos(x) - 1';
     Found: '0;pi/2'),
    (Op: 'solve';
     Text: '2*sin(x) + 3*cos(x)';
     Found: '-atan(3/2)'),
    (Op: 'solve';
     Text: 'sin(x)**2 - 1/4';
     Found: '-pi/6;pi/6;5*pi/6;7*pi/6'),
    (Op: 'solve';
     Text: 'asin(x) - 1';
     Found: 'sin(1)'),
    (Op: 'solve';
     Text: 'x**2 - y';
     Found: '-sqrt(y);sqrt(y)'),
    (Op: 'solve';
     Text: 'x**2 + y*x - 1';
     Found: '-y/2 - sqrt(y**2 + 4)/2;-y/2 + sqrt(y**2 + 4)/2'),
    (Op: 'solve';
     Text: 'y*x + x + 1';
     Found: '-1/(y + 1)'),
    (Op: 'solve';
     Text: 'x*exp(x)';
     Found: '0'),
    (Op: 'solve';
     Text: '(x - 1)*(x - 2)**2';
     Found: '1;2'),
    (Op: 'solve';
     Text: 'exp(x) - a';
     Found: 'log(a)'),
    (Op: 'solve';
     Text: 'a/x + b/(x + 1)';
     Found: '-a/(a + b)'),
    (Op: 'solve';
     Text: 'x*y - z';
     Found: 'z/y'),
    (Op: 'solve';
     Text: 'x**2 - 4*x + 5';
     Found: '2 - I;2 + I'),
    (Op: 'solve';
     Text: 'x**3 + 2*x**2 + x*y';
     Found: '0;-sqrt(1 - y) - 1;sqrt(1 - y) - 1'),
    (Op: 'solve';
     Text: '3*x**3 - 2*x**2 + 5*x - 7';
     Found: '2/9 + (-1/2 - sqrt(3)*I/2)*(1447/1458 + 7*sqrt(597)/162)**(1/3) - ' +
    '41/(81*(-1/2 - sqrt(3)*I/2)*(1447/1458 + 7*sqrt(597)/162)**(1/3));' +
    '2/9 - 41/(81*(-1/2 + sqrt(3)*I/2)*(1447/1458 + 7*sqrt(597)/162)**(' +
    '1/3)) + (-1/2 + sqrt(3)*I/2)*(1447/1458 + 7*sqrt(597)/162)**(1/3);' +
    '-41/(81*(1447/1458 + 7*sqrt(597)/162)**(1/3)) + 2/9 + (1447/1458 +' +
    ' 7*sqrt(597)/162)**(1/3)'),
    (Op: 'solve';
     Text: 'x**4 + 2*x**3 - x - 7';
     Found: '-1/2 - sqrt(3 - 2*sqrt(29))/2;-1/2 + sqrt(3 - 2*sqrt(29))/2;-1/2 +' +
    ' sqrt(3 + 2*sqrt(29))/2;-sqrt(3 + 2*sqrt(29))/2 - 1/2'),
    (Op: 'system';
     Text: 'x + y - 3;x - y - 1|x;y';
     Found: '2;1'),
    (Op: 'system';
     Text: 'x + y - 3;2*x + 2*y - 6|x;y';
     Found: '3 - y;y'),
    (Op: 'system';
     Text: 'x + y - 3;x + y - 4|x;y';
     Found: ''),
    (Op: 'system';
     Text: 'a*x + b*y - 1;x - y|x;y';
     Found: '1/(a + b);1/(a + b)'),
    (Op: 'system';
     Text: 'x + y + z - 6;x - y + z - 2;2*x + y - z - 1|x;y;z';
     Found: '1;2;3'),
    (Op: 'system';
     Text: 'x + y + z - 1;x + 2*y + 3*z - 2|x;y;z';
     Found: 'z;1 - 2*z;z'),
    (Op: 'system';
     Text: 'x**2 + y**2 - 5;x*y - 2|x;y';
     Found: '-2;-1|-1;-2|1;2|2;1'),
    (Op: 'system';
     Text: 'x**2 + y**2 - 1;x - y|x;y';
     Found: '-sqrt(2)/2;-sqrt(2)/2|sqrt(2)/2;sqrt(2)/2'),
    (Op: 'system';
     Text: 'x**2 + y**2 - 1;(x - 1)**2 + y**2 - 1|x;y';
     Found: '1/2;-sqrt(3)/2|1/2;sqrt(3)/2'),
    (Op: 'system';
     Text: 'x*y - 1;x - y|x;y';
     Found: '-1;-1|1;1'),
    (Op: 'system';
     Text: 'x**2 - y**2;x + y - 2|x;y';
     Found: '1;1'),
    (Op: 'system';
     Text: 'x*y*z - 6;x + y + z - 6;x*y + y*z + x*z - 11|x;y;z';
     Found: '1;2;3|1;3;2|2;1;3|2;3;1|3;1;2|3;2;1'),
    (Op: 'system';
     Text: 'exp(x) - y;y - 2|x;y';
     Found: 'log(2);2'),
    (Op: 'definite';
     Text: 'x**2;0;1';
     Found: '1/3'),
    (Op: 'definite';
     Text: 'exp(-x**2);-oo;oo';
     Found: 'sqrt(pi)'),
    (Op: 'definite';
     Text: 'exp(-x);0;oo';
     Found: '1'),
    (Op: 'definite';
     Text: 'sin(x);0;pi';
     Found: '2'),
    (Op: 'definite';
     Text: '1/(1 + x**2);-oo;oo';
     Found: 'pi'),
    (Op: 'definite';
     Text: '1/x;1;2';
     Found: 'log(2)'),
    (Op: 'definite';
     Text: '1/x**2;1;oo';
     Found: '1'),
    (Op: 'definite';
     Text: 'log(x);0;1';
     Found: '-1'),
    (Op: 'definite';
     Text: 'x*exp(-2*x);0;oo';
     Found: '1/4'),
    (Op: 'definite';
     Text: '1/(2 + cos(x));0;2*pi';
     Found: '2*sqrt(3)*pi/3'),
    (Op: 'definite';
     Text: '1/sqrt(1 - x**2);-1;1';
     Found: 'pi'),
    (Op: 'definite';
     Text: '1/sqrt(x);0;1';
     Found: '2'),
    (Op: 'definite';
     Text: 'sqrt(1 - x**2);0;1';
     Found: 'pi/4'),
    (Op: 'definite';
     Text: 'x**2;0;a';
     Found: 'a**3/3'),
    (Op: 'definite';
     Text: '1/(x*(x + 1));1;oo';
     Found: 'log(2)'),
    (Op: 'definite';
     Text: 'exp(-x)*sin(x);0;oo';
     Found: '1/2'),
    (Op: 'definite';
     Text: 'x**2*exp(-x**2);0;oo';
     Found: 'sqrt(pi)/4'),
    (Op: 'definite';
     Text: '1/(x**4 + 1);0;oo';
     Found: 'sqrt(2)*pi/4'),
    (Op: 'definite';
     Text: 'sin(x)**2;0;pi/2';
     Found: 'pi/4'),
    (Op: 'definite';
     Text: 'x*log(x);0;1';
     Found: '-1/4'),
    (Op: 'definite';
     Text: '1/(x**2 + x + 1);-oo;oo';
     Found: '2*sqrt(3)*pi/3'),
    (Op: 'definite';
     Text: 'cos(x);a;b';
     Found: '-sin(a) + sin(b)'),
    (Op: 'definite';
     Text: 'log(x)/x**2;1;oo';
     Found: '1'),
    (Op: 'definite';
     Text: 'x**3;2;0';
     Found: '-4'),
    (Op: 'definite';
     Text: 'tan(x);0;pi/4';
     Found: '-log(sqrt(2)/2)'),
    (Op: 'definite';
     Text: 'atan(x);0;1';
     Found: '-log(2)/2 + pi/4'),
    (Op: 'definite';
     Text: 'log(x)**2;0;1';
     Found: '2'),
    (Op: 'definite';
     Text: 'exp(-x)*x**5;0;oo';
     Found: '120'),
    (Op: 'definite';
     Text: '1/(x**2 - 1);2;oo';
     Found: 'log(3)/2'),
    (Op: 'definite';
     Text: 'sin(x)*cos(x);0;pi/2';
     Found: '1/2'),
    (Op: 'definite';
     Text: '1/(5 + 4*cos(x));0;2*pi';
     Found: '2*pi/3'),
    (Op: 'number';
     Text: '(cos((E)*(1/2)) - E)';
     Found: '-2.5082031703175827'),
    (Op: 'number';
     Text: '((x)*((5/3)*(pi)) - y)';
     Found: '0.993994752564138'),
    (Op: 'number';
     Text: 'asinh(sqrt(x))';
     Found: '0.6151220046560765'),
    (Op: 'number';
     Text: 'cos((x)/(x))';
     Found: '0.5403023058681398'),
    (Op: 'number';
     Text: 'atan(((12)/(1/2))*((x + 3)))';
     Found: '1.5586441472453896'),
    (Op: 'number';
     Text: '1/2';
     Found: '0.5'),
    (Op: 'number';
     Text: '-4';
     Found: '-4.0'),
    (Op: 'number';
     Text: 'E';
     Found: '2.718281828459045'),
    (Op: 'number';
     Text: '(((2)*(y))**3)/((-1 + (1/2)*(E)))';
     Found: '43.506599724291654'),
    (Op: 'number';
     Text: 'cosh(sinh((-1 + E)))';
     Found: '7.457072629302085'),
    (Op: 'number';
     Text: '(((1/2 + z))/((-1)*(y)) + ((y)**3)**(-x))';
     Found: '-0.7494123543303336'),
    (Op: 'number';
     Text: '((1/2 + y))/(log(12))';
     Found: '0.7042518076682281'),
    (Op: 'number';
     Text: '(-4 - (-4)**(-2))';
     Found: '-4.0625'),
    (Op: 'number';
     Text: '((5/3 + 1/2) - (pi + x))';
     Found: '-1.4034974154945552'),
    (Op: 'number';
     Text: '((-1 - -1) - -1)';
     Found: '1.0'),
    (Op: 'number';
     Text: 'sqrt(E)';
     Found: '1.6487212707001282'),
    (Op: 'number';
     Text: '((z)**(1/3))**3';
     Found: '1.375'),
    (Op: 'number';
     Text: '(x + (1/2 - 5/3))';
     Found: '-0.7380952380952381'),
    (Op: 'number';
     Text: 'exp((5/3)/(-4))';
     Found: '0.6592406302004438'),
    (Op: 'number';
     Text: '((y)/(-4) - (x + -1))';
     Found: '0.25892857142857145'),
    (Op: 'number';
     Text: 'sec(sin(x))';
     Found: '1.0930328282136705'),
    (Op: 'number';
     Text: '((z + (z)/(3)) - (tanh(x) - (-1 + 5/3)))';
     Found: '2.095873260242141'),
    (Op: 'number';
     Text: 'cosh(((z)**(-1))*((2)/(x)))';
     Found: '14.908312391115375'),
    (Op: 'number';
     Text: '(((5/3)*(12) - (12 + 2)))*(((12 - E) + (1/2 + -4)))';
     Found: '34.69030902924573'),
    (Op: 'number';
     Text: '(((E + -1) + (pi + x)))*(((z - 2) - (3)/(-1)))';
     Found: '12.560059037723134'),
    (Op: 'number';
     Text: '((5/3)/(12))/((12)*(-1))';
     Found: '-0.011574074074074073'),
    (Op: 'number';
     Text: 'sin(y)';
     Found: '0.9489846193555862'),
    (Op: 'number';
     Text: '(((x + pi))**(-2))**(-1/2)';
     Found: '3.570164082161222'),
    (Op: 'number';
     Text: '(((5/3)**(3/2))*((y)/(2)))**x';
     Found: '1.13536907487094'),
    (Op: 'number';
     Text: '((12)**(-2) - (1/2)*(-4))';
     Found: '2.0069444444444446'),
    (Op: 'number';
     Text: '((1/2)*(x))*(sin(x))';
     Found: '0.08905111178422544'),
    (Op: 'number';
     Text: '((-1 + 5/3))*((1/2)*(E))';
     Found: '0.9060939428196817'),
    (Op: 'number';
     Text: '((pi - x) + (z - 2))';
     Found: '2.0880212250183647'),
    (Op: 'number';
     Text: 'cot(((y)*(3))/((x)**x))';
     Found: '-0.8077252441982078'),
    (Op: 'number';
     Text: 'E';
     Found: '2.718281828459045'),
    (Op: 'number';
     Text: '(12)*((E - 3))';
     Found: '-3.380618058491457'),
    (Op: 'number';
     Text: 'y';
     Found: '1.25'),
    (Op: 'number';
     Text: '((-1 + (3)/(-1)) - ((x)*(-1) + (x + -4)))';
     Found: '0.0'),
    (Op: 'number';
     Text: '(E)*((cot(5/3) + (x)*(y)))';
     Found: '1.1948184489556952'),
    (Op: 'number';
     Text: '((acos(-1))*((2 + x)))*(((x + 2) - (12)*(z)))';
     Found: '-107.35912037624712'),
    (Op: 'number';
     Text: '((2)**(-x))*((x + -1))';
     Found: '-0.424569796896271'),
    (Op: 'number';
     Text: '(3)**(-1)';
     Found: '0.3333333333333333'),
    (Op: 'number';
     Text: '((y)*(5/3))*((x + pi))';
     Found: '7.437841837835879'),
    (Op: 'number';
     Text: '(((2 - 1/2))*((x)**(-x)) + (x)*((y)*(-1)))';
     Found: '1.6210148016446386'),
    (Op: 'number';
     Text: '-4';
     Found: '-4.0'),
    (Op: 'number';
     Text: '((2 - y) + (-4 - pi))';
     Found: '-6.391592653589793'),
    (Op: 'number';
     Text: '((x)/(pi) + (5/3)*(-1))';
     Found: '-1.5302481440164706'),
    (Op: 'number';
     Text: '3';
     Found: '3.0'),
    (Op: 'number';
     Text: '(((5/3 - 5/3) + (x)**(1/3)))**(-x)';
     Found: '1.1286729380538911'),
    (Op: 'number';
     Text: '(((x)**2)/((12 - E)))*(((x)/(pi) - (I)/(I)))';
     Found: '-0.01708918576413831'),
    (Op: 'number';
     Text: '((x)**y)**(1/2)';
     Found: '0.5888633281538089'),
    (Op: 'number';
     Text: '((x - x))*((x)**(-1/2))';
     Found: '0.0'),
    (Op: 'number';
     Text: '(exp(-4))*((z)**(1/3))';
     Found: '0.02036680811730096'),
    (Op: 'number';
     Text: '(((y + -1))*(atan(-4)))*(tanh(atan(12)))';
     Found: '-0.29926765802550137'),
    (Op: 'number';
     Text: '(((12)*(1/2) - (2)**(-2)))/(((3)/(pi) - (x)/(x)))';
     Found: '-127.57835452731054'),
    (Op: 'number';
     Text: 'exp(x)';
     Found: '1.53506300925521'),
    (Op: 'number';
     Text: '(((-1)*(z) + (-1)/(-1)))*(((12)**(-1))**(1/2))';
     Found: '-0.10825317547305482'),
    (Op: 'number';
     Text: '(((2)*(12))/((z)*(2)))**(2*x)';
     Found: '6.404235988157647'),
    (Op: 'number';
     Text: '((pi)**(-1/2))**(1/3)';
     Found: '0.8263074871107581'),
    (Op: 'number';
     Text: 'cosh(((x)**3)**(-1))';
     Found: '164482.01685034527'),
    (Op: 'number';
     Text: 'sinh((x - 2))';
     Found: '-2.30288577699394'),
    (Op: 'number';
     Text: '((sinh(x))**(-1/2) + (sec(5/3))*((x)**(2*x)))';
     Found: '-3.5488082950388162'),
    (Op: 'number';
     Text: '(((pi)/(2) - (x)**(-x)))*(((1/2)**x)*((E - 2)))';
     Found: '0.07096730998123149'),
    (Op: 'number';
     Text: '(((1/2)/(5/3) + (pi)*(5/3)))**2';
     Found: '30.647160434393566'),
    (Op: 'number';
     Text: '5/3';
     Found: '1.6666666666666667'),
    (Op: 'number';
     Text: '((E)**3)**2';
     Found: '403.4287934927351'),
    (Op: 'number';
     Text: 'sec((1/2)**2)';
     Found: '1.0320850239843857'),
    (Op: 'number';
     Text: '((x - -4))*((z)*(z))';
     Found: '8.372767857142858'),
    (Op: 'number';
     Text: '((x - 1/2) + (z)*(E))';
     Found: '3.6662089427026157'),
    (Op: 'number';
     Text: '((12 + y))/(sqrt(z))';
     Found: '11.299637966847353'),
    (Op: 'number';
     Text: '(((1/2 + z))**x)**(-1/2)';
     Found: '0.8739764440387898'),
    (Op: 'number';
     Text: '((y)**(1/3))**3';
     Found: '1.25'),
    (Op: 'number';
     Text: 'sqrt((3)*(x))';
     Found: '1.1338934190276817'),
    (Op: 'number';
     Text: '(log(pi))*((x - -1))';
     Found: '1.635328408356286'),
    (Op: 'number';
     Text: '(y)/((3 + x))';
     Found: '0.3645833333333333'),
    (Op: 'number';
     Text: '(cos((x)*(-4)))*(((1/2)*(12) + (E)**3))';
     Found: '-3.7301667074911595'),
    (Op: 'number';
     Text: '(((1/2 + x))/(cosh(-1)) - ((12)**(1/3))*((5/3)*(3)))';
     Found: '-10.845377742845425'),
    (Op: 'number';
     Text: '(sqrt(1/2))**2';
     Found: '0.5'),
    (Op: 'number';
     Text: 'asinh(cos(I))';
     Found: '1.2184249125858766'),
    (Op: 'number';
     Text: '(sqrt(E) - (2)/(5/3))';
     Found: '0.4487212707001281'),
    (Op: 'number';
     Text: '((2)*(pi) - (x + 1/2))';
     Found: '5.354613878608158'),
    (Op: 'number';
     Text: 'cos(((x - y))**3)';
     Found: '0.8502929152329821'),
    (Op: 'number';
     Text: '((pi + y))*(tan(pi))';
     Found: '0.0'),
    (Op: 'number';
     Text: '((x - 3) - (y - -1))';
     Found: '-4.821428571428571'),
    (Op: 'number';
     Text: '(x)**(-1)';
     Found: '2.3333333333333335'),
    (Op: 'number';
     Text: '(((-1)/(3) - (z)/(pi)) - z)';
     Found: '-2.1460094268360455'),
    (Op: 'number';
     Text: '((E + E) - exp(2))';
     Found: '-1.9524924420125598'),
    (Op: 'number';
     Text: 'pi';
     Found: '3.141592653589793'),
    (Op: 'number';
     Text: '(x)*(((-4 - y) + -4))';
     Found: '-3.9642857142857144'),
    (Op: 'number';
     Text: '(tan((x - 1/2)))*(((1/2)/(z) + cosh(I)))';
     Found: '-0.06467708028771892'),
    (Op: 'number';
     Text: '(pi)*((3)*(3))';
     Found: '28.274333882308138'),
    (Op: 'number';
     Text: '(exp(E))*(-1)';
     Found: '-15.154262241479264'),
    (Op: 'number';
     Text: '((2 - 12) - (12 + pi))';
     Found: '-25.141592653589793'),
    (Op: 'number';
     Text: 'pi';
     Found: '3.141592653589793'),
    (Op: 'number';
     Text: '((x)*(-4) + (x - -1))';
     Found: '-0.2857142857142857'),
    (Op: 'number';
     Text: '(cos((x)*(x)))*((cot(x) + 1/2))';
     Found: '2.643470261925893'),
    (Op: 'number';
     Text: '(((-4)/(E) + log(2)))*(x)';
     Found: '-0.3335873931967817'),
    (Op: 'number';
     Text: '(sec((x + z)) - ((-4)/(I))*(I))';
     Found: '-0.3350346143533464'),
    (Op: 'number';
     Text: '(cos(y))*(1/2)';
     Found: '0.15766118119763434'),
    (Op: 'number';
     Text: '(exp(pi))*((5/3 - z))';
     Found: '6.74936868456062'),
    (Op: 'number';
     Text: '(((z)**(-1/2) + E))/(((2 + 5/3))**(1/2))';
     Found: '1.86493815819048'),
    (Op: 'number';
     Text: '(x + ((5/3 - 1/2))*((3 - 2)))';
     Found: '1.5952380952380953'),
    (Op: 'number';
     Text: '((x)**2 + (5/3 - x))';
     Found: '1.4217687074829932'),
    (Op: 'number';
     Text: '((z + -1))*((x + x))';
     Found: '0.32142857142857145'),
    (Op: 'number';
     Text: '(((-4 - -1))**3 + (sin(3))**(1/2))';
     Found: '-26.62434056905241'),
    (Op: 'number';
     Text: '((pi)*((z + 2)) - ((2)/(-4))*(E))';
     Found: '11.962016120095075'),
    (Op: 'number';
     Text: '1/2';
     Found: '0.5'),
    (Op: 'number';
     Text: '12';
     Found: '12.0'),
    (Op: 'number';
     Text: '((x - -4))*((z + z))';
     Found: '12.178571428571429'),
    (Op: 'number';
     Text: 'sinh(tanh(y))';
     Found: '0.9537427299896869'),
    (Op: 'number';
     Text: '(pi)*(12)';
     Found: '37.69911184307752'),
    (Op: 'number';
     Text: 'asin(((x)*(1/2))*((-4)*(x)))';
     Found: '-0.3761549117643501'),
    (Op: 'number';
     Text: '(x)*((x)/(cosh(y)))';
     Found: '0.09726283998478286'),
    (Op: 'number';
     Text: '3';
     Found: '3.0'),
    (Op: 'number';
     Text: '((pi - 5/3))*((3)**(-1/2))';
     Found: '0.8515489155848416'),
    (Op: 'number';
     Text: '(((12 - z))*((12)*(x)))*(sqrt(E))';
     Found: '90.090840863257'),
    (Op: 'number';
     Text: '5/3';
     Found: '1.6666666666666667'),
    (Op: 'number';
     Text: '((2)**(-x))*((1/2 + 12))';
     Found: '9.287464307105928'),
    (Op: 'number';
     Text: '(z)*((z - x))';
     Found: '1.3013392857142858'),
    (Op: 'number';
     Text: 'atan(asinh(12))';
     Found: '1.2661026017437569'),
    (Op: 'number';
     Text: '((sin(x) - (2)*(x)))**(-1)';
     Found: '-2.264641462259664'),
    (Op: 'number';
     Text: '((y - z))*((y)**(2*x))';
     Found: '-0.15134766967609334'),
    (Op: 'number';
     Text: '(((z)*(pi))*((x)*(12)))/((2 - (z)*(1/2)))';
     Found: '16.926131847912355'),
    (Op: 'number';
     Text: '(((5/3 + x))/((5/3 - -4)) - ((pi + x) - (pi)*(1/2)))';
     Found: '-1.6296198562066613'),
    (Op: 'number';
     Text: 'pi';
     Found: '3.141592653589793'),
    (Op: 'number';
     Text: '((y + 1/2))**(-1/2)';
     Found: '0.7559289460184545'),
    (Op: 'number';
     Text: 'cos((x)**(1/3))';
     Found: '0.7289924462980206'),
    (Op: 'number';
     Text: '(((3)*(2))/(acos(x)))**(3/2)';
     Found: '12.269573905095159'),
    (Op: 'number';
     Text: '((1/2)/(x))*((x + 3))';
     Found: '4.0'),
    (Op: 'number';
     Text: 'y';
     Found: '1.25'),
    (Op: 'number';
     Text: '(1/2)*(((x - -4))**y)';
     Found: '3.2121777654877324'),
    (Op: 'number';
     Text: '((z)*(2))*(x)';
     Found: '1.1785714285714286'),
    (Op: 'number';
     Text: '(((y)**(2*x))**(-x))*(((E)**(1/3))*((x)*(2)))';
     Found: '1.102093500172753'),
    (Op: 'number';
     Text: 'atan(((3)*(pi))*((5/3)*(x)))';
     Found: '1.42333004301078'),
    (Op: 'number';
     Text: '(sin(x) - (x + x))';
     Found: '-0.44157100214980516'),
    (Op: 'number';
     Text: 'log(((5/3)**(-1/2))*((y)**(1/3)))';
     Found: '-0.1810316281115921'),
    (Op: 'number';
     Text: '((pi + x) - tanh(E))';
     Found: '2.578835166360622'),
    (Op: 'number';
     Text: '((sqrt(y))*((3)*(2)))/(cot((x)*(2)))';
     Found: '7.747076689293531'),
    (Op: 'number';
     Text: '((E)**(2*x))/(y)';
     Found: '1.8851347539069285'),
    (Op: 'number';
     Text: '(sin(y))**x';
     Found: '0.9778087777102981'),
    (Op: 'number';
     Text: '((x - x))*((x)/(y))';
     Found: '0.0'),
    (Op: 'number';
     Text: '12';
     Found: '12.0'),
    (Op: 'number';
     Text: '((sec(pi) + (-4 + 12)) - (E)/(3))';
     Found: '6.093906057180318'),
    (Op: 'number';
     Text: 'atan((-1)*(-1))';
     Found: '0.7853981633974483'),
    (Op: 'number';
     Text: 'x';
     Found: '0.42857142857142855'),
    (Op: 'number';
     Text: 'asinh(sec((12)*(1/2)))';
     Found: '0.9104036841160892'),
    (Op: 'number';
     Text: '(1/2 - ((5/3)*(y))*(y))';
     Found: '-2.1041666666666665'),
    (Op: 'number';
     Text: '(((2 + 1/2))**2)*(((pi)*(5/3))*((3)*(-1)))';
     Found: '-98.17477042468104'),
    (Op: 'number';
     Text: '((1/2)*(y))**(-1/2)';
     Found: '1.2649110640673518'),
    (Op: 'number';
     Text: 'x';
     Found: '0.42857142857142855'),
    (Op: 'number';
     Text: 'sec((-1 - x))';
     Found: '7.054877914325443'),
    (Op: 'number';
     Text: 'cos((12)*(3))';
     Found: '-0.12796368962740468'),
    (Op: 'number';
     Text: 'log((E)*(1/2))';
     Found: '0.3068528194400547'),
    (Op: 'number';
     Text: '((5/3)**x + (1/2)*(5/3))';
     Found: '2.0780715839298067'),
    (Op: 'number';
     Text: '((5/3)**(-1))/((z - 5/3))';
     Found: '-2.057142857142857'),
    (Op: 'number';
     Text: '((pi - -1) - 12)';
     Found: '-7.858407346410207'),
    (Op: 'number';
     Text: '((-1)*(12))/((x + y))';
     Found: '-7.148936170212766'),
    (Op: 'number';
     Text: '(((12 + -1))**(1/2) - ((-4 - E))/((z + x)))';
     Found: '7.0416127348475435'),
    (Op: 'number';
     Text: '(((x)*(x))*((5/3)*(5/3)))*(3)';
     Found: '1.530612244897959'),
    (Op: 'number';
     Text: '((x)*(x) + (-4)*(12))';
     Found: '-47.816326530612244'),
    (Op: 'number';
     Text: '(((1/2 + 2))/((-4 + 3)) + (log(z) + (x)*(2)))';
     Found: '-1.3244034117386083'),
    (Op: 'number';
     Text: '(cot(-4))*(x)';
     Found: '-0.3701533519074071'),
    (Op: 'number';
     Text: '((1/2 + -1) - asinh(y))';
     Found: '-1.5475930126492587'),
    (Op: 'number';
     Text: '3';
     Found: '3.0'),
    (Op: 'number';
     Text: '(tanh(2))*(exp(x))';
     Found: '1.4798430780762013'),
    (Op: 'number';
     Text: '(((12 - -4) - (pi)*(1/2)))*(12)';
     Found: '173.15044407846125'),
    (Op: 'number';
     Text: '(((5/3)*(z) + exp(x)))*(((z + E) + (x)/(x)))';
     Found: '19.490612720797866'),
    (Op: 'number';
     Text: '((pi + x) - (x - 5/3))';
     Found: '4.80825932025646'),
    (Op: 'number';
     Text: '((3 + y) - (2 - E))';
     Found: '4.9682818284590455'),
    (Op: 'number';
     Text: '((1/2 - 12))*((y)*(3))';
     Found: '-43.125'),
    (Op: 'number';
     Text: '((5/3)*(5/3))*((z)**(3/2))';
     Found: '4.478695603998067'),
    (Op: 'number';
     Text: '(12 + 5/3)';
     Found: '13.666666666666666'),
    (Op: 'number';
     Text: '((5/3 + E) - sec(2))';
     Found: '6.7879464568480925'),
    (Op: 'number';
     Text: '((pi + z) + (-1 - (pi)**(3/2)))';
     Found: '-2.0517353432419148'),
    (Op: 'number';
     Text: '(((2)/(x))*((x)*(3)))*(((pi)/(1/2))**(1/2))';
     Found: '15.039769647786002'),
    (Op: 'number';
     Text: 'y';
     Found: '1.25'),
    (Op: 'number';
     Text: '((x + pi))*(x)';
     Found: '1.5300703209262378'),
    (Op: 'number';
     Text: '((-1 + x))**(-1)';
     Found: '-1.75'),
    (Op: 'number';
     Text: '((5/3 + pi))**(3/2)';
     Found: '10.543427672976716'),
    (Op: 'number';
     Text: '(pi + (3)*(E))';
     Found: '11.296438138966929'),
    (Op: 'number';
     Text: '((y + z))**(-x)';
     Found: '0.66126137194812'),
    (Op: 'number';
     Text: '((x)**(3/2) + (y)/(x))';
     Found: '3.197232525541514'),
    (Op: 'number';
     Text: '(tan((5/3 - z)))/(((I - I) - sqrt(E)))';
     Found: '-0.18209795702200007'),
    (Op: 'number';
     Text: '(((3)/(x))**y + ((pi + -4))/((y - x)))';
     Found: '10.341018292776422'),
    (Op: 'number';
     Text: '((3)/(pi))*((y)*(-1))';
     Found: '-1.193662073189215'));
