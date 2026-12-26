"""The Spin's sounds: four takes each of the two in assets/audio/sfx/spin
(24 kHz mono). The two arcs come by four times in the 0.4 s, slowing as the
cat lands, at 0, 70, 148 and 241 ms (CatVisual.spin_frame's easing), and each
has a rush of air in time with one. 4 dB above the scratches.

    python3 tools/audio/spin_sounds.py
"""
import numpy as np
from scipy.signal import sosfilt
from scratch_sounds import SR, air, aw, curve, env, ms, ref, save
PASS=[8,78,156,250]; WIDE=[62,72,92,140]   # when each arc comes by, and how long it takes
def put(out,x,at):
    i=ms(at); n=min(len(x),len(out)-i)
    if n>0: out[i:i+n]+=x[:n]
def one(rng,w,lo,hi,q=1.5):  # a single pass of air: up, and longer down
    n=ms(w*1.7); return air(rng,n,[(0,lo*1.3),(w*.42,hi),(w,lo*1.25),(w*1.7,lo*.8)],[(0,0),(w*.15,.3),(w*.42,1),(w*.9,.4),(w*1.35,.1),(w*1.65,0)],q,2)
def whirl(rng):   # four rushes of air, slowing and dropping
    o=np.zeros(ms(560)); j=rng.uniform(.93,1.07)
    for k in range(4):
        put(o,[.8,.9,1,1.05][k]*rng.uniform(.88,1.1)*one(rng,WIDE[k],520*j*[1.15,1.08,1,.85][k],1700*j*[1.2,1.1,1,.8][k]),max(0,PASS[k]-14+rng.uniform(-5,5)))
    return o+.22*air(rng,len(o),[(0,260),(200,420),(560,160)],[(0,0),(60,.8),(300,.7),(540,0)],1.2,2,j)
def ring(rng):    # blades of energy: air with a glassy hum that dips on every pass
    o=whirl(rng)*.75; n=len(o); j=rng.uniform(.96,1.04); t=np.arange(n)/SR*1000
    f=curve([(0,520),(40,760),(78,560),(110,740),(156,540),(200,700),(250,500),(310,600),(420,380),(560,300)],n)*j
    p=2*np.pi*np.cumsum(f)/SR; h=np.sin(p)+.5*np.sin(1.503*p+.4)+.32*np.sin(2.76*p+1)+.18*np.sin(4.07*p)
    e=env([(0,0),(25,.9),(66,.45),(95,1),(140,.45),(180,1),(230,.5),(285,.95),(400,.35),(545,0)],n)
    return o+.42*h*e
def loud3(x):
    w=sosfilt(aw,np.pad(x,(0,2400))); k=int(24000*.09); return np.sqrt(np.convolve(w**2,np.ones(k)/k,'valid').max())

if __name__=="__main__":
    for name,f,seed in [("whirl",whirl,21),("ring",ring,23)]: save("spin",name,f,seed,ref*10**(4/20),loud3,6)
