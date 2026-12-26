from pathlib import Path
assets = Path(__file__).resolve().parents[1] / "assets"
# Procedural texture maps for bark and an individual fir branchlet.
from PIL import Image,ImageDraw
import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter
import random as r
np.random.seed(134)
r.seed(345)
N=1024
y,x=np.mgrid[:N,:N]
def n(h,w, xx=x,yy=y):
    return map_coordinates(np.random.randn(h,w), [yy*h/N,xx*w/N], mode='grid-wrap',order=1 if h>500 else 3)
xx=x+25*n(7,7)+9*n(20,18)+2*n(53,61)+.8*n(170,170)
yy=y+4*n(11,8)+1.4*n(28,24)+.8*n(105,120)+.5*n(410,410)
def wn(h,w):return n(h,w,xx,yy)
crack=wn(114,21)+.4*wn(220,28)+.32*wn(620,130)+.24*wn(960,530)
patch=wn(12,9)+.45*wn(33,50)+.26*wn(100,120)+.13*wn(420,420)
major=np.clip(7*(patch+.45*crack-1.42),0,1)
minor=np.clip(9*(crack-1.65),0,1)
fold=np.clip(12*(wn(273,32)+.33*crack-1.66),0,1)
spike=np.clip(6*(wn(46,114)+.21*patch-1.42),0,1)
wear=np.clip(major+minor+fold,0,1)
height=gaussian_filter(1.-major*.74-minor*.46-fold*.38-spike*.2+.18*patch+.08*crack+.05*n(970,950),.55,mode='wrap')
dx,dy=np.gradient(height)
v=185-19*patch-16*crack+8*n(500,500)+9*n(1024,1024)-28*spike
v=v*(1.-wear)+(45-5*patch+5*n(16,18)+16*n(180,180)+9*n(1024,1024))*wear-50*dx+21*dy
def save(arr,name):Image.fromarray(np.dstack(arr).clip(0,255).astype('uint8')).save(assets / (name+'.png'))
save([v*1.03+3,v*.99,v*.92],'birch')
norm=np.stack([-dy,-dx,np.ones_like(dx)*.45])
save(norm/np.linalg.norm(norm,axis=0)*126+128,'birch_n')
# Spruce tips. Branch emerging from left centre and tapering toward right edge.
res=3
img=Image.new('RGBA',(1024*res,512*res))
d=ImageDraw.Draw(img)
rand=r.uniform
def stroke(x,y,ex,ey,c,w):
    d.line([x*res,y*res,ex*res,ey*res],fill=tuple(np.clip(c,0,255).astype(int)),width=int(res*w))
def shoot(x,y,ex,ey,depth,col):
    vx,vy=ex-x,ey-y
    mag=(vx*vx+vy*vy)**.5
    nx,ny=vx/mag,vy/mag
    stroke(x,y,ex,ey,[69,57,38],3 if depth>0 else 6)
    if depth<2:
        for i in range(28 if depth==0 else 7):
            t=rand(.05,.96)
            tx=x+vx*t
            ty=y+vy*t
            ad=(i%2*2-1)*rand(.32,.72)
            length=(.34-.18*t if depth==0 else rand(.32,.57))*mag
            shoot(tx,ty,tx+length*(.6*nx+ad*ny),ty+length*(.6*ny-ad*nx),depth+1,col*rand(.75,1.3))
    for j in range(int(.95*mag)):
        t=rand(0,1)
        tx=x+vx*t
        ty=y+vy*t
        ad=(j%2*2-1)*rand(.28,.92)
        length=(31 if depth else 50)*rand(.7,1.25)
        c=np.array([85,90,64])*rand(.56,1.38)*col
        stroke(tx,ty,tx+length*(.76*nx+ad*ny),ty+length*(.76*ny-ad*nx),c,rand(1.7,3.8))
shoot(0,256,968,256,0,1.)
img.resize((1024,512),Image.Resampling.LANCZOS).save(assets / 'sprig.png')
