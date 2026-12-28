# after decimate_character.py: same CHAR_GLB and CHAR_WORK; writes fox_s.glb and fox_m.glb into CHAR_WORK
# Takes skin weights and the skeleton from chars.dat's fox_m.glb (run: git checkout 5c26642 -- chars.dat first, to use the old body as the source)
exec(open('tools/render.py').read())
import numpy as np, io, sys, json, struct, os
from scipy.spatial import cKDTree
from scipy.ndimage import distance_transform_edt, median_filter
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import connected_components
from numba import njit
from PIL import Image
S=os.environ.get('CHAR_WORK','charwork')
exec(open('tools/load_character.py').read())
P=P*(1.684/P[:,1].max())
def unit(v): return v/(np.linalg.norm(v,axis=1,keepdims=True)+1e-20)
def vnormals(V,G):
    n=np.cross(V[G[:,1]]-V[G[:,0]],V[G[:,2]]-V[G[:,0]]); N=np.zeros_like(V)
    for k in range(3): np.add.at(N,G[:,k],n)
    return unit(N)
# ---- high resolution samples
U,inv=np.unique((P*2e5).round().astype(np.int64),axis=0,return_inverse=True); inv=inv.ravel()
HV=np.zeros((len(U),3)); HV[inv]=P; HN=vnormals(HV,inv[F])[inv]
tex=np.asarray(image(1)).astype(np.float32)
def texel(uv):
    h,w,_=tex.shape; x=np.clip(uv[:,0]*w-.5,0,w-1.001); y=np.clip(uv[:,1]*h-.5,0,h-1.001)
    x0=x.astype(int); y0=y.astype(int); fx=(x-x0)[:,None]; fy=(y-y0)[:,None]
    return (tex[y0,x0]*(1-fx)*(1-fy)+tex[y0,x0+1]*fx*(1-fy)+tex[y0+1,x0]*(1-fx)*fy+tex[y0+1,x0+1]*fx*fy)
SP=np.r_[P,P[F].mean(1)]; SC=np.r_[texel(UV),texel(UV[F].mean(1))]; SN=np.r_[HN,unit(HN[F].sum(1))]
tree=cKDTree(SP)
def sample(q,n):
    d,i=tree.query(q,k=12,workers=-1)
    dot=(SN[i]*n[:,None,:]).sum(2)
    ok=dot>0.45
    k=np.where(ok.any(1),np.argmax(ok,1),np.argmax(dot,1))
    pick=i[np.arange(len(q)),k]
    return SC[pick],SN[pick]
# ---- joints
rest,_=fk({},OFF['Sacrum'])
def rot_between(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); v=np.cross(a,b); c=a@b
    K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K+K@K/(1+c)
XF={}
for s,sg in (('L',1.0),('R',-1.0)):
    m=np.array([sg,1,1])
    src=[np.array([.19,1.315,-.03])*m,np.array([.375,1.13,.008])*m,np.array([.505,1.02,.09])*m]
    tgt=[rest['Humerus_'+s],rest['Radius_'+s],rest['Capitate_'+s]]
    def seg(i,a_s,b_s,a_t,b_t):
        d=(b_s-a_s)/np.linalg.norm(b_s-a_s); k=np.linalg.norm(b_t-a_t)/np.linalg.norm(b_s-a_s)
        A=rot_between(b_s-a_s,b_t-a_t)@(np.eye(3)+(k-1)*np.outer(d,d)); return A,a_t-A@a_s
    XF['up'+s]=seg(0,src[0],src[1],tgt[0],tgt[1])
    XF['fore'+s]=seg(1,src[1],src[2],tgt[1],tgt[2])
    R=rot_between(src[2]-src[1],tgt[2]-tgt[1]); XF['hand'+s]=(R,tgt[2]-R@src[2])
JN=None
def joint_groups(jn):
    g={}
    for i,b in enumerate(jn):
        s=b[-1]
        if b.startswith('Humerus_'): g[i]='up'+s
        elif b.startswith(('Radius_','Ulna_')): g[i]='fore'+s
        else:
            p=PARENT.get(b)
            while p:
                if p.startswith('Radius_'): g[i]='hand'+p[-1]; break
                p=PARENT.get(p)
    return g
def warp(V,W,grp,inverse=False):
    out=V.copy()
    for key,(A,t) in XF.items():
        cols=[i for i,k in grp.items() if k==key]; w=W[:,cols].sum(1)[:,None]
        if inverse: Ai=np.linalg.inv(A); Y=(V-t)@Ai.T
        else: Y=V@A.T+t
        out+=w*(Y-V)
    return out
# ---- source skin from the current game body
def source_skin():
    j,acc=meshes(cg('fox_m.glb'))
    sk=j['skins'][0]; jn=[j['nodes'][i]['name'] for i in sk['joints']]
    at=j['meshes'][0]['primitives'][0]['attributes']
    V=acc(at['POSITION']).astype(float); J=acc(at['JOINTS_0']).astype(int); w=acc(at['WEIGHTS_0']).astype(float)
    idx=np.concatenate([acc(p['indices']).reshape(-1,3) for p in j['meshes'][0]['primitives']]).astype(int)
    W=np.zeros((len(V),len(jn)))
    for k in range(4): np.add.at(W,(np.arange(len(V)),J[:,k]),w[:,k])
    return V,W,idx,jn
FV,FW,FI,JN=source_skin(); GRP=joint_groups(JN)
FA=warp(FV,FW,GRP,inverse=True); FAN=vnormals(FA,FI)
ftree=cKDTree(FA)
def transfer(V,G):
    N=vnormals(V,G)
    d,i=ftree.query(V,k=12,workers=-1)
    a=np.clip((FAN[i]*N[:,None,:]).sum(2),0,None)**2+1e-3
    a=a/(d**2+1e-5); a/=a.sum(1,keepdims=True)
    W=np.einsum('vk,vkj->vj',a,FW[i])
    E=np.concatenate([G[:,[0,1]],G[:,[1,2]],G[:,[2,0]]])
    A=coo_matrix((np.ones(len(E)*2),(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),(len(V),len(V))).tocsr(); A.data[:]=1
    A=diags(1/np.asarray(A.sum(1)).ravel())@A
    for _ in range(3): W=0.5*W+0.5*(A@W)
    return W
def top4(W):
    J=np.argsort(-W,1)[:,:4]; w=np.take_along_axis(W,J,1); w[w<0.01]=0; w/=w.sum(1,keepdims=True)
    J[w==0]=0; return J.astype(np.uint8),w.astype(np.float32)
# ---- materials
MATS=['skin','shirt','trousers','shoes']
def labels(V,G):
    N=vnormals(V,G); c=V[G].mean(1); fnm=unit(N[G].sum(1))
    col,_=sample(c,fnm); r,g,b=col.T
    skin=((r-b>28)&(r>g))|((r<120)&(r-b>8))
    L=np.full(len(G),1)
    L[(c[:,1]<0.935)&(np.abs(c[:,0])<0.3)]=2
    L[skin&(c[:,1]>0.8)]=0
    L[c[:,1]>1.485]=0
    L[(c[:,1]<1.0)&(np.abs(c[:,0])>0.45)]=0
    L[c[:,1]<0.085]=3
    E=np.sort(np.concatenate([G[:,[0,1]],G[:,[1,2]],G[:,[2,0]]]),1); face=np.tile(np.arange(len(G)),3)
    o=np.lexsort((E[:,1],E[:,0])); E=E[o]; face=face[o]; same=(E[1:]==E[:-1]).all(1)
    a,b_=face[:-1][same],face[1:][same]
    adj=coo_matrix((np.ones(len(a)*2),(np.r_[a,b_],np.r_[b_,a])),(len(G),len(G))).tocsr()
    for _ in range(3):
        votes=adj@np.eye(4)[L]+np.eye(4)[L]*1.01; L=votes.argmax(1)
    return L,adj,fnm,c
# ---- atlas
def charts(V,G,L,adj,fnm):
    sm=fnm.copy()
    for _ in range(4): sm=unit(adj@sm+sm)
    D=np.argmax(np.c_[sm,-sm],1)
    A=adj.tocoo(); m=(L[A.row]==L[A.col])&(D[A.row]==D[A.col])
    k,C=connected_components(coo_matrix((np.ones(m.sum()),(A.row[m],A.col[m])),(len(G),len(G))),directed=False)
    axes=np.r_[np.eye(3),-np.eye(3)]
    for it in range(6):
        size=np.bincount(C,minlength=k); chd=np.zeros(k,int); chd[C]=D
        small=np.where(size<12)[0]; moved=0
        for ch in small:
            fs=np.where(C==ch)[0]
            if len(fs)==0: continue
            nb=adj[fs].indices; nb=nb[(C[nb]!=ch)&(L[nb]==L[fs[0]])]
            if len(nb)==0: continue
            cand=np.unique(C[nb]); cand=cand[np.argsort(-size[cand])]
            for t in cand:
                if (fnm[fs]@axes[chd[t]]).min()>0.15:
                    C[fs]=t; D[fs]=chd[t]; size[t]+=len(fs); size[ch]=0; moved+=1; break
        if not moved: break
    _,C=np.unique(C,return_inverse=True)
    return C,D
def atlas(V,G,C,D,size):
    items=[]
    proj={0:(2,1,-1,-1),1:(0,2,1,1),2:(0,1,1,-1),3:(2,1,1,-1),4:(0,2,1,-1),5:(0,1,-1,-1)}
    order=np.argsort(C,kind='stable'); bounds=np.searchsorted(C[order],np.arange(C.max()+2))
    for ch in range(C.max()+1):
        fs=order[bounds[ch]:bounds[ch+1]]; vs,loc=np.unique(G[fs],return_inverse=True)
        a,b,sa,sb=proj[D[fs[0]]]; uv=np.c_[V[vs,a]*sa,V[vs,b]*sb]; uv-=uv.min(0)
        h=V[vs,1].mean(); k=2.6 if h>1.47 else 1.0
        items.append([uv*k,vs,fs,loc.reshape(-1,3)])
    pad=4
    def pack(s):
        x=y=rh=0; pos=[None]*len(items)
        for i in sorted(range(len(items)),key=lambda i:-items[i][0][:,1].max()):
            w,h=(items[i][0].max(0)*s).astype(int)+2*pad+1
            if x+w>size: x=0; y+=rh; rh=0
            if w>size or y+h>size: return None
            pos[i]=(x+pad,y+pad); x+=w; rh=max(rh,h)
        return pos
    lo,hi=10.0,6000.0
    for _ in range(30):
        mid=(lo+hi)/2
        if pack(mid): lo=mid
        else: hi=mid
    pos=pack(lo)
    nv=[];nuv=[];nf=np.zeros_like(G); base=0
    for (uv,vs,fs,loc),p in zip(items,pos):
        nv.append(vs); nuv.append((uv*lo+np.array(p)+0.5)/size); nf[fs]=loc+base; base+=len(vs)
    print('charts',len(items),'px per metre',round(lo))
    return np.concatenate(nv),np.concatenate(nuv),nf
@njit
def raster(uv,f,size,fid,bary):
    for t in range(len(f)):
        x0,y0=uv[f[t,0]]; x1,y1=uv[f[t,1]]; x2,y2=uv[f[t,2]]
        d=(y1-y2)*(x0-x2)+(x2-x1)*(y0-y2)
        if abs(d)<1e-12: continue
        for y in range(max(int(min(y0,y1,y2))-1,0),min(int(max(y0,y1,y2))+2,size)):
            for x in range(max(int(min(x0,x1,x2))-1,0),min(int(max(x0,x1,x2))+2,size)):
                px=x+0.5; py=y+0.5
                a=((y1-y2)*(px-x2)+(x2-x1)*(py-y2))/d; b=((y2-y0)*(px-x2)+(x0-x2)*(py-y2))/d; c=1-a-b
                m=min(a,b,c)
                if m>=-0.02 and (fid[y,x]<0 or m>bary[y,x,3]):
                    fid[y,x]=t; bary[y,x,0]=a; bary[y,x,1]=b; bary[y,x,2]=c; bary[y,x,3]=m
def tangents(V,uv,f,N):
    e1=V[f[:,1]]-V[f[:,0]]; e2=V[f[:,2]]-V[f[:,0]]; d1=uv[f[:,1]]-uv[f[:,0]]; d2=uv[f[:,2]]-uv[f[:,0]]
    r=d1[:,0]*d2[:,1]-d2[:,0]*d1[:,1]; r=np.where(np.abs(r)<1e-12,1e-12,r)
    T=(e1*d2[:,1:2]-e2*d1[:,1:2])/r[:,None]; B=(e2*d1[:,0:1]-e1*d2[:,0:1])/r[:,None]
    TT=np.zeros_like(V); BB=np.zeros_like(V)
    for k in range(3): np.add.at(TT,f[:,k],unit(T)); np.add.at(BB,f[:,k],unit(B))
    t=unit(TT-N*(TT*N).sum(1)[:,None]); w=np.where((np.cross(N,t)*BB).sum(1)<0,-1.0,1.0)
    # glTF bitangent points to -V in texture space
    return t,-w
def bake(V,uv,f,N,T,w,size):
    fid=np.full((size,size),-1); bary=np.zeros((size,size,4))
    raster(uv*size,f,size,fid,bary)
    ys,xs=np.nonzero(fid>=0); t=fid[ys,xs]; b=np.clip(bary[ys,xs,:3],0,1); b/=b.sum(1,keepdims=True)
    ip=lambda A:(A[f[t]]*b[:,:,None]).sum(1)
    q=ip(V); n=unit(ip(N)); tg=unit(ip(T)); ws=w[f[t,0]]
    col,hn=sample(q,n)
    bt=np.cross(n,tg)*ws[:,None]
    ts=unit(np.c_[(hn*tg).sum(1),(hn*bt).sum(1),np.clip((hn*n).sum(1),0.35,None)])
    C=np.zeros((size,size,3),np.uint8); Nm=np.zeros_like(C)
    C[ys,xs]=np.clip(col,0,255); Nm[ys,xs]=np.clip((ts*0.5+0.5)*255,0,255)
    _,(iy,ix)=distance_transform_edt(fid<0,return_indices=True)
    return C[iy,ix],Nm[iy,ix]
# ---- write
def write(path,V,N,uv,T,J,W,f,L,col,nrm):
    j,b=glb(cg('fox_m.glb'))
    ibm=meshes(cg('fox_m.glb'))[1](j['skins'][0]['inverseBindMatrices']).astype('<f4').tobytes()
    blob=bytearray(); views=[]; accs=[]
    def view(data,target=None):
        while len(blob)%4: blob.append(0)
        v={'buffer':0,'byteOffset':len(blob),'byteLength':len(data)}
        if target: v['target']=target
        blob.extend(data); views.append(v); return len(views)-1
    def add(a,ct,typ,target=34962,minmax=False):
        d={'bufferView':view(a.tobytes(),target),'componentType':ct,'count':len(a),'type':typ}
        if minmax: d['min']=a.min(0).tolist(); d['max']=a.max(0).tolist()
        accs.append(d); return len(accs)-1
    attrs={'POSITION':add(V.astype('<f4'),5126,'VEC3',minmax=True),'NORMAL':add(N.astype('<f4'),5126,'VEC3'),
        'TEXCOORD_0':add(uv.astype('<f4'),5126,'VEC2'),'TANGENT':add(T.astype('<f4'),5126,'VEC4'),
        'JOINTS_0':add(J,5121,'VEC4'),'WEIGHTS_0':add(W.astype('<f4'),5126,'VEC4')}
    prims=[]
    for m in range(4):
        idx=f[L==m].ravel().astype('<u4')
        prims.append({'attributes':attrs,'indices':add(idx,5125,'SCALAR',34963),'material':m})
    j['skins'][0]['inverseBindMatrices']=add(np.frombuffer(ibm,'<f4').reshape(-1,16),5126,'MAT4',None)
    imgs=[]
    for a in (col,nrm):
        o=io.BytesIO(); Image.fromarray(a).save(o,'PNG',optimize=True); imgs.append({'bufferView':view(o.getvalue()),'mimeType':'image/png'})
    j.update(meshes=[{'name':'CricketerBody','primitives':prims}],accessors=accs,bufferViews=views,images=imgs,buffers=[{'byteLength':len(blob)}])
    js=json.dumps(j,separators=(',',':')).encode(); js+=b' '*(-len(js)%4); blob+=b'\0'*(-len(blob)%4)
    with open(path,'wb') as fh:
        fh.write(struct.pack('<III',0x46546C67,2,28+len(js)+len(blob))+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(blob),0x004E4942)+blob)
for name,dec,tsize in (('fox_m',36000,2048),('fox_s',12000,1024)):
    z=np.load(S+'/dec_%d.npz'%dec); V,G=z['V'],z['G']
    L,adj,fnm,_=labels(V,G)
    C,D=charts(V,G,L,adj,fnm)
    vs,uv,nf=atlas(V,G,C,D,tsize)
    N=vnormals(V,G)[vs]; VA=V[vs]; T,w=tangents(VA,uv,nf,N)
    col,nrm=bake(VA,uv,nf,N,T,w,tsize)
    Wt=transfer(V,G)[vs]
    VT=warp(VA,Wt,GRP)
    # carry normals and tangents through the same per-vertex linear warp
    M=np.tile(np.eye(3),(len(VA),1,1))
    for key,(A,t) in XF.items():
        cols=[i for i,k in GRP.items() if k==key]; M+=Wt[:,cols].sum(1)[:,None,None]*(A-np.eye(3))
    NT=unit(np.einsum('vij,vj->vi',np.linalg.inv(M).transpose(0,2,1),N))
    TT=np.einsum('vij,vj->vi',M,T); TT=unit(TT-NT*(TT*NT).sum(1)[:,None])
    # thumb: move as one piece from its base so it cannot stretch when the hand closes
    for sfx,sg in (('L',1),('R',-1)):
        x=VT[:,0]*sg
        thumb=[i for i,b in enumerate(JN) if b.endswith('_'+sfx) and (b.startswith('Thumb') or b=='Metacarpal_1_'+sfx)]
        cap=JN.index('Capitate_'+sfx); met=JN.index('Metacarpal_1_'+sfx)
        hand=x>0.60
        moved=Wt[:,thumb].sum(1)*hand
        for t in thumb: Wt[hand,t]=0
        Wt[:,cap]+=moved
        a=np.clip((VT[:,2]-0.084)/0.02,0,1)*np.clip((0.722-x)/0.012,0,1)*hand
        Wt*=(1-a)[:,None]; Wt[:,met]+=a
    J,W4=top4(Wt)
    write(S+'/'+name+'.glb',VT,NT,uv,np.c_[TT,w],J,W4,nf,L,col,nrm)
    Image.fromarray(col).save(S+'/'+name+'_col.png')
    print(name,'verts',len(VA),'faces',len(nf),'bbox',VT.min(0).round(3),VT.max(0).round(3),'by material',np.bincount(L,minlength=4))
