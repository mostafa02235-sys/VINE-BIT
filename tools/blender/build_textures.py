"""Generates every tileable / utility texture used by the maps (original, procedural)."""
import numpy as np, sys, os
from PIL import Image, ImageDraw, ImageFilter
O=sys.argv[1]; os.makedirs(O,exist_ok=True); rs=np.random.RandomState(4)
def fbm(n,base=4,octv=6,p=.5,seed=0):
    r=np.random.RandomState(seed); out=np.zeros((n,n)); a=1; t=0
    for o in range(octv):
        f=base*2**o
        if f>n: break
        g=r.rand(f,f); xs=np.arange(n)*f/n; i=xs.astype(int); u=xs-i; u=u*u*(3-2*u); j=(i+1)%f
        A=g[np.ix_(i,i)]; B=g[np.ix_(i,j)]; C=g[np.ix_(j,i)]; D=g[np.ix_(j,j)]
        U,V=np.meshgrid(u,u); out+=a*((A*(1-U)+B*U)*(1-V)+(C*(1-U)+D*U)*V); t+=a; a*=p
    return out/t
def nrm(h,s=2.0):
    dx=(np.roll(h,-1,1)-np.roll(h,1,1))*s; dy=(np.roll(h,-1,0)-np.roll(h,1,0))*s
    n=np.stack([-dx,dy,np.ones_like(h)],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True); return n*.5+.5
def sv(name,a): Image.fromarray((np.clip(a,0,1)*255).astype('uint8')).save(f'{O}/{name}.png')
def tint(v,c): return v[...,None]*np.array(c)
N=512
# wall panels (4 m tile, 2x2 staggered plates with seams + bolts)
im=Image.new('L',(N*2,N*2),200); d=ImageDraw.Draw(im); S=N*2
def seam(b): d.rounded_rectangle(b,18,outline=70,width=7)
for b in ((0,0,S//2,S//2),(S//2,0,S,S//4),(S//2,S//4,S,S//2),(0,S//2,S,S*3//4),(0,S*3//4,S//3,S),(S//3,S*3//4,S,S)): seam(b)
h=np.asarray(im.filter(ImageFilter.GaussianBlur(2)).resize((N,N),Image.LANCZOS))/255.; g=fbm(N,4,7,.55,1); g2=fbm(N,32,4,.5,2)
sv('panel_albedo',tint(np.clip(.62+h*.35+.10*(g-.5)+.05*(g2-.5),0,1)/ .92,(1,1,1))); sv('panel_normal',nrm(h*1.6+g2*.10,2.2))
# concrete
g=fbm(N,4,8,.6,3); g2=fbm(N,64,3,.5,4); pits=(fbm(N,64,2,.5,5)>.80)*.12
im=Image.new('L',(N,N),255); d=ImageDraw.Draw(im); d.rectangle((0,0,N-1,N-1),outline=120,width=3); d.line((N//2,0,N//2,N),fill=150,width=3); ln=np.asarray(im.filter(ImageFilter.GaussianBlur(.8)))/255.
c=.80+.22*(g-.5)+.10*(g2-.5)-pits; sv('concrete_albedo',tint(c*(.55+.45*ln),(1,.985,.96))); sv('concrete_normal',nrm(g*.4+g2*.25-pits*2+ln*1.0,1.8))
# asphalt
g=fbm(N,4,5,.5,6); g2=fbm(N,128,2,.5,7); c=.40+.12*(g-.5)+.22*(g2-.5); sv('asphalt_albedo',tint(c,(.92,.96,1.0))); sv('asphalt_normal',nrm(g2*.7,2))
# grass (painterly)
g=fbm(N,3,4,.5,8); st=np.zeros((N,N)); im=Image.new('L',(N*3,N*3),110); d=ImageDraw.Draw(im)
for i in range(9000):
    x,y=rs.rand(2)*N; a=rs.uniform(-.6,.6); L=rs.uniform(10,26); v=int(rs.uniform(70,190))
    for ox in (0,N,2*N):
        for oy in (0,N,2*N):
            if abs(x+ox-N*1.5)<N*.56 and abs(y+oy-N*1.5)<N*.56: d.line((x+ox,y+oy,x+ox+np.sin(a)*L,y+oy-np.cos(a)*L),fill=v,width=2)
st=np.asarray(im.crop((N,N,2*N,2*N)).filter(ImageFilter.GaussianBlur(.7)))/255.
c1,c2=np.array([.20,.42,.13]),np.array([.50,.70,.24]); t=np.clip(.55*g+.75*(st-.2),0,1)[...,None]; sv('grass_albedo',c1*(1-t)+c2*t); sv('grass_normal',nrm(st*.6,1.6))
# dirt, rock
g=fbm(N,4,7,.55,9); g2=fbm(N,40,4,.5,10); t=g[...,None]; sv('dirt_albedo',(np.array([.40,.29,.19])*(1-t)+np.array([.68,.53,.36])*t)*(1+.25*(g2-.5))[...,None])
g=fbm(N,3,8,.6,11); r=1-np.abs(fbm(N,5,5,.55,12)-.5)*4; r=np.clip(r,0,1); t=np.clip(g*1.2-.35*r**3,0,1)[...,None]
sv('rock_albedo',np.array([.30,.31,.36])*(1-t)+np.array([.68,.66,.64])*t); sv('rock_normal',nrm(g*1.3-r**4*.5,3))
# corrugated-metal container paint (neutral, tinted per instance)
g=fbm(N,4,7,.6,13); g2=fbm(N,16,5,.6,14); rust=np.clip((g2*g-.36)*9,0,1)[...,None]; c=(.86+.14*(g-.5))[...,None]*np.ones(3); sv('metal_albedo',c*(1-rust*.55)+np.array([.36,.22,.15])*rust*.55); sv('metal_normal',nrm(g2*.25,1.2))
# leaf cluster (alpha)
A=Image.new('RGBA',(N*2,N*2),(70,120,40,0)); d=ImageDraw.Draw(A)
def leaf(x,y,a,L,W,c):
    pts=[]
    for i in range(13): u=i/12; w=W*np.sin(np.pi*u**.8); pts.append((u*L,w))
    pts=pts+[(q,-w) for q,w in pts[::-1]]; ca,sa=np.cos(a),np.sin(a); f=lambda q,w:(x+q*ca-w*sa,y+q*sa+w*ca)
    d.polygon([f(*p) for p in pts],fill=c); d.line([f(0,0),f(L*.95,0)],fill=tuple(int(v*.78) for v in c[:3])+(255,),width=5)
for i in range(120):
    r=N*(.80*(1-i/120)**.6); a=rs.rand()*6.283; x=N+np.cos(a)*r*.72; y=N+np.sin(a)*r*.72; x-=np.cos(a)*N*.13; y-=np.sin(a)*N*.13; s=rs.uniform(.7,1.15)*(1-.25*r/N)+.15*(i/120)
    v=.55+.45*i/120; leaf(x,y,a+rs.uniform(-.9,.9),N*.42*s*.8,N*.11*s,(int(118*v+30),int(182*v+22),int(62*v+12),255))
A.resize((N,N),Image.LANCZOS).save(f'{O}/leaves.png')
# grass blade clump card
A=Image.new('RGBA',(N,N),(90,150,50,0)); d=ImageDraw.Draw(A)
for i in range(34):
    x=rs.uniform(.12,.88)*N; H=rs.uniform(.45,.97)*N; b=rs.uniform(-.24,.24)*N; w=rs.uniform(9,17); v=rs.uniform(.75,1.1); L=[];R=[]
    for k in range(9): u=k/8; cx=x+b*u*u; y=N-H*u; ww=w*(1-u)**.8; L.append((cx-ww,y)); R.append((cx+ww,y))
    d.polygon(L+R[::-1],fill=(int(min(255,120*v)),int(min(255,185*v)),int(70*v),255))
A.resize((256,256),Image.LANCZOS).save(f'{O}/grass_blades.png')
# bark
g=fbm(N,4,6,.55,15); X=np.arange(N)/N; w=np.sin((X[None,:]*14+g*1.6)*2*np.pi)*.5+.5; t=(w*.6+g*.4)[...,None]; sv('bark_albedo',np.array([.24,.17,.13])*(1-t)+np.array([.55,.42,.31])*t)
# city facade: albedo + emission windows
W=Image.new('RGB',(N,N),(26,34,48)); E=Image.new('RGB',(N,N),(0,0,0)); d=ImageDraw.Draw(W); e=ImageDraw.Draw(E)
pal=[(255,214,150),(150,230,255),(120,255,190),(255,255,255)]
for r in range(16):
    for c in range(12):
        x0=c*N/12+5; y0=r*32+7; b=(x0,y0,x0+N/12-10,y0+20); d.rectangle(b,fill=(52,72,98))
        if rs.rand()<.40: q=pal[rs.choice(4,p=[.42,.30,.13,.15])]; k=rs.uniform(.35,1); e.rectangle(b,fill=tuple(int(v*k) for v in q))
W.save(f'{O}/facade_albedo.png'); E.save(f'{O}/facade_emission.png')
# soft particle, spark, smoke, flame, ring
yy,xx=np.mgrid[0:128,0:128]; q=np.hypot(xx-63.5,yy-63.5)/63.5
def al(name,a,n=None): z=np.ones((128,128,4)); z[...,3]=np.clip(a,0,1); sv(name,z)
al('fx_soft',np.clip(1-q,0,1)**2.2); al('fx_ring',np.exp(-((q-.8)/.07)**2)); f=fbm(128,4,5,.55,16); al('fx_smoke',np.clip(1-q,0,1)**1.1*np.clip(f*2.2-.5,0,1)); al('fx_spark',np.clip(1-np.abs(xx-63.5)/7,0,1)*np.clip(1-np.abs(yy-63.5)/62,0,1)**1.5)
g=np.stack([fbm(256,4,6,.55,s) for s in (20,21,22)],-1); sv('noise',np.clip((g-.5)*2.0+.5,0,1))
# cloud noise (sky)
g=fbm(N,3,8,.55,30); sv('clouds',np.repeat(np.clip((g-.5)*2.6+.5,0,1)[...,None],3,-1))
print('textures ok',len(os.listdir(O)))
