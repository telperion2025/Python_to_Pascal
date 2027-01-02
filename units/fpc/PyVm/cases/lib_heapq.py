import heapq
h = []
heapq.heappush(h, 3)
heapq.heappush(h, 1)
heapq.heappush(h, 2)
print('heap after pushes', h)
print('heap heappop', heapq.heappop(h))
print('heap after pop', h)
print('heap heappushpop', heapq.heappushpop(h, 0))
print('heap after pushpop', h)
print('heap heapreplace', heapq.heapreplace(h, 5))
print('heap after replace', h)
print('heap heapify', heapq.heapify([3, 1, 2]) or [3, 1, 2])
l = [3, 1, 2]
heapq.heapify(l)
print('heap heapified', l)
print('heap nlargest', heapq.nlargest(2, [1, 3, 2, 5, 4]))
print('heap nsmallest', heapq.nsmallest(2, [1, 3, 2, 5, 4]))
print('heap merge', list(heapq.merge([1, 3], [2, 4])))
print('heap heappop empty err', end=' ')
try:
    heapq.heappop([])
except IndexError as e:
    print('IndexError')
h2 = [5, 3, 8, 1]
heapq.heapify(h2)
print('heap h2', h2)
print('heap h2 pop', heapq.heappop(h2))
print('heap h2 pop2', heapq.heappop(h2))
print('heap nlargest n', heapq.nlargest(3, [1, 2, 3, 4, 5]))
print('heap nsmallest n', heapq.nsmallest(3, [5, 4, 3, 2, 1]))
print('heap nlargest key', heapq.nlargest(2, [-1, -3, -2], key=abs))
print('heap merge multi', list(heapq.merge([1, 4], [2, 5], [3, 6])))
