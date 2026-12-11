import sys; sys.path.insert(0,'.')
from layerlib import *
P='C:/Users/floma/Projets/BrawlProto/docs/higgsfield/decor_peint/'
FLIP={1710,2852,3982}
GAIN=np.array([0.92,0.87,0.94])
def src_name(n): return n+('' if n=='07_marche' else '_plat')+'.png'
def place_zone(z, srcdir, bbox=None):
    im=Image.open(srcdir+src_name(z['name'])).convert('RGB')
    if bbox is None:
        m,_=key(Image.open(D+src_name(z['name'])))
        ys,xs=np.where(m); bbox=(xs.min(),ys.min(),xs.max()+1,ys.max()+1)
    c=im.crop(bbox); w=z['w']*2; h=round(c.height*w/c.width)
    c=c.resize((w,h),Image.LANCZOS)
    if z['x'] in FLIP: c=c.transpose(Image.FLIP_LEFT_RIGHT)
    a=np.asarray(c).astype(float)*GAIN
    return a, (z['x']*2, 508-h), bbox
if __name__=='__main__':
    st=np.asarray(strip('street')).astype(float)
    for z in meta['zones']:
        a,(x,y),bb=place_zone(z,D)
        reg=st[y:y+a.shape[0], x:x+a.shape[1]]
        al=reg[...,3]>200
        best=None
        for dy in range(-6,7,2):
          for dx in range(-6,7,2):
            r=st[y+dy:y+dy+a.shape[0], x+dx:x+dx+a.shape[1]]
            if r.shape[:2]!=a.shape[:2]: continue
            m=r[...,3]>200
            e=np.abs(r[...,:3][m]-a[m]).mean()
            if best is None or e<best[0]: best=(e,dx,dy)
        print(z['name'],z['x'],'h',a.shape[0],'y',y,'best',best)
