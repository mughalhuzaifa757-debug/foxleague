import json,struct,io,os,numpy as np
from PIL import Image
S=os.environ.get('CHAR_WORK','charwork')+'/'
b=open(os.environ.get('CHAR_GLB',S+'character.glb'),'rb').read()
n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); bin=b[20+n+8:]
def acc(i):
    a=j['accessors'][i]; bv=j['bufferViews'][a['bufferView']]
    dt={5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]; nc={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']]
    return np.frombuffer(bin,dt,a['count']*nc,bv.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],nc)
p=j['meshes'][0]['primitives'][0]; at=p['attributes']
P=acc(at['POSITION']).astype(float); UV=acc(at['TEXCOORD_0']).astype(float); F=acc(p['indices']).reshape(-1,3).astype(np.int64)
P=np.stack([P[:,0],-P[:,2],P[:,1]],1)   # node rotation: up = -Z
def image(i):
    bv=j['bufferViews'][j['images'][i]['bufferView']]
    return Image.open(io.BytesIO(bin[bv.get('byteOffset',0):bv.get('byteOffset',0)+bv['byteLength']])).convert('RGB')
