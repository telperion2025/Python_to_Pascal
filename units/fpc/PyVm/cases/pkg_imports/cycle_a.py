"""Cycle A - imports cycle_b."""
from . import cycle_b

value_cycle_a = 'cycle_a'

def get_b():
    return cycle_b.value_cycle_b
