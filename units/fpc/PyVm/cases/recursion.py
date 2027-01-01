def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# factorial recursive
def fact(n):
    if n <= 1:
        return 1
    return n * fact(n - 1)
print('fact 0', fact(0))
print('fact 1', fact(1))
print('fact 5', fact(5))
print('fact 10', fact(10))
print('fact 20', fact(20))

# fibonacci recursive (naive)
def fib(n):
    if n <= 1:
        return n
    return fib(n - 1) + fib(n - 2)
print('fib 0', fib(0))
print('fib 1', fib(1))
print('fib 10', fib(10))
print('fib 20', fib(20))

# fibonacci memoized
def fib_memo(n, memo={}):
    if n in memo:
        return memo[n]
    if n <= 1:
        return n
    memo[n] = fib_memo(n - 1, memo) + fib_memo(n - 2, memo)
    return memo[n]
print('fib memo 50', fib_memo(50))
print('fib memo 100', fib_memo(100))

# mutual recursion
def is_even(n):
    if n == 0:
        return True
    return is_odd(n - 1)
def is_odd(n):
    if n == 0:
        return False
    return is_even(n - 1)
print('is_even 10', is_even(10))
print('is_odd 10', is_odd(10))
print('is_even 7', is_even(7))
print('is_odd 7', is_odd(7))

# tree recursion
class Tree:
    def __init__(self, val, left=None, right=None):
        self.val = val
        self.left = left
        self.right = right

def tree_sum(node):
    if node is None:
        return 0
    return node.val + tree_sum(node.left) + tree_sum(node.right)

def tree_depth(node):
    if node is None:
        return 0
    return 1 + max(tree_depth(node.left), tree_depth(node.right))

t = Tree(1, Tree(2, Tree(4), Tree(5)), Tree(3, Tree(6), Tree(7)))
print('tree sum', tree_sum(t))
print('tree depth', tree_depth(t))

# recursion depth limit
sys_limit = 1000
def depth_probe(n):
    if n == 0:
        return 0
    return depth_probe(n - 1) + 1
print('depth 100', depth_probe(100))
print('depth 500', depth_probe(500))
err('depth 2000', depth_probe, 2000)

# RecursionError message
def deep_recursion(n):
    return deep_recursion(n + 1)
err('deep recursion', deep_recursion, 0)

# recursion in __repr__
class RecursiveRepr:
    def __init__(self):
        self.ref = self
    def __repr__(self):
        return f'RR({self.ref})'
rr = RecursiveRepr()
err('recursive repr', repr, rr)

# recursion in __eq__
class RecEq:
    def __init__(self, val):
        self.val = val
        self.other = None
    def __eq__(self, other):
        if self.other is None:
            return self.val == other.val
        return self.other == other.other
re1 = RecEq(1)
re2 = RecEq(1)
re1.other = re2
re2.other = re1
err('recursive eq', lambda: re1 == re2)

# recursion with default arg
def rec_default(n, acc=0):
    if n == 0:
        return acc
    return rec_default(n - 1, acc + n)
print('rec default 100', rec_default(100))

# tail-like recursion
def tail_sum(n, acc=0):
    if n == 0:
        return acc
    return tail_sum(n - 1, acc + n)
print('tail sum 500', tail_sum(500))
err('tail sum 2000', tail_sum, 2000)

# recursion in lambda
fact_lambda = lambda n: 1 if n <= 1 else n * fact_lambda(n - 1)
print('fact lambda 5', fact_lambda(5))

# recursion with *args
def rec_args(*args):
    if not args:
        return 0
    return args[0] + rec_args(*args[1:])
print('rec args', rec_args(1, 2, 3, 4, 5))

# recursion with **kwargs
def rec_kwargs(**kwargs):
    if not kwargs:
        return 0
    k = next(iter(kwargs))
    rest = {k2: v2 for k2, v2 in kwargs.items() if k2 != k}
    return kwargs[k] + rec_kwargs(**rest)
print('rec kwargs', rec_kwargs(a=1, b=2, c=3))

# Ackermann (small values)
def ackermann(m, n):
    if m == 0:
        return n + 1
    if n == 0:
        return ackermann(m - 1, 1)
    return ackermann(m - 1, ackermann(m, n - 1))
print('ack 0 0', ackermann(0, 0))
print('ack 1 1', ackermann(1, 1))
print('ack 2 2', ackermann(2, 2))
print('ack 3 3', ackermann(3, 3))

# recursion in class method
class Recursive:
    def __init__(self, n):
        self.n = n
    def count_down(self):
        if self.n <= 0:
            return 'done'
        self.n -= 1
        return self.count_down()
r = Recursive(5)
print('rec class', r.count_down())

# recursion with global
counter = 0
def rec_global(n):
    global counter
    counter += 1
    if n == 0:
        return counter
    return rec_global(n - 1)
print('rec global 10', rec_global(10))
print('counter after', counter)

# recursion final
print('recursion final', 'done')

# === More recursion tests ===
def rec_power(base, exp):
    if exp == 0:
        return 1
    return base * rec_power(base, exp - 1)
print('rec power 2^10', rec_power(2, 10))
print('rec power 3^5', rec_power(3, 5))
print('rec power 5^0', rec_power(5, 0))

def rec_gcd(a, b):
    if b == 0:
        return a
    return rec_gcd(b, a % b)
print('rec gcd 48 18', rec_gcd(48, 18))
print('rec gcd 100 75', rec_gcd(100, 75))
print('rec gcd 17 5', rec_gcd(17, 5))

def rec_reverse_string(s):
    if len(s) <= 1:
        return s
    return rec_reverse_string(s[1:]) + s[0]
print('rec reverse hello', rec_reverse_string('hello'))
print('rec reverse abc', rec_reverse_string('abc'))
print('rec reverse empty', rec_reverse_string(''))

def rec_sum_list(lst):
    if not lst:
        return 0
    return lst[0] + rec_sum_list(lst[1:])
print('rec sum list', rec_sum_list([1, 2, 3, 4, 5]))
print('rec sum empty', rec_sum_list([]))

def rec_count_digits(n):
    if n < 10:
        return 1
    return 1 + rec_count_digits(n // 10)
print('rec count digits 12345', rec_count_digits(12345))
print('rec count digits 7', rec_count_digits(7))
print('rec count digits 0', rec_count_digits(0))

def rec_binary_search(lst, target, low, high):
    if low > high:
        return -1
    mid = (low + high) // 2
    if lst[mid] == target:
        return mid
    elif lst[mid] < target:
        return rec_binary_search(lst, target, mid + 1, high)
    else:
        return rec_binary_search(lst, target, low, mid - 1)
sorted_lst = [1, 3, 5, 7, 9, 11, 13, 15]
print('rec binsearch 7', rec_binary_search(sorted_lst, 7, 0, len(sorted_lst) - 1))
print('rec binsearch 1', rec_binary_search(sorted_lst, 1, 0, len(sorted_lst) - 1))
print('rec binsearch 15', rec_binary_search(sorted_lst, 15, 0, len(sorted_lst) - 1))
print('rec binsearch 4', rec_binary_search(sorted_lst, 4, 0, len(sorted_lst) - 1))

def rec_hanoi(n, source, dest, aux):
    if n == 1:
        return [(source, dest)]
    moves = rec_hanoi(n - 1, source, aux, dest)
    moves.append((source, dest))
    moves.extend(rec_hanoi(n - 1, aux, dest, source))
    return moves
print('rec hanoi 1', rec_hanoi(1, 'A', 'C', 'B'))
print('rec hanoi 2', rec_hanoi(2, 'A', 'C', 'B'))
print('rec hanoi 3 len', len(rec_hanoi(3, 'A', 'C', 'B')))

def rec_permutations(lst):
    if len(lst) <= 1:
        return [lst]
    result = []
    for i in range(len(lst)):
        rest = lst[:i] + lst[i+1:]
        for p in rec_permutations(rest):
            result.append([lst[i]] + p)
    return result
print('rec perm 3 len', len(rec_permutations([1, 2, 3])))
print('rec perm 2', rec_permutations([1, 2]))

def rec_combinations(lst, k):
    if k == 0:
        return [[]]
    if not lst:
        return []
    with_first = [[lst[0]] + c for c in rec_combinations(lst[1:], k - 1)]
    without_first = rec_combinations(lst[1:], k)
    return with_first + without_first
print('rec combo 3 choose 2', rec_combinations([1, 2, 3], 2))
print('rec combo 4 choose 2 len', len(rec_combinations([1, 2, 3, 4], 2)))

def rec_flatten(lst):
    result = []
    for item in lst:
        if isinstance(item, list):
            result.extend(rec_flatten(item))
        else:
            result.append(item)
    return result
print('rec flatten', rec_flatten([1, [2, 3], [4, [5, 6]]]))
print('rec flatten deep', rec_flatten([[[1]]]))

def rec_tree_traverse(node, depth=0):
    if node is None:
        return []
    result = [(node.val, depth)]
    result.extend(rec_tree_traverse(node.left, depth + 1))
    result.extend(rec_tree_traverse(node.right, depth + 1))
    return result
class TreeNode:
    def __init__(self, val, left=None, right=None):
        self.val = val
        self.left = left
        self.right = right
tree = TreeNode(1, TreeNode(2, TreeNode(4), TreeNode(5)), TreeNode(3))
print('rec tree traverse', rec_tree_traverse(tree))

def rec_ackermann(m, n):
    if m == 0:
        return n + 1
    if n == 0:
        return rec_ackermann(m - 1, 1)
    return rec_ackermann(m - 1, rec_ackermann(m, n - 1))
print('rec ack 0 5', rec_ackermann(0, 5))
print('rec ack 1 3', rec_ackermann(1, 3))
print('rec ack 2 3', rec_ackermann(2, 3))
print('rec ack 3 2', rec_ackermann(3, 2))

# Recursion with memoization
memo_fib = {}
def rec_fib_memo(n):
    if n in memo_fib:
        return memo_fib[n]
    if n <= 1:
        return n
    memo_fib[n] = rec_fib_memo(n - 1) + rec_fib_memo(n - 2)
    return memo_fib[n]
print('rec fib memo 30', rec_fib_memo(30))
print('rec fib memo 50', rec_fib_memo(50))

# Mutual recursion extended
def rec_is_even(n):
    if n == 0:
        return True
    return rec_is_odd(n - 1)
def rec_is_odd(n):
    if n == 0:
        return False
    return rec_is_even(n - 1)
print('rec mutual even 20', rec_is_even(20))
print('rec mutual odd 20', rec_is_odd(20))
print('rec mutual even 15', rec_is_even(15))
print('rec mutual odd 15', rec_is_odd(15))

# Recursion depth exploration
def rec_depth_counter(n, depth=0):
    if n == 0:
        return depth
    return rec_depth_counter(n - 1, depth + 1)
print('rec depth 10', rec_depth_counter(10))
print('rec depth 100', rec_depth_counter(100))
print('rec depth 500', rec_depth_counter(500))
err('rec depth 2000', rec_depth_counter, 2000)

print('recursion final2 done')

# === Final recursion tests ===
def rec_factorial(n):
    if n <= 1:
        return 1
    return n * rec_factorial(n - 1)
print('rec final fact 5', rec_factorial(5))
print('rec final fact 10', rec_factorial(10))
print('rec final fact 15', rec_factorial(15))

def rec_fib(n):
    if n <= 1:
        return n
    return rec_fib(n - 1) + rec_fib(n - 2)
print('rec final fib 10', rec_fib(10))
print('rec final fib 15', rec_fib(15))
print('rec final fib 20', rec_fib(20))

def rec_sum_to(n):
    if n <= 0:
        return 0
    return n + rec_sum_to(n - 1)
print('rec final sum 10', rec_sum_to(10))
print('rec final sum 100', rec_sum_to(100))
print('rec final sum 500', rec_sum_to(500))

def rec_power2(base, exp):
    if exp == 0:
        return 1
    if exp % 2 == 0:
        half = rec_power2(base, exp // 2)
        return half * half
    return base * rec_power2(base, exp - 1)
print('rec final pow2 2^10', rec_power2(2, 10))
print('rec final pow2 3^7', rec_power2(3, 7))
print('rec final pow2 5^0', rec_power2(5, 0))

def rec_reverse_list(lst):
    if not lst:
        return []
    return rec_reverse_list(lst[1:]) + [lst[0]]
print('rec final reverse', rec_reverse_list([1, 2, 3, 4, 5]))

def rec_palindrome(s):
    if len(s) <= 1:
        return True
    if s[0] != s[-1]:
        return False
    return rec_palindrome(s[1:-1])
print('rec final palindrome racecar', rec_palindrome('racecar'))
print('rec final palindrome hello', rec_palindrome('hello'))
print('rec final palindrome a', rec_palindrome('a'))
print('rec final palindrome empty', rec_palindrome(''))

def rec_count_vowels(s):
    if not s:
        return 0
    count = 1 if s[0].lower() in 'aeiou' else 0
    return count + rec_count_vowels(s[1:])
print('rec final vowels hello', rec_count_vowels('hello'))
print('rec final vowels aeiou', rec_count_vowels('aeiou'))
print('rec final vowels xyz', rec_count_vowels('xyz'))

def rec_digit_sum(n):
    if n < 10:
        return n
    return (n % 10) + rec_digit_sum(n // 10)
print('rec final digit sum 12345', rec_digit_sum(12345))
print('rec final digit sum 999', rec_digit_sum(999))
print('rec final digit sum 0', rec_digit_sum(0))

def rec_gcd2(a, b):
    if b == 0:
        return abs(a)
    return rec_gcd2(b, a % b)
print('rec final gcd 48 18', rec_gcd2(48, 18))
print('rec final gcd 101 10', rec_gcd2(101, 10))
print('rec final gcd 0 5', rec_gcd2(0, 5))

def rec_lcm(a, b):
    return abs(a * b) // rec_gcd2(a, b)
print('rec final lcm 4 6', rec_lcm(4, 6))
print('rec final lcm 3 7', rec_lcm(3, 7))
print('rec final lcm 12 18', rec_lcm(12, 18))

def rec_print_numbers(n):
    if n == 0:
        return
    rec_print_numbers(n - 1)
    print(f'rec final print {n}')
rec_print_numbers(3)

def rec_depth_first(node, target, path=None):
    if path is None:
        path = []
    if node is None:
        return None
    path.append(node.val)
    if node.val == target:
        return list(path)
    left = rec_depth_first(node.left, target, path)
    if left:
        return left
    right = rec_depth_first(node.right, target, path)
    if right:
        return right
    path.pop()
    return None
class DFSNode:
    def __init__(self, val, left=None, right=None):
        self.val = val
        self.left = left
        self.right = right
dfs_tree = DFSNode(1, DFSNode(2, DFSNode(4), DFSNode(5)), DFSNode(3, DFSNode(6)))
print('rec final dfs 4', rec_depth_first(dfs_tree, 4))
print('rec final dfs 6', rec_depth_first(dfs_tree, 6))
print('rec final dfs 99', rec_depth_first(dfs_tree, 99))

print('recursion final3 done')

def rec_extra_1(n):
    if n <= 0:
        return 0
    return 1 + rec_extra_1(n - 1)
print('rec extra 1', rec_extra_1(10))
print('rec extra 2', rec_extra_1(100))
print('recursion final4 done')

print('rec pad 1', 'done')
print('recursion final5 done')
