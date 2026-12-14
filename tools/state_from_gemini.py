"""Cut one of Yahya's Gemini weapon-state pictures (pixel art on flat #00FF00) to
the in-game sword's canvas, so it swaps in for the plain sword pixel for pixel.

    python3 tools/state_from_gemini.py gemini.png assets/art/swords/states/sword_01_blood.png \
        assets/art/swords/sword_01.png [gemini_reference_of_the_whole_sword.png]

The reference (a state where the sword is whole, e.g. "worn") sets the pixel grid,
so a shorter picture such as "broken" keeps the same scale. Without it the input
is its own reference. Pass "bottom" as 5th arg when the hilt is drawn at the
bottom (redrawn swords): the pictures are then lined up on the pommel. Needs numpy, pillow, scipy.
"""
import sys, numpy as np
from PIL import Image
from scipy import ndimage
src,dst,ref=sys.argv[1],sys.argv[2],sys.argv[3]
WORN=sys.argv[4] if len(sys.argv)>4 else src
def load(p):
  im=Image.open(p).convert("RGB")
  a=np.asarray(im.resize((1280,int(1280*im.height/im.width)),Image.LANCZOS) if im.width!=1280 else im).astype(int)
  r,g,b=a[...,0],a[...,1],a[...,2]; gr=(g>110)&(g>r+35)&(g>b+35)
  lab,n=ndimage.label(~gr); sizes=ndimage.sum(np.ones_like(lab),lab,range(1,n+1))
  keep=lab==(np.argmax(sizes)+1); gr=~keep
  ys,xs=np.where(keep); return a,gr,(ys.min(),ys.max()+1,xs.min(),xs.max()+1)
aw,gw,(wy0,wy1,wx0,wx1)=load(WORN)
a,green,(y0,y1,x0,x1)=load(src)
R=Image.open(ref).convert("RGBA"); bb=R.getbbox(); W,H=bb[2]-bb[0],bb[3]-bb[1]
cw,ch=(wx1-wx0)/W,(wy1-wy0)/H
BOTTOM=len(sys.argv)>5 and sys.argv[5]=="bottom"
if BOTTOM:
  y0=y1-(wy1-wy0)   # line up on the pommel, the blade end may be shorter (broken)
def gx(gr,y): xs=np.where(~gr[y])[0]; return (xs.min()+xs.max())/2
fy=0.88 if BOTTOM else 0.12
X0=wx0+(gx(green,int(y0+fy*(wy1-wy0)))-gx(gw,int(wy0+fy*(wy1-wy0))))
out=np.zeros((R.height,R.width,4),np.uint8)
def yy_skip(j): return int(y0+(j+.25)*ch)<0
for j in range(H):
  for i in range(-2,W+2):
    if yy_skip(j): continue
    yy0=int(y0+(j+.25)*ch); yy1=int(y0+(j+.75)*ch)+1; xx0=int(X0+(i+.25)*cw); xx1=int(X0+(i+.75)*cw)+1
    if not (0<=bb[0]+i<R.width) or xx0<0 or xx1>a.shape[1] or yy1>a.shape[0]: continue
    blk=a[yy0:yy1,xx0:xx1].reshape(-1,3); gm=green[yy0:yy1,xx0:xx1].reshape(-1)
    if gm.size==0 or gm.mean()>0.5: continue
    out[bb[1]+j,bb[0]+i]=[*np.median(blk[~gm],axis=0).astype(np.uint8),255]
Image.fromarray(out).save(dst)
