def err(l,f):
    try: print(l,f())
    except Exception as e: print(l,type(e).__name__,e)
m=memoryview(b'12'); err('int',lambda:int(m)); err('float',lambda:float(m)); err('int16',lambda:int(m,16))
n=memoryview(b'1x2x')[::2]; err('intnc',lambda:int(n)); err('floatnc',lambda:float(n)); err('fb',lambda:int.from_bytes(n,'big'))
r=memoryview(b'12'); r.release(); err('intrel',lambda:int(r)); err('floatrel',lambda:float(r))
