"""Package init for imports testing."""
__version__ = '1.0.0'
__author__ = 'Test'

from .module_a import value_a
from .module_b import value_b

__all__ = ['value_a', 'value_b', 'sub1', 'sub2']
