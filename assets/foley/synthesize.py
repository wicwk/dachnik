"""Rebuild the original, non-musical Foley bank. Not run by Godot.
Requires NumPy, SciPy, ffmpeg with libvorbis. Durations are in seconds.
"""
import subprocess
from pathlib import Path
import numpy as np
from scipy import signal
from scipy.io import wavfile

OUT = Path(__file__).parent
SR = 32000
rng = np.random.default_rng(140188)
rand = rng.uniform


def timeline(length):
    return np.arange(round(length * SR)) / SR


def normal(x):
    return x / (np.std(x) + 1e-8)


def band(x, lo, hi, order=2):
    return signal.sosfilt(signal.butter(order, (lo, hi), 'bandpass',
                                        fs=SR, output='sos'), x)


def noise(t, lo, hi):
    return normal(band(rng.normal(size=len(t)), lo, hi))


def envelope(t, at, rise, decay):
    x = np.maximum(0, t-at)
    return (1-np.exp(-x/rise))*np.exp(-x/decay)


def pulse(t, center, width):
    return np.exp(-.5*((t-center)/width)**2)


def chirp(t, hz):
    return np.sin(2*np.pi*np.cumsum(hz+np.zeros_like(t))/SR)


def impact(t, at, rate, decay):
    body = chirp(t, rate*(1+.58*np.exp(-np.maximum(t-at, 0)/.011)))
    return (body + .48*noise(t, .8*rate, 3.8*rate))*envelope(t, at, .0015, decay)


def dust(t, n, lo, hi):
    # Micro-contacts between grains, with an irregular tail of bigger breaks.
    impulses = np.zeros_like(t)
    slots = rng.integers(0, len(t), n)
    impulses[slots] = rng.exponential(.6, n)*rng.choice([-1, 1], n)
    return normal(np.tanh(normal(band(impulses, lo, hi))*1.6))


def crunch(t, onset, length):
    texture = dust(t, int(3500*t[-1]), 2600, 11500)
    mass = dust(t, int(850*t[-1]), 410, 3400)
    crumbling = (.23*texture + .49*mass + .31*noise(t, 900, 5500))
    broken = np.clip(1+.64*noise(t, 18, 110), .15, 2.4)
    crush = envelope(t, onset, length*.21, length)
    return crumbling*broken*crush


def boot(material):
    t = timeline(.58 if material == 'snow' else .43)
    at = .051
    front = at+rand(.058,.096)
    x = .075*noise(t, 530, 3800)*pulse(t, .047, .023)
    x += .92*impact(t, at, rand(69,91), .053)
    x += .69*impact(t, front, rand(74,114), .039)
    if material == 'wood':
        x += .32*noise(t, 900, 4800)*envelope(t, at, .00055, .013)
        x += .18*noise(t, 450, 1800)*envelope(t, front, .001, .011)
        for f,level in [(119,.39), (168,.24), (239,.12), (533,.07)]:
            vibration = chirp(t, f*rand(.97,1.04))
            x += level*vibration*(envelope(t, at, .002, .067)+.68*envelope(t, front, .002, .042))
        x += .037*noise(t, 490, 630)*pulse(t, front+.045,.042)
        x += .024*noise(t, 1300, 2100)*pulse(t, front+.047, .039)
    elif material == 'packed':
        x += .67*crunch(t, at-.013, .043)+.48*crunch(t, front, .063)
        x += .39*noise(t, 330, 870)*envelope(t, at, .002, .033)
        x += .23*dust(t, 190, 900, 5700)*envelope(t, front, .003, .064)
    else:
        x *= .69
        x += 1.33*crunch(t, at-.012, .086)+1.15*crunch(t, front, .119)
        x += .35*noise(t, 260, 730)*envelope(t, at-.016, .011, .16)
        x += .12*noise(t, 470, 560)*pulse(t, front+.054, .05)
        x += .25*noise(t, 2300, 9500)*envelope(t, front+.113,.037,.111)
    return x


def dig():
    t = timeline(.85)
    x = .27*noise(t, 110, 640)*pulse(t,.205,.068)
    x += .15*noise(t, 800, 6400)*pulse(t,.207,.064)
    x += 1.47*impact(t,.314,104,.071)
    x += .7*noise(t, 400, 2900)*envelope(t,.313,.0012,.047)
    x += .77*crunch(t,.323,.187)+.65*crunch(t,.516,.107)
    x += .39*noise(t,170,490)*pulse(t,.461,.089)
    x += .26*noise(t,1760,8100)*pulse(t,.642,.073)
    for f, level in [(256,.42), (384,.27), (903,.15), (1720,.10)]:
        x += level*chirp(t, f*rand(.97,1.03))*envelope(t,.318,.0017,.042)
    return x


def click(t, at, steel):
    freq = 1750 if steel else 1030
    x = .84*impact(t,at,rand(270,390),.013)
    x += .86*noise(t,1200,8500)*envelope(t,at,.00018,.004)
    for factor, level in [(1,.28),(1.6,.24),(3.3,.16)]:
        x += level*chirp(t,freq*factor)*envelope(t,at,.0001,.032 if steel else .009)
    return x


def hinge(gate):
    t = timeline(1.13)
    x = click(t,.025,gate)+.51*click(t,.073,gate)
    x += .6*impact(t,.063,103,.043)
    # Stick-slip friction as a sequence of strained, inharmonic vibrations.
    for center, width, rate in [(.219,.071,164),(.432,.103,274),(.651,.083,187)]:
        strain = pulse(t,center,width)
        freq = rate*(1+.21*strain+.072*noise(t,6,42)+.08*(t-center))
        freq *= 1.4 if gate else .79
        phases = chirp(t,freq)+.53*chirp(t,freq*2.83)+.21*chirp(t,freq*5.1)
        rough = .76+.44*noise(t,3,33)
        x += strain*rough*(.24*phases+.087*noise(t,940,2930))
    x += .153*noise(t,65,520)*pulse(t,.512,.225)
    x += .88*impact(t,.856,82,.065)
    x += .34*click(t,.861,gate)+.18*click(t,.902,gate)
    return x


def handling(switch):
    t = timeline(.36)
    if switch:
        x = .35*click(t,.012,False)+click(t,.056,False)+.17*click(t,.061,False)
        x += .35*impact(t,.059,217,.025)
    else:
        x = .55*impact(t,.067,132,.044)
        x += .18*click(t,.12,False)
        x += .24*noise(t,540,4700)*pulse(t,.081,.038)
        x += .12*noise(t,140,730)*pulse(t,.164,.044)
    return x


def pcm(x):
    return np.int16(np.clip(x, -.98, .98)*32767)


def effect(key, x):
    x = band(x,52,12400)
    # Sparse, short early reflections under the canopy.
    for delay, gain in [(.0143,.076),(.0261,-.059),(.0422,.047),(.065,.032)]:
        offset = int(delay*SR)
        x[offset:] += x[:-offset]*gain
    x[:320] *= np.linspace(0,1,320)**2
    x[-1440:] *= np.linspace(1,0,1440)**2
    x = np.tanh(x*1.74/np.max(np.abs(x)))
    wavfile.write(OUT/(key+'.wav'),SR,pcm(x))


def wind():
    wrap = 2*SR
    t = timeline(22)
    gust = np.interp(t,np.arange(30),rand(.29,.83,30))
    gust += .15*pulse(t,7.1,2.4)+.24*pulse(t,16.3,1.74)
    body = .56*noise(t,51,162)+.31*noise(t,180,461)+.11*noise(t,680,1560)
    air = .14*noise(t,320,810)+.064*noise(t,1230,4500)
    sides=[]
    for delay in (-.31,.31):
        breeze = np.interp(t+delay,t,gust)
        drift = .27*noise(t,63,254)+.092*noise(t,400,560)+.05*noise(t,950,3400)
        x = (body*gust+air*breeze**2+drift*breeze)*.37
        fade = np.linspace(0,np.pi/2,wrap)
        x[:wrap] = x[:wrap]*np.sin(fade)+x[-wrap:]*np.cos(fade)
        sides.append(x[:-wrap])
    stereo = np.stack(sides,axis=-1)
    for key in ['out','in']:
        if key == 'in':
            stereo = signal.sosfilt(signal.butter(2,340,fs=SR,output='sos'),stereo,axis=0)
        subprocess.run(['ffmpeg','-loglevel','error','-y','-f','s16le','-ar',str(SR),
                        '-ac','2','-i','-','-c:a','libvorbis','-q:a','5',
                        str(OUT/('wind_'+key+'.ogg'))],input=pcm(stereo).tobytes(),check=True)


if __name__ == '__main__':
    for material in ['wood','snow','packed']:
        for k in range(4):
            effect(material+str(k),boot(material))
    for k in range(3):
        effect('dig'+str(k),dig())
    effect('gate0',hinge(True))
    effect('door0',hinge(False))
    effect('switch0',handling(True))
    effect('item0',handling(False))
    wind()
