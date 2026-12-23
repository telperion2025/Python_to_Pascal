{ Lib/numbers.py of CPython 3.12.13, written by src/numbers_goldens.py }

const
  NUMBERS_SOURCE =
    '# Copyright 2007 Google, Inc. All Rights Reserved.'#10 +
    '# Licensed to PSF under a Contributor Agreement.'#10#10 +
    '"""Abstract Base Classes (ABCs) for numbers, according to PEP' +
    ' 3141.'#10#10 +
    'TODO: Fill out more detailed documentation on the operators."' +
    '""'#10#10 +
    '############ Maintenance notes ##############################' +
    '###########'#10'#'#10 +
    '# ABCs are different from other standard library modules in t' +
    'hat they'#10 +
    '# specify compliance tests.  In general, once an ABC has been' +
    ' published,'#10 +
    '# new methods (either abstract or concrete) cannot be added.' +
    #10'#'#10 +
    '# Though classes that inherit from an ABC would automatically' +
    ' receive a'#10 +
    '# new mixin method, registered classes would become non-compl' +
    'iant and'#10 +
    '# violate the contract promised by ``isinstance(someobj, Some' +
    'ABC)``.'#10'#'#10 +
    '# Though irritating, the correct procedure for adding new abs' +
    'tract or'#10 +
    '# mixin methods is to create a new ABC as a subclass of the p' +
    'revious'#10'# ABC.'#10'#'#10 +
    '# Because they are so hard to change, new ABCs should have th' +
    'eir APIs'#10'# carefully thought through prior to publication.' +
    #10'#'#10 +
    '# Since ABCMeta only checks for the presence of methods, it i' +
    's possible'#10 +
    '# to alter the signature of a method by adding optional argum' +
    'ents'#10 +
    '# or changing parameter names.  This is still a bit dubious b' +
    'ut at'#10 +
    '# least it won''t cause isinstance() to return an incorrect r' +
    'esult.'#10'#'#10'#'#10 +
    '#############################################################' +
    '##########'#10#10'from abc import ABCMeta, abstractmethod'#10 +
    #10 +
    '__all__ = ["Number", "Complex", "Real", "Rational", "Integral' +
    '"]'#10#10'class Number(metaclass=ABCMeta):'#10 +
    '    """All numbers inherit from this class.'#10#10 +
    '    If you just want to check if an argument x is a number, w' +
    'ithout'#10'    caring what kind, use isinstance(x, Number).'#10 +
    '    """'#10'    __slots__ = ()'#10#10 +
    '    # Concrete numeric types must provide their own hash impl' +
    'ementation'#10'    __hash__ = None'#10#10#10 +
    '## Notes on Decimal'#10'## ----------------'#10 +
    '## Decimal has all of the methods specified by the Real abc, ' +
    'but it should'#10 +
    '## not be registered as a Real because decimals do not intero' +
    'perate with'#10 +
    '## binary floats (i.e.  Decimal(''3.14'') + 2.71828 is undefi' +
    'ned).  But,'#10 +
    '## abstract reals are expected to interoperate (i.e. R1 + R2 ' +
    'should be'#10 +
    '## expected to work if R1 and R2 are both Reals).'#10#10 +
    'class Complex(Number):'#10 +
    '    """Complex defines the operations that work on the builti' +
    'n complex type.'#10#10 +
    '    In short, those are: a conversion to complex, .real, .ima' +
    'g, +, -,'#10'    *, /, **, abs(), .conjugate, ==, and !=.'#10 +
    #10 +
    '    If it is given heterogeneous arguments, and doesn''t have' +
    ' special'#10 +
    '    knowledge about them, it should fall back to the builtin ' +
    'complex'#10'    type as described below.'#10'    """'#10#10 +
    '    __slots__ = ()'#10#10'    @abstractmethod'#10 +
    '    def __complex__(self):'#10 +
    '        """Return a builtin complex instance. Called for comp' +
    'lex(self)."""'#10#10'    def __bool__(self):'#10 +
    '        """True if self != 0. Called for bool(self)."""'#10 +
    '        return self != 0'#10#10'    @property'#10 +
    '    @abstractmethod'#10'    def real(self):'#10 +
    '        """Retrieve the real component of this number.'#10#10 +
    '        This should subclass Real.'#10'        """'#10 +
    '        raise NotImplementedError'#10#10'    @property'#10 +
    '    @abstractmethod'#10'    def imag(self):'#10 +
    '        """Retrieve the imaginary component of this number.'#10 +
    #10'        This should subclass Real.'#10'        """'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __add__(self, other):'#10 +
    '        """self + other"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __radd__(self, other):'#10 +
    '        """other + self"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __neg__(self):'#10'        """-self"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __pos__(self):'#10'        """+self"""'#10 +
    '        raise NotImplementedError'#10#10 +
    '    def __sub__(self, other):'#10'        """self - other"""' +
    #10'        return self + -other'#10#10 +
    '    def __rsub__(self, other):'#10'        """other - self"""' +
    #10'        return -self + other'#10#10'    @abstractmethod'#10 +
    '    def __mul__(self, other):'#10'        """self * other"""' +
    #10'        raise NotImplementedError'#10#10 +
    '    @abstractmethod'#10'    def __rmul__(self, other):'#10 +
    '        """other * self"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __truediv__(self, other):'#10 +
    '        """self / other: Should promote to float when necessa' +
    'ry."""'#10'        raise NotImplementedError'#10#10 +
    '    @abstractmethod'#10'    def __rtruediv__(self, other):'#10 +
    '        """other / self"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __pow__(self, exponent):'#10 +
    '        """self ** exponent; should promote to float or compl' +
    'ex when necessary."""'#10'        raise NotImplementedError'#10 +
    #10'    @abstractmethod'#10'    def __rpow__(self, base):'#10 +
    '        """base ** self"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __abs__(self):'#10 +
    '        """Returns the Real distance from 0. Called for abs(s' +
    'elf)."""'#10'        raise NotImplementedError'#10#10 +
    '    @abstractmethod'#10'    def conjugate(self):'#10 +
    '        """(x+y*i).conjugate() returns (x-y*i)."""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __eq__(self, other):'#10 +
    '        """self == other"""'#10 +
    '        raise NotImplementedError'#10#10 +
    'Complex.register(complex)'#10#10#10'class Real(Complex):'#10 +
    '    """To Complex, Real adds the operations that work on real' +
    ' numbers.'#10#10 +
    '    In short, those are: a conversion to float, trunc(), divm' +
    'od,'#10'    %, <, <=, >, and >=.'#10#10 +
    '    Real also provides defaults for the derived operations.'#10 +
    '    """'#10#10'    __slots__ = ()'#10#10'    @abstractmethod' +
    #10'    def __float__(self):'#10 +
    '        """Any Real can be converted to a native float object' +
    '.'#10#10'        Called for float(self)."""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __trunc__(self):'#10 +
    '        """trunc(self): Truncates self to an Integral.'#10#10 +
    '        Returns an Integral i such that:'#10 +
    '          * i > 0 iff self > 0;'#10 +
    '          * abs(i) <= abs(self);'#10 +
    '          * for any Integral j satisfying the first two condi' +
    'tions,'#10 +
    '            abs(i) >= abs(j) [i.e. i has "maximal" abs among ' +
    'those].'#10'        i.e. "truncate towards 0".'#10'        """' +
    #10'        raise NotImplementedError'#10#10 +
    '    @abstractmethod'#10'    def __floor__(self):'#10 +
    '        """Finds the greatest Integral <= self."""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __ceil__(self):'#10 +
    '        """Finds the least Integral >= self."""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __round__(self, ndigits=None):'#10 +
    '        """Rounds self to ndigits decimal places, defaulting ' +
    'to 0.'#10#10 +
    '        If ndigits is omitted or None, returns an Integral, o' +
    'therwise'#10'        returns a Real. Rounds half toward even.' +
    #10'        """'#10'        raise NotImplementedError'#10#10 +
    '    def __divmod__(self, other):'#10 +
    '        """divmod(self, other): The pair (self // other, self' +
    ' % other).'#10#10 +
    '        Sometimes this can be computed faster than the pair o' +
    'f'#10'        operations.'#10'        """'#10 +
    '        return (self // other, self % other)'#10#10 +
    '    def __rdivmod__(self, other):'#10 +
    '        """divmod(other, self): The pair (other // self, othe' +
    'r % self).'#10#10 +
    '        Sometimes this can be computed faster than the pair o' +
    'f'#10'        operations.'#10'        """'#10 +
    '        return (other // self, other % self)'#10#10 +
    '    @abstractmethod'#10'    def __floordiv__(self, other):'#10 +
    '        """self // other: The floor() of self/other."""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __rfloordiv__(self, other):'#10 +
    '        """other // self: The floor() of other/self."""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __mod__(self, other):'#10 +
    '        """self % other"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __rmod__(self, other):'#10 +
    '        """other % self"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __lt__(self, other):'#10'        """self < other'#10 +
    #10 +
    '        < on Reals defines a total ordering, except perhaps f' +
    'or NaN."""'#10'        raise NotImplementedError'#10#10 +
    '    @abstractmethod'#10'    def __le__(self, other):'#10 +
    '        """self <= other"""'#10 +
    '        raise NotImplementedError'#10#10 +
    '    # Concrete implementations of Complex abstract methods.'#10 +
    '    def __complex__(self):'#10 +
    '        """complex(self) == complex(float(self), 0)"""'#10 +
    '        return complex(float(self))'#10#10'    @property'#10 +
    '    def real(self):'#10 +
    '        """Real numbers are their real component."""'#10 +
    '        return +self'#10#10'    @property'#10 +
    '    def imag(self):'#10 +
    '        """Real numbers have no imaginary component."""'#10 +
    '        return 0'#10#10'    def conjugate(self):'#10 +
    '        """Conjugate is a no-op for Reals."""'#10 +
    '        return +self'#10#10'Real.register(float)'#10#10#10 +
    'class Rational(Real):'#10 +
    '    """.numerator and .denominator should be in lowest terms.' +
    '"""'#10#10'    __slots__ = ()'#10#10'    @property'#10 +
    '    @abstractmethod'#10'    def numerator(self):'#10 +
    '        raise NotImplementedError'#10#10'    @property'#10 +
    '    @abstractmethod'#10'    def denominator(self):'#10 +
    '        raise NotImplementedError'#10#10 +
    '    # Concrete implementation of Real''s conversion to float.' +
    #10'    def __float__(self):'#10 +
    '        """float(self) = self.numerator / self.denominator'#10 +
    #10 +
    '        It''s important that this conversion use the integer''s' +
    ' "true"'#10 +
    '        division rather than casting one side to float before' +
    ' dividing'#10 +
    '        so that ratios of huge integers convert without overf' +
    'lowing.'#10#10'        """'#10 +
    '        return int(self.numerator) / int(self.denominator)'#10 +
    #10#10'class Integral(Rational):'#10 +
    '    """Integral adds methods that work on integral numbers.'#10 +
    #10 +
    '    In short, these are conversion to int, pow with modulus, ' +
    'and the'#10'    bit-string operations.'#10'    """'#10#10 +
    '    __slots__ = ()'#10#10'    @abstractmethod'#10 +
    '    def __int__(self):'#10'        """int(self)"""'#10 +
    '        raise NotImplementedError'#10#10 +
    '    def __index__(self):'#10 +
    '        """Called whenever an index is needed, such as in sli' +
    'cing"""'#10'        return int(self)'#10#10 +
    '    @abstractmethod'#10 +
    '    def __pow__(self, exponent, modulus=None):'#10 +
    '        """self ** exponent % modulus, but maybe faster.'#10#10 +
    '        Accept the modulus argument if you want to support th' +
    'e'#10 +
    '        3-argument version of pow(). Raise a TypeError if exp' +
    'onent < 0'#10 +
    '        or any argument isn''t Integral. Otherwise, just impl' +
    'ement the'#10'        2-argument version described in Complex.' +
    #10'        """'#10'        raise NotImplementedError'#10#10 +
    '    @abstractmethod'#10'    def __lshift__(self, other):'#10 +
    '        """self << other"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __rlshift__(self, other):'#10 +
    '        """other << self"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __rshift__(self, other):'#10 +
    '        """self >> other"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __rrshift__(self, other):'#10 +
    '        """other >> self"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __and__(self, other):'#10 +
    '        """self & other"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __rand__(self, other):'#10 +
    '        """other & self"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __xor__(self, other):'#10 +
    '        """self ^ other"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __rxor__(self, other):'#10 +
    '        """other ^ self"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __or__(self, other):'#10'        """self | other"""' +
    #10'        raise NotImplementedError'#10#10 +
    '    @abstractmethod'#10'    def __ror__(self, other):'#10 +
    '        """other | self"""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def __invert__(self):'#10'        """~self"""'#10 +
    '        raise NotImplementedError'#10#10 +
    '    # Concrete implementations of Rational and Real abstract ' +
    'methods.'#10'    def __float__(self):'#10 +
    '        """float(self) == float(int(self))"""'#10 +
    '        return float(int(self))'#10#10'    @property'#10 +
    '    def numerator(self):'#10 +
    '        """Integers are their own numerators."""'#10 +
    '        return +self'#10#10'    @property'#10 +
    '    def denominator(self):'#10 +
    '        """Integers have a denominator of 1."""'#10 +
    '        return 1'#10#10'Integral.register(int)'#10;
