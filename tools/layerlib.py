from PIL import Image
import numpy as np, json
L='C:/Users/floma/Projets/AshesCity/assets/levels/ferrailles/'
D='C:/Users/floma/Projets/BrawlProto/docs/higgsfield/decor/'
meta=json.load(open(L+'level.json'))
def strip(name):
    ims=[Image.open(L+f'{name}_{i}.png').convert('RGBA') for i in range(meta['chunks'][name])]
    W=sum(i.width for i in ims); H=ims[0].height
    s=Image.new('RGBA',(W,H)); x=0
    for i in ims: s.paste(i,(x,0)); x+=i.width
    return s
def key(img, thr=40):
    a=np.asarray(img.convert('RGB')).astype(float)
    bg=np.median(a[0:3].reshape(-1,3),0)
    return np.abs(a-bg).sum(2)>thr, bg
