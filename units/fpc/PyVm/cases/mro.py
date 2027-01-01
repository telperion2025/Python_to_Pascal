def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# MRO basics
class A:
    pass
class B(A):
    pass
class C(A):
    pass
class D(B, C):
    pass

print('mro D', [c.__name__ for c in D.__mro__])
print('mro B', [c.__name__ for c in B.__mro__])
print('mro C', [c.__name__ for c in C.__mro__])
print('mro A', [c.__name__ for c in A.__mro__])

# MRO linearization
class O:
    pass
class X(O):
    pass
class Y(O):
    pass
class Z(X, Y):
    pass
print('mro Z', [c.__name__ for c in Z.__mro__])

# diamond problem
class Base:
    def method(self):
        return 'Base'
class Left(Base):
    def method(self):
        return 'Left>' + super().method()
class Right(Base):
    def method(self):
        return 'Right>' + super().method()
class Diamond(Left, Right):
    def method(self):
        return 'Diamond>' + super().method()
d = Diamond()
print('diamond', d.method())
print('diamond mro', [c.__name__ for c in Diamond.__mro__])

# MRO method resolution order
class A1:
    def who(self):
        return 'A1'
class B1(A1):
    def who(self):
        return 'B1'
class C1(A1):
    def who(self):
        return 'C1'
class D1(B1, C1):
    pass
d1 = D1()
print('mro method', d1.who())
print('mro D1', [c.__name__ for c in D1.__mro__])

# super() follows MRO
class A2:
    def chain(self):
        return ['A2']
class B2(A2):
    def chain(self):
        return ['B2'] + super().chain()
class C2(A2):
    def chain(self):
        return ['C2'] + super().chain()
class D2(B2, C2):
    def chain(self):
        return ['D2'] + super().chain()
d2 = D2()
print('super mro', d2.chain())

# MRO with object
class WithObject:
    pass
print('mro object', [c.__name__ for c in WithObject.__mro__])

# MRO is C3 linearization
class P:
    pass
class Q(P):
    pass
class R(P):
    pass
class S(Q, R):
    pass
print('mro S', [c.__name__ for c in S.__mro__])

# inconsistent MRO error
try:
    class Bad1(A):
        pass
    class Bad2(A):
        pass
    class Bad3(Bad1, Bad2):
        pass
    class Bad4(Bad2, Bad1):
        pass
    class Bad5(Bad3, Bad4):
        pass
    print('bad mro created', Bad5.__mro__)
except TypeError as e:
    print('bad mro', type(e).__name__, str(e))

# MRO with more complex hierarchy
class Animal:
    def sound(self):
        return '...'
class Mammal(Animal):
    def sound(self):
        return 'mammal ' + super().sound()
class Bird(Animal):
    def sound(self):
        return 'bird ' + super().sound()
class Bat(Mammal, Bird):
    def sound(self):
        return 'bat ' + super().sound()
bat = Bat()
print('bat sound', bat.sound())
print('bat mro', [c.__name__ for c in Bat.__mro__])

# MRO attribute lookup
class A3:
    x = 'A3'
class B3(A3):
    x = 'B3'
class C3(A3):
    x = 'C3'
class D3(B3, C3):
    pass
print('mro attr', D3.x)
d3 = D3()
print('mro inst attr', d3.x)

# MRO super() attribute
class A4:
    def __init__(self):
        self.val = 'A4'
class B4(A4):
    def __init__(self):
        super().__init__()
        self.val += '+B4'
class C4(A4):
    def __init__(self):
        super().__init__()
        self.val += '+C4'
class D4(B4, C4):
    def __init__(self):
        super().__init__()
        self.val += '+D4'
d4 = D4()
print('mro init', d4.val)

# MRO length
print('mro len D', len(D.__mro__))
print('mro len object', len(object.__mro__))

# MRO index
print('mro index', D.__mro__.index(B))
print('mro index2', D.__mro__.index(C))
print('mro index3', D.__mro__.index(A))
print('mro index4', D.__mro__.index(object))

# MRO contains
print('mro contains', B in D.__mro__)
print('mro contains2', A in D.__mro__)
print('mro contains3', object in D.__mro__)

# MRO reversed
print('mro reversed', [c.__name__ for c in reversed(D.__mro__)])

# MRO iteration
print('mro iter', [c.__name__ for c in D.__mro__])

# MRO slicing
print('mro slice', [c.__name__ for c in D.__mro__[1:3]])

# MRO with mixins
class Mixin1:
    def m1(self):
        return 'm1'
class Mixin2:
    def m2(self):
        return 'm2'
class Base4:
    def base(self):
        return 'base'
class Combined(Mixin1, Mixin2, Base4):
    pass
comb = Combined()
print('mixin m1', comb.m1())
print('mixin m2', comb.m2())
print('mixin base', comb.base())
print('mixin mro', [c.__name__ for c in Combined.__mro__])

# MRO with cooperative multiple inheritance
class CoA:
    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.a = 'A'
class CoB:
    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.b = 'B'
class CoC(CoA, CoB):
    def __init__(self, **kwargs):
        super().__init__(**kwargs)
        self.c = 'C'
cc = CoC()
print('coop a', cc.a)
print('coop b', cc.b)
print('coop c', cc.c)
print('coop mro', [c.__name__ for c in CoC.__mro__])

# MRO method override order
class MRO_A:
    def method(self):
        return 'A'
class MRO_B(MRO_A):
    def method(self):
        return 'B'
class MRO_C(MRO_A):
    def method(self):
        return 'C'
class MRO_D(MRO_B, MRO_C):
    pass
class MRO_E(MRO_C, MRO_B):
    pass
print('mro D method', MRO_D().method())
print('mro E method', MRO_E().method())
print('mro D', [c.__name__ for c in MRO_D.__mro__])
print('mro E', [c.__name__ for c in MRO_E.__mro__])

# MRO with 3 levels
class L1:
    pass
class L2(L1):
    pass
class L3(L2):
    pass
class L4(L1):
    pass
class L5(L3, L4):
    pass
print('mro L5', [c.__name__ for c in L5.__mro__])

# MRO super() with no args
class SA:
    def method(self):
        return 'SA'
class SB(SA):
    def method(self):
        return 'SB+' + super().method()
class SC(SB):
    def method(self):
        return 'SC+' + super().method()
sc = SC()
print('super no args', sc.method())

# MRO super() with explicit args
class EA:
    def method(self):
        return 'EA'
class EB(EA):
    def method(self):
        return 'EB+' + super(EB, self).method()
e = EB()
print('super explicit', e.method())

# MRO type comparison
print('mro type', type(D.__mro__).__name__)

# MRO tuple
print('mro is tuple', isinstance(D.__mro__, tuple))

# MRO immutability
err('mro setitem', lambda: D.__mro__.__setitem__(0, None))

# MRO eq
print('mro eq', D.__mro__ == D.__mro__)

# MRO hash (tuples are hashable if elements are)
print('mro hash', hash(D.__mro__) == hash(D.__mro__))

# MRO with abstract-like pattern
class AbstractBase:
    def method(self):
        raise NotImplementedError
class Concrete1(AbstractBase):
    def method(self):
        return 'C1'
class Concrete2(AbstractBase):
    def method(self):
        return 'C2'
class Combined2(Concrete1, Concrete2):
    pass
print('abstract mro', Combined2().method())
print('abstract mro list', [c.__name__ for c in Combined2.__mro__])

# MRO with property
class PropA:
    @property
    def value(self):
        return 'A'
class PropB(PropA):
    @property
    def value(self):
        return 'B+' + super().value
class PropC(PropA):
    @property
    def value(self):
        return 'C+' + super().value
class PropD(PropB, PropC):
    pass
print('prop mro', PropD().value)

# MRO with classmethod
class CMA:
    @classmethod
    def method(cls):
        return f'A:{cls.__name__}'
class CMB(CMA):
    @classmethod
    def method(cls):
        return f'B:{cls.__name__}+' + super().method()
class CMC(CMA):
    @classmethod
    def method(cls):
        return f'C:{cls.__name__}+' + super().method()
class CMD(CMB, CMC):
    pass
print('classmethod mro', CMD.method())

# MRO with staticmethod
class SMA:
    @staticmethod
    def method():
        return 'SA'
class SMB(SMA):
    @staticmethod
    def method():
        return 'SB'
class SMD(SMB, SMA):
    pass
print('staticmethod mro', SMD.method())

# MRO final
class FinalA:
    def identify(self):
        return 'FinalA'
class FinalB(FinalA):
    def identify(self):
        return 'FinalB>' + super().identify()
class FinalC(FinalA):
    def identify(self):
        return 'FinalC>' + super().identify()
class FinalD(FinalB, FinalC):
    def identify(self):
        return 'FinalD>' + super().identify()
fd = FinalD()
print('final mro method', fd.identify())
print('final mro', [c.__name__ for c in FinalD.__mro__])
print('final mro len', len(FinalD.__mro__))
# more MRO tests
class MA:
    def method(self):
        return 'MA'
class MB(MA):
    def method(self):
        return 'MB>' + super().method()
class MC(MA):
    def method(self):
        return 'MC>' + super().method()
class MD(MB, MC):
    def method(self):
        return 'MD>' + super().method()
class ME(MC, MB):
    def method(self):
        return 'ME>' + super().method()
print('mro MD', MD().method())
print('mro ME', ME().method())
print('mro MD list', [c.__name__ for c in MD.__mro__])
print('mro ME list', [c.__name__ for c in ME.__mro__])

# MRO with 4 levels
class L1A:
    pass
class L2A(L1A):
    pass
class L3A(L2A):
    pass
class L4A(L1A):
    pass
class L5A(L3A, L4A):
    pass
print('mro L5A', [c.__name__ for c in L5A.__mro__])

# MRO super() chain with init
class InitA:
    def __init__(self):
        self.val = ['A']
class InitB(InitA):
    def __init__(self):
        super().__init__()
        self.val.append('B')
class InitC(InitA):
    def __init__(self):
        super().__init__()
        self.val.append('C')
class InitD(InitB, InitC):
    def __init__(self):
        super().__init__()
        self.val.append('D')
id_obj = InitD()
print('mro init chain', id_obj.val)

# MRO attribute lookup order
class AttrA:
    x = 'A'
    y = 'A'
class AttrB(AttrA):
    x = 'B'
class AttrC(AttrA):
    x = 'C'
    y = 'C'
class AttrD(AttrB, AttrC):
    pass
print('mro attr x', AttrD.x)
print('mro attr y', AttrD.y)

# MRO with property
class PropMA:
    @property
    def val(self):
        return 'A'
class PropMB(PropMA):
    @property
    def val(self):
        return 'B>' + super().val
class PropMC(PropMA):
    @property
    def val(self):
        return 'C>' + super().val
class PropMD(PropMB, PropMC):
    pass
print('mro prop', PropMD().val)

# MRO with classmethod
class CMMA:
    @classmethod
    def who(cls):
        return f'A:{cls.__name__}'
class CMMB(CMMA):
    @classmethod
    def who(cls):
        return f'B:{cls.__name__}>' + super().who()
class CMMC(CMMA):
    @classmethod
    def who(cls):
        return f'C:{cls.__name__}>' + super().who()
class CMMD(CMMB, CMMC):
    pass
print('mro classmethod', CMMD.who())

# MRO with staticmethod
class SMMA:
    @staticmethod
    def val():
        return 'A'
class SMMB(SMMA):
    @staticmethod
    def val():
        return 'B'
class SMMD(SMMB, SMMA):
    pass
print('mro staticmethod', SMMD.val())

# MRO with __call__
class CallA:
    def __call__(self):
        return 'A'
class CallB(CallA):
    def __call__(self):
        return 'B>' + super().__call__()
class CallC(CallA):
    def __call__(self):
        return 'C>' + super().__call__()
class CallD(CallB, CallC):
    pass
print('mro call', CallD()())

# MRO with __str__
class StrA:
    def __str__(self):
        return 'A'
class StrB(StrA):
    def __str__(self):
        return 'B>' + super().__str__()
class StrC(StrA):
    def __str__(self):
        return 'C>' + super().__str__()
class StrD(StrB, StrC):
    pass
print('mro str', str(StrD()))

# MRO with __repr__
class RepA:
    def __repr__(self):
        return 'RepA'
class RepB(RepA):
    def __repr__(self):
        return 'RepB'
class RepD(RepB, RepA):
    pass
print('mro repr', repr(RepD()))

# MRO with __len__
class LenA:
    def __len__(self):
        return 1
class LenB(LenA):
    def __len__(self):
        return 2
class LenD(LenB, LenA):
    pass
print('mro len', len(LenD()))

# MRO with __getitem__
class GetA:
    def __getitem__(self, key):
        return f'A:{key}'
class GetB(GetA):
    def __getitem__(self, key):
        return f'B:{key}'
class GetD(GetB, GetA):
    pass
print('mro getitem', GetD()[0])

# MRO with __contains__
class ContA:
    def __contains__(self, item):
        return 'A'
class ContB(ContA):
    def __contains__(self, item):
        return 'B'
class ContD(ContB, ContA):
    pass
print('mro contains', 1 in ContD())

# MRO with __iter__
class IterA:
    def __iter__(self):
        return iter([1])
class IterB(IterA):
    def __iter__(self):
        return iter([2])
class IterD(IterB, IterA):
    pass
print('mro iter', list(IterD()))

# MRO with __bool__
class BoolA:
    def __bool__(self):
        return True
class BoolB(BoolA):
    def __bool__(self):
        return False
class BoolD(BoolB, BoolA):
    pass
print('mro bool', bool(BoolD()))

# MRO with __int__
class IntA:
    def __int__(self):
        return 1
class IntB(IntA):
    def __int__(self):
        return 2
class IntD(IntB, IntA):
    pass
print('mro int', int(IntD()))

# MRO with __float__
class FloatA:
    def __float__(self):
        return 1.0
class FloatB(FloatA):
    def __float__(self):
        return 2.0
class FloatD(FloatB, FloatA):
    pass
print('mro float', float(FloatD()))

# MRO with __index__
class IndexA:
    def __index__(self):
        return 1
class IndexB(IndexA):
    def __index__(self):
        return 2
class IndexD(IndexB, IndexA):
    pass
print('mro index', [0, 1, 2, 3][IndexD()])

# MRO with __eq__
class EqA:
    def __eq__(self, other):
        return 'A'
class EqB(EqA):
    def __eq__(self, other):
        return 'B'
class EqD(EqB, EqA):
    pass
print('mro eq', EqD() == EqD())

# MRO with __lt__
class LtA:
    def __lt__(self, other):
        return True
class LtB(LtA):
    def __lt__(self, other):
        return False
class LtD(LtB, LtA):
    pass
print('mro lt', LtD() < LtD())

# MRO with __hash__
class HashA:
    def __hash__(self):
        return 1
class HashB(HashA):
    def __hash__(self):
        return 2
class HashD(HashB, HashA):
    pass
print('mro hash', hash(HashD()))

# MRO with __add__
class AddA:
    def __add__(self, other):
        return 'A'
class AddB(AddA):
    def __add__(self, other):
        return 'B'
class AddD(AddB, AddA):
    pass
print('mro add', AddD() + AddD())

# MRO with __radd__
class RAddA:
    def __radd__(self, other):
        return 'RA'
class RAddB(RAddA):
    def __radd__(self, other):
        return 'RB'
class RAddD(RAddB, RAddA):
    pass
print('mro radd', 1 + RAddD())

# MRO with __sub__
class SubA:
    def __sub__(self, other):
        return 'A'
class SubB(SubA):
    def __sub__(self, other):
        return 'B'
class SubD(SubB, SubA):
    pass
print('mro sub', SubD() - SubD())

# MRO with __mul__
class MulA:
    def __mul__(self, other):
        return 'A'
class MulB(MulA):
    def __mul__(self, other):
        return 'B'
class MulD(MulB, MulA):
    pass
print('mro mul', MulD() * 2)

# MRO with __neg__
class NegA:
    def __neg__(self):
        return 'A'
class NegB(NegA):
    def __neg__(self):
        return 'B'
class NegD(NegB, NegA):
    pass
print('mro neg', -NegD())

# MRO with __abs__
class AbsA:
    def __abs__(self):
        return 1
class AbsB(AbsA):
    def __abs__(self):
        return 2
class AbsD(AbsB, AbsA):
    pass
print('mro abs', abs(AbsD()))

# MRO with __invert__
class InvA:
    def __invert__(self):
        return 'A'
class InvB(InvA):
    def __invert__(self):
        return 'B'
class InvD(InvB, InvA):
    pass
print('mro invert', ~InvD())

# MRO with __and__
class AndA:
    def __and__(self, other):
        return 'A'
class AndB(AndA):
    def __and__(self, other):
        return 'B'
class AndD(AndB, AndA):
    pass
print('mro and', AndD() & AndD())

# MRO with __or__
class OrA:
    def __or__(self, other):
        return 'A'
class OrB(OrA):
    def __or__(self, other):
        return 'B'
class OrD(OrB, OrA):
    pass
print('mro or', OrD() | OrD())

# MRO with __xor__
class XorA:
    def __xor__(self, other):
        return 'A'
class XorB(XorA):
    def __xor__(self, other):
        return 'B'
class XorD(XorB, XorA):
    pass
print('mro xor', XorD() ^ XorD())

# MRO with __lshift__
class LshiftA:
    def __lshift__(self, other):
        return 'A'
class LshiftB(LshiftA):
    def __lshift__(self, other):
        return 'B'
class LshiftD(LshiftB, LshiftA):
    pass
print('mro lshift', LshiftD() << 2)

# MRO with __rshift__
class RshiftA:
    def __rshift__(self, other):
        return 'A'
class RshiftB(RshiftA):
    def __rshift__(self, other):
        return 'B'
class RshiftD(RshiftB, RshiftA):
    pass
print('mro rshift', RshiftD() >> 2)

# MRO with __pow__
class PowA:
    def __pow__(self, other):
        return 'A'
class PowB(PowA):
    def __pow__(self, other):
        return 'B'
class PowD(PowB, PowA):
    pass
print('mro pow', PowD() ** 2)

# MRO with __mod__
class ModA:
    def __mod__(self, other):
        return 'A'
class ModB(ModA):
    def __mod__(self, other):
        return 'B'
class ModD(ModB, ModA):
    pass
print('mro mod', ModD() % 2)

# MRO with __floordiv__
class FdivA:
    def __floordiv__(self, other):
        return 'A'
class FdivB(FdivA):
    def __floordiv__(self, other):
        return 'B'
class FdivD(FdivB, FdivA):
    pass
print('mro floordiv', FdivD() // 2)

# MRO with __truediv__
class TdivA:
    def __truediv__(self, other):
        return 'A'
class TdivB(TdivA):
    def __truediv__(self, other):
        return 'B'
class TdivD(TdivB, TdivA):
    pass
print('mro truediv', TdivD() / 2)

# MRO with __divmod__
class DivmodA:
    def __divmod__(self, other):
        return ('A', 'A')
class DivmodB(DivmodA):
    def __divmod__(self, other):
        return ('B', 'B')
class DivmodD(DivmodB, DivmodA):
    pass
print('mro divmod', divmod(DivmodD(), 2))

# MRO with __round__
class RoundA:
    def __round__(self, n=None):
        return 1
class RoundB(RoundA):
    def __round__(self, n=None):
        return 2
class RoundD(RoundB, RoundA):
    pass
print('mro round', round(RoundD()))

# MRO with __trunc__
class TruncA:
    def __trunc__(self):
        return 1
class TruncB(TruncA):
    def __trunc__(self):
        return 2
class TruncD(TruncB, TruncA):
    pass
print('mro trunc', TruncD().__trunc__())

# MRO with __floor__
class FloorA:
    def __floor__(self):
        return 1
class FloorB(FloorA):
    def __floor__(self):
        return 2
class FloorD(FloorB, FloorA):
    pass
print('mro floor', FloorD().__floor__())

# MRO with __ceil__
class CeilA:
    def __ceil__(self):
        return 1
class CeilB(CeilA):
    def __ceil__(self):
        return 2
class CeilD(CeilB, CeilA):
    pass
print('mro ceil', CeilD().__ceil__())

# MRO final comprehensive test
class FinalMA:
    def identify(self):
        return ['FinalMA']
class FinalMB(FinalMA):
    def identify(self):
        return ['FinalMB'] + super().identify()
class FinalMC(FinalMA):
    def identify(self):
        return ['FinalMC'] + super().identify()
class FinalMD(FinalMB, FinalMC):
    def identify(self):
        return ['FinalMD'] + super().identify()
class FinalME(FinalMC, FinalMB):
    def identify(self):
        return ['FinalME'] + super().identify()
fmd = FinalMD()
fme = FinalME()
print('final MD identify', fmd.identify())
print('final ME identify', fme.identify())
print('final MD mro', [c.__name__ for c in FinalMD.__mro__])
print('final ME mro', [c.__name__ for c in FinalME.__mro__])
print('final MD mro len', len(FinalMD.__mro__))
print('final ME mro len', len(FinalME.__mro__))

# MRO edge cases and additional tests
class EdgeA:
    pass
class EdgeB(EdgeA):
    pass
class EdgeC(EdgeA):
    pass
class EdgeD(EdgeB, EdgeC):
    pass
class EdgeE(EdgeD, EdgeA):
    pass
print('edge mro', [c.__name__ for c in EdgeE.__mro__])

# MRO with __mro__ modification attempt
err('mro assign', lambda: setattr(EdgeD, '__mro__', ()))

# MRO entries
print('mro entries type', type(EdgeD.__mro__).__name__)
print('mro entries len', len(EdgeD.__mro__))
print('mro entries 0', EdgeD.__mro__[0].__name__)
print('mro entries -1', EdgeD.__mro__[-1].__name__)

# MRO reversed iteration
print('mro rev iter', [c.__name__ for c in reversed(EdgeD.__mro__)])

# MRO contains check
print('mro has EdgeB', EdgeB in EdgeD.__mro__)
print('mro has EdgeA', EdgeA in EdgeD.__mro__)
print('mro has object', object in EdgeD.__mro__)
print('mro has EdgeC', EdgeC in EdgeD.__mro__)

# MRO index
print('mro idx EdgeD', EdgeD.__mro__.index(EdgeD))
print('mro idx EdgeB', EdgeD.__mro__.index(EdgeB))
print('mro idx EdgeC', EdgeD.__mro__.index(EdgeC))
print('mro idx EdgeA', EdgeD.__mro__.index(EdgeA))
print('mro idx object', EdgeD.__mro__.index(object))

# MRO count
print('mro count EdgeA', EdgeD.__mro__.count(EdgeA))

# MRO slicing
print('mro slice 1:3', [c.__name__ for c in EdgeD.__mro__[1:3]])
print('mro slice :2', [c.__name__ for c in EdgeD.__mro__[:2]])
print('mro slice 2:', [c.__name__ for c in EdgeD.__mro__[2:]])

# MRO with super() and explicit class
class SuperA:
    def method(self):
        return 'A'
class SuperB(SuperA):
    def method(self):
        return 'B>' + super().method()
class SuperC(SuperA):
    def method(self):
        return 'C>' + super().method()
class SuperD(SuperB, SuperC):
    def method(self):
        return 'D>' + super().method()
    def call_b_direct(self):
        return 'D>' + super(SuperB, self).method()
sd = SuperD()
print('super normal', sd.method())
print('super direct', sd.call_b_direct())

# MRO with type() comparison
print('mro type eq', type(EdgeD) == type)
print('mro is type', isinstance(EdgeD, type))

# MRO with issubclass
print('mro issubclass B D', issubclass(EdgeB, EdgeD))
print('mro issubclass D B', issubclass(EdgeD, EdgeB))
print('mro issubclass A D', issubclass(EdgeA, EdgeD))
print('mro issubclass D A', issubclass(EdgeD, EdgeA))

# MRO with isinstance
class MroInstance:
    pass
class MroSub(MroInstance):
    pass
mi = MroSub()
print('mro isinstance sub', isinstance(mi, MroSub))
print('mro isinstance base', isinstance(mi, MroInstance))
print('mro isinstance obj', isinstance(mi, object))

# MRO with __bases__
print('mro bases D', [c.__name__ for c in EdgeD.__bases__])
print('mro bases B', [c.__name__ for c in EdgeB.__bases__])
print('mro bases A', [c.__name__ for c in EdgeA.__bases__])

# MRO with __subclasses__
class SubBase:
    pass
class Sub1(SubBase):
    pass
class Sub2(SubBase):
    pass
class Sub3(Sub1):
    pass
print('mro subclasses', sorted([c.__name__ for c in SubBase.__subclasses__()]))

# MRO with __init_subclass__
class InitSubBase:
    children = []
    def __init_subclass__(cls, **kwargs):
        super().__init_subclass__(**kwargs)
        InitSubBase.children.append(cls.__name__)
class InitSub1(InitSubBase):
    pass
class InitSub2(InitSubBase):
    pass
print('mro init subclass', InitSubBase.children)

# MRO final comprehensive
class ComprehensiveA:
    def identify(self):
        return 'A'
class ComprehensiveB(ComprehensiveA):
    def identify(self):
        return 'B>' + super().identify()
class ComprehensiveC(ComprehensiveA):
    def identify(self):
        return 'C>' + super().identify()
class ComprehensiveD(ComprehensiveB, ComprehensiveC):
    def identify(self):
        return 'D>' + super().identify()
class ComprehensiveE(ComprehensiveD):
    def identify(self):
        return 'E>' + super().identify()
ce = ComprehensiveE()
print('comprehensive identify', ce.identify())
print('comprehensive mro', [c.__name__ for c in ComprehensiveE.__mro__])
print('comprehensive mro len', len(ComprehensiveE.__mro__))
print('comprehensive bases', [c.__name__ for c in ComprehensiveE.__bases__])
print('comprehensive issubclass A', issubclass(ComprehensiveE, ComprehensiveA))
print('comprehensive issubclass D', issubclass(ComprehensiveE, ComprehensiveD))
