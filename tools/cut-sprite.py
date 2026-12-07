import sys, numpy as np
from PIL import Image
from scipy import ndimage as nd
src, dst = sys.argv[1], sys.argv[2]
im = np.asarray(Image.open(src).convert('RGB')).astype(np.float32)
H,W,_ = im.shape
mn = im.min(2); mx = im.max(2); sat = mx-mn
near = (mn>=226)&(sat<=24)
lab, n = nd.label(near, structure=np.ones((3,3)))
border = set(np.unique(np.concatenate([lab[0],lab[-1],lab[:,0],lab[:,-1]]))) - {0}
idx = np.arange(1,n+1)
area = nd.sum(near, lab, idx)
meanmn = nd.mean(mn, lab, idx)
meansat = nd.mean(sat, lab, idx)
bgids = [i for i,a,m,s in zip(idx,area,meanmn,meansat) if i in border or (a>=H*W*float(sys.argv[3] if len(sys.argv)>3 else 0.0004) and m>=247 and s<=6)]
bg = np.isin(lab, bgids)
bg = nd.binary_opening(bg, iterations=1) | (bg & np.isin(lab, list(border)))
# soft edge: pixels within 3px of bg get alpha from how far from white they are
dist = nd.distance_transform_edt(~bg)
a = np.ones((H,W),np.float32)
a[bg] = 0
edge = (~bg)&(dist<=3)
wa = np.clip((255-mn)/60.0, 0, 1)
a[edge] = np.maximum(wa[edge], np.clip((dist[edge]-1)/2.5,0,1)*0.0 + wa[edge])
a = np.where(edge & (dist>2.5), np.maximum(a,0.85), a)
# un-mix white from semi-transparent edge pixels
out = im.copy()
m = edge & (a>0.02)
for c in range(3):
    ch = out[...,c]
    ch[m] = np.clip((ch[m]-255*(1-a[m]))/a[m],0,255)
rgba = np.dstack([out, a*255]).clip(0,255).astype(np.uint8)
img = Image.fromarray(rgba,'RGBA')
bb = img.getchannel('A').point(lambda v:255 if v>20 else 0).getbbox()
img = img.crop(bb); img.thumbnail((440,440), Image.LANCZOS)
img.save(dst)
print(dst, img.size, len(bgids)-len(border), 'interior holes')
