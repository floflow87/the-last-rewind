import sys, os, shutil; sys.path.insert(0,'.')
from rebuild import *
only=sys.argv[1:] or ['street','city','sky','mid','fg','ground']
BK=L+'_pixel/'
os.makedirs(BK,exist_ok=True)
for f in os.listdir(L):
    if f.endswith('.png') and not os.path.exists(BK+f): shutil.copy(L+f,BK+f)
def oldstrip(name):
    ims=[Image.open(BK+f'{name}_{i}.png').convert('RGBA') for i in range(meta['chunks'][name])]
    s=Image.new('RGBA',(sum(i.width for i in ims),ims[0].height)); x=0
    for i in ims: s.paste(i,(x,0)); x+=i.width
    return s,[i.width for i in ims]
def save(name,arr,widths):
    im=Image.fromarray(np.clip(arr,0,255).astype(np.uint8),'RGBA'); x=0
    for i,w in enumerate(widths):
        im.crop((x,0,x+w,im.height)).save(L+f'{name}_{i}.png'); x+=w
def isbg(a,thr=38):
    bg=np.median(np.concatenate([a[:4,:4].reshape(-1,3),a[:4,-4:].reshape(-1,3),a[-4:,:4].reshape(-1,3),a[-4:,-4:].reshape(-1,3)]),0)
    return np.sqrt(((a-bg)**2).sum(2))<thr
def paint_over(out, cover, a, x, y, bgmask=None):
    H,W=out.shape[:2]; h,w=a.shape[:2]
    x0,y0=max(0,x),max(0,y); x1,y1=min(W,x+w),min(H,y+h)
    sub=a[y0-y:y1-y, x0-x:x1-x]
    m=np.ones(sub.shape[:2],bool) if bgmask is None else ~bgmask[y0-y:y1-y, x0-x:x1-x]
    m&=out[y0:y1,x0:x1,3]>0
    o=out[y0:y1,x0:x1,:3]; o[m]=sub[m]; cover[y0:y1,x0:x1]|=m
def rgb(p): return np.asarray(Image.open(p).convert('RGB')).astype(float)

if 'street' in only:
    s,wd=oldstrip('street'); out=np.asarray(s).astype(float).copy(); cov=np.zeros(out.shape[:2],bool)
    DX={'05_epaves':2,'06_conteneurs':2,'07_marche':2,'09_entrepot':2}
    for z in meta['zones']:
        a,(x,y),bb=place_zone(z,P)
        _,_,_=None,None,None
        bgm=isbg(np.asarray(Image.open(P+src_name(z['name'])).convert('RGB').crop(bb).resize((a.shape[1],a.shape[0]))).astype(float))
        if z['x'] in FLIP: bgm=bgm[:,::-1]
        dx=DX.get(z['name'],0) if z['x'] not in (1710,3982) else (2 if z['x']==1710 else 0)
        paint_over(out,cov,a,x+dx,y,bgm)
    print('street couvert',cov.mean()/ (out[...,3]>0).mean()); save('street',out,wd)
if 'city' in only:
    s,wd=oldstrip('city'); out=np.asarray(s).astype(float).copy(); cov=np.zeros(out.shape[:2],bool)
    src=rgb(P+'01_horizon-ville.png')[319:576]; bgm=isbg(rgb(P+'01_horizon-ville.png'))[319:576]
    for x,fl in ((0,0),(1344,1),(2688,0)):
        a=src[:, ::-1] if fl else src; b=bgm[:, ::-1] if fl else bgm
        paint_over(out,cov,a,x,171,b)
    print('city couvert',cov.mean()/(out[...,3]>0).mean()); save('city',out,wd)
if 'sky' in only:
    s,wd=oldstrip('sky'); out=np.asarray(s).astype(float).copy()
    sky=np.asarray(Image.open(P+'00_ciel.png').convert('RGB').resize((1808,498),Image.LANCZOS)).astype(float)
    t=np.ones((498,1,1)); t[-24:,0,0]=np.linspace(1,0,24)
    out[:498,:,:3]=sky*t+out[:498,:,:3]*(1-t); save('sky',out,wd)
if 'mid' in only:
    s,wd=oldstrip('mid'); out=np.asarray(s).astype(float).copy()
    import json as J; plan=J.load(open('tiles/plan.json'))
    acc=np.zeros(out.shape[:2]+(3,)); wsum=np.zeros(out.shape[:2]); 
    for i,(x,y,w,h) in enumerate(plan['mid']):
        a=np.asarray(Image.open(P+f'mid_{i}.png').convert('RGB').resize((w,h),Image.LANCZOS)).astype(float)
        bg=isbg(a)
        ramp=np.minimum(np.minimum(np.arange(w)+1,w-np.arange(w))/60.0,1)[None,:]*np.ones((h,1))
        ramp=ramp*(~bg)+1e-4
        x1=min(x+w,out.shape[1]); ww=x1-x
        acc[y:y+h,x:x1]+=a[:,:ww]*ramp[:,:ww,None]; wsum[y:y+h,x:x1]+=ramp[:,:ww]
    painted=acc/np.maximum(wsum,1e-6)[...,None]
    m=(wsum>0.05)&(out[...,3]>0)
    out[...,:3][m]=painted[m]; print('mid couvert',m.sum()/(out[...,3]>0).sum()); save('mid',out,wd)
if 'fg' in only:
    import json as J; plan=J.load(open('tiles/plan.json'))
    pk=Image.open(P+'fg_pack.png').convert('RGB').resize((1120,480),Image.LANCZOS)
    for i,(x,y,w,h) in enumerate(plan['fg']):
        old=np.asarray(Image.open(BK+f'fg_{i}.png').convert('RGBA')).astype(float).copy()
        a=np.asarray(pk.crop((x,y,x+w,y+h))).astype(float); bg=isbg(np.asarray(pk).astype(float))[y:y+h,x:x+w]
        m=(old[...,3]>0)&~bg; old[...,:3][m]=a[m]
        Image.fromarray(old.astype(np.uint8),'RGBA').save(L+f'fg_{i}.png')
    print('fg ok')
if 'ground' in only and os.path.exists(P+'10_sol.png'):
    s,wd=oldstrip('ground'); out=np.asarray(s).astype(float).copy()
    src=rgb(P+'10_sol.png')[310:566]; x=0; k=0
    while x<out.shape[1]:
        a=src[:, ::-1] if k%2 else src; w=min(1344,out.shape[1]-x)
        out[:256,x:x+w,:3]=a[:256,:w]; x+=1344; k+=1
    save('ground',out,wd); print('ground ok')
