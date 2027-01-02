s=12345
def rnd(n):
    global s
    s=(s*1103515245+12345)%(2**31); return (s>>8)%n
bad=0
for n in list(range(0,70))+[100,127,128,129,500,1000,5000]:
    for kind in range(7):
        a=[rnd(n+1) for _ in range(n)]
        if kind==1: a=list(range(n//2,n))+list(range(n//2))
        if kind==2: a=sorted(a[:n//2])+sorted(a[n//2:])
        if kind==3: a=[x//4 for x in a]
        if kind==4: a=list(range(n,0,-1))
        if kind==5: a=sorted(a); a[n//3:n//2]=[1]*(n//2-n//3)
        b=[(x,i) for i,x in enumerate(a)]
        for rev in (False,True):
            c=list(b); c.sort(key=lambda t:t[0],reverse=rev)
            d=list(a); d.sort(reverse=rev)
            ok=len(set(c))==n and all((c[i][0]<c[i+1][0])!=rev and c[i][0]!=c[i+1][0] or c[i][0]==c[i+1][0] and c[i][1]<c[i+1][1] for i in range(n-1)) and d==[t[0] for t in c]
            if not ok:
                bad+=1
                if bad<4: print('bad',n,kind,rev)
print('bad',bad)
