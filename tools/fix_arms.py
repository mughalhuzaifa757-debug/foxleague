# re-solve both arms of every clip so elbows move continuously; wrist positions and hand directions are kept
exec(open('tools/rig.py').read())
import json,math,sys
REST,_=fk({},OFF['Sacrum'])
def unit(v): return v/(np.linalg.norm(v)+1e-12)
def mat(q): return np.stack([qr(q,e) for e in np.eye(3)],1)
def quat(M):
    t=np.trace(M)
    if t>0: s=math.sqrt(t+1)*2; q=[(M[2,1]-M[1,2])/s,(M[0,2]-M[2,0])/s,(M[1,0]-M[0,1])/s,s/4]
    else:
        i=int(np.argmax(np.diag(M))); j=(i+1)%3; k=(i+2)%3; s=math.sqrt(1+M[i,i]-M[j,j]-M[k,k])*2
        q=[0,0,0,(M[k,j]-M[j,k])/s]; q[i]=s/4; q[j]=(M[j,i]+M[i,j])/s; q[k]=(M[k,i]+M[i,k])/s
    return unit(np.array(q))
def frame(d,n):
    x=unit(d); n=unit(n-x*(n@x)); return np.stack([x,n,np.cross(x,n)],1)
def depth(wp,wq,pt):
    d=0.0
    v=qr(qc(wq['Vertebra_T7']),pt-wp['Vertebra_T7'])
    if -0.3<v[1]<0.2:
        r=math.hypot(v[0]/0.19,(v[2]-0.02)/0.14)
        d=max(d,(1-r)*0.15)
    head=(wp['Occipital'] if 'Occipital' in wp else wp['Vertebra_C1'])+np.array([0,0.04,0.02])
    d=max(d,0.13-np.linalg.norm(pt-head))
    return max(d,0.0)
def carry(n,d0,d1):
    # move a side vector along with a limb direction without adding twist
    v=np.cross(d0,d1); c=float(d0@d1)
    if c<-0.999: return n
    n=n*c+np.cross(v,n)+v*(v@n)/(1+c)
    return unit(n-d1*(n@d1))
def turn(n,target,axis,limit):
    t=target-axis*(target@axis)
    if np.linalg.norm(t)<0.2: return n
    t=unit(t); a=math.atan2(float(np.cross(n,t)@axis),float(n@t)); a=max(-limit,min(limit,a))
    return unit(n*math.cos(a)+np.cross(axis,n)*math.sin(a))
K=72
def solve_arm(frames,s,loop):
    orr=OFF['Radius_'+s]; oc=OFF['Capitate_'+s]+0
    # capitate may hang from the radius through other carpals
    p=PARENT['Capitate_'+s]
    while p!='Radius_'+s: oc=oc+OFF[p]; p=PARENT[p]
    a=np.linalg.norm(orr); b=np.linalg.norm(oc); T=len(frames)
    nrest=unit(np.cross(orr,oc))
    cand=np.zeros((T,K,3)); unary=np.zeros((T,K)); data=[]; e1=None
    for t,(wp,wq,_) in enumerate(frames):
        S=wp['Humerus_'+s]; W=wp['Capitate_'+s]; E=wp['Radius_'+s]
        d=W-S; L=min(np.linalg.norm(d),a+b-1e-4); u=unit(d)
        x=(a*a-b*b+L*L)/(2*L); r=math.sqrt(max(a*a-x*x,0))
        if e1 is None: e1=unit(np.cross(u,[0,0,1]) if abs(u[2])<0.9 else np.cross(u,[0,1,0]))
        else: e1=unit(e1-u*(e1@u))
        e2=np.cross(u,e1)
        # natural elbow: down, a little back and out
        pref=unit(np.array([0.5 if s=='L' else -0.5,-0.7,-0.45])); pref=qr(wq['Vertebra_T7'],pref)
        for k in range(K):
            ph=2*math.pi*k/K; dirv=e1*math.cos(ph)+e2*math.sin(ph); En=S+u*x+dirv*r; cand[t,k]=En
            pen=depth(wp,wq,En)+depth(wp,wq,(En+W)/2)
            unary[t,k]=40*pen**2+0.004*(1-dirv@pref)+0.02*((En-E)**2).sum()
        data.append((S,W,E))
    for t in ([0,T-1] if not loop else []):
        unary[t]+=5000*((cand[t]-data[t][2])**2).sum(1)
    cost=unary[0].copy(); back=np.zeros((T,K),int)
    for t in range(1,T):
        d2=((cand[t][:,None,:]-cand[t-1][None,:,:])**2).sum(2)
        tot=cost[None,:]+90.0*d2
        back[t]=tot.argmin(1); cost=tot.min(1)+unary[t]
    path=[int(cost.argmin())]
    for t in range(T-1,0,-1): path.append(back[t][path[-1]])
    path=path[::-1]
    E=np.array([cand[t,path[t]] for t in range(T)])
    if not loop: E[0]=data[0][2]; E[-1]=data[-1][2]
    sm=E.copy()
    for t in range(1,T-1): sm[t]=(E[t-1]+2*E[t]+E[t+1])/4
    ns=[]; ms=[]; dirs=[]; nprev=None
    for t,(wp,wq,_) in enumerate(frames):
        S,W,_=data[t]; u=unit(W-S); En=sm[t]
        xx=(a*a-b*b+np.linalg.norm(W-S)**2)/(2*np.linalg.norm(W-S))
        rad=(En-S)-u*((En-S)@u); En=S+u*xx+unit(rad)*math.sqrt(max(a*a-xx*xx,0))
        up=unit(En-S); fo=unit(W-En)
        raw=np.cross(up,fo); sin=np.linalg.norm(raw)
        if nprev is None:
            n=carry(unit(qr(wq['Humerus_'+s],nrest)),up,up); m=carry(unit(qr(qm(wq['Humerus_'+s],frames[0][2][s]),nrest)),fo,fo)
        else:
            n=carry(nprev,upp,up); m=carry(mprev,fop,fo)
            if sin>0.12: n=turn(n,unit(raw),up,math.radians(18)*min(1,sin*2))
            m=turn(m,n,fo,math.radians(18))
        nprev,mprev,upp,fop=n,m,up,fo
        ns.append(n); ms.append(m); dirs.append((up,fo))
    # finish with the same twist the clip started from (the base pose)
    def close(vec,end,axis):
        t=end-axis*(end@axis)
        if np.linalg.norm(t)<1e-3: return 0.0
        t=unit(t); return math.atan2(float(np.cross(vec,t)@axis),float(vec@t))
    wq=frames[-1][1]
    en=close(ns[-1],qr(wq['Humerus_'+s],nrest),dirs[-1][0]); em=close(ms[-1],qr(qm(wq['Humerus_'+s],frames[-1][2][s]),nrest),dirs[-1][1])
    out=[]
    for t,(up,fo) in enumerate(dirs):
        w=t/(T-1); w=w*w*(3-2*w)
        def spin(v,ax,an): return v*math.cos(an)+np.cross(ax,v)*math.sin(an)
        n=spin(ns[t],up,en*w); m=spin(ms[t],fo,em*w)
        out.append((quat(frame(up,n)@frame(orr,nrest).T),quat(frame(fo,m)@frame(oc,nrest).T),fo))
    return out
def fix(clip,shift=None):
    T=clip['frames']; bones=clip['bones']
    frames=[]
    for f in range(T):
        rot={b:np.array(v[f],float) for b,v in bones.items() if b in OFF}
        frames.append(fk(rot,OFF['Sacrum']+np.array(clip['root'][f]))+({s:rot.get('Ulna_'+s,I) for s in 'LR'},))
    if shift is not None:
        for f in range(T):
            for s in 'LR': frames[f][0]['Capitate_'+s]=frames[f][0]['Capitate_'+s]+shift[f]
    new={}
    for s in 'LR':
        arm=solve_arm(frames,s,clip['loop'])
        hum='Humerus_'+s; rad='Radius_'+s; uln='Ulna_'+s
        kids=[b for b in BONES if PARENT[b]==rad]
        hands=[frames[f][1]['Capitate_'+s].copy() for f in range(T)]
        # soften any one-frame hand jump (the bat hand is left exact so the bat path does not change)
        if not (s=='R' and clip.get('bat')):
            for t in range(1,T):
                d=hands[t-1]@hands[t]; ang=2*math.acos(min(1,abs(d)))
                if ang>math.radians(40): hands[t]=slerp(hands[t-1],hands[t],math.radians(40)/ang)
        tw_prev=0.0
        for f,(Qs,Qu,fo) in enumerate(arm):
            wq=frames[f][1]; par=wq[PARENT[hum]]
            # half of the hand's twist about the forearm goes into the radius
            rel=qm(hands[f],qc(Qu)); ax=fo
            tw=2*math.atan2(float(rel[:3]@ax),float(rel[3]))
            tw=(tw+math.pi)%(2*math.pi)-math.pi
            tw=tw_prev+math.remainder(tw-tw_prev,2*math.pi)*0.6; tw=max(-1.5,min(1.5,tw)); tw_prev=tw
            h=0.0; Qr=qm(np.r_[ax*math.sin(h/2),math.cos(h/2)],Qu)
            new.setdefault(hum,[]).append(qm(qc(par),Qs))
            new.setdefault(rad,[]).append(qm(qc(Qs),Qr))
            new.setdefault(uln,[]).append(qm(qc(Qs),Qu))
            local=qm(qc(Qr),hands[f])
            for k in kids: new.setdefault(k,[]).append(local)
    for b,a in new.items():
        a=[unit(q) for q in a]
        for i in range(1,T):
            if a[i]@a[i-1]<0: a[i]=-a[i]
        bones[b]=[[round(float(x),4) for x in q] for q in a]
    return clip
if __name__=='__main__':
    d=json.load(open(sys.argv[1]))
    for n,c in d['clips'].items():
        c['bat']=n.startswith('bat_'); fix(c); del c['bat']
    json.dump(d,open(sys.argv[2],'w'),separators=(',',':'))
