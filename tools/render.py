import sys
from PIL import Image,ImageDraw
exec(open('tools/ik.py').read())
def meshes(blob,name_filter=None):
    j,bin=glb(blob)
    def acc(i):
        a=j['accessors'][i]; bv=j['bufferViews'][a['bufferView']]
        dt={5120:'i1',5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]
        nc={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
        off=bv.get('byteOffset',0)+a.get('byteOffset',0); size=np.dtype(dt).itemsize*nc
        st=bv.get('byteStride',size)
        raw=np.frombuffer(bin,np.uint8,offset=off,count=st*(a['count']-1)+size)
        rows=np.stack([raw[i*st:i*st+size] for i in range(a['count'])])
        r=np.frombuffer(rows.tobytes(),dt).reshape(a['count'],nc)
        if a.get('normalized'): r=r/np.iinfo(dt).max
        return r
    return j,acc
j,acc=meshes(cg('fox_s.glb'))
prims=[]
for n in j['nodes']:
    if 'mesh' in n:
        sk=j['skins'][n['skin']]; ibm=acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
        jn=[j['nodes'][i]['name'] for i in sk['joints']]
        for p in j['meshes'][n['mesh']]['primitives']:
            at=p['attributes']
            col=j['materials'][p['material']].get('pbrMetallicRoughness',{}).get('baseColorFactor',[.7,.55,.45,1])[:3]
            prims.append((acc(at['POSITION']).astype(float),acc(at['JOINTS_0']).astype(int),acc(at['WEIGHTS_0']).astype(float),acc(p['indices']).reshape(-1,3).astype(int),np.array(col),jn,ibm,j['materials'][p['material']]['name']))
jb,ab=meshes(mg('gear_bat.glb'))
bat=[]
def tm(n):
    M=np.eye(4)
    if 'matrix' in n: return np.array(n['matrix']).reshape(4,4).T
    q=n.get('rotation',[0,0,0,1]); t=n.get('translation',[0,0,0])
    for i in range(3): M[:3,i]=qr(np.array(q,float),np.eye(3)[i])
    M[:3,3]=t; return M
for n in jb['nodes']:
    if 'mesh' in n:
        for p in jb['meshes'][n['mesh']]['primitives']:
            v=ab(p['attributes']['POSITION']).astype(float); v=(tm(n)@np.c_[v,np.ones(len(v))].T).T[:,:3]
            bat.append((v,ab(p['indices']).reshape(-1,3).astype(int)))
def draw(rot,hip,yaw,size=(330,400),bat_on=True):
    wp,wq=fk(rot,hip); tris=[]
    for v,jt,w,idx,col,jn,ibm,mn in prims:
        Ms=[]
        for k,bn in enumerate(jn):
            W=np.eye(4)
            for i in range(3): W[:3,i]=qr(wq[bn],np.eye(3)[i])
            W[:3,3]=wp[bn]; Ms.append(W@ibm[k])
        Ms=np.array(Ms); vh=np.c_[v,np.ones(len(v))]
        sk=np.einsum('vi,viab,vb->va',w,Ms[jt],vh)[:,:3]
        if mn in('shirt','kit_primary'): col=np.array([.1,.45,.8])
        if mn=='trousers': col=np.array([.1,.2,.45])
        tris.append((sk[idx],col))
    if bat_on:
        q=qm(wq['Capitate_R'],QB); o=wp['Capitate_R']+qr(wq['Capitate_R'],O)
        for v,idx in bat:
            vv=np.array([o+qr(q,x) for x in v]); tris.append((vv[idx],np.array([.95,.7,.25])))
    R=np.array([[math.cos(yaw),0,-math.sin(yaw)],[0,1,0],[math.sin(yaw),0,math.cos(yaw)]])
    T=np.concatenate([t for t,c in tris])@R.T; C=np.concatenate([np.repeat(c[None],len(t),0) for t,c in tris])
    n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-9
    sh=0.45+0.55*np.abs(n@np.array([.3,.5,.81]))
    im=Image.new('RGB',size,(40,44,52)); d=ImageDraw.Draw(im); s=size[1]/2.3
    for i in np.argsort(T[:,:,2].mean(1)):
        pts=[(size[0]/2+p[0]*s,size[1]-20-p[1]*s) for p in T[i]]
        d.polygon(pts,fill=tuple(int(x) for x in np.clip(C[i]*sh[i]*255,0,255)))
    return im
def sheet(rows,out,yaws=(0.5,)):
    W=330; us=(0,.25,.47,.75)
    im=Image.new('RGB',(W*8+10,400*len(rows)),(255,255,255)); d=ImageDraw.Draw(im)
    for r,n in enumerate(rows):
        c=CL['clips'][n]
        for i,u in enumerate(us):
            rot,h=game_pose(n,int(u*(c['frames']-1))); o,_=solve(rot,h)
            im.paste(draw(rot,h,yaws[0]),(i*W,r*400)); im.paste(draw(o,h,yaws[0]),(4*W+10+i*W,r*400))
        d.text((6,r*400+6),n+'  BEFORE',fill='white'); d.text((4*W+16,r*400+6),'AFTER',fill='white')
    im.save(out)
