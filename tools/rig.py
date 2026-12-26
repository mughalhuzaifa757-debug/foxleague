import json,struct,math,re,sys,os
import numpy as np
sys.path.insert(0,os.path.join(os.getcwd(),'tools'))
from dat import op
R='./'   # run from the repo root
midx,mg=op(R+'misc.dat'); cidx,cg=op(R+'chars.dat')
def glb(b):
    n=struct.unpack('<I',b[12:16])[0]; return json.loads(b[20:20+n]), b[20+n+8:]
J,_=glb(cg('fox_s.glb')); N=J['nodes']; NAME={x.get('name'):i for i,x in enumerate(N)}
PAR={}
for i,x in enumerate(N):
    for c in x.get('children',[]): PAR[c]=i
CL=json.loads(mg('clips.json')); FL=np.frombuffer(mg('clips.bin'),'<f4').reshape(-1,87)
src=open(R+'actor.gd').read()
CHAINS=json.loads(re.search(r'ANAT_CHAINS := (\{.*\})\n',src).group(1))
BONES=[]
def walk(i):
    nm=N[i].get('name')
    if nm: BONES.append(nm)
    for c in N[i].get('children',[]): walk(c)
walk(NAME['Sacrum'])
OFF={b:np.array(N[NAME[b]].get('translation',[0,0,0]),float) for b in BONES}
PARENT={b:(None if b=='Sacrum' else N[PAR[NAME[b]]]['name']) for b in BONES}
def qm(a,b):
    ax,ay,az,aw=a; bx,by,bz,bw=b
    return np.array([aw*bx+ax*bw+ay*bz-az*by, aw*by-ax*bz+ay*bw+az*bx, aw*bz+ax*by-ay*bx+az*bw, aw*bw-ax*bx-ay*by-az*bz])
def qc(q): return np.array([-q[0],-q[1],-q[2],q[3]])
def qr(q,v):
    u=q[:3]; return v+2*np.cross(u,np.cross(u,v)+q[3]*v)
def slerp(a,b,t):
    d=float(a@b)
    if d<0: b=-b; d=-d
    if d>0.9995: r=a+t*(b-a); return r/np.linalg.norm(r)
    th=math.acos(d); return (math.sin((1-t)*th)*a+math.sin(t*th)*b)/math.sin(th)
I=np.array([0,0,0,1.])
def fk(rot,hip):
    wp={};wq={}
    for b in BONES:
        q=rot.get(b,I); p=PARENT[b]
        if p is None: wp[b]=hip; wq[b]=q
        else: wp[b]=wp[p]+qr(wq[p],OFF[b]); wq[b]=qm(wq[p],q)
    return wp,wq
HS=0.86/0.895
def game_pose(name,f):
    c=CL['clips'][name]; row=FL[c['off']//4//87+f] if (c['off']//4)%87==0 else np.frombuffer(mg('clips.bin'),'<f4')[c['off']//4+f*87:][:87]
    rot={}
    for i,ch in enumerate(CL['bones']):
        q=np.array(row[3+i*4:7+i*4],float)
        for bn,fr in CHAINS[ch]:
            if bn in OFF: rot[bn]=slerp(I,q,fr) if fr<0.999 else q
    return rot,row[:3].astype(float)*HS
