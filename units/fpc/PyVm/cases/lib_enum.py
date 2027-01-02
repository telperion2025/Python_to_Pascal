import enum
print('enum name', enum.__name__)
print('enum Enum type', type(enum.Enum).__name__)
print('enum IntEnum type', type(enum.IntEnum).__name__)
print('enum Flag type', type(enum.Flag).__name__)
print('enum IntFlag type', type(enum.IntFlag).__name__)
print('enum StrEnum type', type(enum.StrEnum).__name__) if hasattr(enum, 'StrEnum') else None
print('enum auto type', type(enum.auto).__name__)
print('enum unique type', type(enum.unique).__name__)
print('enum property type', type(enum.property).__name__) if hasattr(enum, 'property') else None
class Color(enum.Enum):
    RED = 1
    GREEN = 2
    BLUE = 3
print('enum Color.RED', Color.RED)
print('enum Color.RED value', Color.RED.value)
print('enum Color.RED name', Color.RED.name)
print('enum Color(1)', Color(1))
print('enum Color["RED"]', Color['RED'])
print('enum list Color', list(Color))
print('enum Color.RED is Color.RED', Color.RED is Color.RED)
print('enum Color.RED == Color.RED', Color.RED == Color.RED)
print('enum Color.RED != Color.GREEN', Color.RED != Color.GREEN)
print('enum repr', repr(Color.RED))
print('enum str', str(Color.RED))
print('enum iter len', len(list(Color)))
class Num(enum.IntEnum):
    ONE = 1
    TWO = 2
print('enum IntEnum ONE', Num.ONE)
print('enum IntEnum ONE + 1', Num.ONE + 1)
print('enum IntEnum ONE == 1', Num.ONE == 1)
print('enum IntEnum int', int(Num.ONE))
class Perm(enum.Flag):
    R = 1
    W = 2
    X = 4
print('enum Flag R', Perm.R)
print('enum Flag R|W', Perm.R | Perm.W)
print('enum Flag R&W', Perm.R & Perm.W)
print('enum Flag in', Perm.R in Perm.R | Perm.W)
print('enum auto', enum.auto())
print('enum EnumMeta', hasattr(enum, 'EnumMeta'))
print('enum EnumType', hasattr(enum, 'EnumType'))
print('enum _EnumDict', hasattr(enum, '_EnumDict'))
print('enum verify', hasattr(enum, 'verify'))
print('enum member', hasattr(enum, 'member'))
print('enum nonmember', hasattr(enum, 'nonmember'))
print('enum global_enum', hasattr(enum, 'global_enum'))
print('enum show_flag_values', hasattr(enum, 'show_flag_values'))
