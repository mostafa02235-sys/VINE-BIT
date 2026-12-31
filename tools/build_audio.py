"""Synthesises every sound effect (original, no samples)."""
import numpy as np, wave, sys, os
O=sys.argv[1]; SR=44100; r=np.random.RandomState(2); os.makedirs(O,exist_ok=True)
T=lambda d:np.arange(int(SR*d))/SR
def lp(x,f):
    a=1-np.exp(-2*np.pi*np.asarray(f)/SR); y=np.zeros_like(x); s=0.; a=np.broadcast_to(a,x.shape)
    for i in range(len(x)): s+=a[i]*(x[i]-s); y[i]=s
    return y
def sw(t,f0,f1,k=6): f=f1+(f0-f1)*np.exp(-t*k); return np.sin(2*np.pi*np.cumsum(f)/SR)
def ns(t): return r.randn(len(t))
env=lambda t,a,d:np.minimum(t/a,1)*np.exp(-t/d)
def sv(n,x,g=.85):
    x=x/np.abs(x).max()*g; k=min(400,len(x)//4); x[-k:]*=np.linspace(1,0,k)
    with wave.open(f'{O}/{n}.wav','wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32767).astype('<i2').tobytes())
t=T(.42); sv('fire_orb',sw(t,620,95,11)*env(t,.004,.10)+.55*lp(ns(t),900+3500*np.exp(-t*14))*env(t,.006,.12)*2+.25*sw(t,1500,300,18)*env(t,.002,.05))
t=T(.6); sv('impact',np.tanh(2.2*sw(t,210,42,12)*env(t,.002,.14))+1.6*lp(ns(t),400+5000*np.exp(-t*16))*env(t,.002,.13))
t=T(.13); sv('hit_marker',(np.sin(2*np.pi*1850*t)+.5*np.sin(2*np.pi*2780*t))*env(t,.001,.028),.6)
t=T(.65); sv('eliminate',sum(np.sin(2*np.pi*f*np.maximum(t-d,0))*env(np.maximum(t-d,0),.003,.16)*(t>=d) for f,d in ((784,0),(1175,.07),(1568,.14)))+.5*sw(t,300,60,9)*env(t,.003,.12),.7)
t=T(1.8); u=t/1.8; sv('recharge',(np.sin(2*np.pi*np.cumsum(120+420*u**2)/SR)*.6+.3*np.sin(2*np.pi*np.cumsum(240+840*u**2)/SR))*u*(1+.5*np.sin(2*np.pi*(6+16*u)*t))+.25*lp(ns(t),300+2500*u)*u,.5)
t=T(.4); sv('recharged',(np.sin(2*np.pi*880*t)+.6*np.sin(2*np.pi*1320*t)+.3*np.sin(2*np.pi*1760*t))*env(t,.003,.11),.5)
t=T(.12); sv('empty',(np.sign(np.sin(2*np.pi*190*t))*.3+lp(ns(t),2400))*env(t,.001,.02),.45)
t=T(.28); sv('jump',lp(ns(t),700+1500*t/.28)*env(t,.03,.08)+.3*sw(t,170,300,8)*env(t,.01,.06),.45)
t=T(.30); sv('land',sw(t,130,48,18)*env(t,.002,.07)+.7*lp(ns(t),900)*env(t,.002,.05),.6)
for i in range(4): t=T(.16); sv(f'step_{i}',lp(ns(t),700+260*i)*env(t,.003,.030)+.5*sw(t,120+12*i,60,25)*env(t,.002,.03),.4)
t=T(.10); sv('ui_tap',(np.sin(2*np.pi*1200*t)+.4*np.sin(2*np.pi*2400*t))*env(t,.001,.018),.4)
t=T(.5); sv('ui_play',(sw(t,220,880,-0+5)*.5+np.sin(2*np.pi*660*t)*.6+np.sin(2*np.pi*990*t)*.4)*env(t,.01,.14),.6)
t=T(.45); sv('hurt',np.tanh(2*sw(t,260,80,10))*env(t,.003,.12)+.4*lp(ns(t),1500)*env(t,.002,.06),.55)
t=T(.35); sv('dash',lp(ns(t),500+4500*np.sin(np.pi*t/.35))*np.sin(np.pi*t/.35),.5)
# ambience loop: slow pad (all partials complete whole cycles over 16 s => seamless)
D=16; t=T(D); x=np.zeros_like(t)
for f,a in ((55,.5),(82.5,.35),(110,.3),(164.8,.16),(220,.12),(247,.08),(329.6,.06)):
    f=round(f*D)/D; x+=a*np.sin(2*np.pi*f*t+r.rand()*6)*(1+.45*np.sin(2*np.pi*round(r.uniform(1,5))/D*t+r.rand()*6))
x=x/np.abs(x).max()*.4
with wave.open(f'{O}/lobby_pad.wav','wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR//2); w.writeframes((x[::2]*32767).astype('<i2').tobytes())
