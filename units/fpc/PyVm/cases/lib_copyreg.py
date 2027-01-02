import copyreg
print('copyreg name', copyreg.__name__)
print('copyreg pickle type', type(copyreg.pickle).__name__)
print('copyreg constructor type', type(copyreg.constructor).__name__)
print('copyreg _reconstructor', hasattr(copyreg, '_reconstructor'))
print('copyreg __all__', hasattr(copyreg, '__all__'))
class C:
    def __init__(self, x):
        self.x = x
def reduce_C(obj):
    return (C, (obj.x,))
copyreg.pickle(C, reduce_C)
print('copyreg pickle registered', C in copyreg.dispatch_table)
print('copyreg dispatch_table type', type(copyreg.dispatch_table).__name__)
print('copyreg dispatch_table len', len(copyreg.dispatch_table) > 0)
print('copyreg _inverted_registry', hasattr(copyreg, '_inverted_registry'))
print('copyreg _slotnames', hasattr(copyreg, '_slotnames'))
print('copyreg _reconstructor type', type(copyreg._reconstructor).__name__) if hasattr(copyreg, '_reconstructor') else None
print('copyreg add_extension', hasattr(copyreg, 'add_extension'))
print('copyreg remove_extension', hasattr(copyreg, 'remove_extension'))
print('copyreg clear_extension_cache', hasattr(copyreg, 'clear_extension_cache'))
