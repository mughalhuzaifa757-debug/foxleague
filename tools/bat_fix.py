# pushes the hands out of the chest (body eases back, feet stay planted), limits neck twist, then re-solves the arms
import csv,sys,json,math
exec(open('tools/fix_arms.py').read().split("if __name__=='__main__':")[0])
src,out,targets=sys.argv[1:4]
TG={r['name']:r for r in csv.DictReader(open(targets))}
NK=[b for b in BONES if b.startswith('Vertebra_C')]+['Occipital']
# candidate hand offsets relative to the body, in chest space
C=np.array([(x,y,z) for x in np.arange(-0.30,0.301,0.025) for y in (-0.08,-0.04,0,0.04,0.08) for z in np.arange(-0.05,0.331,0.025)])
def inside(v):
    # how far points (chest space) are inside the torso+hand-radius volume, in metres
    r=np.sqrt((v[:,0]/0.205)**2+((v[:,2]-0.02)/0.165)**2)
    band=np.clip((v[:,1]+0.40)/0.06,0,1)*np.clip((0.24-v[:,1])/0.06,0,1)
    return np.clip(1-r,0,1)*0.17*band
def fkc(clip,f):
    rot={b:np.array(a[f],float) for b,a in clip['bones'].items() if b in OFF}
    return rot,fk(rot,OFF['Sacrum']+np.array(clip['root'][f]))
def offsets(clip,name):
    T=clip['frames']; K=len(C); un=np.zeros((T,K)); W=np.zeros((T,K,3))
    for f in range(T):
        _,(wp,wq)=fkc(clip,f)
        t7=wp['Vertebra_T7']; q=wq['Vertebra_T7']; M=mat(q)
        cw=C@M.T; W[f]=cw
        head=wp['Occipital']+np.array([0,0.04,0.02])
        pen=np.zeros(K); over=np.zeros(K)
        for s in 'LR':
            wr=wp['Capitate_'+s]; kn=wr+qr(wq['Capitate_'+s],np.array([0.05 if s=='L' else -0.05,0,0]))
            for pt,wt in ((wr,1),(kn,1)):
                pen+=wt*inside((pt-t7)@M+C)**2
                pen+=np.clip(0.14-np.linalg.norm(pt+cw-head,axis=1),0,None)**2
            over+=np.clip(np.linalg.norm(wr+cw-wp['Humerus_'+s],axis=1)-0.43,0,None)**2
        un[f]=400*pen+600*over+1.0*(C**2).sum(1)
    if not clip['loop']:
        for f in (0,T-1): un[f]+=1000*(C**2).sum(1)
    cost=un[0].copy(); back=np.zeros((T,K),np.int32)
    Wf=W.astype(np.float32)
    for t in range(1,T):
        a=Wf[t]; b=Wf[t-1]
        d2=(a**2).sum(1)[:,None]+(b**2).sum(1)[None,:]-2*a@b.T
        tot=cost[None,:]+90.0*d2; back[t]=tot.argmin(1); cost=tot[np.arange(K),back[t]]+un[t]
    path=[int(cost.argmin())]
    for t in range(T-1,0,-1): path.append(int(back[t][path[-1]]))
    path=path[::-1]
    d=np.array([W[t,path[t]] for t in range(T)])
    for _ in range(8):
        e=d.copy()
        for t in range(T):
            a=d[(t-1)%T] if clip['loop'] else d[max(t-1,0)]; b=d[(t+1)%T] if clip['loop'] else d[min(t+1,T-1)]
            e[t]=(a+2*d[t]+b)/4
        if not clip['loop']: e[0]=d[0]; e[-1]=d[-1]
        d=e
    return d
def aim(d0,n0,d1,n1): return quat(frame(d1,n1)@frame(d0,n0).T)
def move_body(clip,f,shift):
    rot,(wp,wq)=fkc(clip,f)
    # lower the hips a little if a planted foot would be out of reach
    drop=0.0
    for s in 'LR':
        a=np.linalg.norm(OFF['Tibia_'+s]); b=np.linalg.norm(OFF['Talus_'+s])
        H=wp['Femur_'+s]+shift; A=wp['Talus_'+s]; h=math.hypot(*(A-H)[[0,2]]); v=H[1]-A[1]; L=0.998*(a+b)
        if h*h+v*v>L*L: drop=max(drop,v-math.sqrt(max(L*L-h*h,0)))
    shift=shift-np.array([0,min(drop,0.08),0])
    for s in 'LR':
        a=np.linalg.norm(OFF['Tibia_'+s]); b=np.linalg.norm(OFF['Talus_'+s])
        H0=wp['Femur_'+s]; K0=wp['Tibia_'+s]; A=wp['Talus_'+s]; H=H0+shift
        L=min(np.linalg.norm(A-H),a+b-1e-4); u=unit(A-H); x=(a*a-b*b+L*L)/(2*L); r=math.sqrt(max(a*a-x*x,0))
        bend=(K0-H0)-u*((K0-H0)@u); K=H+u*x+unit(bend)*r
        def side(h,k,an): return unit(np.cross(k-h,an-k)+1e-6*qr(wq['Femur_'+s],np.array([1.,0,0])))
        n0=side(H0,K0,A); n1=side(H,K,A)
        qf=qm(aim(K0-H0,n0,K-H,n1),wq['Femur_'+s]); qt=qm(aim(A-K0,n0,A-K,n1),wq['Tibia_'+s])
        clip['bones']['Femur_'+s][f]=[round(float(v),4) for v in unit(qm(qc(wq[PARENT['Femur_'+s]]),qf))]
        clip['bones']['Tibia_'+s][f]=[round(float(v),4) for v in unit(qm(qc(qf),qt))]
        clip['bones']['Talus_'+s][f]=[round(float(v),4) for v in unit(qm(qc(qt),wq['Talus_'+s]))]
    clip['root'][f]=[round(float(v),4) for v in np.array(clip['root'][f])+shift]
    return shift
def limit_neck(clip,f,mx=math.radians(92)):
    q=I
    for b in NK:
        if b in clip['bones']: q=qm(q,np.array(clip['bones'][b][f],float))
    ang=2*math.acos(min(1,abs(q[3])))
    if ang<=mx: return
    k=mx/ang
    for b in NK:
        if b in clip['bones']:
            v=np.array(clip['bones'][b][f],float)
            if v[3]<0: v=-v
            clip['bones'][b][f]=[round(float(x),4) for x in unit(slerp(I,v,k))]
d=json.load(open(src))
for n,c in d['clips'].items():
    T=c['frames']; one=[[0,0,0,1]]*T
    for b in [x+'_'+s for x in ('Femur','Tibia','Talus') for s in 'LR']: c['bones'].setdefault(b,[list(q) for q in one])
    for f in range(T): limit_neck(c,f)
    off=offsets(c,n)
    r=TG.get(n,{}); cf=float(r['contact_s'])*30 if r.get('contact_s') else None
    shift=np.zeros((T,3)); miss=0
    for f in range(T):
        near=math.exp(-((f-cf)/6.0)**2) if cf is not None else 0
        h=off[f]*np.array([1,0,1]); body=-h*(0.55+0.45*near); lim=0.11+0.04*near
        ln=np.linalg.norm(body)
        if ln>lim: body*=lim/ln
        real=move_body(c,f,body)
        shift[f]=off[f]+real          # hand movement in world space
    c['bat']=True; fix(c,off); del c['bat']
    if cf is not None: miss=np.linalg.norm(shift[min(int(round(cf)),T-1)])*100
    print(n,'body %.0f cm, hands %.0f cm, contact moved %.0f cm'%(np.linalg.norm(off-shift,axis=1).max()*100,np.linalg.norm(shift,axis=1).max()*100,miss),flush=True)
json.dump(d,open(out,'w'),separators=(',',':'))
