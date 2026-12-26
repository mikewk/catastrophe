"""The cat's scratches: four takes each of the sounds in assets/audio/sfx/scratch
(24 kHz mono), matched in loudness to the old one, scratch.wav, which the
clawed ones are partly made from. Needs numpy and scipy.

    python3 tools/audio/scratch_sounds.py
"""
import os
import numpy as np
from scipy.io import wavfile
from scipy.signal import resample_poly, butter, sosfilt
SR=48000; SFX=os.path.join(os.path.dirname(__file__),"../../assets/audio/sfx")
cur24=wavfile.read(SFX+"/scratch.wav")[1]/32768.; cur=resample_poly(cur24,2,1)

def curve(pts,n):
    """Smooth path through (ms, value) points, log-interpolated."""
    t=np.arange(n)/SR*1000; x=[p[0] for p in pts]; y=np.log([p[1] for p in pts])
    v=np.interp(t,x,y); k=int(SR*.012); w=np.hanning(k); w/=w.sum()
    return np.exp(np.convolve(np.pad(v,(k,k),'edge'),w,'same')[k:-k])
def env(pts,n):
    t=np.arange(n)/SR*1000; v=np.interp(t,[p[0] for p in pts],[p[1] for p in pts]); k=int(SR*.008); w=np.hanning(k); w/=w.sum()
    return np.convolve(np.pad(v,(k,k),'edge'),w,'same')[k:-k]
def sweep(x,fc,q,stages=2):
    """A band-pass that moves: the 'oo' in shwoop."""
    for _ in range(stages):
        g=np.tan(np.pi*np.minimum(fc,SR*.45)/SR); k=1/q; a1=1/(1+g*(g+k)); a2=g*a1; a3=g*a2; s1=s2=0.; y=np.empty_like(x)
        for i in range(len(x)):
            v3=x[i]-s2; v1=a1[i]*s1+a2[i]*v3; v2=s2+a2[i]*s1+a3[i]*v3; s1=2*v1-s1; s2=2*v2-s2; y[i]=v1*k
        x=y
    return x
def speed(x,f):
    return np.interp(np.arange(int(len(x)/f))*f,np.arange(len(x)),x)
def fit(x,n): return np.pad(x,(0,max(0,n-len(x))))[:n]
def air(rng,n,arc,e,q=1.6,stages=2,j=1.):
    x=sweep(rng.standard_normal(n),curve(arc,n)*j,q,stages); x/=np.sqrt((x**2).mean())+1e-9
    return x*env(e,n)
def claws(rng,f,lp=None):
    """The current scratch's own tearing, slowed down."""
    x=speed(cur,f*rng.uniform(.96,1.04))
    return sosfilt(butter(2,lp,fs=SR,output='sos'),x) if lp else x
ms=lambda m:int(SR*m/1000)
def soft(rng):   # smooth rush of air
    j=rng.uniform(.93,1.07); d=rng.uniform(-8,8); n=ms(270)
    return air(rng,n,[(0,420),(75+d,1350),(150+d,620),(270,300)],[(0,0),(18,.25),(72+d,1),(125+d,.55),(200,.14),(262,0)],1.5,2,j)+.35*air(rng,n,[(0,220),(80,520),(270,190)],[(0,0),(80+d,1),(170,.4),(255,0)],1.2,2,j)
def clawed(rng): # shwoop with claws in it
    n=ms(270); x=soft(rng); c=fit(claws(rng,.62,5200),n); c=np.roll(c,ms(12)); c[:ms(12)]=0
    return x+2.6*c/np.abs(c).max()
def slowed(rng): # the current scratch at half speed, swept
    n=ms(280); c=fit(claws(rng,.46,3600),n); j=rng.uniform(.94,1.06)
    s=sweep(c.copy(),curve([(0,500),(80,1600),(160,700),(280,350)],n)*j,1.1,1)
    return s/np.sqrt((s**2).mean())*.8+.45*air(rng,n,[(0,300),(85,950),(280,260)],[(0,0),(80,1),(150,.5),(270,0)],1.6,2,j)
def half(rng):   # the scratch, lower, over a light shwoop
    n=ms(230); c=fit(claws(rng,.76,7500),n); j=rng.uniform(.94,1.06)
    return 4.2*c/np.abs(c).max()+.75*air(rng,n,[(0,700),(60,2000),(130,1000),(230,520)],[(0,0),(14,.3),(58,1),(110,.45),(170,.1),(222,0)],1.4,2,j)
def shwip(rng):  # quick and light
    j=rng.uniform(.93,1.07); d=rng.uniform(-5,5); n=ms(190)
    return air(rng,n,[(0,900),(48+d,2700),(105+d,1500),(190,800)],[(0,0),(12,.3),(46+d,1),(90+d,.45),(140,.1),(182,0)],1.4,2,j)+.3*air(rng,n,[(0,400),(50,900),(190,380)],[(0,0),(50+d,1),(110,.4),(180,0)],1.2,2,j)
aw=butter(2,[500,9000],'band',fs=24000,output='sos')
def loud(x):  # weighted level of the loudest 90 ms
    w=sosfilt(aw,np.pad(x,(0,2400))); k=int(24000*.09); return np.sqrt(np.convolve(w**2,np.ones(k)/k,'valid').max())
ref=loud(cur24)
def save(folder,name,f,seed,level=ref,loudness=loud,tail=4):
    for k in range(4):
        x=f(np.random.default_rng(seed*10+k)); x=sosfilt(butter(2,70,'high',fs=SR,output='sos'),x); n=ms(tail); x[-n:]*=np.linspace(1,0,n)
        y=resample_poly(x,1,2); y*=level/loudness(y); pk=np.abs(y).max()
        if pk>.92: y=np.tanh(y/pk*1.5)/np.tanh(1.5)*.92
        y=y[:np.nonzero(np.abs(y)>.0008)[0][-1]+120]
        wavfile.write(f"{SFX}/{folder}/{name}_{k+1}.wav",24000,(np.clip(y,-1,1)*32767).astype(np.int16))
if __name__=="__main__":
    for name,f,seed in [("side_soft",soft,4),("side_clawed",clawed,6),("side_slow",slowed,7),("down_halfway",half,8),("up_shwip",shwip,9)]: save("scratch",name,f,seed)
