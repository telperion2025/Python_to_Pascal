# Run a program on a pty, print the name of the pty and pass the bytes on.
# A lone Ctrl-C becomes SIGINT, as the unix port expects it.
#   python3 pty_run.py FLASH_DIRECTORY PROGRAM ARGUMENTS...
import os,pty,sys,tty,time,termios
LIB=os.path.join(os.path.dirname(os.path.abspath(__file__)),"modules")
m,s=os.openpty(); tty.setraw(s); print(os.ttyname(s),flush=True)
m2,s2=os.openpty(); tty.setraw(s2)
child=os.fork()
if child==0:
    os.setsid(); [os.dup2(s2,i) for i in (0,1)]; os.chdir(sys.argv[1]); os.environ['MICROPYPATH']=LIB
    os.execv(sys.argv[2],sys.argv[2:])
import select
log=open(sys.argv[1]+'.log','ab',0)
while 1:
    r,_,_=select.select([m,m2],[],[])
    for f in r:
        d=os.read(f,4096)
        if not d: sys.exit()
        if f==m and d==b'\x03': os.kill(child,2); continue
        os.write(m2 if f==m else m,d)
