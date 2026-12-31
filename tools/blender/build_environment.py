"""Builds all VINE ARENA + lobby meshes and the arena layout (terrain, placements, colliders)."""
import sys,os,math,json,random; sys.path.insert(0,os.path.dirname(__file__))
import bpy,bmesh,numpy as np
from mathutils import Vector as V,noise,Matrix
from envkit import Kit
OUT=sys.argv[1]; MAP=sys.argv[2]; os.makedirs(OUT,exist_ok=True); os.makedirs(MAP,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True); random.seed(11); COL={}
DRESS={}
def fin(k,a=35):
    if k.name in DRESS: DRESS[k.name](k)
    COL[k.name]=k.finish(OUT,a)
# ================= detail kit: pipes, vents, doors, signs, furniture =================
def pipe(k,pts,r=.07,m='metal_dark',clamps=True):
    k.tube(pts,r,m,10)
    if clamps:
        for p,q in zip(pts,pts[1:]):
            d=V(q)-V(p); L=d.length
            for t in ([.5] if L<3 else [.2,.5,.8]): c=V(p)+d*t; n=d.normalized(); k.tube([c-n*.05,c+n*.05],r*1.35,'panel_dark',10)
def vent(k,c,sz,ax='z',n=6):
    # louvred vent; ax = facing axis with sign
    x,y,z=c; w,h=sz; s_=-1 if ax[0]=='-' else 1; a=ax[-1]; t=.09*s_
    B=lambda u0,u1,y0,y1,d0,d1,m,b=.015: k.box(*( (x+u0,x+u1,y+y0,y+y1,*sorted((z+d0,z+d1))) if a=='z' else (*sorted((x+d0,x+d1)),y+y0,y+y1,z+u0,z+u1)),m,b,False)
    B(-w/2,w/2,-h/2,h/2,0,t*.35,'panel_dark'); B(-w/2,w/2,h/2-.06,h/2,0,t,'metal_dark'); B(-w/2,w/2,-h/2,-h/2+.06,0,t,'metal_dark'); B(-w/2,-w/2+.06,-h/2,h/2,0,t,'metal_dark'); B(w/2-.06,w/2,-h/2,h/2,0,t,'metal_dark')
    for i in range(n): q=-h/2+.1+(h-.2)*(i+.5)/n; B(-w/2+.05,w/2-.05,q-.016,q+.016,t*.3,t*.85,'metal_grate',.004)
def quad(k,c,sz,mat,yaw=0,pitch=0):
    bm=bmesh.new(); u=bm.loops.layers.uv.verify(); w,h=sz[0]/2,sz[1]/2; f=bm.faces.new([bm.verts.new(q) for q in ((-w,-h,0),(w,-h,0),(w,h,0),(-w,h,0))])
    for l,q in zip(f.loops,((0,0),(1,0),(1,1),(0,1))): l[u].uv=q
    k.add(bm,mat,Matrix.Translation(c)@Matrix.Rotation(math.radians(yaw),4,'Y')@Matrix.Rotation(math.radians(pitch),4,'X'),uv=-1)
def screen(k,c,w,h,yaw=0,mat='holo_a'):
    x,y,z=c; ca,sa=math.cos(math.radians(yaw)),math.sin(math.radians(yaw)); k.box(x-w/2-.05,x+w/2+.05,y-h/2-.05,y+h/2+.05,z-.05,z+.03,'panel_dark',.02,False,(0,yaw,0)); quad(k,(x+sa*.045,y,z+ca*.045),(w,h),mat,yaw)
def table(k,x,y,z,w,d,h=.76,m='wood'):
    k.box(x-w/2,x+w/2,y+h-.06,y+h,z-d/2,z+d/2,m,.02); [k.box(x+a*(w/2-.08)-.03,x+a*(w/2-.08)+.03,y,y+h-.06,z+b*(d/2-.08)-.03,z+b*(d/2-.08)+.03,'metal_dark',.01,False) for a in (-1,1) for b in (-1,1)]
def chair(k,x,y,z,yaw=0,m='accent'):
    c,s_=math.cos(math.radians(yaw)),math.sin(math.radians(yaw)); P=lambda a,b:(x+a*c+b*s_,z-a*s_+b*c)
    k.lathe([(.26,0),(.26,.03),(.04,.06),(.04,.42),(.10,.44)],'metal_dark',(x,y,z),14); k.lathe([(0,.43),(.24,.44),(.27,.49),(.25,.54),(0,.54)],m,(x,y,z),18); q=P(0,-.23); k.box(q[0]-.22,q[0]+.22,y+.62,y+1.02,q[1]-.03,q[1]+.03,m,.03,False,(0,yaw,0))
def sofa(k,x,y,z,w,yaw=0,m='accent'):
    R=(0,yaw,0); c,s_=math.cos(math.radians(yaw)),math.sin(math.radians(yaw)); P=lambda a,b:(x+a*c+b*s_,z-a*s_+b*c)
    for a,b,w_,d_,y0,y1,mm in ((0,0,w,.85,.10,.42,m),(0,-.36,w,.18,.42,.86,m),(-w/2+.08,.02,.18,.85,.42,.62,'panel_dark'),(w/2-.08,.02,.18,.85,.42,.62,'panel_dark')): q=P(a,b); k.box(q[0]-w_/2,q[0]+w_/2,y+y0,y+y1,q[1]-d_/2,q[1]+d_/2,mm,.07,y0<.2,R,3)
def shelf(k,x,y,z,w,h=2.0,yaw=0):
    ax=abs(yaw)>45; B=lambda u0,u1,y0,y1,d0,d1,m,b=.01,col=False: k.box(*((x+d0,x+d1,y+y0,y+y1,z+u0,z+u1) if ax else (x+u0,x+u1,y+y0,y+y1,z+d0,z+d1)),m,b,col)
    B(-w/2,w/2,0,h,-.02,.02,'panel_dark',.01,True)
    for u in (-w/2,w/2): B(u-.03,u+.03,0,h,-.2,.2,'metal_dark')
    for i in range(4):
        q=.15+i*(h-.3)/3; B(-w/2,w/2,q-.02,q+.02,-.2,.2,'metal_grate')
        u=-w/2+.15; j=0
        while u<w/2-.25: L=.18+((i*7+j*5)%4)*.07; B(u,u+L,q+.02,q+.2+((i+j)%3)*.06,-.14,.12,['crate','accent','panel','panel_dark','wood'][(i*2+j)%5],.015); u+=L+.06; j+=1
def solar(k,x,y,z,n=3):
    for i in range(n):
        q=x+i*2.1; k.box(q-.95,q+.95,y+.55,y+.61,z-.6,z+.6,'panel_dark',.01,False,(-24,0,0)); k.box(q-.90,q+.90,y+.60,y+.625,z-.56,z+.56,'solar',.0,False,(-24,0,0)); [k.tube([(q+a*.7,y,z+b*.4),(q+a*.7,y+.55-b*.18,z+b*.4)],.03,'metal_dark',6) for a in (-1,1) for b in (-1,1)]
def dress_centre(k):
    W,D,H=15,10,4.2; F2=H+.3; H2=F2+3.9; R=H2+.35
    for z,s_ in ((D+.19,1),(-D-.19,-1)):      # facade rhythm: ribs, plinth, cornice
        for x in (-13.6,-7.85,-3.2,3.2,7.85,13.6): k.box(x-.16,x+.16,.2,R-.3,*sorted((z,z+.18*s_)),'panel_dark',.03,False); k.box(x-.03,x+.03,1.2,R-1.2,*sorted((z+.17*s_,z+.20*s_)),'glow_green',.0,False)
        for a,b in ((-15,-2.4),(2.4,15)): k.box(a,b,.12,.62,*sorted((z,z+.10*s_)),'tech',.02,False)
        k.box(-15,15,F2+3.35,F2+3.6,*sorted((z,z+.14*s_)),'metal_dark',.03,False)
    pipe(k,[(-14.5,.1,-D-.42),(-14.5,R+.5,-D-.42),(-14.5,R+.9,-D+.2)],.10); pipe(k,[(-14.1,.1,-D-.42),(-14.1,3.6,-D-.42),(-5.2,3.6,-D-.42),(-5.2,R+.3,-D-.42)],.07); pipe(k,[(14.4,.1,-D-.42),(14.4,R+.6,-D-.42)],.12)
    for x in (-10,2.9,11): vent(k,(x,F2+2.6 if x>5 else 3.55,-D-.16),(1.5,.7),'-z')
    vent(k,(-W-.16,3.4,-7.6),(1.4,.8),'-x'); vent(k,(W+.16,3.4,-8),(1.4,.8),'x'); vent(k,(W+.16,F2+2.4,8),(1.6,.9),'x')
    for q in (-1,1): k.box(q*1.75-.42,q*1.75+.42,.14,3.1,D-.06,D+.02,'tech',.02,False); k.box(q*1.36-.025,q*1.36+.025,.3,3.0,D-.09,D+.05,'glow_green',.0,False)
    quad(k,(0,F2+4.55,D+.64),(7.2,1.5),'holo_b'); [k.box(x-.05,x+.05,R-.4,R+1.0,D+.50,D+.60,'metal_dark',.01,False) for x in (-3.5,3.5)]
    solar(k,-2.5,R,-7.6,4); pipe(k,[(9,R+.7,-5.2),(9,R+.7,-3.2),(5.5,R+.7,-3.2),(5.5,R,-3.2)],.22,'panel'); pipe(k,[(12,R+.5,-5.2),(12,R+.5,1),(13.6,R+.5,1),(13.6,R,1)],.14); k.lathe([(.9,0),(.9,2.0),(.7,2.4),(0,2.5)],'panel',(-12.2,R,-.4),24); k.torus((-12.2,R+1.2,-.4),.92,.05,'accent',28,6); k.col((-12.2,R+1.2,-.4),(1.6,2.4,1.6))
    # ground floor: lounge, office, monitor wall, ceiling ducts
    sofa(k,-9.6,.12,7.6,2.6,180); sofa(k,-11.9,.12,5.4,2.0,90); table(k,-9.6,.12,5.6,1.5,.9,.42); screen(k,(-9.6,2.2,-9.80),3.6,1.6,0,'holo_a'); shelf(k,-5.4,.12,-2,3.0,2.1,90); shelf(k,5.4,.12,-6.6,2.4,2.1,90)
    table(k,9.4,.12,6.6,2.4,1.0); chair(k,9.0,.12,7.6,180); chair(k,10.0,.12,5.6); screen(k,(9.4,1.35,6.5),1.1,.6,180,'holo_b'); table(k,12.6,.12,3.4,1.0,2.4); chair(k,11.6,.12,3.4,90)
    for x in (-9.5,9.5): k.box(x-.35,x+.35,H-.50,H-.05,-9.6,9.6,'metal_grate',.04,False); [vent(k,(x-.36,H-.28,z),(.7,.3),'-x',3) for z in (-6,0,6)]
    k.box(-4.2,4.2,.125,.14,4.2,8.8,'accent',.0,False); k.box(-4.0,4.0,.13,.145,4.4,8.6,'panel_dark',.0,False)
    # upper floor: briefing table, beds, lockers
    table(k,3,F2,5.6,3.4,1.6); [chair(k,3+a*1.1,F2,5.6+b*1.35,180 if b>0 else 0) for a in (-1,0,1) for b in (-1,1)]; quad(k,(3,F2+1.25,5.6),(1.6,.9),'holo_a',0,-20); shelf(k,14.6,F2,-4.5,3.2,2.1,90); shelf(k,-3.2,F2,-6,3.6,2.1,90); sofa(k,-11,F2,7.8,2.8,180)
    for i in range(4): k.box(-14.6,-13.9,F2,F2+2.0,-9.4+i*.8,-8.7+i*.8,'panel_dark',.03,i in (0,3)); k.box(-13.9,-13.88,F2+1.2,F2+1.24,-9.2+i*.8,-8.9+i*.8,'glow_green',.0,False)
DRESS['training_centre']=dress_centre
def dress_hangar(k):
    W,L=12,17
    for z in (-12,-4,4,12): pipe(k,[(-W+.55,.15,z),(-W+.55,2.6,z),(-W+1.4,5.2,z)],.06); pipe(k,[(W-.55,.15,z),(W-.55,2.6,z),(W-1.4,5.2,z)],.06)
    pipe(k,[(-W+.7,2.5,-L+.5),(-W+.7,2.5,L-.5)],.11,'accent'); pipe(k,[(W-.7,2.5,-L+.5),(W-.7,2.5,L-.5)],.11,'accent')
    for z in (-9,9): vent(k,(W+.30,1.5,z),(2.0,1.0),'x'); vent(k,(-W-.30,1.5,z),(2.0,1.0),'-x')
    k.box(-8,8,8.8,9.05,-.25,.25,'accent',.03,False); k.box(1.2,2.4,8.2,8.8,-.5,.5,'metal_dark',.05,False); k.tube([(1.8,8.2,0),(1.8,5.9,0)],.03,'metal_dark',6); k.torus((1.8,5.75,0),.16,.05,'metal_dark',18,6,'Z')
    # engine on a stand, tool wall, barrels, floor stripes
    k.box(5.2,8.2,.1,.5,-7.4,-5.0,'metal_dark',.05); k.lathe([(0,-1.5),(.55,-1.45),(.75,-1.0),(.78,.2),(.6,.9),(.42,1.5),(.30,1.55),(0,1.2)],'panel',(6.7,1.35,-6.2),28,'X'); [k.torus((6.7+x,1.35,-6.2),.80-abs(x)*.12,.05,'metal_dark',28,6,'X') for x in (-1.0,-.4,.2)]; k.lathe([(0,0),(.30,.02),(.36,.10),(0,.12)],'glow_cyan',(8.2,1.35,-6.2),20,'X')
    for i in range(5): a=i*1.3; x,z=8.8+math.cos(a)*.7,9.5+math.sin(a)*.7; k.lathe([(.30,0),(.32,.04),(.30,.1),(.32,.42),(.30,.5),(.32,.85),(.30,.92),(0,.92)],['accent','crate','metal_dark'][i%3],(x,.1,z),18)
    k.col((8.8,.6,9.5),(2,1.1,2)); shelf(k,11.3,.1,-1.5,4.0,2.0,90)
    for z in range(-15,16,3): k.box(-1.6,-1.45,.10,.112,z-1,z+1,'glow_white',.0,False); k.box(1.45,1.6,.10,.112,z-1,z+1,'glow_white',.0,False)
    quad(k,(0,11.6,L+.35),(6.4,1.3),'holo_b'); quad(k,(0,11.6,-L-.35),(6.4,1.3),'holo_b',180)
DRESS['hangar']=dress_hangar
def dress_lab(k):
    W,D,H=7,6,4; R=H+.35
    for x in (-6.7,-2.0,2.0,6.7): k.box(x-.12,x+.12,.15,H,D+.15,D+.30,'panel_dark',.03,False)
    pipe(k,[(-W-.35,.1,-4.4),(-W-.35,H+.8,-4.4),(-5,H+.8,-4.4)],.10); pipe(k,[(-W-.35,.1,-4.0),(-W-.35,2.0,-4.0),(-W-.35,2.0,4.6),(-W-.35,.1,4.6)],.07,'accent'); vent(k,(2,3.45,-D-.16),(1.2,.6),'-z'); vent(k,(W+.16,3.2,2.5),(1.4,.7),'x')
    solar(k,-2.2,R,-3.4,3); k.lathe([(0,0),(1.0,.32),(1.25,.75),(1.2,.75),(.95,.40),(0,.1)],'panel',(4.8,R+1.3,-3.6),28); k.tube([(4.8,R,-3.6),(4.8,R+1.4,-3.6)],.07,'metal_dark',8)
    table(k,3.5,.12,3.9,2.6,.9); chair(k,3.5,.12,4.9,180); screen(k,(3.5,1.45,-.3),1.6,.8,0,'holo_a'); shelf(k,-1.6,.12,-5.6,2.6,2.0); quad(k,(-.6,2.3,1.6),(1.4,1.4),'holo_a',30); k.lathe([(.7,0),(.7,.12),(.5,.2),(0,.2)],'panel_dark',(-.6,.12,1.6),28); k.torus((-.6,.32,1.6),.5,.03,'glow_cyan',28,6)
    quad(k,(0,3.55,D+.33),(2.6,.55),'holo_b')
DRESS['lab']=dress_lab
def dress_spire(k):
    for i in range(10): a=i*math.pi/5+.31; x,z=math.cos(a)*7.6,math.sin(a)*7.6; k.box(x-.9,x+.9,.0,.46,z-.26,z+.26,'wood',.04,True,(0,-math.degrees(a)+90,0)) if i%2 else k.lathe([(.55,0),(.62,.5),(.55,.55),(.5,.45),(0,.45)],'concrete',(x,0,z),20)
DRESS['vine_spire']=dress_spire


# ================= buildings =================
def ac(k,x,y,z):
    k.box(x-.9,x+.9,y,y+1.1,z-.7,z+.7,'panel',.08); k.lathe([(.5,0),(.5,.12),(.42,.14),(.40,.05),(0,.05)],'metal_dark',(x,y+1.1,z),20); k.box(x-.95,x+.95,y+.15,y+.25,z-.74,z+.74,'accent',.02,False)
def planter(k,x,y,z,sx,sz):
    k.box(x-sx/2,x+sx/2,y,y+.6,z-sz/2,z+sz/2,'concrete',.08); k.box(x-sx/2+.1,x+sx/2-.1,y+.5,y+.62,z-sz/2+.1,z+sz/2-.1,'dirt',.02,False)
def lamp_strip(k,x0,x1,y,z0,z1,m='glow_white'): k.box(x0,x1,y-.05,y,z0,z1,m,.015,False)

# --- Training Centre: 30 x 20 m, two floors + roof terrace; origin = ground centre, front = +z
k=Kit('training_centre'); W,D,H=15,10,4.2
k.box(-W-1.2,W+1.2,-1.5,.12,-D-1.2,D+1.2,'concrete',.08)
k.wall('x',D,-W,W,.12,H,.3,'panel',[(-2.2,2.2,.12,3.2,'door'),(-12.5,-8.5,1.0,3.3,'win'),(-7.2,-3.8,1.0,3.3,'win'),(3.8,7.2,1.0,3.3,'win'),(8.5,12.5,1.0,3.3,'win')])
k.wall('x',-D,-W,W,.12,H,.3,'panel',[(-1.5,1.5,.12,3.0,'door'),(-12,-6,1.2,3.2,'win'),(6,9,1.2,3.2,'win')])
k.wall('z',-W,-D,D,.12,H,.3,'panel',[(-1.5,1.5,.12,3.0,'door'),(4,8,1.0,3.3,'win')])
k.wall('z',W,-D,D,.12,H,.3,'panel',[(-6,-3,1.0,3.3,'win'),(3,6,.12,3.0,'door')])
# interior partitions
k.wall('z',-5,-D,D,.12,H,.2,'panel_dark',[(-7,-4.8,.12,2.8,'door'),(3.5,6.5,.12,2.8,'door')])
k.wall('z',5,-D,D,.12,H,.2,'panel_dark',[(3.5,6.5,.12,2.8,'door'),(-3.4,-.6,1.1,2.8,'win')])
# floor 2 slab with stair opening (x 7..14, z -9..-6.2)
for b in ((-W,7,-D,D),(13.0,W,-D,D),(7,13.0,-6.0,D),(7,13.0,-D,-9.2)): k.box(b[0],b[1],H,H+.3,b[2],b[3],'concrete',.0)
k.stairs(7.2,-7.6,.12,H+.3,2.6,5.8,'x+')
k.rail((7,-6.0),(12.0,-6.0),H+.3); k.rail((7,-9.0),(7,-6.0),H+.3)
F2=H+.3; H2=F2+3.9
k.wall('x',D,-W,W,F2,H2,.3,'panel',[(-13,-8,F2+.8,F2+3.1,'win'),(-6,-1.4,F2+.8,F2+3.1,'win'),(1.5,4.5,F2,F2+2.9,'door'),(8,13,F2+.8,F2+3.1,'win')])
k.wall('x',-D,-W,W,F2,H2,.3,'panel',[(-12,-7,F2+.9,F2+3,'win'),(-4,1,F2+.9,F2+3,'win')])
k.wall('z',-W,-D,D,F2,H2,.3,'panel',[(-6,-1,F2+.8,F2+3.1,'win'),(3.5,6.2,F2,F2+2.9,'door')]); k.wall('z',W,-D,D,F2,H2,.3,'panel',[(0,6,F2+.8,F2+3.1,'win')])
k.wall('z',-3,-D,D,F2,H2,.2,'panel_dark',[(2,5,F2,F2+2.8,'door')])
# roof with stair opening (x -13..-6, z -8.8..-6)
for b in ((-W-.5,-13.2,-D-.5,D+.5),(-6,W+.5,-D-.5,D+.5),(-13.2,-6,-5.8,D+.5),(-13.2,-6,-D-.5,-9.0)): k.box(b[0],b[1],H2,H2+.35,b[2],b[3],'concrete',.0)
k.stairs(-6.2,-7.4,F2,H2+.35,2.6,6.9,'x-'); R=H2+.35
k.rail((-13.2,-5.8),(-7.5,-5.8),R); k.rail((-6,-8.8),(-6,-5.8),R)
for a,b in (((-W-.4,D+.4),(W+.4,D+.4)),((-W-.4,-D-.4),(W+.4,-D-.4)),((-W-.4,-D-.4),(-W-.4,D+.4)),((W+.4,-D-.4),(W+.4,D+.4))): k.rail(a,b,R,1.05,True)
k.box(-W-.6,W+.6,H-.1,H+.45,D+.1,D+.35,'accent',.05,False); k.box(-W-.58,W+.58,H+.1,H+.2,D+.32,D+.38,'glow_green',.02,False)
k.box(-W-.7,W+.7,R-.45,R+.02,D+.35,D+.62,'panel_dark',.06,False); k.box(-W-.7,W+.7,R-.45,R+.02,-D-.62,-D-.35,'panel_dark',.06,False); k.box(-W-.72,-W-.35,R-.45,R+.02,-D-.6,D+.6,'panel_dark',.06,False); k.box(W+.35,W+.72,R-.45,R+.02,-D-.6,D+.6,'panel_dark',.06,False)
# balcony over the entrance + pillars
k.box(-6.5,6.5,H,H+.3,D+.1,D+3.6,'concrete',.05); k.rail((-6.4,D+3.5),(6.4,D+3.5),F2,1.05,True); k.rail((-6.4,D+.2),(-6.4,D+3.5),F2); k.rail((6.4,D+.2),(6.4,D+3.5),F2)
for x in (-5.8,5.8):
    k.lathe([(.55,-.6),(.55,.3),(.30,.5),(.26,3.5),(.42,3.9),(.42,4.2)],'panel',(x,0,D+3.0),24); k.col((x,2,D+3),(.6,4.2,.6)); k.torus((x,.9,D+3.0),.31,.035,'glow_green',28,6)
for x in (-15.05,15.05):
    for z in (-10,10): k.box(x-.35,x+.35,-.5,R+.7,z-.35,z+.35,'panel_dark',.12)
for i,(a,b) in enumerate(((-13,-7),(-3,3),(7,13))):
    lamp_strip(k,a,b,H-.02,-.15,.15); lamp_strip(k,a,b,H2-.02,2-.15,2.15)
ac(k,9,R,-6); ac(k,12,R,-6); planter(k,2,R,7,9,1.4); planter(k,-10,R,6,5,1.4); k.box(-2,2,R,R+.9,-3.6,-3.0,'panel_dark',.08); k.box(4,4.6,R,R+.95,-2,2.5,'panel_dark',.08)
k.tube([(12,R,6),(12,R+5,6),(12,R+7.5,6)],[.10,.07,.02],'metal_dark',10); k.torus((12,R+4.5,6),.7,.05,'glow_green',28,6); k.lathe([(0,0),(.9,.35),(1.1,.8),(1.05,.8),(.85,.42),(0,.1)],'panel',(12,R+2.6,6),28)
# interior furniture / cover
k.box(-1.8,1.8,.12,1.2,-2.4,-1.4,'panel',.12); k.box(-1.85,1.85,1.15,1.26,-2.5,-1.3,'accent',.03,False); k.box(-1.6,1.6,.5,.56,-1.42,-1.37,'glow_green',.01,False)
for z in (-7,-3,2): k.box(-13.8,-13.0,.12,2.2,z-1.2,z+1.2,'metal_dark',.05); [k.box(-13.0,-12.96,.3+.62*j,.8+.62*j,z-1.05,z+1.05,'accent' if j==1 else 'panel_dark',.01,False) for j in range(3)]
k.box(8.5,12,.12,1.0,.5,1.7,'panel',.08); k.box(8.4,12.1,1.0,1.1,.4,1.8,'panel_dark',.03,False); k.box(-10,-7,F2,F2+1.0,-1,1,'panel',.1); k.box(3,6,F2,F2+1.1,-3,-2.2,'panel',.1)
fin(k)

# --- Hangar: 24 x 34 arched, open ends
k=Kit('hangar'); W,L=12,17
k.box(-W-1,W+1,-1.5,.10,-L-1,L+1,'concrete',.08)
N=14; 
def arch(r,y0=2.2): return [(r*math.cos(math.pi*i/N),y0+r*.72*math.sin(math.pi*i/N)) for i in range(N+1)]
o_,i_=arch(W+.25),arch(W)
bm=bmesh.new(); vs=[[bm.verts.new((x,y,z)) for x,y in p] for p in (o_,i_) for z in (-L,L)]
for a,b,fl in ((vs[0],vs[1],0),(vs[3],vs[2],0),(vs[2],vs[0],0),(vs[1],vs[3],0)):
    for i in range(N): bm.faces.new((a[i],a[i+1],b[i+1],b[i]))
bmesh.ops.recalc_face_normals(bm,faces=bm.faces); k.add(bm,'panel',smooth=True)
for i in range(N):
    (x0,y0),(x1,y1)=o_[i],o_[i+1]; k.col(((x0+x1)/2*.99,(y0+y1)/2-.05,0),(math.hypot(x1-x0,y1-y0)+.1,.3,2*L),(0,0,math.degrees(math.atan2(y1-y0,x1-x0))))
for s in (-1,1): k.wall('z',s*(W+.1),-L,L,.1,2.35,.35,'panel_dark',[(-2,2,.1,2.3,'door')] if s<0 else [])
for z in (-L,-L/2,0,L/2,L): k.tube([(x*1.0,y+.02,z) for x,y in arch(W+.02 if abs(z)<L else W+.2)],.22,'metal_dark',8); [k.box(s*(W+.0)-.3,s*(W+.0)+.3,.1,2.4,z-.3,z+.3,'metal_dark',.06) for s in (-1,1)]
for z in (-L-.16,L+.16): k.tube([(x*.985,y,z) for x,y in arch(W+.1)],.07,'glow_green',6)
for z in range(-14,15,7): k.box(-3,3,10.2,10.35,z-.15,z+.15,'glow_white',.02,False)
# mezzanine + stair
k.box(-W+.3,-6.5,3.2,3.45,-L+1,2,'metal_grate',.02); k.rail((-6.5,-L+1),(-6.5,2),3.45); k.rail((-W+.4,-L+1),(-6.5,-L+1),3.45)
for z in (-15,-9,-3,1.5): k.box(-6.75,-6.5,.1,3.2,z-.12,z+.12,'metal_dark',.03)
k.stairs(-9,8.0,.1,3.45,2.4,6.0,'z-','metal_grate')
for x,z,w,h,d in ((3,-8,2.4,1.4,2.4),(3.4,-8,1.4,2.5,1.4),(7,2,3,1.2,1.6),(-2,9,1.8,1.3,1.8),(6,11,2.2,2.2,2.2),(-3,-3,2.8,1.1,1.2)): k.box(x-w/2,x+w/2,.1,h,z-d/2,z+d/2,random.choice(['crate','panel','accent']),.1)
fin(k)

# --- Sky deck: three platforms, ramps and a bridge (elevated combat space)
k=Kit('sky_deck')
def plat(x,z,y,s,gaps=()):
    k.box(x-s,x+s,y-.4,y,z-s,z+s,'panel_dark',.12); k.box(x-s-.06,x+s+.06,y-.26,y-.16,z-s-.06,z+s+.06,'glow_green',.02,False); k.box(x-s+.5,x+s-.5,y,y+.03,z-s+.5,z+s-.5,'metal_grate',.01,False)
    k.lathe([(1.7,-1.5),(1.7,.2),(1.0,.8),(.75,2),(.75,y-1.6),(1.6,y-.4)],'panel',(x,0,z),32); k.col((x,(y-1.9)/2,z),(1.7,y+1.1,1.7)); k.torus((x,1.5,z),.95,.05,'glow_green',36,6)
    for sd,(a,b) in {'n':((-s,-s),(s,-s)),'s':((-s,s),(s,s)),'w':((-s,-s),(-s,s)),'e':((s,-s),(s,s))}.items():
        g=[q for q in gaps if q[0]==sd]
        if not g: k.rail((x+a[0],z+a[1]),(x+b[0],z+b[1]),y)
        else:
            _,g0,g1=g[0]
            if sd in 'ns': k.rail((x-s,z+a[1]),(x+g0,z+a[1]),y) if g0>-s+.1 else 0; k.rail((x+g1,z+a[1]),(x+s,z+a[1]),y) if g1<s-.1 else 0
            else: k.rail((x+a[0],z-s),(x+a[0],z+g0),y) if g0>-s+.1 else 0; k.rail((x+a[0],z+g1),(x+a[0],z+s),y) if g1<s-.1 else 0
plat(0,0,4,5,[('s',-1.5,1.5),('e',-1.6,1.6)]); plat(17,0,7,5,[('w',-1.6,1.6),('n',-1.6,1.6)]); plat(17,-18,5,4.5,[('s',-1.6,1.6),('w',-1.5,1.5)])
def ramp(x0,y0,z0,x1,y1,z1,w):
    a,b=V((x0,y0,z0)),V((x1,y1,z1)); L=(b-a).length; run=math.hypot(x1-x0,z1-z0); p=math.degrees(math.atan2(y1-y0,run)); c=(a+b)/2
    if abs(x1-x0)>abs(z1-z0): sg=1 if x1>x0 else -1; k.box(c.x-L/2,c.x+L/2,c.y-.36,c.y-.06,c.z-w/2,c.z+w/2,'metal_grate',.04,True,(0,0,p*sg)); off=V((0,0,w/2))
    else: sg=1 if z1>z0 else -1; k.box(c.x-w/2,c.x+w/2,c.y-.36,c.y-.06,c.z-L/2,c.z+L/2,'metal_grate',.04,True,(-p*sg,0,0)); off=V((w/2,0,0))
    for q in (-1,1): k.tube([a+off*q+V((0,1,0)),b+off*q+V((0,1,0))],.04,'metal_dark',8); [k.tube([a.lerp(b,i/5)+off*q-V((0,.1,0)),a.lerp(b,i/5)+off*q+V((0,1,0))],.03,'metal_dark',6) for i in range(6)]
k.stairs(0,12.2,0,4,3,7.2,'z-'); ramp(5,4,0,12,7,0,3); ramp(17,7,-5,17,5,-13.5,3); k.stairs(4.0,-18,0,5,3,8.5,'x+')
for x,z,y in ((2.6,-2.6,4),(-3,2,4),(19.5,2.8,7),(14.6,-2,7),(18.8,-20,5)): k.box(x-.9,x+.9,y,y+1.15,z-.35,z+.35,'panel',.1); k.box(x-.8,x+.8,y+.5,y+.58,z-.38,z+.38,'glow_green',.01,False)
fin(k)

# --- Lab block: 14 x 12, one floor, roof reachable by outside stair
k=Kit('lab'); W,D,H=7,6,4
k.box(-W-1,W+1,-1.5,.12,-D-1,D+1,'concrete',.08)
k.wall('x',D,-W,W,.12,H,.3,'panel',[(-1.4,1.4,.12,3,'door'),(-6,-2.6,1,3.1,'win'),(2.6,6,1,3.1,'win')]); k.wall('x',-D,-W,W,.12,H,.3,'panel',[(-5,1,1,3.1,'win'),(3,5.4,.12,3,'door')])
k.wall('z',-W,-D,D,.12,H,.3,'panel',[(-3,3,1,3.1,'win')]); k.wall('z',W,-D,D,.12,H,.3,'panel',[])
k.box(-W-.5,W+.5,H,H+.35,-D-.5,D+.5,'concrete',.06); R=H+.35
k.box(-W-.6,W+.6,H-.15,H+.40,D+.4,D+.65,'accent',.05,False); k.box(-W-.55,W+.55,H+.07,H+.16,D+.62,D+.68,'glow_green',.02,False)
k.stairs(W+1.75,5.5,.0,R,2.2,7.6,'z-'); k.box(W+.5,W+2.9,R-.3,R,-4.4,-2.05,'concrete',.04)
k.rail((-W-.4,D+.4),(W+.4,D+.4),R,1.05,True); k.rail((-W-.4,-D-.4),(W+.4,-D-.4),R,1.05,True); k.rail((-W-.4,-D-.4),(-W-.4,D+.4),R,1.05,True); k.rail((W+.4,-2.0),(W+.4,D+.4),R)
ac(k,-4,R,-3); planter(k,2,R,3.5,6,1.3); lamp_strip(k,-4,4,H-.01,-.15,.15)
k.lathe([(1.0,0),(1.0,.2),(.7,.3),(.7,2.6),(1.0,2.7),(1.0,3.0),(0,3.0)],'panel_dark',(-4.5,.12,-3.6),28); k.lathe([(.66,.3),(.72,1.4),(.66,2.6)],'glow_green',(-4.5,.12,-3.6),28); k.col((-4.5,1.6,-3.6),(1.6,3,1.6))
k.box(1.5,5.5,.12,1.05,-1,.2,'panel',.1)
fin(k)

# --- Lookout tower
k=Kit('lookout'); k.box(-4,4,-2,.15,-4,4,'concrete',.1)
for x in (-2.6,2.6):
    for z in (-2.6,2.6): k.tube([(x*1.15,0,z*1.15),(x*.85,8,z*.85)],.18,'metal_dark',10); k.col((x,4,z),(.45,8,.45))
k.stairs(-2.9,1.4,.15,4.1,1.6,5.6,'x+' ,'metal_grate') if False else None
k.box(-3.6,3.6,7.7,8,-3.6,3.6,'panel_dark',.1); k.box(-3.7,3.7,7.8,7.9,-3.7,3.7,'glow_green',.02,False)
k.rail((-3.5,-3.5),(3.5,-3.5),8); k.rail((-3.5,-3.5),(-3.5,3.5),8); k.rail((3.5,-3.5),(3.5,3.5),8); k.rail((-3.5,3.5),(-1.5,3.5),8); k.rail((1.5,3.5),(3.5,3.5),8)
k.stairs(0,16.1,0,8,2.8,12.6,'z-','metal_grate')
for x in (-3,3):
    for z in (-3,3): k.tube([(x,8,z),(x*1.05,11,z*1.05)],.09,'metal_dark',8)
k.lathe([(5.0,10.9),(4.9,11.1),(2.5,11.9),(0,12.3)],'panel',(0,0,0),8,smooth=False); k.lathe([(5.02,10.95),(5.06,11.02),(5.0,11.08)],'glow_green',(0,0,0),8)
fin(k)

# --- Shooting range canopy (firing line), origin centre, targets towards -z
k=Kit('range'); k.box(-13,13,-1.5,.12,-3,3,'concrete',.06)
for x in range(-12,13,6): k.box(x-.2,x+.2,.1,3.6,2.3,2.7,'metal_dark',.05); k.tube([(x,3.5,2.6),(x,4.0,0),(x,3.9,-2.8)],.12,'metal_dark',8)
bm=bmesh.new(); prev=None
for i in range(13):
    t=i/12; z=3.3-6.6*t; y=3.65+.55*math.sin(t*math.pi*.8); r=[bm.verts.new((x,y+d,z)) for d in (0,.14) for x in (-13.2,13.2)]
    if prev: bm.faces.new((prev[2],prev[3],r[3],r[2])); bm.faces.new((prev[0],r[0],r[1],prev[1])); bm.faces.new((prev[0],prev[2],r[2],r[0])); bm.faces.new((prev[1],r[1],r[3],prev[3]))
    prev=r
bmesh.ops.recalc_face_normals(bm,faces=bm.faces); k.add(bm,'panel',smooth=True); k.box(-13.2,13.2,4.05,4.2,-3.4,-3.25,'glow_green',.03,False); k.col((0,4,0),(26.4,.3,6.6))
for x in range(-12,13,4): k.box(x-.12,x+.12,.1,1.5,-2.8,-1.2,'panel_dark',.05)
for x in range(-10,13,4): k.box(x-1.6,x+1.6,.95,1.05,-2.7,-2.1,'accent',.03,False); k.col((x,.55,-2.4),(3.6,1.0,.5)); k.box(x-1.6,x+1.6,.12,.95,-2.45,-2.3,'panel',.04,False)
k.box(-12,-6,.12,.55,1.4,2.0,'panel',.08); k.box(6,12,.12,.55,1.4,2.0,'panel',.08)
fin(k)

# ================= containers and cover =================
def container(name,open_=False):
    k=Kit(name); L,W,H=6.1,2.45,2.6; bm=bmesh.new(); 
    def corr(axis,at,a0,a1,y0,y1,sgn):
        prof=[]; a=a0; st=[(0,0),(.09,0),(.13,.045),(.22,.045),(.26,0)]
        while a<a1-.01:
            for da,d in st[:-1]:
                if a+da<a1: prof.append((a+da,d))
            a+=.26
        prof.append((a1,0)); 
        r=[]
        for p,d in prof:
            q=at-sgn*d; r.append([bm.verts.new((p,y,q) if axis=='x' else (q,y,p)) for y in (y0,y1)])
        for A,B in zip(r,r[1:]): bm.faces.new((A[0],B[0],B[1],A[1]))
    for s in (1,-1): corr('x',s*(W/2-.03),-L/2+.1,L/2-.1,.16,H-.12,s)
    if not open_: corr('z',-L/2+.05,-W/2+.1,W/2-.1,.16,H-.12,-1)
    k.add(bm,'container'); k.box(-L/2+.04,L/2-.04,H-.09,H-.03,-W/2+.04,W/2-.04,'container',0,False); k.box(-L/2+.05,L/2-.05,.1,.18,-W/2+.05,W/2-.05,'crate' if open_ else 'metal_dark',0,False)
    for y in (0,H-.14):
        for z in (-W/2,W/2-.12): k.box(-L/2,L/2,y,y+.14,z,z+.12,'container',.02,False)
        for x in (-L/2,L/2-.12): k.box(x,x+.12,y,y+.14,-W/2,W/2,'container',.02,False)
    for x in (-L/2,L/2-.14):
        for z in (-W/2,W/2-.14): k.box(x,x+.14,0,H,z,z+.14,'container',.02,False); k.box(x-.01,x+.15,-.01,.15,z-.01,z+.15,'metal_dark',.02,False); k.box(x-.01,x+.15,H-.14,H+.01,z-.01,z+.15,'metal_dark',.02,False)
    if open_: k.col((0,H-.06,0),(L,.12,W)); k.col((0,.09,0),(L,.18,W)); k.col((0,H/2,W/2-.06),(L,H,.12)); k.col((0,H/2,-W/2+.06),(L,H,.12))
    else:
        for s in (-1,1): k.box(L/2-.06,L/2,.16,H-.14,s*.6-.55,s*.6+.55,'container',.02,False); [k.tube([(L/2+.035,.2,s*q),(L/2+.035,H-.2,s*q)],.022,'metal_dark',8) for q in (.28,.85)]; [k.box(L/2,L/2+.05,y,y+.06,s*.55-.45,s*.55+.45,'metal_dark',.01,False) for y in (.7,1.9)]
        k.col((0,H/2,0),(L,H,W))
    fin(k)
container('container'); container('container_open',True)
k=Kit('barrier'); bm=bmesh.new(); pr=[(-.35,0),(.35,0),(.33,.18),(.16,.42),(.12,1.05),(-.12,1.05),(-.16,.42),(-.33,.18)]; A=[bm.verts.new((-1.5,y,z)) for z,y in pr]; B=[bm.verts.new((1.5,y,z)) for z,y in pr]
for i in range(8): bm.faces.new((A[i],A[(i+1)%8],B[(i+1)%8],B[i]))
bm.faces.new(A[::-1]); bm.faces.new(B); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bmesh.ops.bevel(bm,geom=bm.edges[:],offset=.03,segments=2,affect='EDGES',profile=.6); k.add(bm,'concrete'); k.box(-1.3,1.3,.72,.80,-.15,.15,'glow_green',.01,False); k.col((0,.52,0),(3,1.05,.4)); fin(k)
k=Kit('cover_wall'); k.box(-1.6,1.6,0,1.35,-.22,.22,'panel',.1); k.box(-1.75,-1.45,0,1.5,-.32,.32,'panel_dark',.08); k.box(1.45,1.75,0,1.5,-.32,.32,'panel_dark',.08); k.box(-1.4,1.4,1.0,1.08,-.25,.25,'glow_green',.01,False); k.box(-1.3,1.3,.2,.5,-.25,.25,'accent',.04,False); fin(k)
k=Kit('crate'); s=.7; k.box(-s,s,0,1.4,-s,s,'crate',.05)
for a in (-1,1):
    for b in (-1,1): k.box(a*.66-.09,a*.66+.09,0,1.42,b*.66-.09,b*.66+.09,'metal_dark',.03,False); k.box(-.7,.7,.7+a*.62-.09,.7+a*.62+.09,b*.66-.08,b*.66+.08,'metal_dark',.03,False); k.box(b*.66-.08,b*.66+.08,.7+a*.62-.09,.7+a*.62+.09,-.7,.7,'metal_dark',.03,False)
k.box(-.3,.3,.6,.8,-.74,.74,'glow_green',.02,False); fin(k)
k=Kit('street_lamp'); k.lathe([(.32,0),(.32,.3),(.14,.5),(.09,4.4)],'metal_dark',n=16); k.tube([(0,4.3,0),(.15,4.9,0),(.7,5.25,0),(1.7,5.3,0)],[.09,.085,.07,.05],'metal_dark',10); k.box(.8,1.8,5.17,5.24,-.13,.13,'glow_white',.03,False); k.torus((0,1.1,0),.13,.025,'glow_green',20,6); k.col((0,2.4,0),(.3,4.8,.3)); fin(k)
k=Kit('fence_post'); k.lathe([(.7,-2),(.7,.4),(.4,.8),(.28,2),(.24,8),(.45,8.4),(.45,8.8),(0,9.2)],'panel_dark',n=20); 
for y in (2.2,4.6,7): k.torus((0,y,0),.32,.06,'glow_green',24,6)
fin(k)

# ================= training stations and grapple towers
k=Kit('station_pad'); k.lathe([(1.55,-.3),(1.55,.06),(1.42,.14),(1.18,.14),(1.14,.10),(0,.10)],'panel_dark',n=48); k.lathe([(1.02,.10),(.98,.125),(.90,.10)],'glow_white',n=48)
for a in range(4): t=a*math.pi/2+.785; k.lathe([(.10,0),(.10,.5),(.05,.62),(0,.64)],'panel',(math.cos(t)*1.45,0,math.sin(t)*1.45),12)
k.cols=[]; fin(k)
for nm,h in (('grapple_tower_a',11),('grapple_tower_b',19)):
    k=Kit(nm); k.lathe([(3.2,-1.5),(3.2,.25),(2.6,.5),(1.5,1.0),(1.15,2.2),(1.0,h*.5),(1.15,h-1.6),(2.2,h-.7),(3.4,h-.35),(3.6,h-.3),(3.6,h-.05),(3.5,h),(0,h)],'panel',n=40)
    for y in (2.4,h*.5,h-1.8): k.torus((0,y,0),1.22,.08,'glow_green',36,6)
    k.torus((0,h-.18,0),3.62,.05,'glow_green',56,6)
    for a in range(3): t=a*2.094+.4; k.box(math.cos(t)*2.6-.55,math.cos(t)*2.6+.55,h,h+1.0,math.sin(t)*2.6-.18,math.sin(t)*2.6+.18,'panel_dark',.08,True,(0,-math.degrees(t)+90,0))
    k.tube([(0,h,0),(0,h+3.2,0)],[.09,.03],'metal_dark',10); k.lathe([(0,0),(.22,.22),(0,.44)],'glow_green',(0,h+3.1,0),12)
    for r in (0,45): k.col((0,h/2-.4,0),(2.0,h-.2,2.0),(0,r,0)); k.col((0,h-.2,0),(5.3,.4,5.3),(0,r,0))
    k.col((0,.1,0),(4.8,.8,4.8)); k.col((0,.1,0),(4.8,.8,4.8),(0,45,0)); fin(k)

# ================= Vine Spire landmark =================
k=Kit('vine_spire'); 
k.lathe([(9,-1),(9,.35),(8.6,.5),(6.4,.5),(6.2,.95),(5.6,1.0),(3.2,1.0),(2.9,1.3),(2.4,1.35)],'concrete',n=64); k.lathe([(8.62,.505),(8.35,.53),(8.1,.505)],'glow_green',n=64); k.lathe([(5.4,1.0),(5.3,1.03),(5.2,1.0)],'glow_green',n=64)
k.lathe([(2.2,1.3),(1.5,2.6),(1.05,6),(.8,11),(.55,17),(.2,22),(0,24)],'panel_dark',n=40)
for j in range(5):
    P=[];Rr=[]
    for i in range(90):
        t=i/89; y=1.0+21*t; r=(2.5-1.75*t**.75)+.28*math.sin(t*19+j*1.7); a=j*2*math.pi/5+t*(8.6 if j%2 else 7.2); P.append((r*math.cos(a),y,r*math.sin(a))); Rr.append(.30*(1-t)**.7+.05)
    k.tube(P,Rr,'vine' if j%3 else 'glow_green',10,uv=.5)
for y,r in ((6,3.6),(11,2.9),(16,2.2)): k.torus((0,y,0),r,.10,'panel',56,8); k.torus((0,y+.16,0),r,.035,'glow_green',56,6); [k.tube([(0,y,0),(r*math.cos(a),y,r*math.sin(a))],.06,'metal_dark',6) for a in (0,2.09,4.19)]
k.col((0,.0,0),(17,.9,7)); k.col((0,0,0),(17,.9,7),(0,45,0)); k.col((0,0,0),(17,.9,7),(0,90,0)); k.col((0,0,0),(17,.9,7),(0,135,0)); k.col((0,.5,0),(11.6,1.0,4.8)); k.col((0,.5,0),(11.6,1.0,4.8),(0,45,0)); k.col((0,.5,0),(11.6,1.0,4.8),(0,90,0)); k.col((0,.5,0),(11.6,1.0,4.8),(0,135,0)); k.col((0,8,0),(3,16,3)); k.col((0,8,0),(3,16,3),(0,45,0))
fin(k)

# ================= nature =================
def tree(name,seed,h,spread,clumps):
    random.seed(seed); k=Kit(name); P=[];x=z=0
    for i in range(9): t=i/8; P.append((x,h*.72*t-.3,z)); x+=random.uniform(-.13,.13); z+=random.uniform(-.13,.13)
    k.tube(P,[.30*(1-.68*i/8)+(.16 if i==0 else 0) for i in range(9)],'bark',10,uv=.6); top=V(P[-1]); C=[(top+V((0,h*.10,0)),spread*.62)]
    for i in range(clumps):
        a=2*math.pi*i/clumps+random.uniform(-.4,.4); st=V(P[random.choice((4,5,6))]); e=top+V((math.cos(a)*spread*random.uniform(.55,.8),random.uniform(-.16,.10)*h,math.sin(a)*spread*random.uniform(.55,.8)))
        m=st.lerp(e,.5)+V((0,.25,0)); k.tube([st,m,e],[.11,.08,.03],'bark',6,uv=.6); C.append((e,spread*random.uniform(.42,.56)))
    me_bm=bmesh.new(); u=me_bm.loops.layers.uv.verify(); cl=me_bm.verts.layers.float_vector.new('nrm'); allc=sum((c for c,_ in C),V())/len(C)
    for c,r in C:
        for i in range(int(20+r*12)):
            g=i*2.39996; yy=1-2*(i+.5)/(20+r*12); rr=math.sqrt(1-yy*yy); d=V((math.cos(g)*rr,yy,math.sin(g)*rr)); p=c+V((d.x,d.y*.78,d.z))*r*random.uniform(.70,.95)
            s=r*random.uniform(.55,.75); q=(d+V((random.uniform(-.6,.6),random.uniform(-.3,.7),random.uniform(-.6,.6)))).normalized(); a=q.orthogonal().normalized(); a.rotate(__import__('mathutils').Quaternion(q,random.uniform(0,6.28))); b=q.cross(a)
            vs=[me_bm.verts.new(p+(a*i1+b*i2)*s) for i1,i2 in ((-1,-1),(1,-1),(1,1),(-1,1))]; f=me_bm.faces.new(vs)
            nn=((p-c).normalized()*.65+(p-allc).normalized()*.5+V((0,.25,0))).normalized()
            for l,uv in zip(f.loops,((0,0),(1,0),(1,1),(0,1))): l[u].uv=uv; l.vert[cl]=nn
    me=bpy.data.meshes.new(name); tb=bmesh.new(); [tb.from_mesh(p) for p in k.parts]; tb.to_mesh(me); tb.free(); lm=bpy.data.meshes.new('lv'); me_bm.to_mesh(lm); me_bm.free()
    nr=[V(a.vector) for a in lm.attributes['nrm'].data]; lm.attributes.remove(lm.attributes['nrm'])
    fix=lambda v:V((v.x,-v.z,v.y)); obs=[]
    for m_,mt in ((me,'bark'),(lm,'leaves')):
        for v in m_.vertices: v.co=fix(v.co)
        m_.materials.clear(); m_.materials.append(bpy.data.materials.get(mt) or bpy.data.materials.new(mt)); m_.update()
        for p_ in m_.polygons: p_.use_smooth=True; p_.material_index=0
        o=bpy.data.objects.new(mt,m_); bpy.context.scene.collection.objects.link(o); obs.append(o)
    lm.normals_split_custom_set_from_vertices([fix(n) for n in nr])
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]; bpy.context.view_layer.objects.active=obs[0]; bpy.ops.object.join()
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb',export_format='GLB',use_selection=True,export_animations=False); obs[0].data.calc_loop_triangles(); print('KIT',name,len(obs[0].data.loop_triangles),'tris'); bpy.data.objects.remove(obs[0]); COL[name]=[[0,h*.35,0,.6,h*.8,.6,0,0,0]]
tree('tree_a',3,6.4,2.7,6); tree('tree_b',8,8.2,3.1,7); tree('tree_c',15,4.6,2.0,5); tree('bush',21,1.0,.9,4)
def rock(name,seed,s,det=4):
    k=Kit(name,.35); bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=det,radius=1); o=V((seed*3.1,seed*1.7,seed*.9))
    for v in bm.verts:
        n=v.co.normalized(); d=1+.34*noise.noise(n*1.1+o)+.16*abs(noise.noise(n*2.6+o))+.05*noise.noise(n*7+o)
        for pl in range(7): a=V((math.sin(seed*7+pl*2.1),math.cos(seed*3+pl*1.3)*.7,math.sin(seed*5+pl*3.7))).normalized(); q=n.dot(a)*d; d-= max(0,q-.80)*.85
        v.co=V((n.x*s[0],n.y*s[1],n.z*s[2]))*d
    k.add(bm,'rock',smooth=True); k.cols=[]; fin(k,60); COL[name]=[[0,0,0,s[0]*1.45,s[1]*1.6,s[2]*1.45,0,0,0]]
rock('rock_a',1,(1.5,1.1,1.3)); rock('rock_b',2,(2.6,2.3,2.0)); rock('rock_c',5,(.7,.5,.8),3)

# ================= training target (rounded robot) =================
k=Kit('target_bot')
k.lathe([(0,.30),(.18,.30),(.30,.38),(.33,.46),(.28,.52),(.12,.60),(.09,.72)],'panel_dark',n=28); k.torus((0,.40,0),.335,.022,'glow_orange',32,6)
k.lathe([(.08,.70),(.17,.76),(.27,.95),(.33,1.18),(.34,1.34),(.28,1.47),(.13,1.54),(.075,1.58),(.075,1.64)],'panel',n=32)
k.lathe([(.06,1.62),(.13,1.65),(.185,1.74),(.195,1.84),(.165,1.94),(.09,2.0),(0,2.015)],'panel',n=32)
for r,m in ((.23,'glow_orange'),(.165,'panel_dark'),(.10,'glow_orange')): k.lathe([(0,.0),(r,.0),(r,.02),(0,.022)],m,(0,1.20,.325+(.23-r)*.16),28,'Z')
k.box(-.135,.135,1.80,1.87,.135,.20,'glow_orange',.03,False)
for s in (-1,1): k.lathe([(0,-.13),(.09,-.10),(.13,0),(.09,.10),(0,.13)],'panel_dark',(s*.40,1.36,0),20,'X'); k.tube([(s*.44,1.32,0),(s*.52,1.12,.02),(s*.50,.92,.08)],[.062,.055,.045],'panel',12); k.lathe([(0,-.08),(.075,-.03),(.07,.04),(0,.08)],'panel_dark',(s*.50,.86,.09),16)
k.cols=[]; fin(k,40)

# ================= 0.3 props =================
k=Kit('bench'); k.box(-1,1,.40,.47,-.24,.24,'wood',.015); k.box(-1,1,.62,.95,-.27,-.21,'wood',.015,False,(8,0,0)); [k.box(x-.05,x+.05,0,.9,-.24,-.16,'metal_dark',.01,False) or k.box(x-.05,x+.05,0,.42,-.24,.22,'metal_dark',.02,False) for x in (-.8,.8)]; k.cols=[[0,.3,0,2,.6,.5,0,0,0]]; fin(k)
k=Kit('sign_post'); k.lathe([(.20,0),(.20,.12),(.07,.2),(.06,3.3),(0,3.34)],'metal_dark',n=14)
for y,yw,m in ((2.95,0,'accent'),(2.52,35,'panel_dark'),(2.09,-50,'accent')):
    c_,s_=math.cos(math.radians(yw)),math.sin(math.radians(yw)); k.box(.72*c_-.70,.72*c_+.70,y-.16,y+.16,-.72*s_-.03,-.72*s_+.03,m,.02,False,(0,yw,0)); quad(k,(.72*c_+.036*s_,y,-.72*s_+.036*c_),(1.2,.24),'sign',yw)
k.cols=[[0,1.5,0,.25,3,.25,0,0,0]]; fin(k)
k=Kit('holo_board'); k.box(-1.5,1.5,0,.22,-.35,.35,'panel_dark',.05); k.box(-1.35,1.35,.20,.26,-.22,.22,'glow_green',.02,False); [k.box(x-.06,x+.06,.2,2.9,-.08,.08,'metal_dark',.02,False) for x in (-1.45,1.45)]; k.box(-1.5,1.5,2.86,3.0,-.12,.12,'panel_dark',.04,False); quad(k,(0,1.6,.0),(2.7,2.4),'holo_a'); quad(k,(0,1.6,-.01),(2.7,2.4),'holo_a',180); k.cols=[[0,1.5,0,3.0,3.0,.3,0,0,0]]; fin(k)
k=Kit('barrel'); k.lathe([(.29,0),(.31,.03),(.29,.09),(.31,.40),(.29,.46),(.31,.52),(.31,.80),(.29,.86),(.31,.90),(.28,.93),(.27,.89),(0,.89)],'crate',n=22); k.lathe([(.315,.56),(.315,.74)],'accent',n=22); k.cols=[[0,.46,0,.56,.92,.56,0,0,0]]; fin(k)
k=Kit('terminal'); k.box(-.35,.35,0,1.0,-.22,.22,'panel_dark',.06); k.box(-.45,.45,.98,1.06,-.32,.30,'accent',.02,False,(18,0,0)); quad(k,(0,1.42,-.05),(.95,.62),'holo_a',0,-10); k.box(-.36,.36,.10,.14,.21,.235,'glow_green',.0,False); k.cols=[[0,.55,0,.7,1.1,.5,0,0,0]]; fin(k)
k=Kit('planter_box'); k.box(-1.3,1.3,0,.62,-.55,.55,'concrete',.07); k.box(-1.18,1.18,.5,.60,-.43,.43,'dirt',.01,False); k.box(-1.32,1.32,.26,.31,-.57,.57,'accent',.01,False); k.cols=[[0,.31,0,2.6,.62,1.1,0,0,0]]; fin(k)
k=Kit('bollard'); k.lathe([(.16,0),(.16,.75),(.13,.86),(0,.9)],'metal_dark',n=14); k.lathe([(.165,.55),(.165,.66)],'glow_green',n=14); k.cols=[[0,.45,0,.3,.9,.3,0,0,0]]; fin(k)
k=Kit('pipe_stack'); 
for i,(x,y) in enumerate(((-.62,.3),(0,.3),(.62,.3),(-.31,.83),(.31,.83))): bm=bmesh.new(); k.lathe([(.30,-1.7),(.30,1.7),(.25,1.7),(.25,-1.7),(.30,-1.7)],'metal_grate',(x,y,0),18,'Z')
[k.box(-1.0,1.0,0,.10,z-.08,z+.08,'wood',.01,False) for z in (-1.1,1.1)]; k.cols=[[0,.55,0,1.9,1.1,3.4,0,0,0]]; fin(k)
k=Kit('power_unit'); k.box(-1.1,1.1,0,.15,-.8,.8,'concrete',.02); k.box(-1.0,1.0,.15,1.7,-.7,.7,'tech',.06); vent(k,(0,1.1,.70),(1.5,.8),'z'); pipe(k,[(-1.05,1.3,-.3),(-1.45,1.3,-.3),(-1.45,-.3,-.3)],.08); k.box(-.9,.9,1.42,1.47,.69,.73,'glow_orange',.0,False); k.cols=[[0,.85,0,2.2,1.7,1.6,0,0,0]]; fin(k)
k=Kit('drill_rig')      # training equipment: swing-through striking frame
[k.lathe([(.35,0),(.35,.12),(.09,.2),(.08,2.7)],'metal_dark',(x,0,0),16) for x in (-1.3,1.3)]; k.tube([(-1.35,2.65,0),(1.35,2.65,0)],.07,'accent',10)
for x in (-.65,0,.65): k.tube([(x,2.62,0),(x,2.05,0)],.018,'metal_dark',6); k.lathe([(.0,.62),(.16,.66),(.19,.8),(.19,1.85),(.15,2.0),(0,2.05)],'panel_dark',(x,0,0),18); k.lathe([(.195,1.15),(.195,1.28)],'glow_orange',(x,0,0),18)
k.cols=[[-1.3,1.3,0,.3,2.6,.3,0,0,0],[1.3,1.3,0,.3,2.6,.3,0,0,0]]; fin(k)
k=Kit('bridge'); k.box(-1.5,1.5,-.16,0,-6,6,'wood',.02); [k.box(-1.55,1.55,-.30,-.14,z-.12,z+.12,'metal_dark',.02,False) for z in (-5.5,-2.75,0,2.75,5.5)]
for q in (-1,1): k.box(q*1.5-.07,q*1.5+.07,-.36,-.10,-6,6,'metal_dark',.02,False); k.rail((q*1.45,-6),(q*1.45,6),0,1.05,True)
for z in (-6,6): [k.tube([(q*1.2,-4.5,z),(q*1.2,-.2,z)],.14,'metal_dark',10) for q in (-1,1)]
fin(k)
k=Kit('kerb'); k.box(-1.01,1.01,-.3,.10,-.10,.10,'concrete',.025,False); fin(k)
def pine(name,seed,h):
    k=Kit(name); random.seed(seed); k.tube([(0,-.4,0),(.02,h*.35,.02),(0,h*.96,0)],[.24,.16,.03],'bark',10,uv=.5); k.cols=[[0,h*.3,0,.5,h*.6,.5,0,0,0]]; lay=9
    for i in range(lay):
        t=i/(lay-1); y=h*(.20+.74*t); R=(1-t)**.85*h*.27+.18; n=max(5,int(11-5*t))
        for j in range(n):
            a=j*2*math.pi/n+i*.7+random.uniform(-.15,.15); d=V((math.cos(a),0,math.sin(a))); sd=V((-d.z,0,d.x)); L=R*random.uniform(.85,1.12); w=L*.40; b=V((0,y,0)); bm=bmesh.new(); u=bm.loops.layers.uv.verify(); P=[b-sd*w*.35+V((0,.1,0)),b+sd*w*.35+V((0,.1,0)),b+d*L*.6+sd*w-V((0,L*.20,0)),b+d*L-V((0,L*.42,0)),b+d*L*.6-sd*w-V((0,L*.20,0))]; vs=[bm.verts.new(q) for q in P]
            for f,uv_ in (((0,1,2),((.35,1),(.65,1),(.98,.42))),((0,2,4),((.35,1),(.98,.42),(.02,.42))),((4,2,3),((.02,.42),(.98,.42),(.5,.02)))):
                q=bm.faces.new([vs[z] for z in f])
                for l,w_ in zip(q.loops,uv_): l[u].uv=w_
            k.add(bm,'needles',smooth=True,uv=-1)
    fin(k,180)
pine('tree_pine',4,8.4)
def tallrock(name,seed,s):
    k=Kit(name,.3); bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=5,radius=1); o=V((seed*2.3,seed*1.1,seed*.7))
    for v in bm.verts:
        n=v.co.normalized(); st=round(n.y*5+.6*noise.noise(n*1.3+o))/5; d=1+.30*noise.noise(n*1.4+o)+.10*noise.noise(n*4+o)+.03*noise.noise(n*11+o); v.co=V((n.x*s[0]*(1-.10*st),(n.y*.55+st*.45)*s[1],n.z*s[2]*(1-.10*st)))*d
    k.add(bm,'rock',smooth=True); fin(k,50); COL[name]=[[0,0,0,s[0]*1.5,s[1]*1.7,s[2]*1.5,0,0,0]]
tallrock('cliff_a',3,(4.2,4.6,3.2)); tallrock('cliff_b',9,(3.0,6.2,2.8))

# ================= lobby =================
k=Kit('lobby_roof')     # rooftop headquarters: deck, glass balustrade, side towers, gantry, planters
k.box(-16,16,-1.6,-.36,-13,9,'concrete',.05,False); k.box(-15.2,15.2,-.37,-.34,-12.2,8,'tech',.0,False)
for x in (-9.5,-6.9,6.9,9.5): k.box(x-.05,x+.05,-.35,-.325,-12,8,'glow_green',.0,False)
for z in (-10.4,-7.6): k.box(-6.8,6.8,-.35,-.325,z-.04,z+.04,'glow_white',.0,False)
for i in range(-7,8): x=i*2.1; k.box(x-1.0,x+1.0,-.3,.75,-12.42,-12.36,'glass',.0,False); k.box(x+1.0,x+1.1,-.36,.85,-12.46,-12.30,'metal_dark',.01,False)
k.box(-15.8,15.8,.75,.83,-12.48,-12.28,'metal_dark',.02,False); k.box(-15.8,15.8,.70,.74,-12.30,-12.26,'glow_green',.0,False)
for q in (-1,1):
    k.box(q*11.6-2.0,q*11.6+2.0,-.36,4.2,-11.2,-5.4,'panel',.12,False); k.box(q*11.6-2.1,q*11.6+2.1,4.1,4.5,-11.3,-5.3,'panel_dark',.08,False); k.box(q*9.58-.03,q*9.58+.03,.2,3.6,-10.6,-6.0,'tech',.02,False); k.box(q*9.52-.03,q*9.52+.03,2.7,2.8,-10.8,-5.8,'glow_green',.0,False); vent(k,(q*11.6,3.3,-5.40),(2.2,.8),'z'); k.box(q*11.6-1.5,q*11.6+1.5,.4,2.6,-5.42,-5.34,'glass',.0,False)
    pipe(k,[(q*13.8,-.3,-5.0),(q*13.8,4.8,-5.0),(q*12.4,4.8,-7)],.12); k.lathe([(0,0),(.9,.30),(1.15,.75),(1.1,.75),(.85,.38),(0,.1)],'panel',(q*11.0,5.6,-8.6),28); k.tube([(q*11.0,4.5,-8.6),(q*11.0,5.7,-8.6)],.08,'metal_dark',8); k.tube([(q*12.9,4.5,-9.8),(q*12.9,9.6,-9.8)],[.10,.03],'metal_dark',8); k.lathe([(0,0),(.09,.05),(0,.18)],'glow_red',(q*12.9,9.6,-9.8),10)
    planter(k,q*8.4,-.36,1.6,1.3,4.6); quad(k,(q*7.8,2.05,-8.6),(3.0,1.9),'holo_a',q*-22); k.box(q*7.8-.9,q*7.8+.9,-.36,-.16,-8.9,-8.3,'panel_dark',.04,False); k.box(q*7.8-.8,q*7.8+.8,-.17,-.13,-8.75,-8.45,'glow_green',.0,False); sofa(k,q*8.2,-.36,-3.2,2.2,q*-70)
k.tube([(-9.6,4.3,-8.3),(-6,5.4,-8.3),(0,5.8,-8.3),(6,5.4,-8.3),(9.6,4.3,-8.3)],.16,'metal_dark',10); k.tube([(-9.6,4.0,-8.3),(-6,5.1,-8.3),(0,5.5,-8.3),(6,5.1,-8.3),(9.6,4.0,-8.3)],.05,'glow_green',8); [k.lathe([(0,0),(.22,-.05),(.28,-.35),(0,-.36)],'panel_dark',(x,5.3-abs(x)*.05,-8.1),18) for x in (-4,-1.5,1.5,4)]; k.cols=[]; fin(k)
k=Kit('lobby_platform'); k.lathe([(4.6,-1.2),(4.9,-.75),(4.9,-.35),(4.5,-.22),(3.5,-.22),(3.45,-.02),(3.3,0),(0,0)],'panel_dark',n=96); k.lathe([(4.52,-.215),(4.4,-.18),(4.2,-.215)],'glow_green',n=96); k.lathe([(3.05,.0),(3.0,.014),(2.92,.0)],'glow_green',n=96); k.lathe([(1.45,.0),(1.42,.012),(1.36,.0)],'glow_white',n=72)
for i in range(12): a=i*math.pi/6; k.box(3.62,4.3,-.22,-.12,-.32,.32,'panel',.05,False)
for i in range(8):
    a=i*math.pi/4+.39; p=(math.cos(a)*5.4,-.36,math.sin(a)*5.4); k.lathe([(.30,0),(.30,.08),(.20,.12),(0,.12)],'panel_dark',p,20); k.torus((p[0],-.24,p[2]),.17,.025,'glow_green',20,6)
fin(k)
for i,(h,prof) in enumerate([(46,[(7,0),(7,8),(6.2,9),(6.0,34),(4.4,38),(3.2,46),(.3,47),(.2,58)]),(34,[(8,0),(8,24),(7,25),(6.6,33),(5.6,34),(0,34.4)]),(62,[(6,0),(5,18),(4.4,40),(4.9,55),(3.2,62),(0,63)]),(28,[(9,0),(9.4,6),(9,20),(6,26),(0,28)])]):
    k=Kit(f'city_tower_{i}'); n=[8,6,40,40][i]; bm=bmesh.new(); u=bm.loops.layers.uv.verify(); R=[]
    for r,y in prof: R.append([bm.verts.new((r*math.cos(2*math.pi*q/n),y,r*math.sin(2*math.pi*q/n))) for q in range(n)])
    for (r0,y0),(r1,y1),A,B in zip(prof,prof[1:],R,R[1:]):
        for q in range(n):
            f=bm.faces.new((A[q],B[q],B[(q+1)%n],A[(q+1)%n])); rep={8:4,6:3}.get(n,6); a,b=q/n*rep,(q+1)/n*rep
            for l,w in zip(f.loops,((a,y0/13),(a,y1/13),(b,y1/13),(b,y0/13))): l[u].uv=w
    k.add(bm,'facade',smooth=n>20,uv=-1)
    for (r,y) in prof[1:4]: k.torus((0,y+.1,0),r*1.03,.16,'glow_green' if i%2==0 else 'glow_cyan',max(n,24) if n>20 else n,6)
    if i==2: k.torus((0,48,0),8.2,.55,'panel_dark',56,10); k.torus((0,48.6,0),8.2,.16,'glow_green',56,6); [k.tube([(0,48,0),(8.2*math.cos(a),48,8.2*math.sin(a))],.25,'panel_dark',6) for a in (0,1.57,3.14,4.71)]
    fin(k)
k=Kit('hover_car'); k.lathe([(0,-2.1),(.55,-1.9),(.95,-1.0),(1.0,.4),(.8,1.6),(.35,2.2),(0,2.3)],'panel_dark',n=20,axis='Z'); bpy.data; k.box(-.7,.7,-.15,-.02,-2.2,-1.95,'glow_red',.04,False); k.box(-.5,.5,-.1,.05,1.9,2.25,'glow_white',.04,False); k.box(-1.3,1.3,-.35,-.2,-1.2,1.0,'glow_cyan',.06,False); fin(k)

# ================= arena layout =================
S=300; N=151; g=np.linspace(-150,150,N); X,Z=np.meshgrid(g,g); H=np.zeros((N,N))
for j in range(N):
    for i in range(N):
        x,z=g[i],g[j]; H[j,i]=3.4*noise.noise(V((x*.016,z*.016,3.3)))+1.3*noise.noise(V((x*.045,z*.045,9.1)))
sm=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def hill(cx,cz,r,h,p=1.0): global H; d=np.hypot(X-cx,Z-cz)/r; H=H+h*(1-sm(0,1,d))**p
hill(-88,-88,62,19); hill(100,95,55,11); hill(-110,100,45,9); hill(30,-125,50,9)
pond=(98,-88); d=np.hypot((X-pond[0]),(Z-pond[1])*1.2); H=H-(1-sm(10,34,d))*(H+5.2)
edge=np.maximum(abs(X),abs(Z)); H=H+sm(122,150,edge)*(9+3*np.sin(X*.09)+3*np.sin(Z*.11))
B=[ # name,x,z,y,yaw,(pad half x, half z)
 ('vine_spire',0,0,0,0,(20,20)),('training_centre',0,-58,2.0,0,(19,15)),('hangar',-72,-6,1.0,90,(21,16)),('sky_deck',52,-22,2.0,0,(26,22)),('lab',30,64,.5,180,(14,13)),('range',-58,72,.2,0,(17,8)),('lookout',-88,-84,17.0,0,(6,18))]
pads=[(x,z,y,p[0],p[1]) for _,x,z,y,_,p in B]+[(-58,42,.2,17,26),(66,52,-.6,26,24),(0,30,.2,12,10),(-28,38,.2,9.5,9.5),(0,-98,2.0,54,9),(31,28,.2,12,10)]
roads=[[(0,-40),(0,-20)],[(0,18),(0,120)],[(-20,0),(-50,-4)],[(18,-2),(38,-8)],[(0,-18),(12,-14),(18,0),(12,14),(0,18),(-12,14),(-18,0),(-12,-14),(0,-18)],[(0,100),(-30,108),(-84,96),(-108,50),(-104,0),(-96,-40),(-50,-58),(-20,-52)],[(0,100),(40,104),(88,80),(104,30),(98,-30),(70,-62),(20,-52)],[(0,46),(24,46),(44,50)],[(-10,70),(-40,72)],[(0,46),(-8,60),(-10,70)],[(30,50),(28,46)],[(-96,-40),(-90,-58)]]
def segd(p,q):
    a=np.array(p,float); b=np.array(q,float); v=b-a; t=np.clip(((X-a[0])*v[0]+(Z-a[1])*v[1])/(v@v),0,1); return np.hypot(X-(a[0]+t*v[0]),Z-(a[1]+t*v[1]))
RD=np.full((N,N),1e9)
for r in roads:
    for a,b in zip(r,r[1:]): RD=np.minimum(RD,segd(a,b))
# soften terrain under roads, then stamp the pads
Hs=H.copy()
for _ in range(14): Hs=(np.roll(Hs,1,0)+np.roll(Hs,-1,0)+np.roll(Hs,1,1)+np.roll(Hs,-1,1)+Hs)/5
w=1-sm(4,12,RD); H=H*(1-w)+Hs*w
for x,z,y,a,b in pads:
    dx=np.maximum(abs(X-x)-a,0); dz=np.maximum(abs(Z-z)-b,0); w=1-sm(0,16 if y<10 else 26,np.hypot(dx,dz)); H=H*(1-w)+y*w
def hat(x,z):
    fx,fz=(x+150)/2,(z+150)/2; i,j=int(np.clip(fx,0,N-2)),int(np.clip(fz,0,N-2)); u,v=fx-i,fz-j
    return float((H[j,i]*(1-u)+H[j,i+1]*u)*(1-v)+(H[j+1,i]*(1-u)+H[j+1,i+1]*u)*v)
# splat: R asphalt, G dirt, B paint-line, A unused
from PIL import Image,ImageFilter
M=1024; gm=np.linspace(-150,150,M); X,Z=np.meshgrid(gm,gm); RD=np.full((M,M),1e9); RI=np.zeros((M,M))
for r in roads:
    for a,b in zip(r,r[1:]): RD=np.minimum(RD,segd(a,b))
nz=np.asarray(Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../textures/env/noise.png')).resize((M,M)))/255.
rj=RD+(nz[...,0]-.5)*.5; Rm=1-sm(3.1,3.5,rj); Rm=np.maximum(Rm,1-sm(19.3,19.8,np.hypot(X,Z)))
for x,z,y,a,b in [(66,52,0,24,20)]: Rm=np.maximum(Rm,(1-sm(0,.6,np.maximum(abs(X-x)-a,0)+np.maximum(abs(Z-z)-b,0)))*(nz[...,1]>.22))
Gm=np.clip((1-sm(3.4,6.4,RD+(nz[...,1]-.5)*4))*.9,0,1); Gm=np.maximum(Gm,np.clip((nz[...,2]-.66)*5,0,.8)); dp=np.hypot(X-pond[0],(Z-pond[1])*1.2); Gm=np.maximum(Gm,(1-sm(24,31,dp+(nz[...,0]-.5)*6)))
rg=(abs(X+58)<15)&(Z<68)&(Z>14); Gm=np.maximum(Gm,rg*(.55+.4*nz[...,0]))
Bm=(1-sm(.07,.16,abs(RD-2.7)))*(np.hypot(X,Z)>20.5); Bm=np.maximum(Bm,1-sm(.08,.18,abs(np.hypot(X,Z)-18.6))); Bm=np.maximum(Bm,1-sm(.08,.18,abs(np.hypot(X,Z)-10.8)))
# paved strip beside the main street and round the plaza (alpha), worn paths in the grass
Pm=np.zeros((M,M)); SD=np.full((M,M),1e9)
for a,b in (((0,18),(0,98)),((0,-40),(0,-18)),((-18,0),(-48,-3.8))): SD=np.minimum(SD,segd(a,b))
Pm=(1-sm(5.3,5.5,SD))*(1-Rm); Pm=np.maximum(Pm,(1-sm(23.2,23.6,np.hypot(X,Z)))*(1-Rm))
TR=np.full((M,M),1e9)
for t_ in ([(5,34),(18,40),(30,56)],[(-5,52),(-20,48),(-42,40)],[(-88,-60),(-70,-30)],[(98,-30),(112,-52),(116,-66)],[(116,-110),(104,-122),(60,-126)],[(100,95),(88,80)],[(-108,50),(-112,84),(-110,100)]):
    for a,b in zip(t_,t_[1:]): TR=np.minimum(TR,segd(a,b))
Gm=np.maximum(Gm,(1-sm(.7,1.7,TR+(nz[...,0]-.5)*1.6))*.95); Gm=Gm*(1-Pm)
Image.fromarray((np.stack([Rm,Gm,Bm*Rm,Pm],-1).clip(0,1)*255).astype('uint8')).save(f'{MAP}/splat.png')
# props
random.seed(5); pr=[]
def put(n,x,z,yaw=0,y=None,s=1.0,tint=None): pr.append([n,round(x,2),round(hat(x,z) if y is None else y,3),round(z,2),round(yaw,1),round(s,3),tint or ''])
CY=-.6; cs=['d8462f','2f7fd0','e0a526','35a35a','c9ced6','7a4bd0']
yard=[('container',52,40,0,0),('container',52,40,0,1),('container',58.6,40,0,0),('container_open',68,40,0,0),('container',75,43,90,0),('container',75,43,90,1),('container',50,50,90,0),('container_open',58,51,90,0),('container',64,49,0,0),('container',64,52,0,0),('container',64,49,0,1),('container',78,56,0,0),('container',78,59,0,0),('container',78,56,0,1),('container',54,62,0,0),('container_open',62,63,0,0),('container',69,62,90,0),('container',69,62,90,1),('container',84,46,90,0)]
for i,(n,x,z,a,l) in enumerate(yard): put(n,x,z,a,CY+l*2.61,1,cs[(i*5+l)%6])
for x,z in ((60.5,44),(71,50),(55,56),(73,60),(82,51),(66.2,45),(48,58)): put('crate',x,z,random.uniform(0,90),CY)
put('crate',60.9,45.6,12,CY); put('crate',61.1,44.2,40,CY+1.41)
for i in range(8): a=i*math.pi/4+.39; put('cover_wall' if i%2 else 'barrier',math.cos(a)*14.5,math.sin(a)*14.5,-math.degrees(a)+90,0)
for x,z,a in ((-6,-36,0),(6,-36,0),(-16,-40,30),(16,-40,-30),(-46,-14,80),(-48,8,100),(34,-14,20),(44,4,70),(20,40,0),(-30,20,60),(6,82,0),(-6,90,0),(96,0,90),(-104,24,90),(-60,-54,30),(60,-60,-20),(16,60,90),(40,74,0)): put('barrier' if (x+z)%4 else 'cover_wall',x,z,a)
for a in range(4): t=a*math.pi/2+.785; put('street_lamp',math.cos(t)*17.4,math.sin(t)*17.4,-math.degrees(t)+180,0)
for x,z,a in ((4.4,34,180),(-4.4,56,0),(4.4,78,180),(-4.4,98,0),(-34,-6.5,90),(-90,-34,0),(90,-28,180),(92,44,180),(-104,70,0),(-36,-60,90),(44,-62,90),(48,108,-90)): put('street_lamp',x,z,a)
clear=[(x,z,a+3,b+3) for x,z,y,a,b in pads]
def ok(x,z,m): 
    if abs(x)>136 or abs(z)>136: return False
    if any(abs(x-c[0])<c[2]+m and abs(z-c[1])<c[3]+m for c in clear): return False
    if math.hypot(x-pond[0],(z-pond[1])*1.2)<30: return False
    return min(math.hypot(x-(a[0]+t*(b[0]-a[0])),z-(a[1]+t*(b[1]-a[1]))) for r in roads for a,b in zip(r,r[1:]) for t in [i/12 for i in range(13)])>5.5+m
T=[]
def scatter(names,n,md,m,smin,smax,clus=False):
    c=0;t=0
    while c<n and t<40000:
        t+=1; x,z=random.uniform(-136,136),random.uniform(-136,136)
        if clus and noise.noise(V((x*.03,z*.03,1.7)))<-.05: continue
        if not ok(x,z,m) or any(math.hypot(x-a,z-b)<md for a,b in T): continue
        T.append((x,z)); s=random.uniform(smin,smax); put(random.choice(names),x,z,random.uniform(0,360),hat(x,z)-(.05 if names[0]!='rock_a' else .25*s),s); c+=1
# designed places first, so scattered nature keeps clear of them
def spot(n,x,z,yaw=0,y=None,s=1.0): put(n,x,z,yaw,y,s); T.append((x,z))
for z in (22,44,56,68,90): spot('bench',5.0,z,-90); spot('bench',-5.0,z+5,90) if z not in (22,) else None
for x,z,a in ((4.9,41,-60),(-5.0,70,30),(-23,-6,100),(20,-10,-20),(-22,-51,60),(88,74,-140),(-98,-36,80)): spot('sign_post',x,z,a)
for x,z,a in ((-5.4,20.5,35),(17.5,-52,-30),(-17,-46.5,25),(22,58,150)): spot('holo_board',x,z,a)
for a in range(8): t=a*math.pi/4; spot('planter_box',math.cos(t)*18.2,math.sin(t)*18.2,-math.degrees(t)+90,0) if a not in (0,2,4,6) else None
for a in range(16): t=a*math.pi/8+.2; put('bollard',math.cos(t)*19.6,math.sin(t)*19.6,0,0)
for x,z,a,y in ((-79,-20,10,1.0),(-65,11,80,1.0),(44,-60,0,None),(20,72,0,None)): spot('power_unit',x,z,a,y)
for x,z,a,y in ((80,40.5,20,CY),(48.5,57,80,CY),(-80,-22,0,None)): spot('pipe_stack',x,z,a,y)
for x,z in ((57,46.5),(57.7,46.1),(57.2,45.7),(72.5,47),(73.2,47.3),(81,57),(-61,10),(-61.6,10.5)): put('barrel',x,z,random.uniform(0,90),CY if x>0 else 1.0)
for x,z,a in ((-17,33,0),(-17,43,0),(-46,28,90)): spot('drill_rig',x,z,a,.2 if x>-20 else None)
for x,z,a,y in ((3.2,20.4,20,None),(-9.5,39.5,120,None),(36,57,180,None)): spot('terminal',x,z,a,y)
# footbridge over the pond
by=max(hat(116,-88-19),hat(116,-88+19))+.12
for i in (-1,0,1): put('bridge',116,-88+i*12,0,by)
T+= [(116,z) for z in range(-112,-60,4)]
# kerbs along the paved main street and the plaza approach
def kerbline(p,q,off):
    a=V((p[0],0,p[1])); b=V((q[0],0,q[1])); d=(b-a).normalized(); n=V((-d.z,0,d.x)); L=(b-a).length
    for i in range(int(L//2)):
        for sd in (-1,1): c=a+d*(i*2+1)+n*sd*off; put('kerb',c.x,c.z,math.degrees(math.atan2(-d.z,d.x)),hat(c.x,c.z)-.01)
kerbline((0,21),(0,98),3.55); kerbline((0,-38),(0,-21),3.55); kerbline((-21,0),(-48,-3.8),3.55)
for x,z,a in ((-118,-60,20),(-122,-52,70),(-70,-112,40),(-104,-116,10),(128,60,30),(124,72,80),(118,120,0),(-128,120,50),(-100,128,10),(40,-138,0),(20,-134,60),(130,-128,30),(70,-120,20)): spot('cliff_a' if (x+z)%8 else 'cliff_b',x,z,a,hat(x,z)-1.0,random.uniform(.85,1.35))
scatter(['tree_pine'],58,4.2,1.5,.75,1.35,True)
scatter(['tree_a','tree_b','tree_a','tree_c'],110,5.0,1.5,.8,1.25,True); scatter(['rock_a','rock_b','rock_c','rock_a'],70,3.2,.5,.6,1.5); scatter(['bush'],150,2.0,-1.5,.8,1.6,True)
for i in range(26): a=i/26*6.283; r=28+random.uniform(-2,3); x,z=pond[0]+math.cos(a)*r,pond[1]+math.sin(a)*r/1.2; put(random.choice(['rock_a','rock_c','bush']),x,z,random.uniform(0,360),None,random.uniform(.5,1.1))
for i in range(-7,8):
    for x,z in ((i*20,-143),(i*20,143),(-143,i*20),(143,i*20)): 
        if [x,z] not in [[q[1],q[3]] for q in pr if q[0]=='fence_post']: put('fence_post',x,z)
tg=[[-66,56,0],[-60,50,0],[-54,42,0],[-48,34,0],[-68,30,0],[-58,20,0],[-9,9,0],[10,-9.5,0],[60,57,0],[-8,-34,0]]; targets=[{'p':[x,round(hat(x,z),3),z]} for x,z,_ in tg]
targets[7]['p'][1]=0.; targets[6]['p'][1]=0.
mv=[[[-70,38],[-46,38]],[[-70,25],[-46,25]],[[-12,-26],[12,-26]],[[56,46],[72,46]],[[24,8],[24,-10]]]
moving=[{'a':[a[0],round(hat(*a),3),a[1]],'b':[b[0],round(hat(*b),3),b[1]]} for a,b in mv]
put('grapple_tower_a',26,24,0,.2); put('grapple_tower_b',37,31,30,.2)
for a_ in range(6): t_=a_*math.pi/3; put('cover_wall',-28+math.cos(t_)*8.6,38+math.sin(t_)*8.6,-math.degrees(t_)+90,.2) if a_ not in (0,) else None
for x_ in (-49,): put('cover_wall',x_,-98,90,2.0)
json.dump({'size':S,'n':N,'heights':[round(float(v),3) for v in H.ravel()],'buildings':[[n,x,y,z,a] for n,x,z,y,a,_ in B],'props':pr,'targets':targets,'moving':moving,'spawns':[[0,hat(0,30)+.1,30],[6,hat(6,34)+.1,34],[-6,hat(-6,34)+.1,34]],'pond':[pond[0],-2.6,pond[1],34],'colliders':COL},open(f'{MAP}/layout.json','w'),separators=(',',':'))
print('LAYOUT',H.min(),H.max(),len(pr),'props')
