"""Generate tileable 1K material maps. Requires Python, NumPy, Pillow and SciPy."""
from pathlib import Path
import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter
from PIL import Image

out=Path(__file__).resolve().parents[1]/'assets'
rng=np.random.default_rng(108)
n=1024
v,u=np.mgrid[:n,:n].astype('f')/n
def noise(x,y=None,du=0,dv=0):
    y=y or x
    a=rng.standard_normal((y,x)).astype('f')
    return map_coordinates(a,[(v+dv)*y,(u+du)*x],mode='grid-wrap',order=3)
def fbm(s=4,count=7):
    return sum(noise(s<<i)*(.72**i) for i in range(count))
def sat(x):return np.clip(x,0.,1.)
def img(key,x):
    Image.fromarray(np.uint8(sat(x)*255+.5)).save(out/(key+'.png'),compress_level=2)
def rgb(code):return np.array(list(bytes.fromhex(code)),dtype='f')/255
def mix(a,b,x):return a+(b-a)*x[:,:,None]
def shade(a,x):return a*x[:,:,None]
def maps(key,h,r):
    dx=(np.roll(h,1,1)-np.roll(h,-1,1))*.5
    dy=(np.roll(h,-1,0)-np.roll(h,1,0))*.5
    normal=np.stack([dx,dy,np.ones_like(h)],axis=-1)
    normal/=np.linalg.norm(normal,axis=-1)[:,:,None]
    img(key+'_normal',normal*.5+.5)
    img(key+'_rough',r)
micro=noise(1024)
cloud=fbm()
fleck=fbm(25,6)
warp=.013*noise(4,8)+.004*noise(7,22)+.0007*noise(12,65)
knot=noise(8,19)
warp+=.012*sat(knot-1.1)**2
rings=noise(8,215,0,warp)
long=noise(4,63,0,warp)
grain=noise(34,640,0,warp)
fibres=noise(90,490,0,warp)
fiss=sat((-noise(7,420,0,warp)-1.75)*2)*sat(.55+long*.46)
rough=micro*.049+fleck*.028
base=.08*rings+.073*long+.055*grain+.047*fibres+.064*cloud+rough-.47*fiss-.3*sat(knot-1.4)
peel=cloud*.39+fleck*.37+grain*.39+long*.32+noise(24,184,0,warp)*.63
chip=sat((peel-1.14)*7)
edge=sat((peel-.97)*6)-chip
for key,col in [('plank','827970'),('dark','594437'),('wood','90765c')]:
    img(key,shade(rgb(col),1+base))
for key,col in [('paint','82948e'),('trim','ddd7ca')]:
    paint=shade(rgb(col),1+.57*base-.12*fiss-.24*edge)
    img(key,mix(paint,shade(rgb('6d5744'),.96+base),chip))
maps('wood',.28*grain+.13*fibres+.23*rings-.9*fiss+.07*micro,.79+.09*fleck+.05*grain)
maps('paint',.25*grain+.17*fibres+.2*rings-.69*fiss+.1*micro-.9*chip+.16*edge,.69+.13*chip+.07*fleck)
rust=sat((cloud+.63*fleck-1.4)*1.8)
pits=sat((fleck-1.9)*3)
for key,col,wear in [('metal','473e37','925633'),('steel','a4a19a','6b6258'),('red','a24630','623c29'),('brick','a08268','6c5447')]:
    img(key,shade(mix(rgb(col),rgb(wear),rust),1+rough*1.6+.06*cloud-.23*pits))
maps('metal',.12*fleck+.09*micro-.59*pits+.37*rust,.57+.14*rust+.08*fleck)
crust=fbm(12,6)
img('snow',shade(rgb('edf0f0'),1+.012*cloud+.014*crust+.021*micro-.043*sat(-crust-1.7)))
maps('snow',.36*crust+.098*micro+.13*fleck,.82+.055*crust+.1*micro)
img('cloud',sat(.55+.105*fbm(5,7)))
