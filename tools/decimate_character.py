# usage (repo root): CHAR_GLB=model.glb CHAR_WORK=dir python3 tools/decimate_character.py 36000 12000
# quadric edge-collapse decimation (batched independent edges)
import numpy as np, sys, time, os
exec(open(os.environ.get('CHAR_LOADER','tools/load_character.py')).read())
P=P*(1.684/P[:,1].max())
U,first,inv=np.unique((P*2e5).round().astype(np.int64),axis=0,return_index=True,return_inverse=True)
V=P[first].copy(); G=inv.ravel()[F]
G=G[(G[:,0]!=G[:,1])&(G[:,1]!=G[:,2])&(G[:,0]!=G[:,2])]
def fn(V,G):
    n=np.cross(V[G[:,1]]-V[G[:,0]],V[G[:,2]]-V[G[:,0]]); a=np.linalg.norm(n,axis=1)
    return n/(a[:,None]+1e-20),a/2
n,a=fn(V,G)
p=np.c_[n,-(n*V[G[:,0]]).sum(1)]
# detail weight: face and hands keep more triangles
c=V[G].mean(1); w=np.ones(len(G))
w[c[:,1]>1.45]=4.0; w[(c[:,1]>1.46)&(c[:,2]>0.03)&(c[:,1]<1.62)]=10.0
w[(np.abs(c[:,0])>0.50)&(c[:,1]<1.06)]=5.0
K=(p[:,:,None]*p[:,None,:])*(a*w)[:,None,None]
Q=np.zeros((len(V),4,4))
for k in range(3): np.add.at(Q,G[:,k],K)
from scipy.sparse import coo_matrix
ban=np.zeros(0,np.int64); stall=0
targets=[int(x) for x in sys.argv[1:]]; rnd=0; rng=np.random.default_rng(1); t0=time.time()
for tgt in targets:
    while len(G)>tgt*1.005:
        E=np.sort(np.concatenate([G[:,[0,1]],G[:,[1,2]],G[:,[2,0]]]),1)
        key=E[:,0]*len(V)+E[:,1]; key=np.unique(key); e0,e1=key//len(V),key%len(V)
        Qe=Q[e0]+Q[e1]
        cands=np.stack([(V[e0]+V[e1])/2,V[e0],V[e1]],1)
        h=np.concatenate([cands,np.ones((len(e0),3,1))],2)
        cost=np.einsum('eci,eij,ecj->ec',h,Qe,h,optimize=True)
        best=cost.argmin(1); r=np.arange(len(e0)); cost=cost[r,best]; pos=cands[r,best]
        # small length term keeps triangles even
        cost=cost+1e-7*((V[e0]-V[e1])**2).sum(1)
        need=max((len(G)-tgt)//2,1)
        A=coo_matrix((np.ones(len(e0)*2,np.int32),(np.r_[e0,e1],np.r_[e1,e0])),(len(V),len(V))).tocsr()
        order=np.argsort(cost)
        order=order[~np.isin(key[order],ban)]
        pool=order[:max(need*6,3000)]
        common=np.asarray(A[e0[pool]].multiply(A[e1[pool]]).sum(1)).ravel()
        ban=np.union1d(ban,key[pool[common!=2]]); pool=pool[common==2]
        rank=np.full(len(e0),len(e0)); rank[pool]=np.arange(len(pool))
        vm=np.full(len(V),len(e0)); np.minimum.at(vm,e0[pool],rank[pool]); np.minimum.at(vm,e1[pool],rank[pool])
        nm=vm.copy(); np.minimum.at(nm,e0,vm[e1]); np.minimum.at(nm,e1,vm[e0])
        sel=pool[(rank[pool]==nm[e0[pool]])&(rank[pool]==nm[e1[pool]])][:need]
        if len(sel)==0:
            stall+=1
            if stall>20: break
            continue
        stall=0
        for attempt in range(3):
            M=np.arange(len(V)); M[e1[sel]]=e0[sel]
            V2=V.copy(); V2[e0[sel]]=pos[sel]
            G2=M[G]; keep=(G2[:,0]!=G2[:,1])&(G2[:,1]!=G2[:,2])&(G2[:,0]!=G2[:,2])
            n0,_=fn(V,G[keep]); n1,a1=fn(V2,G2[keep])
            bad=((n0*n1).sum(1)<0.2)
            if not bad.any(): break
            bv=np.zeros(len(V),bool); bv[G2[keep][bad].ravel()]=True
            ban=np.union1d(ban,key[sel[bv[e0[sel]]]]); sel=sel[~bv[e0[sel]]]
        Q[e0[sel]]+=Q[e1[sel]]; V=V2; G=G2[keep]; rnd+=1
        if rnd%20==0: print('round',rnd,'faces',len(G),'t',round(time.time()-t0),flush=True)
        if rnd%15==0: ban=np.zeros(0,np.int64)
    used,inv2=np.unique(G,return_inverse=True)
    np.savez(S+'dec_%d.npz'%tgt,V=V[used],G=inv2.reshape(-1,3))
    print('target',tgt,'got faces',len(G),'verts',len(used),flush=True)
