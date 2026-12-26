from pathlib import Path
assets = Path(__file__).resolve().parents[1] / "assets"
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
np.random.seed(119)
size=1024
y,x=np.indices((size,size),dtype=float)
def noise(sigma):
    n=gaussian_filter(np.random.randn(size,size),sigma,mode='wrap')
    return n / n.std()
u=x+noise(24)*.68+noise(7)*.4
v=y+noise(25)*.46+noise(5)*.4
def red(a):
    dist=abs((a+32)%128-64)
    return (dist<32)*.88+(abs(dist-26)<1.4)*.16+(abs(dist-40)<1.2)*.37
ix = red(u)
iy = red(v)
a=(ix+iy)*.5
w=np.array([211.,197,167])
r=np.array([126.,56,42])
img=w+(r-w)*a[:,:,None]+(np.array([2,5,4])*((ix+iy)==0)[:,:,None])
weave=np.sin(u*np.pi*.5)*np.sin(v*np.pi*.5)*6+np.sin((x+y)*np.pi/2)*2
chip=np.clip(noise(3)+noise(.4)*.7+noise(9)*.5-2.65,0,1)*.52
img+=(w-img)*chip[:,:,None]
img+=(weave+noise(.4)*5+noise(1)*4+noise(15)*3+noise(50)*4)[:,:,None]
Image.fromarray(np.uint8(np.clip(img,0,255))).save(assets / 'gingham.jpg',quality=96)
