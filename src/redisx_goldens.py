"""Records what redis-py 8.2.1 sends to a Redis server and gets from it.

Writes units/extras/RedisX/redisx_goldens.inc: for each call the bytes of
the request, the bytes of the reply and repr() of the result. The test
program plays the server with them.

Usage: python3.12 src/redisx_goldens.py   (needs redis and redis-server)
"""

import socket
import subprocess
import tempfile
import threading
import time
from pathlib import Path

import redis

from pascal_literals import pas

OUT = (Path(__file__).resolve().parent.parent / 'units' / 'extras' /
       'RedisX' / 'redisx_goldens.inc')
PORT = 17399


class Recorder:
    """A server between the client and the Redis server."""

    def __init__(self):
        self.sent, self.got = b'', b''
        self.listener = socket.create_server(('127.0.0.1', 0))
        self.port = self.listener.getsockname()[1]
        threading.Thread(target=self.serve, daemon=True).start()

    def serve(self):
        while True:
            client, _ = self.listener.accept()
            server = socket.create_connection(('127.0.0.1', PORT))
            threading.Thread(target=self.pump, args=(client, server, True),
                             daemon=True).start()
            threading.Thread(target=self.pump, args=(server, client, False),
                             daemon=True).start()

    def pump(self, source, target, out):
        while data := source.recv(65536):
            if out:
                self.sent += data
            else:
                self.got += data
            target.sendall(data)


SCRIPT = "redis.call('SET', KEYS[1], ARGV[1]) return redis.call('GET', KEYS[1])"


def calls(r):
    return [
        lambda: r.ping(),
        lambda: r.set('quote.1', 'Früh "auf"\r\n', ex=60),
        lambda: r.get('quote.1'), lambda: r.get('nothing'),
        lambda: r.set('quote.1', 'x', nx=True),
        lambda: r.set('other', 'x', xx=True),
        lambda: r.set('milli', 'y', px=90000),
        lambda: r.set('quote.1', 'z', keepttl=True),
        lambda: r.ttl('quote.1'), lambda: r.ttl('nothing'),
        lambda: r.expire('quote.1', 100), lambda: r.persist('quote.1'),
        lambda: r.ttl('quote.1'), lambda: r.exists('quote.1', 'nothing'),
        lambda: r.delete('quote.1', 'milli', 'nothing'),
        lambda: r.incr('n'), lambda: r.incr('n', 10), lambda: r.decr('n', 3),
        lambda: r.incrbyfloat('n', 0.5), lambda: r.append('n', '!'),
        lambda: r.strlen('n'), lambda: r.incr('n'),
        lambda: r.mset({'a': 1, 'b': 'two'}),
        lambda: r.mget('a', 'none', 'b'), lambda: r.type('a'),
        lambda: r.rename('a', 'c'), lambda: r.rename('a', 'c'),
        lambda: sorted(r.keys('[bc]')), lambda: r.dbsize(),
        lambda: r.hset('h', 'name', 'Ann'),
        lambda: r.hset('h', mapping={'age': 30, 'town': ''}),
        lambda: r.hget('h', 'name'), lambda: r.hget('h', 'no'),
        lambda: list(r.hgetall('h').items()), lambda: r.hgetall('no'),
        lambda: r.hdel('h', 'town', 'no'), lambda: r.hexists('h', 'age'),
        lambda: r.hkeys('h'), lambda: r.hvals('h'), lambda: r.hlen('h'),
        lambda: r.hincrby('h', 'age', 5),
        lambda: r.rpush('l', 'b', 'c', 'd'), lambda: r.lpush('l', 'a'),
        lambda: r.lrange('l', 0, -1), lambda: r.llen('l'),
        lambda: r.lpop('l'), lambda: r.rpop('l'), lambda: r.lindex('l', 0),
        lambda: r.lset('l', 0, 'B'), lambda: r.lrem('l', 0, 'c'),
        lambda: r.ltrim('l', 0, 0), lambda: r.blpop(['l'], 1),
        lambda: r.lpop('l'),
        lambda: r.sadd('s', 'x', 'y', 'x'), lambda: r.sadd('t', 'y', 'z'),
        lambda: r.sismember('s', 'x'), lambda: r.scard('s'),
        lambda: r.sinter('s', 't'), lambda: r.srem('s', 'x', 'q'),
        lambda: r.smembers('s'), lambda: len(r.sunion('s', 't')),
        lambda: r.sdiff('t', 's'),
        lambda: r.zadd('z', {'ann': 3, 'bob': 1.5, 'eve': 2}),
        lambda: r.zscore('z', 'bob'), lambda: r.zscore('z', 'no'),
        lambda: r.zrange('z', 0, -1), lambda: r.zrevrange('z', 0, 1),
        lambda: r.zrange('z', 0, -1, withscores=True),
        lambda: r.zrangebyscore('z', 1.5, 2), lambda: r.zrank('z', 'eve'),
        lambda: r.zrank('z', 'no'), lambda: r.zincrby('z', 2, 'bob'),
        lambda: r.zcard('z'), lambda: r.zrem('z', 'bob'),
        lambda: r.lpush('z', 'a'),
        lambda: r.eval(SCRIPT, 1, 'e', 'from Lua'),
        lambda: r.publish('news', 'nobody hears'),
        lambda: r.execute_command('NONSENSE', 1),
        lambda: r.flushdb(),
    ]


def main():
    with tempfile.TemporaryDirectory() as folder:
        server = subprocess.Popen(
            ['redis-server', '--port', str(PORT), '--save', '', '--dir', folder,
             '--bind', '127.0.0.1'], stdout=subprocess.DEVNULL)
        try:
            time.sleep(1)
            recorder = Recorder()
            r = redis.Redis(port=recorder.port, decode_responses=True,
                            protocol=2)
            r.ping()
            rows = []
            for call in calls(r):
                recorder.sent = recorder.got = b''
                try:
                    result = repr(call())
                except redis.RedisError as e:
                    result = '%s: %s' % (type(e).__name__, e)
                time.sleep(0.01)
                rows.append((recorder.sent, recorder.got, result))
        finally:
            server.terminate()
            server.wait()
    OUT.write_text(
        '{ Written by src/redisx_goldens.py with redis-py %s. }\n'
        'const\n  REDIS_GOLDENS: array[0..%d] of record\n'
        '    Sent, Got, Want: string;\n  end = (\n%s\n  );\n' % (
            redis.__version__, len(rows) - 1, ',\n'.join(
                '    (Sent: %s;\n    Got: %s;\n    Want: %s)' % tuple(
                    map(pas, row)) for row in rows)))


if __name__ == '__main__':
    main()
