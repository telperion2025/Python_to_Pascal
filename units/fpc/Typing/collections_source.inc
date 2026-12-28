{ Two classes of Lib/collections/__init__.py of CPython 3.12.13, written by src/typing_goldens.py }

const
  COLLECTIONS_SOURCE =
    'from collections.abc import MutableMapping, MutableSequence'#10 +
    #10'class Counter(dict):'#10 +
    '    ''''''Dict subclass for counting hashable items.  Sometim' +
    'es called a bag'#10 +
    '    or multiset.  Elements are stored as dictionary keys and ' +
    'their counts'#10'    are stored as dictionary values.'#10#10 +
    '    >>> c = Counter(''abcdeabcdabcaba'')  # count elements fr' +
    'om a string'#10#10 +
    '    >>> c.most_common(3)                # three most common e' +
    'lements'#10'    [(''a'', 5), (''b'', 4), (''c'', 3)]'#10 +
    '    >>> sorted(c)                       # list all unique ele' +
    'ments'#10'    [''a'', ''b'', ''c'', ''d'', ''e'']'#10 +
    '    >>> ''''.join(sorted(c.elements()))   # list elements wit' +
    'h repetitions'#10'    ''aaaaabbbbcccdde'''#10 +
    '    >>> sum(c.values())                 # total of all counts' +
    #10'    15'#10#10 +
    '    >>> c[''a'']                          # count of letter ''a' +
    ''''#10'    5'#10 +
    '    >>> for elem in ''shazam'':           # update counts fro' +
    'm an iterable'#10 +
    '    ...     c[elem] += 1                # by adding 1 to each' +
    ' element''s count'#10 +
    '    >>> c[''a'']                          # now there are sev' +
    'en ''a'''#10'    7'#10 +
    '    >>> del c[''b'']                      # remove all ''b''' +
    #10 +
    '    >>> c[''b'']                          # now there are zer' +
    'o ''b'''#10'    0'#10#10 +
    '    >>> d = Counter(''simsalabim'')       # make another coun' +
    'ter'#10 +
    '    >>> c.update(d)                     # add in the second c' +
    'ounter'#10 +
    '    >>> c[''a'']                          # now there are nin' +
    'e ''a'''#10'    9'#10#10 +
    '    >>> c.clear()                       # empty the counter'#10 +
    '    >>> c'#10'    Counter()'#10#10 +
    '    Note:  If a count is set to zero or reduced to zero, it w' +
    'ill remain'#10 +
    '    in the counter until the entry is deleted or the counter ' +
    'is cleared:'#10#10'    >>> c = Counter(''aaabbc'')'#10 +
    '    >>> c[''b''] -= 2                     # reduce the count ' +
    'of ''b'' by two'#10 +
    '    >>> c.most_common()                 # ''b'' is still in, ' +
    'but its count is zero'#10 +
    '    [(''a'', 3), (''c'', 1), (''b'', 0)]'#10#10'    '''''''#10 +
    '    # References:'#10 +
    '    #   http://en.wikipedia.org/wiki/Multiset'#10 +
    '    #   http://www.gnu.org/software/smalltalk/manual-base/htm' +
    'l_node/Bag.html'#10 +
    '    #   http://www.java2s.com/Tutorial/Cpp/0380__set-multiset' +
    '/Catalog0380__set-multiset.htm'#10 +
    '    #   http://code.activestate.com/recipes/259174/'#10 +
    '    #   Knuth, TAOCP Vol. II section 4.6.3'#10#10 +
    '    def __init__(self, iterable=None, /, **kwds):'#10 +
    '        ''''''Create a new, empty Counter object.  And if giv' +
    'en, count elements'#10 +
    '        from an input iterable.  Or, initialize the count fro' +
    'm another mapping'#10'        of elements to their counts.'#10 +
    #10 +
    '        >>> c = Counter()                           # a new, ' +
    'empty counter'#10 +
    '        >>> c = Counter(''gallahad'')                 # a new' +
    ' counter from an iterable'#10 +
    '        >>> c = Counter({''a'': 4, ''b'': 2})           # a n' +
    'ew counter from a mapping'#10 +
    '        >>> c = Counter(a=4, b=2)                   # a new c' +
    'ounter from keyword args'#10#10'        '''''''#10 +
    '        super().__init__()'#10 +
    '        self.update(iterable, **kwds)'#10#10 +
    '    def __missing__(self, key):'#10 +
    '        ''The count of elements not in the Counter is zero.''' +
    #10 +
    '        # Needed so that self[missing_item] does not raise Ke' +
    'yError'#10'        return 0'#10#10'    def total(self):'#10 +
    '        ''Sum of the counts'''#10 +
    '        return sum(self.values())'#10#10 +
    '    def most_common(self, n=None):'#10 +
    '        ''''''List the n most common elements and their count' +
    's from the most'#10 +
    '        common to the least.  If n is None, then list all ele' +
    'ment counts.'#10#10 +
    '        >>> Counter(''abracadabra'').most_common(3)'#10 +
    '        [(''a'', 5), (''b'', 2), (''r'', 2)]'#10#10 +
    '        '''''''#10 +
    '        # Emulate Bag.sortedByCount from Smalltalk'#10 +
    '        if n is None:'#10 +
    '            return sorted(self.items(), key=_itemgetter(1), r' +
    'everse=True)'#10#10 +
    '        # Lazy import to speedup Python startup time'#10 +
    '        import heapq'#10 +
    '        return heapq.nlargest(n, self.items(), key=_itemgette' +
    'r(1))'#10#10'    def elements(self):'#10 +
    '        ''''''Iterator over elements repeating each as many t' +
    'imes as its count.'#10#10'        >>> c = Counter(''ABCABC'')' +
    #10'        >>> sorted(c.elements())'#10 +
    '        [''A'', ''A'', ''B'', ''B'', ''C'', ''C'']'#10#10 +
    '        Knuth''s example for prime factors of 1836:  2**2 * 3' +
    '**3 * 17**1'#10#10'        >>> import math'#10 +
    '        >>> prime_factors = Counter({2: 2, 3: 3, 17: 1})'#10 +
    '        >>> math.prod(prime_factors.elements())'#10 +
    '        1836'#10#10 +
    '        Note, if an element''s count has been set to zero or ' +
    'is a negative'#10'        number, elements() will ignore it.' +
    #10#10'        '''''''#10 +
    '        # Emulate Bag.do from Smalltalk and Multiset.begin fr' +
    'om C++.'#10 +
    '        return _chain.from_iterable(_starmap(_repeat, self.it' +
    'ems()))'#10#10'    # Override dict methods where necessary'#10 +
    #10'    @classmethod'#10 +
    '    def fromkeys(cls, iterable, v=None):'#10 +
    '        # There is no equivalent method for counters because ' +
    'the semantics'#10 +
    '        # would be ambiguous in cases such as Counter.fromkey' +
    's(''aaabbc'', v=2).'#10 +
    '        # Initializing counters to zero values isn''t necessa' +
    'ry because zero'#10 +
    '        # is already the default value for counter lookups.  ' +
    'Initializing'#10 +
    '        # to one is easily accomplished with Counter(set(iter' +
    'able)).  For'#10 +
    '        # more exotic cases, create a dictionary first using ' +
    'a dictionary'#10'        # comprehension or dict.fromkeys().' +
    #10'        raise NotImplementedError('#10 +
    '            ''Counter.fromkeys() is undefined.  Use Counter(i' +
    'terable) instead.'')'#10#10 +
    '    def update(self, iterable=None, /, **kwds):'#10 +
    '        ''''''Like dict.update() but add counts instead of re' +
    'placing them.'#10#10 +
    '        Source can be an iterable, a dictionary, or another C' +
    'ounter instance.'#10#10'        >>> c = Counter(''which'')'#10 +
    '        >>> c.update(''witch'')           # add elements from' +
    ' another iterable'#10'        >>> d = Counter(''watch'')'#10 +
    '        >>> c.update(d)                 # add elements from a' +
    'nother counter'#10 +
    '        >>> c[''h'']                      # four ''h'' in whi' +
    'ch, witch, and watch'#10'        4'#10#10'        '''''''#10 +
    '        # The regular dict.update() operation makes no sense ' +
    'here because the'#10 +
    '        # replace behavior results in some of the original un' +
    'touched counts'#10 +
    '        # being mixed-in with all of the other counts for a m' +
    'ismash that'#10 +
    '        # doesn''t have a straight-forward interpretation in ' +
    'most counting'#10 +
    '        # contexts.  Instead, we implement straight-addition.' +
    '  Both the inputs'#10 +
    '        # and outputs are allowed to contain zero and negativ' +
    'e counts.'#10#10'        if iterable is not None:'#10 +
    '            if isinstance(iterable, Mapping):'#10 +
    '                if self:'#10 +
    '                    self_get = self.get'#10 +
    '                    for elem, count in iterable.items():'#10 +
    '                        self[elem] = count + self_get(elem, 0' +
    ')'#10'                else:'#10 +
    '                    # fast path when counter is empty'#10 +
    '                    super().update(iterable)'#10 +
    '            else:'#10 +
    '                _count_elements(self, iterable)'#10 +
    '        if kwds:'#10'            self.update(kwds)'#10#10 +
    '    def subtract(self, iterable=None, /, **kwds):'#10 +
    '        ''''''Like dict.update() but subtracts counts instead' +
    ' of replacing them.'#10 +
    '        Counts can be reduced below zero.  Both the inputs an' +
    'd outputs are'#10 +
    '        allowed to contain zero and negative counts.'#10#10 +
    '        Source can be an iterable, a dictionary, or another C' +
    'ounter instance.'#10#10'        >>> c = Counter(''which'')'#10 +
    '        >>> c.subtract(''witch'')             # subtract elem' +
    'ents from another iterable'#10 +
    '        >>> c.subtract(Counter(''watch''))    # subtract elem' +
    'ents from another counter'#10 +
    '        >>> c[''h'']                          # 2 in which, m' +
    'inus 1 in witch, minus 1 in watch'#10'        0'#10 +
    '        >>> c[''w'']                          # 1 in which, m' +
    'inus 1 in witch, minus 1 in watch'#10'        -1'#10#10 +
    '        '''''''#10'        if iterable is not None:'#10 +
    '            self_get = self.get'#10 +
    '            if isinstance(iterable, Mapping):'#10 +
    '                for elem, count in iterable.items():'#10 +
    '                    self[elem] = self_get(elem, 0) - count'#10 +
    '            else:'#10'                for elem in iterable:'#10 +
    '                    self[elem] = self_get(elem, 0) - 1'#10 +
    '        if kwds:'#10'            self.subtract(kwds)'#10#10 +
    '    def copy(self):'#10'        ''Return a shallow copy.'''#10 +
    '        return self.__class__(self)'#10#10 +
    '    def __reduce__(self):'#10 +
    '        return self.__class__, (dict(self),)'#10#10 +
    '    def __delitem__(self, elem):'#10 +
    '        ''Like dict.__delitem__() but does not raise KeyError' +
    ' for missing values.'''#10'        if elem in self:'#10 +
    '            super().__delitem__(elem)'#10#10 +
    '    def __repr__(self):'#10'        if not self:'#10 +
    '            return f''{self.__class__.__name__}()'''#10 +
    '        try:'#10 +
    '            # dict() preserves the ordering returned by most_' +
    'common()'#10'            d = dict(self.most_common())'#10 +
    '        except TypeError:'#10 +
    '            # handle case where values are not orderable'#10 +
    '            d = dict(self)'#10 +
    '        return f''{self.__class__.__name__}({d!r})'''#10#10 +
    '    # Multiset-style mathematical operations discussed in:'#10 +
    '    #       Knuth TAOCP Volume II section 4.6.3 exercise 19'#10 +
    '    #       and at http://en.wikipedia.org/wiki/Multiset'#10 +
    '    #'#10 +
    '    # Outputs guaranteed to only include positive counts.'#10 +
    '    #'#10 +
    '    # To strip negative and zero counts, add-in an empty coun' +
    'ter:'#10'    #       c += Counter()'#10'    #'#10 +
    '    # Results are ordered according to when an element is fir' +
    'st'#10 +
    '    # encountered in the left operand and then by the order'#10 +
    '    # encountered in the right operand.'#10'    #'#10 +
    '    # When the multiplicities are all zero or one, multiset o' +
    'perations'#10 +
    '    # are guaranteed to be equivalent to the corresponding op' +
    'erations'#10'    # for regular sets.'#10 +
    '    #     Given counter multisets such as:'#10 +
    '    #         cp = Counter(a=1, b=0, c=1)'#10 +
    '    #         cq = Counter(c=1, d=0, e=1)'#10 +
    '    #     The corresponding regular sets would be:'#10 +
    '    #         sp = {''a'', ''c''}'#10 +
    '    #         sq = {''c'', ''e''}'#10 +
    '    #     All of the following relations would hold:'#10 +
    '    #         set(cp + cq) == sp | sq'#10 +
    '    #         set(cp - cq) == sp - sq'#10 +
    '    #         set(cp | cq) == sp | sq'#10 +
    '    #         set(cp & cq) == sp & sq'#10 +
    '    #         (cp == cq) == (sp == sq)'#10 +
    '    #         (cp != cq) == (sp != sq)'#10 +
    '    #         (cp <= cq) == (sp <= sq)'#10 +
    '    #         (cp < cq) == (sp < sq)'#10 +
    '    #         (cp >= cq) == (sp >= sq)'#10 +
    '    #         (cp > cq) == (sp > sq)'#10#10 +
    '    def __eq__(self, other):'#10 +
    '        ''True if all counts agree. Missing counts are treate' +
    'd as zero.'''#10'        if not isinstance(other, Counter):'#10 +
    '            return NotImplemented'#10 +
    '        return all(self[e] == other[e] for c in (self, other)' +
    ' for e in c)'#10#10'    def __ne__(self, other):'#10 +
    '        ''True if any counts disagree. Missing counts are tre' +
    'ated as zero.'''#10'        if not isinstance(other, Counter):' +
    #10'            return NotImplemented'#10 +
    '        return not self == other'#10#10 +
    '    def __le__(self, other):'#10 +
    '        ''True if all counts in self are a subset of those in' +
    ' other.'''#10'        if not isinstance(other, Counter):'#10 +
    '            return NotImplemented'#10 +
    '        return all(self[e] <= other[e] for c in (self, other)' +
    ' for e in c)'#10#10'    def __lt__(self, other):'#10 +
    '        ''True if all counts in self are a proper subset of t' +
    'hose in other.'''#10 +
    '        if not isinstance(other, Counter):'#10 +
    '            return NotImplemented'#10 +
    '        return self <= other and self != other'#10#10 +
    '    def __ge__(self, other):'#10 +
    '        ''True if all counts in self are a superset of those ' +
    'in other.'''#10'        if not isinstance(other, Counter):'#10 +
    '            return NotImplemented'#10 +
    '        return all(self[e] >= other[e] for c in (self, other)' +
    ' for e in c)'#10#10'    def __gt__(self, other):'#10 +
    '        ''True if all counts in self are a proper superset of' +
    ' those in other.'''#10 +
    '        if not isinstance(other, Counter):'#10 +
    '            return NotImplemented'#10 +
    '        return self >= other and self != other'#10#10 +
    '    def __add__(self, other):'#10 +
    '        ''''''Add counts from two counters.'#10#10 +
    '        >>> Counter(''abbb'') + Counter(''bcc'')'#10 +
    '        Counter({''b'': 4, ''c'': 2, ''a'': 1})'#10#10 +
    '        '''''''#10'        if not isinstance(other, Counter):' +
    #10'            return NotImplemented'#10 +
    '        result = Counter()'#10 +
    '        for elem, count in self.items():'#10 +
    '            newcount = count + other[elem]'#10 +
    '            if newcount > 0:'#10 +
    '                result[elem] = newcount'#10 +
    '        for elem, count in other.items():'#10 +
    '            if elem not in self and count > 0:'#10 +
    '                result[elem] = count'#10'        return result' +
    #10#10'    def __sub__(self, other):'#10 +
    '        '''''' Subtract count, but keep only results with pos' +
    'itive counts.'#10#10 +
    '        >>> Counter(''abbbc'') - Counter(''bccd'')'#10 +
    '        Counter({''b'': 2, ''a'': 1})'#10#10'        '''''''#10 +
    '        if not isinstance(other, Counter):'#10 +
    '            return NotImplemented'#10 +
    '        result = Counter()'#10 +
    '        for elem, count in self.items():'#10 +
    '            newcount = count - other[elem]'#10 +
    '            if newcount > 0:'#10 +
    '                result[elem] = newcount'#10 +
    '        for elem, count in other.items():'#10 +
    '            if elem not in self and count < 0:'#10 +
    '                result[elem] = 0 - count'#10 +
    '        return result'#10#10'    def __or__(self, other):'#10 +
    '        ''''''Union is the maximum of value in either of the ' +
    'input counters.'#10#10 +
    '        >>> Counter(''abbb'') | Counter(''bcc'')'#10 +
    '        Counter({''b'': 3, ''c'': 2, ''a'': 1})'#10#10 +
    '        '''''''#10'        if not isinstance(other, Counter):' +
    #10'            return NotImplemented'#10 +
    '        result = Counter()'#10 +
    '        for elem, count in self.items():'#10 +
    '            other_count = other[elem]'#10 +
    '            newcount = other_count if count < other_count els' +
    'e count'#10'            if newcount > 0:'#10 +
    '                result[elem] = newcount'#10 +
    '        for elem, count in other.items():'#10 +
    '            if elem not in self and count > 0:'#10 +
    '                result[elem] = count'#10'        return result' +
    #10#10'    def __and__(self, other):'#10 +
    '        '''''' Intersection is the minimum of corresponding c' +
    'ounts.'#10#10'        >>> Counter(''abbb'') & Counter(''bcc'')' +
    #10'        Counter({''b'': 1})'#10#10'        '''''''#10 +
    '        if not isinstance(other, Counter):'#10 +
    '            return NotImplemented'#10 +
    '        result = Counter()'#10 +
    '        for elem, count in self.items():'#10 +
    '            other_count = other[elem]'#10 +
    '            newcount = count if count < other_count else othe' +
    'r_count'#10'            if newcount > 0:'#10 +
    '                result[elem] = newcount'#10 +
    '        return result'#10#10'    def __pos__(self):'#10 +
    '        ''Adds an empty counter, effectively stripping negati' +
    've and zero counts'''#10'        result = Counter()'#10 +
    '        for elem, count in self.items():'#10 +
    '            if count > 0:'#10 +
    '                result[elem] = count'#10'        return result' +
    #10#10'    def __neg__(self):'#10 +
    '        ''''''Subtracts from an empty counter.  Strips positi' +
    've and zero counts,'#10 +
    '        and flips the sign on negative counts.'#10#10 +
    '        '''''''#10'        result = Counter()'#10 +
    '        for elem, count in self.items():'#10 +
    '            if count < 0:'#10 +
    '                result[elem] = 0 - count'#10 +
    '        return result'#10#10'    def _keep_positive(self):'#10 +
    '        ''''''Internal method to strip elements with a negati' +
    've or zero count'''''''#10 +
    '        nonpositive = [elem for elem, count in self.items() i' +
    'f not count > 0]'#10'        for elem in nonpositive:'#10 +
    '            del self[elem]'#10'        return self'#10#10 +
    '    def __iadd__(self, other):'#10 +
    '        ''''''Inplace add from another counter, keeping only ' +
    'positive counts.'#10#10'        >>> c = Counter(''abbb'')'#10 +
    '        >>> c += Counter(''bcc'')'#10'        >>> c'#10 +
    '        Counter({''b'': 4, ''c'': 2, ''a'': 1})'#10#10 +
    '        '''''''#10'        for elem, count in other.items():' +
    #10'            self[elem] += count'#10 +
    '        return self._keep_positive()'#10#10 +
    '    def __isub__(self, other):'#10 +
    '        ''''''Inplace subtract counter, but keep only results' +
    ' with positive counts.'#10#10 +
    '        >>> c = Counter(''abbbc'')'#10 +
    '        >>> c -= Counter(''bccd'')'#10'        >>> c'#10 +
    '        Counter({''b'': 2, ''a'': 1})'#10#10'        '''''''#10 +
    '        for elem, count in other.items():'#10 +
    '            self[elem] -= count'#10 +
    '        return self._keep_positive()'#10#10 +
    '    def __ior__(self, other):'#10 +
    '        ''''''Inplace union is the maximum of value from eith' +
    'er counter.'#10#10'        >>> c = Counter(''abbb'')'#10 +
    '        >>> c |= Counter(''bcc'')'#10'        >>> c'#10 +
    '        Counter({''b'': 3, ''c'': 2, ''a'': 1})'#10#10 +
    '        '''''''#10 +
    '        for elem, other_count in other.items():'#10 +
    '            count = self[elem]'#10 +
    '            if other_count > count:'#10 +
    '                self[elem] = other_count'#10 +
    '        return self._keep_positive()'#10#10 +
    '    def __iand__(self, other):'#10 +
    '        ''''''Inplace intersection is the minimum of correspo' +
    'nding counts.'#10#10'        >>> c = Counter(''abbb'')'#10 +
    '        >>> c &= Counter(''bcc'')'#10'        >>> c'#10 +
    '        Counter({''b'': 1})'#10#10'        '''''''#10 +
    '        for elem, count in self.items():'#10 +
    '            other_count = other[elem]'#10 +
    '            if other_count < count:'#10 +
    '                self[elem] = other_count'#10 +
    '        return self._keep_positive()'#10#10#10 +
    'class ChainMap(MutableMapping):'#10 +
    '    '''''' A ChainMap groups multiple dicts (or other mapping' +
    's) together'#10'    to create a single, updateable view.'#10#10 +
    '    The underlying mappings are stored in a list.  That list ' +
    'is public and can'#10 +
    '    be accessed or updated using the *maps* attribute.  There' +
    ' is no other'#10'    state.'#10#10 +
    '    Lookups search the underlying mappings successively until' +
    ' a key is found.'#10 +
    '    In contrast, writes, updates, and deletions only operate ' +
    'on the first'#10'    mapping.'#10#10'    '''''''#10#10 +
    '    def __init__(self, *maps):'#10 +
    '        ''''''Initialize a ChainMap by setting *maps* to the ' +
    'given mappings.'#10 +
    '        If no mappings are provided, a single empty dictionar' +
    'y is used.'#10#10'        '''''''#10 +
    '        self.maps = list(maps) or [{}]          # always at l' +
    'east one map'#10#10'    def __missing__(self, key):'#10 +
    '        raise KeyError(key)'#10#10 +
    '    def __getitem__(self, key):'#10 +
    '        for mapping in self.maps:'#10'            try:'#10 +
    '                return mapping[key]             # can''t use ' +
    '''key in mapping'' with defaultdict'#10 +
    '            except KeyError:'#10'                pass'#10 +
    '        return self.__missing__(key)            # support sub' +
    'classes that define __missing__'#10#10 +
    '    def get(self, key, default=None):'#10 +
    '        return self[key] if key in self else default'#10#10 +
    '    def __len__(self):'#10 +
    '        return len(set().union(*self.maps))     # reuses stor' +
    'ed hash values if possible'#10#10'    def __iter__(self):'#10 +
    '        d = {}'#10 +
    '        for mapping in map(dict.fromkeys, reversed(self.maps)' +
    '):'#10 +
    '            d |= mapping                        # reuses stor' +
    'ed hash values if possible'#10'        return iter(d)'#10#10 +
    '    def __contains__(self, key):'#10 +
    '        return any(key in m for m in self.maps)'#10#10 +
    '    def __bool__(self):'#10'        return any(self.maps)'#10 +
    #10'    def __repr__(self):'#10 +
    '        return f''{self.__class__.__name__}({", ".join(map(re' +
    'pr, self.maps))})'''#10#10'    @classmethod'#10 +
    '    def fromkeys(cls, iterable, *args):'#10 +
    '        ''Create a ChainMap with a single dict created from t' +
    'he iterable.'''#10 +
    '        return cls(dict.fromkeys(iterable, *args))'#10#10 +
    '    def copy(self):'#10 +
    '        ''New ChainMap or subclass with a new copy of maps[0]' +
    ' and refs to maps[1:]'''#10 +
    '        return self.__class__(self.maps[0].copy(), *self.maps' +
    '[1:])'#10#10'    __copy__ = copy'#10#10 +
    '    def new_child(self, m=None, **kwargs):      # like Django' +
    '''s Context.push()'#10 +
    '        ''''''New ChainMap with a new map followed by all pre' +
    'vious maps.'#10 +
    '        If no map is provided, an empty dict is used.'#10 +
    '        Keyword arguments update the map or new empty dict.'#10 +
    '        '''''''#10'        if m is None:'#10 +
    '            m = kwargs'#10'        elif kwargs:'#10 +
    '            m.update(kwargs)'#10 +
    '        return self.__class__(m, *self.maps)'#10#10 +
    '    @property'#10 +
    '    def parents(self):                          # like Django' +
    '''s Context.pop()'#10'        ''New ChainMap from maps[1:].''' +
    #10'        return self.__class__(*self.maps[1:])'#10#10 +
    '    def __setitem__(self, key, value):'#10 +
    '        self.maps[0][key] = value'#10#10 +
    '    def __delitem__(self, key):'#10'        try:'#10 +
    '            del self.maps[0][key]'#10'        except KeyError:' +
    #10 +
    '            raise KeyError(f''Key not found in the first mapp' +
    'ing: {key!r}'')'#10#10'    def popitem(self):'#10 +
    '        ''Remove and return an item pair from maps[0]. Raise ' +
    'KeyError is maps[0] is empty.'''#10'        try:'#10 +
    '            return self.maps[0].popitem()'#10 +
    '        except KeyError:'#10 +
    '            raise KeyError(''No keys found in the first mappi' +
    'ng.'')'#10#10'    def pop(self, key, *args):'#10 +
    '        ''Remove *key* from maps[0] and return its value. Rai' +
    'se KeyError if *key* not in maps[0].'''#10'        try:'#10 +
    '            return self.maps[0].pop(key, *args)'#10 +
    '        except KeyError:'#10 +
    '            raise KeyError(f''Key not found in the first mapp' +
    'ing: {key!r}'')'#10#10'    def clear(self):'#10 +
    '        ''Clear maps[0], leaving maps[1:] intact.'''#10 +
    '        self.maps[0].clear()'#10#10 +
    '    def __ior__(self, other):'#10 +
    '        self.maps[0].update(other)'#10'        return self'#10 +
    #10'    def __or__(self, other):'#10 +
    '        if not isinstance(other, Mapping):'#10 +
    '            return NotImplemented'#10'        m = self.copy()' +
    #10'        m.maps[0].update(other)'#10'        return m'#10#10 +
    '    def __ror__(self, other):'#10 +
    '        if not isinstance(other, Mapping):'#10 +
    '            return NotImplemented'#10'        m = dict(other)' +
    #10'        for child in reversed(self.maps):'#10 +
    '            m.update(child)'#10 +
    '        return self.__class__(m)'#10;
