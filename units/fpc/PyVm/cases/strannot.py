def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# basic annotations
def annotated(a: int, b: str) -> bool:
    return True
print('annot defaults', annotated.__annotations__)

# annotation with default
def annot_default(a: int = 5, b: str = 'hello') -> str:
    return b * a
print('annot default result', annot_default())
print('annot default annotations', annot_default.__annotations__)

# variable annotations
x: int = 10
y: str = 'hello'
z: list[int] = [1, 2, 3]
print('var annot x', x)
print('var annot y', y)
print('var annot z', z)

# class annotations
class Annotated:
    a: int
    b: str = 'default'
    c: list[int] = [1, 2]
print('class annotations', Annotated.__annotations__)

# instance annotations via __init__
class InstanceAnnot:
    def __init__(self):
        self.x: int = 42
        self.y: str = 'test'
ia = InstanceAnnot()
print('instance x', ia.x)
print('instance y', ia.y)

# function annotation access
def get_annotations(f):
    return f.__annotations__
print('get annots', get_annotations(annotated))

# annotation with None
def annot_none(a: None) -> None:
    pass
print('annot none', annot_none.__annotations__)

# annotation with string (forward ref)
def annot_string(a: 'SomeClass') -> 'SomeClass':
    pass
print('annot string', annot_string.__annotations__)

# annotation with typing-like syntax (no import)
def annot_generic(a: 'list[int]', b: 'dict[str, int]') -> 'tuple[int, ...]':
    pass
print('annot generic', annot_generic.__annotations__)

# annotation only (no assignment)
def annot_only():
    q: int
    print('annot only local', 'q' in dir())
annot_only()

# class-level annotation only
class AnnotOnly:
    p: int
    q: str
print('annot only class', AnnotOnly.__annotations__)
print('annot only has p', hasattr(AnnotOnly, 'p'))

# annotation with complex default
def annot_complex(a: int = 2 ** 10, b: float = 3.14) -> float:
    return a + b
print('annot complex', annot_complex())

# lambda annotations (not allowed syntactically, but via __annotations__)
lam = lambda x: x * 2
print('lambda annotations', lam.__annotations__)

# method annotations
class MethodAnnot:
    def method(self, a: int, b: str = 'x') -> bool:
        return True
    @classmethod
    def cm(cls, x: int) -> int:
        return x
    @staticmethod
    def sm(y: str) -> str:
        return y
print('method annot', MethodAnnot.method.__annotations__)
print('classmethod annot', MethodAnnot.cm.__annotations__)
print('staticmethod annot', MethodAnnot.sm.__annotations__)

# property annotations
class PropAnnot:
    @property
    def prop(self) -> int:
        return 42
    @prop.setter
    def prop(self, value: int) -> None:
        pass
print('prop fget annot', PropAnnot.prop.fget.__annotations__)
print('prop fset annot', PropAnnot.prop.fset.__annotations__)

# annotation evaluation order
def annot_order(a: print('evaluating a') or int, b: print('evaluating b') or str) -> print('evaluating return') or bool:
    return True
print('annot order done')

# __annotations__ is a dict
print('annotations type', type(annotated.__annotations__).__name__)
print('annotations keys', sorted(annotated.__annotations__.keys()))

# modifying __annotations__
def mod_annot(a: int) -> str:
    return str(a)
mod_annot.__annotations__['extra'] = 'added'
print('mod annotations', mod_annot.__annotations__)

# annotation with *args and **kwargs
def annot_args(*args: int, **kwargs: str) -> None:
    pass
print('annot args', annot_args.__annotations__)

# annotation with keyword-only
def annot_kwonly(a: int, *, b: str, c: float = 1.0) -> bool:
    return True
print('annot kwonly', annot_kwonly.__annotations__)

# annotation with positional-only (3.8+)
def annot_posonly(a: int, /, b: str) -> bool:
    return True
print('annot posonly', annot_posonly.__annotations__)

# nested function annotations
def outer_annot() -> 'outer':
    def inner(x: int) -> int:
        return x
    return inner
inner_fn = outer_annot()
print('nested annot', inner_fn.__annotations__)

# annotation with class reference
class RefClass:
    def method(self, other: 'RefClass') -> bool:
        return isinstance(other, RefClass)
print('ref class annot', RefClass.method.__annotations__)

# type alias (3.12 style with `type` statement - simulate)
# In 3.12: type IntList = list[int]
# We test the concept with assignment
IntList = list[int]
print('type alias', IntList)
print('type alias name', IntList.__name__)

# annotation does not enforce
def no_enforce(a: int) -> str:
    return a  # returns int despite str annotation
print('no enforce', no_enforce(42), type(no_enforce(42)).__name__)

# annotation with callable
def annot_callable(f: 'callable') -> int:
    return f()
print('annot callable', annot_callable(lambda: 42))

# final
print('strannot final', 'done')

# === More annotation tests ===
# Annotation with various types
def annot_types(a: int, b: float, c: str, d: bool, e: list, f: dict, g: tuple, h: set) -> None:
    pass
print('annot types count', len(annot_types.__annotations__))
print('annot types keys', sorted(annot_types.__annotations__.keys()))

# Annotation with Optional-like (string)
def annot_optional(x: 'int | None') -> 'str | None':
    pass
print('annot optional', annot_optional.__annotations__)

# Annotation with List-like (string)
def annot_list(x: 'list[int]') -> 'list[str]':
    pass
print('annot list', annot_list.__annotations__)

# Annotation with Dict-like (string)
def annot_dict(x: 'dict[str, int]') -> 'dict[int, str]':
    pass
print('annot dict', annot_dict.__annotations__)

# Annotation with Tuple-like (string)
def annot_tuple(x: 'tuple[int, ...]') -> 'tuple[str, int]':
    pass
print('annot tuple', annot_tuple.__annotations__)

# Annotation with Callable-like (string)
def annot_callable2(x: 'callable') -> 'callable':
    pass
print('annot callable2', annot_callable2.__annotations__)

# Annotation with TypeVar-like (string)
def annot_typevar(x: 'T') -> 'T':
    pass
print('annot typevar', annot_typevar.__annotations__)

# Annotation with class itself
def annot_self(x: 'Annotated') -> 'Annotated':
    pass
print('annot self', annot_self.__annotations__)

# Annotation evaluation - annotations are evaluated at def time
def annot_eval_time():
    print('annot eval: defining function')
    def inner(a: print('annot eval: evaluating') or int) -> print('annot eval: return') or str:
        return str(a)
    return inner
f = annot_eval_time()
print('annot eval result', f(42))

# Annotation with complex expression
def annot_complex_expr(a: (1 + 1), b: ('a' + 'b'), c: [1, 2, 3]) -> {'x': 1}:
    pass
print('annot complex expr a', annot_complex_expr.__annotations__['a'])
print('annot complex expr b', annot_complex_expr.__annotations__['b'])
print('annot complex expr c', annot_complex_expr.__annotations__['c'])
print('annot complex expr return', annot_complex_expr.__annotations__['return'])

# Annotation with lambda (not directly, but via assignment)
def annot_with_lambda(a: (lambda x: x)(42)) -> (lambda: 'result')():
    pass
print('annot lambda a', annot_with_lambda.__annotations__['a'])
print('annot lambda return', annot_with_lambda.__annotations__['return'])

# Class variable annotations
class ClassAnnot:
    x: int = 1
    y: str = 'hello'
    z: list[int] = [1, 2, 3]
    def __init__(self):
        self.a: int = 10
        self.b: str = 'world'
print('class annot', ClassAnnot.__annotations__)
print('class annot keys', sorted(ClassAnnot.__annotations__.keys()))
ca = ClassAnnot()
print('class inst a', ca.a)
print('class inst b', ca.b)

# Method annotations
class MethodAnnot2:
    def method1(self, a: int) -> str:
        pass
    def method2(self, b: str, c: float = 1.0) -> bool:
        pass
    @classmethod
    def cm(cls, x: int) -> int:
        pass
    @staticmethod
    def sm(y: str) -> str:
        pass
print('method1 annot', MethodAnnot2.method1.__annotations__)
print('method2 annot', MethodAnnot2.method2.__annotations__)
print('cm annot', MethodAnnot2.cm.__annotations__)
print('sm annot', MethodAnnot2.sm.__annotations__)

# Property annotations
class PropAnnot2:
    @property
    def value(self) -> int:
        return 42
    @value.setter
    def value(self, v: int) -> None:
        pass
    @value.deleter
    def value(self) -> None:
        pass
print('prop fget annot', PropAnnot2.value.fget.__annotations__)
print('prop fset annot', PropAnnot2.value.fset.__annotations__)
print('prop fdel annot', PropAnnot2.value.fdel.__annotations__)

# Annotation with *args and **kwargs
def annot_varargs(*args: int, **kwargs: str) -> None:
    pass
print('annot varargs keys', sorted(annot_varargs.__annotations__.keys()))

# Annotation with positional-only
def annot_posonly2(a: int, /, b: str, *, c: float) -> bool:
    pass
print('annot posonly2 keys', sorted(annot_posonly2.__annotations__.keys()))

# Annotation with keyword-only
def annot_kwonly2(a: int, *, b: str, c: float = 1.0) -> bool:
    pass
print('annot kwonly2 keys', sorted(annot_kwonly2.__annotations__.keys()))

# Annotation with defaults
def annot_defaults2(a: int = 42, b: str = 'default') -> str:
    pass
print('annot defaults2', annot_defaults2.__defaults__)
print('annot defaults2 annot', annot_defaults2.__annotations__)

# Nested function annotations
def annot_outer() -> 'outer_return':
    def annot_inner(x: int) -> int:
        return x
    return annot_inner
inner_fn2 = annot_outer()
print('annot outer return', annot_outer.__annotations__)
print('annot inner', inner_fn2.__annotations__)

# Annotation does not affect runtime
def annot_no_enforce(a: int, b: str) -> float:
    return a + b  # This would fail at runtime if types were enforced
try:
    result = annot_no_enforce(1, 2)
    print('annot no enforce result', result)
except TypeError as e:
    print('annot no enforce error', type(e).__name__)

# __annotations__ is mutable
def annot_mutable(a: int) -> str:
    pass
annot_mutable.__annotations__['new_key'] = 'new_value'
print('annot mutable', annot_mutable.__annotations__)

# Annotation with None return
def annot_none_return() -> None:
    pass
print('annot none return', annot_none_return.__annotations__)

# Annotation with no return annotation
def annot_no_return(a: int):
    pass
print('annot no return keys', sorted(annot_no_return.__annotations__.keys()))

# Annotation with only return
def annot_only_return() -> int:
    pass
print('annot only return keys', sorted(annot_only_return.__annotations__.keys()))

# Variable annotations at module level
mod_var: int = 42
mod_str: str = 'hello'
mod_list: list = [1, 2, 3]
print('mod var', mod_var)
print('mod str', mod_str)
print('mod list', mod_list)

# Variable annotations in function
def annot_local_vars():
    local_int: int = 10
    local_str: str = 'test'
    local_list: list[int] = [1, 2]
    print('annot local int', local_int)
    print('annot local str', local_str)
    print('annot local list', local_list)
annot_local_vars()

# Annotation-only variable (no assignment)
def annot_only_var():
    x: int
    print('annot only var in locals', 'x' in locals())
    print('annot only var in dir', 'x' in dir())
annot_only_var()

# Class annotation-only
class AnnotOnlyClass:
    x: int
    y: str
print('annot only class', AnnotOnlyClass.__annotations__)
print('annot only class has x', hasattr(AnnotOnlyClass, 'x'))

print('strannot final2 done')

# === Final annotation tests ===
# Annotation with builtin generics
def annot_builtin_gen(a: list[int], b: dict[str, int], c: tuple[int, ...], d: set[str]) -> frozenset[int]:
    pass
print('annot builtin gen keys', sorted(annot_builtin_gen.__annotations__.keys()))

# Annotation with Union-like syntax (string)
def annot_union(x: 'int | str') -> 'int | str':
    pass
print('annot union', annot_union.__annotations__)

# Annotation with Literal-like (string)
def annot_literal(x: "Literal['a', 'b', 'c']") -> "Literal[1, 2, 3]":
    pass
print('annot literal', annot_literal.__annotations__)

# Annotation with Annotated-like (string)
def annot_annotated(x: "Annotated[int, 'metadata']") -> int:
    pass
print('annot annotated', annot_annotated.__annotations__)

# Annotation with ClassVar-like (string)
class AnnotClassVar:
    x: "ClassVar[int]" = 42
    y: int = 10
print('annot classvar', AnnotClassVar.__annotations__)

# Annotation with Final-like (string)
def annot_final(x: "Final[int]") -> None:
    pass
print('annot final', annot_final.__annotations__)

# Annotation with TypeAlias
def annot_type_alias():
    MyInt: "TypeAlias" = int
    return MyInt
print('annot type alias', annot_type_alias())

# Annotation with NewType-like
def annot_newtype():
    UserId = int  # Simulating NewType
    def get_user(uid: UserId) -> str:
        return str(uid)
    return get_user
fn = annot_newtype()
print('annot newtype', fn.__annotations__)

# Annotation with TypedDict-like (string)
def annot_typed_dict(x: "TypedDict('Point', {'x': int, 'y': int})") -> None:
    pass
print('annot typed dict', annot_typed_dict.__annotations__)

# Annotation with Protocol-like (string)
def annot_protocol(x: "Protocol") -> None:
    pass
print('annot protocol', annot_protocol.__annotations__)

# Annotation evaluation order with side effects
def annot_side_effect():
    results = []
    def mark(name, val):
        results.append(name)
        return val
    def func(a: mark('a', int), b: mark('b', str)) -> mark('return', bool):
        pass
    return results
print('annot side effect order', annot_side_effect())

# Annotation with forward reference resolution
def annot_forward_ref():
    def func(x: 'NotYetDefined') -> 'AlsoNotDefined':
        pass
    return func.__annotations__
print('annot forward ref', annot_forward_ref())

# Annotation with string containing quotes
def annot_quotes(x: "it's a string") -> 'say "hello"':
    pass
print('annot quotes', annot_quotes.__annotations__)

# Annotation with empty string
def annot_empty_str(x: '') -> '':
    pass
print('annot empty str', annot_empty_str.__annotations__)

# Multiple annotations on same line
def annot_multi(a: int, b: int, c: int) -> int:
    pass
print('annot multi count', len(annot_multi.__annotations__))

# Annotation inheritance
class AnnotBase:
    def method(self, x: int) -> str:
        pass
class AnnotDerived(AnnotBase):
    def method(self, x: int) -> str:
        pass
print('annot base method', AnnotBase.method.__annotations__)
print('annot derived method', AnnotDerived.method.__annotations__)

# Annotation with dunder methods
class AnnotDunder:
    def __init__(self, x: int) -> None:
        self.x = x
    def __str__(self) -> str:
        return str(self.x)
    def __repr__(self) -> str:
        return f'AnnotDunder({self.x})'
    def __eq__(self, other: 'AnnotDunder') -> bool:
        return self.x == other.x
print('annot dunder init', AnnotDunder.__init__.__annotations__)
print('annot dunder str', AnnotDunder.__str__.__annotations__)
print('annot dunder eq', AnnotDunder.__eq__.__annotations__)

print('strannot final3 done')

def annot_extra_1(a: int) -> str:
    pass
print('annot extra 1', annot_extra_1.__annotations__)

def annot_extra_2(x: float, y: float) -> float:
    pass
print('annot extra 2', annot_extra_2.__annotations__)
print('strannot final4 done')

def annot_pad_1(a: int, b: str) -> bool:
    pass
print('annot pad 1', annot_pad_1.__annotations__)
print('annot pad 2', len(annot_pad_1.__annotations__))
print('strannot final5 done')
