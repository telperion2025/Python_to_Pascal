import sys, os, io, codecs, stat, errno
def t(n, f):
    try: print(n, repr(f()))
    except Exception as e: print(n, type(e).__name__, str(e).replace(D,'<D>'))
import posix
D='/tmp/vmio_test'; 
for a in ('a','b','c','d/x'):
    try: os.unlink(D+'/'+a)
    except OSError: pass
for a in ('/d',''):
    try: os.rmdir(D+a)
    except OSError: pass
os.mkdir(D); p=D+'/a'
def w(s,**k):
    with open(p,'w',**k) as f: return f.write(s)
def r(m='r',**k):
    with open(p,m,**k) as f: return f.read()
t('w', lambda: (w('h\xe9llo\nw\u20acrld\n',encoding='utf-8'), r(encoding='utf-8'), r('rb')))
t('crlf', lambda: (w('a\nb\n',newline='\r\n'), r('rb'), r(), r(newline=''), list(open(p)), list(open(p,newline='\n'))))
t('mode', lambda: open(p,'rw'))
t('mode2', lambda: open(p,'q'))
t('bin', lambda: open(p,'rb',encoding='utf-8'))
t('buf0', lambda: open(p,'r',buffering=0))
t('missing', lambda: open(D+'/nope'))
t('isdir', lambda: open(D))
t('excl', lambda: open(p,'x'))
t('unicodeerr', lambda: (open(p,'wb').write(b'\xff\xfe!'), ) )
def g():
    with open(p,'wb') as f: f.write(b'ab\xffcd')
    return r(encoding='utf-8',errors='replace'), r(encoding='utf-8',errors='surrogateescape'), r(encoding='latin-1')
t('err', g); t('err2', lambda: r(encoding='utf-8')); t('enc', lambda: r(encoding='nix'))
def seek():
    with open(p,'w+') as f:
        f.write('line1\nline2\nline3\n'); f.seek(0); a=f.readline(); q=f.tell(); b=f.read(3); f.seek(q); c=f.readlines(); f.seek(0,2); z=f.tell(); f.truncate(4); f.seek(0); return a,q,b,c,z,f.read(),f.name.endswith('a'),f.mode,f.encoding.lower(),f.closed
t('seek', seek)
t('relseek', lambda: open(p).seek(1,1))
def closed():
    f=open(p); f.close(); return f.closed, f.read()
t('closed', closed)
t('notread', lambda: open(p,'a').read())
def raw():
    with open(p,'wb',buffering=0) as f: n=f.write(b'0123456789')
    b=bytearray(4)
    with open(p,'rb') as f: return n,f.peek(2)[:2],f.readinto(b),b,f.read1(2),f.seek(-1,1),f.read(),f.read(),type(f).__name__,type(f.raw).__name__
t('raw', raw)
def rp():
    with open(p,'r+b') as f: f.read(3); f.write(b'XY'); f.seek(0); return f.read(), type(f).__name__
t('r+', rp)
b=io.BytesIO(b'abc\ndef'); t('bio', lambda: (b.readline(), b.tell(), b.write(b'ZZZZZ'), b.getvalue(), b.seek(1), b.read(2), b.getbuffer().nbytes, b.truncate(2), b.getvalue()))
s=io.StringIO('x\ny\r\nz',newline=None); t('sio', lambda: (s.read(), s.seek(0), list(s), s.newlines)); t('sioerr', lambda: s.write(b'x'))
tw=io.TextIOWrapper(io.BytesIO(),encoding='utf-16',newline='\r\n',write_through=True); tw.write('a\n\u20ac'); t('tw', lambda: (tw.buffer.getvalue(), tw.line_buffering, tw.seek(0), tw.read()))
t('reconf', lambda: (tw.reconfigure(line_buffering=True), tw.line_buffering))
t('rw', lambda: io.BufferedRWPair(io.BytesIO(b'q'),io.BytesIO()).read())
class R(io.RawIOBase):
    d=b'hello world'
    def readable(s): return True
    def readinto(s,b):
        n=min(3,len(b),len(s.d)); b[:n]=s.d[:n]; s.d=s.d[n:]; return n
t('pyraw', lambda: (io.BufferedReader(R(),4).read(7), R().readall(), io.TextIOWrapper(io.BufferedReader(R())).read()))
t('inst', lambda: (isinstance(b,io.IOBase), isinstance(s,io.TextIOBase), isinstance(R(),io.RawIOBase), io.DEFAULT_BUFFER_SIZE, io.SEEK_END))
t('unsup', lambda: io.RawIOBase().fileno())
t('inc', lambda: [io.IncrementalNewlineDecoder(None,True).decode(x) for x in ('a\r\n','b\r')])
t('stat', lambda: (os.stat(p).st_size, stat.filemode(os.stat(p).st_mode), stat.S_ISREG(os.stat(p).st_mode), stat.filemode(os.stat(D).st_mode)))
t('os1', lambda: (os.rename(p,D+'/b'), sorted(os.listdir(D)), os.path.exists(p), os.symlink('b',D+'/c'), os.readlink(D+'/c'), os.path.islink(D+'/c'), os.path.realpath(D+'/c').endswith('/b')))
t('os2', lambda: (os.chmod(D+'/b',0o600), oct(os.stat(D+'/b').st_mode), os.access(D+'/b',os.R_OK), os.makedirs(D+'/d/e'), os.removedirs(D+'/d/e')))
def sc():
    with os.scandir(D) as it: return sorted((e.name,e.is_file(),e.is_symlink(),e.is_dir(),repr(e)) for e in it)
t('scan', sc)
def walk():
    os.makedirs(D+'/d',exist_ok=True); open(D+'/d/x','w').close(); return [(a[len(D):],sorted(b),sorted(c)) for a,b,c in os.walk(D)]
t('walk', walk)
t('fd', lambda: [(f:=os.open(D+'/b',os.O_RDWR|os.O_CREAT)), os.write(f,b'hey'), os.lseek(f,0,0), os.read(f,2), os.fstat(f).st_size, os.close(f)][1:])
def pipe():
    a,b=os.pipe(); os.write(b,b'xy'); os.close(b); x=os.read(a,9); os.close(a); return x
t('pipe', pipe); t('bad', lambda: os.close(999)); t('rmdir', lambda: os.rmdir(D)); t('unl', lambda: os.unlink(D+'/zz')); t('ren', lambda: os.rename(D+'/zz',D+'/yy'))
os.environ['VMX']='1'; t('env', lambda: (os.getenv('VMX'), os.environ.pop('VMX'), os.getenv('VMX','no'), os.environb.get(b'VMX')))
t('path', lambda: (os.path.join('a','/b','c'), os.path.splitext('x.tar.gz'), os.path.normpath('a/../b//c'), os.path.relpath('/a/b','/a/c'), os.path.commonpath(['/a/b','/a/c']), os.fspath(b'x')))
t('fsp', lambda: os.fspath(3)); t('strerr', lambda: os.strerror(errno.ENOENT)); t('urand', lambda: len(os.urandom(5)))
for e in ('utf-8','utf-16-le','utf-32','latin-1','cp1252','ascii','utf-7','cp437','koi8-r','idna','punycode','unicode_escape','raw_unicode_escape','utf-8-sig','mac-roman','big5','shift_jis','gb18030','euc-kr'):
    t('enc '+e, lambda: 'h\xe9'.encode(e)); t('dec '+e, lambda: b'a\\xe9z'.decode(e))
t('hex', lambda: (codecs.encode(b'ab','hex'), codecs.decode('nop','rot13'), codecs.encode(b'ab','base64')))
t('codec', lambda: (codecs.lookup('UTF8').name, codecs.getincrementaldecoder('utf-8')().decode(b'\xe2\x82'), codecs.BOM_UTF8))
codecs.register_error('zz', lambda e: ('<%d-%d>'%(e.start,e.end), e.end)); t('reg', lambda: ('a\u20acb'.encode('ascii','zz'), b'a\xff'.decode('utf-8','zz'), 'a\u20ac'.encode('ascii','namereplace'), 'a\u20ac'.encode('ascii','xmlcharrefreplace')))
def gcf():
    open(p,'w').write('unflushed'); return r()
t('gcclose', gcf)
print('err text', file=sys.stderr); print('a','b',sep='-',end='!\n',file=sys.stdout,flush=True); t('std', lambda: (sys.stdout.encoding.lower(), sys.stdout.name, sys.stdin.fileno(), type(sys.stdout).__name__)); sys.stdout.write('done\n')
