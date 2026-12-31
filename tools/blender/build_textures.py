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
# ---- 0.3: effect sprites, decals, flowers, wood, tech panels
def alc(name,rgb,a): sv(name,np.dstack([np.clip(rgb,0,1),np.clip(a,0,1)]))
one=np.ones((128,128,3)); f2=fbm(128,5,5,.6,41)
S4=Image.new('L',(512,512),0); d=ImageDraw.Draw(S4); d.polygon([(250,40),(330,190),(300,470),(215,330),(190,150)],fill=235); d.line([(250,40),(215,330)],fill=255,width=8); al('fx_shard',np.asarray(S4.resize((128,128),Image.LANCZOS))/255.)
S4=Image.new('L',(512,512),0); d=ImageDraw.Draw(S4); d.polygon([(256+150*np.sin(np.pi*u**.8)*.62*q,40+432*u) for q,U in ((1,np.linspace(0,1,24)),(-1,np.linspace(1,0,24))) for u in U],fill=255); d.line([(256,60),(256,470)],fill=150,width=10); al('fx_leaf',np.asarray(S4.resize((128,128),Image.LANCZOS))/255.)
# lightning strip: 4 variants stacked, u along the bolt
S4=Image.new('L',(1024,512),0); d=ImageDraw.Draw(S4)
for v in range(4):
    r_=np.random.RandomState(50+v); ys=np.zeros(33); st_=32
    ys[0]=ys[32]=0
    while st_>1:
        for i in range(st_//2,33,st_): ys[i]=(ys[i-st_//2]+ys[min(i+st_//2,32)])/2+r_.uniform(-1,1)*st_*1.05
        st_//=2
    P_=[(i*32,64+v*128+float(np.clip(ys[i],-46,46))) for i in range(33)]; d.line(P_,fill=255,width=7)
    for b_ in (9,19,25): x_,y_=P_[b_]; q_=r_.uniform(-1,1); d.line([(x_,y_),(x_+40,y_+q_*28),(x_+80,float(np.clip(y_+q_*40,8+v*128,120+v*128)))],fill=190,width=4)
core=np.asarray(S4)/255.; glow=np.asarray(S4.filter(ImageFilter.GaussianBlur(9)))/255.; a_=np.clip(core+glow*1.5,0,1); a_=np.asarray(Image.fromarray((a_*255).astype('uint8')).resize((512,256),Image.LANCZOS))/255.; sv('fx_bolt',np.dstack([np.ones((256,512,3)),a_]))
# decals: scorch and chipped wall
al('fx_scorch',np.clip(1.15-q*1.25+(f2-.5)*1.1,0,1)**1.5*(q<1)); rays=np.abs(((np.arctan2(yy-63.5,xx-63.5)*3.5/np.pi+f2*1.4)%1)-.5)*2; k_=np.clip((1-q)*1.1,0,1); alc('fx_crack',one*(.16+.5*(q<.20)[...,None]*f2[...,None]),np.clip((rays>.86-.25*(1-q))*k_*1.4+np.clip(1-q/.24+(f2-.5)*1.6,0,1),0,1)*(q<.97))
al('fx_drop',np.clip(1-np.hypot((xx-63.5)/18,(yy-70)/42),0,1)**.7)
# flowers + fern cards (atlas: 2 flowers, 2 ferns)
A=Image.new('RGBA',(1024,1024),(90,150,60,0)); d=ImageDraw.Draw(A)
def stem(x,y,h,bend,w,c): d.line([(x+bend*u*u,y-h*u) for u in np.linspace(0,1,12)],fill=c,width=w,joint='curve'); return x+bend,y-h
for cell,(c1_,c2_) in enumerate((((255,244,250),(255,196,60)),((255,150,70),(120,40,20)))):
    ox=cell*512
    for i in range(7):
        x_,y_=stem(ox+256+rs.uniform(-120,120),508,rs.uniform(230,420),rs.uniform(-90,90),9,(70,130,50,255)); R_=rs.uniform(34,52)
        for k in range(7): a=k*6.283/7+i; d.ellipse([x_+np.cos(a)*R_*.75-R_*.5,y_+np.sin(a)*R_*.6-R_*.42,x_+np.cos(a)*R_*.75+R_*.5,y_+np.sin(a)*R_*.6+R_*.42],fill=c1_+(255,))
        d.ellipse([x_-R_*.42,y_-R_*.36,x_+R_*.42,y_+R_*.36],fill=c2_+(255,))
for cell in (0,1):
    ox=cell*512
    for i in range(9):
        b=(-1+2*i/8)*210; H=rs.uniform(300,440)*(1-abs(b)/520); n_=16
        for k in range(1,n_+1):
            u=k/n_; x_=ox+256+b*u**1.4; y_=1020-H*np.sin(u*1.45); L=(1-u)*62+12; v=rs.uniform(.8,1.1); c=(int(74*v),int((150-20*cell)*v),int(58*v),255)
            for sd in (-1,1): d.polygon([(x_,y_),(x_+sd*L,y_-L*.35),(x_+sd*L*.7,y_+L*.18)],fill=c)
A.resize((512,512),Image.LANCZOS).save(f'{O}/flora.png')
# wood planks, tech panel (lights + greebles), road paint wear
g=fbm(N,4,6,.55,45); Y_,X_=np.mgrid[0:N,0:N]; pl=X_//(N//6); gr=np.sin((X_*.09+fbm(N,3,5,.5,46)*14+pl*3.1))*.5+.5; t=np.clip(.35+.3*g+.25*gr+((pl*37)%5-2)*.05,0,1)[...,None]; ln=((X_%(N//6))<4)|((Y_+pl*131)%N<4); sv('wood_albedo',(np.array([.34,.22,.13])*(1-t)+np.array([.72,.53,.34])*t)*(1-.6*ln[...,None])); sv('wood_normal',nrm(gr*.35-ln*1.4+g*.3,1.8))
im=Image.new('L',(N*2,N*2),150); d=ImageDraw.Draw(im); em=Image.new('L',(N*2,N*2),0); e=ImageDraw.Draw(em); r_=np.random.RandomState(60)
for i in range(46): x,y=r_.randint(0,31)*32,r_.randint(0,31)*32; w_,h_=r_.randint(1,7)*32,r_.randint(1,5)*32; v=int(r_.uniform(110,215)); d.rounded_rectangle((x+4,y+4,x+w_-4,y+h_-4),8,fill=v,outline=60,width=4)
for i in range(26): x,y=r_.randint(0,30)*32,r_.randint(0,30)*32; L=r_.randint(1,4)*32; b=(x+8,y+12,x+L,y+20) if i%2 else (x+12,y+8,x+20,y+L); e.rectangle(b,fill=255)
h=np.asarray(im.filter(ImageFilter.GaussianBlur(2)).resize((N,N),Image.LANCZOS))/255.; sv('tech_albedo',tint(.42+.5*h+.08*(fbm(N,8,5,.5,61)-.5),(1,1,1))); sv('tech_normal',nrm(h*2.2,2.2)); z=np.asarray(em.resize((N,N),Image.LANCZOS))/255.; sv('tech_emission',tint(z,(1,1,1)))
# fabric/skin detail and roughness variation
sv('rough_var',tint(np.clip(.55+.6*(fbm(N,5,7,.6,62)-.5)+.25*(fbm(N,48,3,.5,63)-.5),0,1),(1,1,1)))
# pine branch, solar cells, signs, holographic adverts (all brands invented for VINE BIT)
from PIL import ImageFont
FN=lambda z,w='BlackItalic':ImageFont.truetype(os.path.join(os.path.dirname(os.path.abspath(__file__)),f'../../ui/fonts/BarlowCondensed-{w}.ttf'),z)
A=Image.new('RGBA',(1024,1024),(40,90,60,0)); d=ImageDraw.Draw(A); r_=np.random.RandomState(70)
for i in range(1500):
    u=r_.rand(); y=20+u*960; w_=(470*np.sin(np.pi*min(1,.12+u*.95))**.7)*(.35+.65*(u if u<.6 else 1-(u-.6)*1.2)); x=512+r_.uniform(-1,1)*w_*.8; a=np.arctan2(1.0,(x-512)/220.)+r_.uniform(-.25,.25); L=r_.uniform(50,95); v=.6+.5*r_.rand(); d.line((x,1000-y,x+np.cos(a)*L*np.sign(x-512+.1)*np.sign(np.cos(a)+1e-6)*1.0,1000-y-abs(np.sin(a))*L*.55),fill=(int(52*v),int(118*v),int(74*v),255),width=int(r_.uniform(9,15)))
A.resize((N,N),Image.LANCZOS).save(f'{O}/needles.png')
im=Image.new('RGB',(256,256),(16,30,62)); d=ImageDraw.Draw(im)
for i in range(4):
    for j in range(4): d.rectangle((i*64+4,j*64+4,i*64+59,j*64+59),fill=(24+6*((i+j)%2),52+8*((i*j)%3),110),outline=(120,150,190)); d.line((i*64+32,j*64+4,i*64+32,j*64+59),fill=(90,120,165))
im.save(f'{O}/solar.png')
im=Image.new('RGB',(512,128),(12,30,24)); d=ImageDraw.Draw(im); d.rectangle((6,6,505,121),outline=(56,255,110),width=5); d.polygon([(430,30),(486,64),(430,98),(430,78),(388,78),(388,50),(430,50)],fill=(56,255,110)); d.text((28,14),'TRAINING',font=FN(92),fill=(240,255,245)); im.save(f'{O}/sign.png')
im=Image.new('L',(1024,1024),0); d=ImageDraw.Draw(im)
def ad(i,big,small,art):
    y=i*256; d.rectangle((14,y+14,1009,y+241),outline=90,width=3); art(140,y+128); d.text((270,y+36),big,font=FN(132),fill=255); d.text((276,y+176),small,font=FN(44,'Bold'),fill=170)
def a0(x,y): [d.arc((x-90+k*22,y-90+k*22,x+90-k*22,y+90-k*22),30+k*60,300+k*60,fill=255,width=9) for k in range(3)]; d.polygon([(x-22,y-26),(x,y+30),(x+22,y-26),(x+8,y-26),(x,y-2),(x-8,y-26)],fill=255)
def a1(x,y): d.polygon([(x-70,y+70),(x-30,y-80),(x+8,y-10),(x+38,y-60),(x+78,y+70)],outline=255,width=8); d.ellipse((x-18,y+12,x+22,y+52),fill=255)
def a2(x,y): [d.rounded_rectangle((x-80+k*40,y+70-(40+37*((k*3)%4)),x-54+k*40,y+70),5,fill=255) for k in range(4)]; d.line((x-90,y-10,x-40,y-50,x+10,y-30,x+84,y-88),fill=200,width=7)
def a3(x,y): d.ellipse((x-84,y-84,x+84,y+84),outline=255,width=8); [d.line((x,y,x+78*np.cos(t),y+78*np.sin(t)),fill=140,width=4) for t in np.linspace(0,6.283,7)[:-1]]; d.ellipse((x-26,y-26,x+26,y+26),fill=255)
ad(0,'VINE ARENA','TRAIN  /  CLIMB  /  STRIKE',a0); ad(1,'KITE-9 AIR','THE CITY FROM ABOVE',a1); ad(2,'LUMENWORKS','POWER GRID 98%',a2); ad(3,'ORBIT TEA','NOW WITH SLOWER MOONS',a3)
im.resize((1024,1024)).save(f'{O}/holo.png')
print('textures ok',len(os.listdir(O)))
