import json,struct,sys
def op(p):
    f=open(p,'rb'); n=struct.unpack('<I',f.read(4))[0]; idx=json.loads(f.read(n)); base=4+n
    def get(k):
        o,l=idx[k][:2]; f.seek(base+o); return f.read(l)
    return idx,get
