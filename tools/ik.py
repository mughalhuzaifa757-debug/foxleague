exec(open('tools/rig.py').read())
def aa(ax,a): ax=ax/np.linalg.norm(ax); return np.r_[ax*math.sin(a/2),math.cos(a/2)]
def between(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); c=np.cross(a,b); d=float(a@b)
    if d<-0.9999: return aa(np.cross(a,[0,1,0]) if abs(a[1])<0.9 else np.cross(a,[1,0,0]),math.pi)
    q=np.r_[c,1+d]; return q/np.linalg.norm(q)
CARP=['Capitate_L','Hamate_L','Trapezium_L','Trapezoid_L','Scaphoid_L','Lunate_L','Triquetrum_L','Pisiform_L']
O=np.array([0,-0.02,0.03]); QB=aa(np.array([1.,0,0]),1.4137167); SP=0.085
SIDE={'L':1,'R':-1}
def arm(out,hip,sd,T,qh,forearm_share=0.6):
    wp,wq=fk(out,hip); S=wp['Humerus_'+sd]; E=wp['Radius_'+sd]
    a=OFF['Radius_'+sd]; b0=OFF['Capitate_'+sd]; s=SIDE[sd]
    V=T-S; L=np.linalg.norm(a); M=np.linalg.norm(b0)
    dist=min(max(np.linalg.norm(V),0.14),(L+M)*0.995); n=V/np.linalg.norm(V)
    lo,hi=0.0,2.6
    for _ in range(24):
        m=(lo+hi)/2
        if np.linalg.norm(a+qr(aa(np.array([0,1.,0]),-s*m),b0))>dist: lo=m
        else: hi=m
    qe=aa(np.array([0,1.,0]),-s*lo); end=a+qr(qe,b0)
    pole=(E-S)/L+np.array([s*0.5,-0.7,0.0]); pole=pole-n*(pole@n)
    if np.linalg.norm(pole)<1e-4: pole=np.array([s,-1.,0])
    pole/=np.linalg.norm(pole)
    q1=between(end,n); ap=qr(q1,a); ap=ap-n*(ap@n)
    qH=qm(aa(n,math.atan2(float(np.cross(ap,pole)@n),float(ap@pole))),q1)
    qRad=qm(qH,qe)
    local=qm(qc(qRad),qh); tax=b0/M; p=tax*(local[:3]@tax); tw=np.r_[p,local[3]]; tw/=np.linalg.norm(tw)
    th=2*math.atan2(float(tw[:3]@tax),float(tw[3]))
    c0=0.35*SIDE[sd]
    th=(th-c0+math.pi)%(2*math.pi)-math.pi+c0
    qRad2=qm(qRad,aa(tax,th*forearm_share)); hand=qm(qc(qRad2),qh)
    out['Humerus_'+sd]=qm(qc(wq['Scapula_'+sd]),qH)
    out['Radius_'+sd]=qm(qc(qH),qRad2); out['Ulna_'+sd]=qm(qc(qH),qm(qRad,aa(tax,th*0.3)))
    for c in CARP: out[c[:-1]+sd]=hand
MAXR=(np.linalg.norm(OFF['Radius_L'])+np.linalg.norm(OFF['Capitate_L']))*0.97
def solve(rot,hip,w=1.0):
    wp,wq=fk(rot,hip)
    qR=wq['Capitate_R']; gR=wp['Capitate_R']+qr(qR,O); ax=qr(qm(qR,QB),np.array([0,-1.,0]))
    d0=np.linalg.norm(wp['Capitate_L']+qr(wq['Capitate_L'],O)-(gR-ax*SP))
    out=dict(rot)
    base=qR
    def best(g):
        gL=g-ax*SP; E=fk(out,hip)[0]['Radius_L']; b=None
        for k in range(-12,13):
            phi=k*math.pi/12; qh=qm(aa(ax,phi),base); T=gL-qr(qh,O)
            f=T-E; f/=np.linalg.norm(f)
            bend=math.acos(max(-1,min(1,float(f@qr(qh,np.array([1.,0,0]))))))
            c=bend+0.25*abs(phi)+6*max(0,np.linalg.norm(T-fk_s)-MAXR)
            if b is None: b=[]
            b.append((c,phi))
        m=min(x[0] for x in b); sx=sum(math.exp(-(c-m)*4)*math.sin(p) for c,p in b); cx=sum(math.exp(-(c-m)*4)*math.cos(p) for c,p in b)
        qh=qm(aa(ax,math.atan2(sx,cx)),base); T=gL-qr(qh,O); f=T-E; f/=np.linalg.norm(f)
        return (0,qh,T,math.acos(max(-1,min(1,float(f@qr(qh,np.array([1.,0,0])))))))
    # clavicle reaches toward the handle first
    wp0=wp; gL=gR-ax*SP
    C=wp['Clavicle_L']; S=wp['Humerus_L']
    short=np.linalg.norm(gL-S)-MAXR
    if short>-0.05:
        q=between(S-C,gL-C); ang=2*math.acos(min(1,abs(q[3])))
        lim=min(1,0.5/max(ang,1e-6))*min(1,(short+0.05)/0.15)
        qw=slerp(I,q,lim); wc=wq['Clavicle_L']; par=wq[PARENT['Clavicle_L']]
        out['Clavicle_L']=qm(qc(par),qm(qw,wc))
    fk_s=fk(out,hip)[0]['Humerus_L']
    g=gR.copy()
    for it in range(4):
        c,qh,T,bend=best(g)
        over=np.linalg.norm(T-fk_s)-MAXR
        if over<=0.002: break
        g=g+(fk_s-T)/np.linalg.norm(fk_s-T)*over
    if np.linalg.norm(g-gR)>0.003:
        arm(out,hip,'R',g-qr(qR,O),qR,0.0)
        wp2,wq2=fk(out,hip); g=wp2['Capitate_R']+qr(wq2['Capitate_R'],O)
        c,qh,T,bend=best(g)
    arm(out,hip,'L',T,qh)
    if w<1: out={k:slerp(rot.get(k,I),v,w) for k,v in out.items()}
    return out,(d0,bend,np.linalg.norm(g-gR))
