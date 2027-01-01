"""Cycle B - imports cycle_a."""
from . import cycle_a

value_cycle_b = 'cycle_b'

def get_a():
    return cycle_a.value_cycle_a
