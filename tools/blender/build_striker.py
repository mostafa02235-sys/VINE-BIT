"""Builds the STRIKER hero (outfit, hair, gloves, sneakers, textures, animation set).
Inputs: CC0 Quaternius Universal Base Character + Universal Animation Library 1/2.
Run: python3 build_striker.py <cc0_assets_dir> <out.glb> [preview_dir]"""
import bpy, bmesh, sys, math, random
import numpy as np
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree
SRC, OUT = sys.argv[1].rstrip('/')+'/', sys.argv[2]
random.seed(7)
TEX = 2048
C = bpy.context

bpy.ops.wm.read_factory_settings(use_empty=True)
def load(f):
    b=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=SRC+f+'.glb')
    n=[o for o in bpy.data.objects if o not in b]
    for o in list(n):
        if o.name.startswith('Icosphere'): n.remove(o); bpy.data.objects.remove(o)
    return n
base=load('characters/Superhero_Male')
arm=next(o for o in base if o.type=='ARMATURE'); arm.name='Armature'
body=bpy.data.objects['SuperHero_Male']; brows=bpy.data.objects['Eyebrows']; eyes=bpy.data.objects['Eyes']
hairset=load('hair/Hair_Buzzed'); cap=next(o for o in hairset if o.type=='MESH')
VG=[g.name for g in body.vertex_groups]; VI={n:i for i,n in enumerate(VG)}
bones={b.name:b.head_local.copy() for b in arm.data.bones}

PART={k:i for i,k in enumerate(['shirt','jacket','jrib','collar','panel','pants','pocket','knee','shoe','sole','lace','glove','gring','core'])}

def new_bm(smooth=0):
    bm=bmesh.new(); bm.from_mesh(body.data)
    bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5)
    for _ in range(smooth): bmesh.ops.smooth_vert(bm,verts=bm.verts,factor=0.5,use_axis_x=True,use_axis_y=True,use_axis_z=True)
    bm.normal_update(); bm.faces.layers.int.new('part'); return bm
def cut(bm,co,no,filt=None,clear=True):
    if filt:
        fs=[f for f in bm.faces if filt(f.calc_center_median())]
        geom=list({v for f in fs for v in f.verts})+list({e for f in fs for e in f.edges})+fs
    else: geom=bm.verts[:]+bm.edges[:]+bm.faces[:]
    bmesh.ops.bisect_plane(bm,geom=geom,plane_co=co,plane_no=no,clear_outer=clear,dist=1e-5)
def drop(bm,fn):
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if fn(f.calc_center_median())],context='FACES')
def setpart(bm,name,fs=None):
    l=bm.faces.layers.int['part']
    for f in (fs or bm.faces): f[l]=PART[name]
def offset(bm,fn):
    bm.normal_update(); d=[(v,v.normal.copy()*fn(v.co)) for v in bm.verts]
    for v,o in d: v.co+=o
    bm.normal_update()
def bedges(bm,fn): return [e for e in bm.edges if e.is_boundary and fn((e.verts[0].co+e.verts[1].co)/2)]
def extrude(bm,edges,mv,part=None):
    r=bmesh.ops.extrude_edge_only(bm,edges=edges)['geom']
    vs=[g for g in r if isinstance(g,bmesh.types.BMVert)]; fs=[g for g in r if isinstance(g,bmesh.types.BMFace)]
    for v in vs: v.co=mv(v.co.copy())
    if part: setpart(bm,part,fs)
    vs=set(vs); return [g for g in r if isinstance(g,bmesh.types.BMEdge) and g.verts[0] in vs and g.verts[1] in vs]
def panel(bm,planes,filt,h,part,bev=0.006):
    """Raised, bevelled panel cut out of the surface by planes (normals point out of the panel)."""
    for co,no in planes: cut(bm,co,no,filt,False)
    ins=lambda c: filt(c) and all((c-Vector(co)).dot(Vector(no))<0 for co,no in planes)
    fs=[f for f in bm.faces if ins(f.calc_center_median())]
    if not fs: print('EMPTY PANEL',part); return
    setpart(bm,part,fs)
    r=bmesh.ops.extrude_face_region(bm,geom=fs)['geom']
    bmesh.ops.delete(bm,geom=fs,context='FACES_ONLY')
    bm.normal_update()
    nf=[g for g in r if isinstance(g,bmesh.types.BMFace)]; vs=[g for g in r if isinstance(g,bmesh.types.BMVert)]
    ns={v:sum((f.normal for f in v.link_faces if f in set(nf)),Vector()).normalized() for v in vs}
    for v in vs: v.co+=ns[v]*h
    bm.normal_update()
    bmesh.ops.inset_region(bm,faces=nf,thickness=bev,depth=bev*0.45,use_even_offset=True)
    setpart(bm,part,[f for f in bm.faces if any(v in set(vs) for v in f.verts)])
def to_obj(bm,name):
    bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4])
    for f in bm.faces: f.smooth=True
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o=bpy.data.objects.new(name,me); C.scene.collection.objects.link(o)
    for n in VG: o.vertex_groups.new(name=n)
    return o
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(max(0,min(1,(x-a)/(b-a))))
V=Vector
NP=V((0,0.02,1.523)); NN=V((0,-0.40,0.916))   # neck plane
objs=[]

# ---------- skin (head + neck only) ----------
bm=new_bm(); cut(bm,NP-V((0,0,0.075)),-NN); drop(bm,lambda c:abs(c.x)>0.15)
skin=to_obj(bm,'Skin'); skin.data.materials.append(body.data.materials[0])

# ---------- shirt ----------
bm=new_bm(3); cut(bm,(0,0,0.93),(0,0,-1)); cut(bm,(.17,0,0),(1,0,0)); cut(bm,(-.17,0,0),(-1,0,0)); cut(bm,(0,0.03,0),(0,1,0))
cut(bm,NP+V((0,0,0.004)),NN); offset(bm,lambda c:0.007); setpart(bm,'shirt')
e=bedges(bm,lambda c:(c-NP).dot(NN)>-0.012)
e=extrude(bm,e,lambda c:c+V((0,-0.002,0.012)),'shirt'); extrude(bm,e,lambda c:c+V((0,0.008,-0.002)),'shirt')
objs.append(to_obj(bm,'Shirt'))

# ---------- jacket ----------
bm=new_bm(12)
cut(bm,(0,0,0.985),(0,0,-1)); cut(bm,(0.672,0,0),(1,0,0)); cut(bm,(-0.672,0,0),(-1,0,0)); cut(bm,NP-V((0,0,0.004)),NN)
def jo(c):
    ax=abs(c.x)
    if ax<0.23:
        z=c.z; t=0.030+0.016*ss(1.24,1.08,z)-0.016*ss(1.04,0.985,z)
        t-=0.012*ss(1.38,1.5,z)
        return t+0.004*noise.noise(c*14)
    t=0.024+0.010*ss(.44,.60,ax)-0.016*ss(.625,.672,ax)
    fold=0.0045*math.sin(ax*95+c.z*18)*(math.exp(-((ax-.47)/.06)**2)+0.8*math.exp(-((ax-.61)/.04)**2))
    return t+fold+0.003*noise.noise(c*16)
offset(bm,jo); setpart(bm,'jacket')
fr=lambda c:c.y<0.0 and abs(c.x)<0.16
a0,z0,a1,z1=0.016,0.98,0.078,1.50
for s in (1,-1): cut(bm,(s*a0,0,z0),V((s*(z1-z0),0,-(a1-a0))).normalized(),fr,False)
drop(bm,lambda c:c.y<0.0 and abs(c.x)<a0+(a1-a0)*(c.z-z0)/(z1-z0)-1e-4)
isfront=lambda c:c.y<0.01 and abs(abs(c.x)-(a0+(a1-a0)*(c.z-z0)/(z1-z0)))<0.004
# hem rib
e=bedges(bm,lambda c:c.z<0.992 and abs(c.x)<.3)
cen=V((0,0.02,0))
def scl(k,dz): return lambda c:V((c.x*k,cen.y+(c.y-cen.y)*k,c.z+dz))
for k,dz in ((1.035,-0.006),(1.02,-0.022),(1.0,-0.024),(0.95,-0.004),(0.93,0.03)): e=extrude(bm,e,scl(k,dz),'jrib')
# cuffs
for s in (1,-1):
    e=bedges(bm,lambda c:c.x*s>0.668); cc=V((0,0.066,1.456))
    for k,dx in ((1.12,0.002),(1.12,0.020),(1.05,0.006),(0.86,0.0),(0.82,-0.02)):
        e=extrude(bm,e,lambda c:V((c.x+s*dx,cc.y+(c.y-cc.y)*k,cc.z+(c.z-cc.z)*k)) ,'jrib')
# collar (stand-up, flaring)
e=bedges(bm,lambda c:(c-NP).dot(NN)>-0.03 and abs(c.x)<.2 and not isfront(c))
def col(k,up): return lambda c:V((c.x*k,0.02+(c.y-0.02)*k,c.z))+NN*up
for k,up in ((0.985,0.014),(1.0,0.022),(1.05,0.022),(1.06,0.006),(0.95,0.0),(0.90,-0.03),(0.88,-0.03)): e=extrude(bm,e,col(k,up),'collar')
# front edge thickness
e=bedges(bm,lambda c:c.y<0.02 and abs(c.x)<0.12 and c.z>0.93 and c.z<1.6)
e=extrude(bm,e,lambda c:c+V((-0.004 if c.x>0 else 0.004,0.006,0)))
extrude(bm,e,lambda c:c+V((0.006 if c.x>0 else -0.006,0.012,0)))
bm.normal_update()
# raised shoulder armour + chest pocket + back plate
for s in (1,-1):
    f=lambda c:c.x*s>0.18 and c.x*s<0.36 and c.z>1.44
    panel(bm,[((s*.215,0,0),(-s,0,0)),((s*.325,0,0),(s,0,0)),((0,.015,0),(0,-1,0)),((0,.128,0),(0,1,0)),((0,0,1.468),(0,0,-1))],f,0.012,'panel',0.007)
panel(bm,[((.055,0,0),V((1,0,.25)).normalized()),((-.055,0,0),V((-1,0,.25)).normalized()),((0,0,1.10),(0,0,-1)),((0,0,1.19),(0,0,1))],lambda c:c.y>0.05 and c.z>1.05 and c.z<1.24 and abs(c.x)<.12,0.010,'panel',0.007)
objs.append(to_obj(bm,'Jacket'))

# ---------- pants ----------
bm=new_bm(10); cut(bm,(0,0,1.03),(0,0,1)); cut(bm,(0,0,0.165),(0,0,-1)); drop(bm,lambda c:abs(c.x)>.3)
def po(c):
    z=c.z; t=0.014+0.013*ss(.95,.8,z)*ss(.52,.62,z)+0.022*ss(.42,.30,z)*ss(.165,.22,z)+0.006*ss(.5,.42,z)
    t+=0.004*math.sin(z*85+c.y*20)*(math.exp(-((z-.24)/.05)**2)+.7*math.exp(-((z-.47)/.04)**2)+.6*math.exp(-((z-.86)/.04)**2))
    return t+0.003*noise.noise(c*15)
sx={v:(1 if v.co.x>0 else -1) for v in bm.verts if v.co.z<0.86 and abs(v.co.x)>1e-4}
offset(bm,po)
for v,s in sx.items():
    if v.co.x*s<0.004: v.co.x=0.004*s
setpart(bm,'pants')
for s in (1,-1):
    e=bedges(bm,lambda c:c.z<0.18 and c.x*s>0); q=V((s*.114,.085,0))
    for k,dz in ((1.05,-0.004),(1.05,-0.018),(1.0,-0.02),(.88,-0.002),(.85,0.02)):
        e=extrude(bm,e,lambda c:V((q.x+(c.x-q.x)*k,q.y+(c.y-q.y)*k,c.z+dz)),'jrib')
    side=lambda c:c.x*s>0.15 and .55<c.z<.86
    panel(bm,[((0,0,.62),(0,0,-1)),((0,0,.765),(0,0,1)),((0,-.03,0),(0,-1,0)),((0,.085,0),(0,1,0)),((s*.165,0,0),(-s,0,0))],side,0.014,'pocket',0.007)
    kn=lambda c:c.x*s>0.02 and c.y<0.02 and .4<c.z<.7
    panel(bm,[((0,0,.475),(0,0,-1)),((0,0,.60),(0,0,1)),((s*.06,0,0),V((-s,0,-.12)).normalized()),((s*.168,0,0),V((s,0,-.12)).normalized()),((0,0.0,0),(0,1,0))],kn,0.013,'knee',0.008)
objs.append(to_obj(bm,'Pants'))

# ---------- gloves ----------
bm=new_bm(0); drop(bm,lambda c:abs(c.x)<.6)
for s in (1,-1): cut(bm,(s*.682,0,0),(-s,0,0),lambda c:c.x*s>.5)
offset(bm,lambda c:0.0045+0.004*ss(.73,.69,abs(c.x))); setpart(bm,'glove')
for s in (1,-1):
    f=lambda c:c.x*s>.7 and c.x*s<.86 and c.z>1.45
    panel(bm,[((s*.745,0,0),(-s,0,0)),((s*.80,0,0),(s,0,0)),((0,.035,0),(0,-1,0)),((0,.092,0),(0,1,0)),((0,0,1.462),(0,0,-1))],f,0.005,'gring',0.004)
objs.append(to_obj(bm,'Gloves'))

# ---------- parametric parts ----------
def loft(rings,part,weights,closed=True,caps=(True,True)):
    bm=bmesh.new(); pl=bm.faces.layers.int.new('part'); dl=bm.verts.layers.deform.verify()
    R=[]
    for r in rings:
        row=[]
        for p in r:
            v=bm.verts.new(p)
            for n,w in weights(V(p)).items():
                if w>0.001: v[dl][VI[n]]=w
            row.append(v)
        R.append(row)
    N=len(R[0])
    for a,b in zip(R,R[1:]):
        for i in range(N if closed else N-1):
            f=bm.faces.new((a[i],a[(i+1)%N],b[(i+1)%N],b[i])); f[pl]=PART[part] if isinstance(part,str) else PART[part(f.calc_center_median())]
    for flag,row,rev in ((caps[0],R[0],True),(caps[1],R[-1],False)):
        if flag:
            f=bm.faces.new(row[::-1] if rev else row); f[pl]=PART[part] if isinstance(part,str) else PART[part(f.calc_center_median())]
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    return bm
def foot_w(s):
    S='_l' if s>0 else '_r'
    def w(p):
        b=ss(-.03,-.085,p.y)*ss(.09,.06,p.z); c=ss(.10,.17,p.z)
        return {'ball'+S:b*(1-c),'foot'+S:(1-b)*(1-c),'calf'+S:c}
    return w
def outline(s,z,front,back,wid,n=26):
    r=[]; L=(back-front)/2; cy=(back+front)/2
    for i in range(n):
        a=2*math.pi*i/n; ca,sa=math.cos(a),math.sin(a)
        ey=math.copysign(abs(ca)**0.82,ca); ex=math.copysign(abs(sa)**0.82,sa)
        y=cy-ey*L; t=(back-y)/(back-front+1e-6)
        hw=wid*(0.80+0.30*ss(.35,.78,t)-0.10*ss(.85,1,t))
        toe=0.012*ss(.3,1,t)*ss(.12,.05,z)
        r.append((s*(0.114+toe)+s*ex*hw*(1.04 if ex>0 else 1),y,z+ (0.010*ss(.80,1.0,t)*ss(.05,0.0,z))))
    return r
for s in (1,-1):
    sole=[(0.0,-.150,.142,.046),(0.004,-.160,.150,.052),(0.018,-.163,.152,.054),(0.020,-.160,.149,.051),(0.024,-.160,.149,.051),(0.026,-.163,.153,.054),(0.042,-.160,.150,.053),(0.045,-.150,.142,.046)]
    objs.append(to_obj(loft([outline(s,*q) for q in sole],'sole',foot_w(s)),'Sole'))
    up=[(0.040,-.152,.144,.047),(0.054,-.150,.144,.0475),(0.066,-.138,.143,.0465),(0.077,-.112,.142,.0455),(0.088,-.076,.142,.0445),(0.099,-.045,.142,.0435),(0.111,-.020,.143,.0425),(0.124,-.006,.145,.0425),(0.140,.003,.147,.043),(0.156,.007,.150,.0445),(0.163,.008,.150,.0445),(0.164,.016,.143,.039),(0.140,.022,.136,.034)]
    objs.append(to_obj(loft([outline(s,*q) for q in up],'shoe',foot_w(s),caps=(False,False)),'Shoe'))
    # laces: arcs across the instep
    for k in range(5):
        z=.074+.0145*k; y=[-.112,-.078,-.047,-.022,-.008][k]; rings=[]
        for j in range(9):
            u=-1+2*j/8; cx=s*.120+u*.026; cz=z+.0125-.016*u*u; cy=y+.004+.012*u*u
            rings.append([(cx,cy+.0045*math.cos(a),cz+.0032*math.sin(a)) for a in [2*math.pi*m/6 for m in range(6)]])
        objs.append(to_obj(loft(rings,'lace',foot_w(s)),'Lace'))
    # tongue / heel tab
    r=[[(s*.114+dx,.004+ty+dy,.150+tz) for dx,dy in ((-.024,.006),(-.018,-.004),(0,-.008),(.018,-.004),(.024,.006),(0,.004))] for ty,tz in ((.006,0),(-.002,.016),(-.008,.034),(-.004,.040))]
    objs.append(to_obj(loft(r,'lace',foot_w(s)),'Tongue'))
    # wrist energy ring
    S='_l' if s>0 else '_r'; rings=[]
    for i in range(29):
        a=2*math.pi*i/28; cy,cz=.066,1.456
        rings.append([(s*(.700+.009*math.cos(b)),cy+(.041+.006*math.sin(b))*math.cos(a),cz+(.036+.006*math.sin(b))*math.sin(a)) for b in [2*math.pi*m/6 for m in range(6)]])
    objs.append(to_obj(loft(rings,'gring',lambda p:{'hand'+S:.5,'lowerarm'+S:.5},caps=(False,False)),'WristRing'))
    # orb core on the back of the hand
    rings=[]
    for i in range(6):
        t=i/5*math.pi/2; r=.0135*math.cos(t)
        rings.append([(s*.773+r*math.cos(a),.063+r*math.sin(a),1.4765+.010*math.sin(t)) for a in [2*math.pi*m/14 for m in range(14)]])
    objs.append(to_obj(loft(rings[:-1],'core',lambda p:{'hand'+S:1.0}),'Core'))

# ---------- hair: scalp cap + sculpted messy locks ----------
hb=bmesh.new(); hb.from_mesh(cap.data); bmesh.ops.remove_doubles(hb,verts=hb.verts,dist=1e-5); hb.normal_update()
for v in hb.verts: v.co+=v.normal*0.003
bvh=BVHTree.FromBMesh(hb)
hairline=[(v.co.copy(),v.normal.copy()) for v in hb.verts if v.normal.z>-0.5]
hl=bmesh.new(); hdl=hl.verts.layers.deform.verify(); H=VI['Head']
def lock(root,nrm,flow,L,w,lift,curl,seg=6):
    side=flow.cross(nrm).normalized(); p=root-nrm*0.004; d=(flow+nrm*lift).normalized(); prev=None
    for i in range(seg+1):
        t=i/seg; ww=w*(math.sin(min(1,t*2.2+.35)*math.pi/2))*(1-t**2.6)+0.0004; th=ww*.42
        up=side.cross(d).normalized()
        ring=[hl.verts.new(p+o) for o in (side*ww,up*th*1.2,-side*ww,-up*th*.7)]
        for v in ring: v[hdl][H]=1.0
        if prev:
            for k in range(4): hl.faces.new((prev[k],prev[(k+1)%4],ring[(k+1)%4],ring[k]))
        prev=ring; p=p+d*(L/seg)
        d=(d-nrm*(lift*.55+.10)*(1.6/seg)+side*curl/seg+V((0,0,-.30/seg))).normalized()
        hit=bvh.find_nearest(p)
        if hit[0] is not None:
            q=(p-hit[0]).dot(hit[1])
            if q<0.004: p=hit[0]+hit[1]*0.004
    hl.faces.new(prev)
crown=V((0.012,0.055,1.83))
def flow_at(c,n):
    f=(c-crown); f=f-n*f.dot(n); return f.normalized() if f.length>1e-4 else V((0,-1,0))
seeds=[]; tries=0
while len(seeds)<125 and tries<6000:
    tries+=1; c,n=random.choice(hairline)
    if c.z<1.665 or n.length<.5: continue
    if any((c-q).length<0.0135 for q,_ in seeds): continue
    seeds.append((c,n))
seeds.sort(key=lambda s:s[0].z)
for c,n in seeds:
    f=flow_at(c,n); f=(f+V((random.uniform(-.45,.45),random.uniform(-.3,.3),random.uniform(-.1,.3)))).normalized()
    f=(f-n*f.dot(n)).normalized()
    front=ss(-.03,-.075,c.y)*ss(1.70,1.76,c.z); top=ss(1.76,1.80,c.z); low=ss(1.74,1.69,c.z)
    if front>.3: f=(f+V((.55,-.35,.25))).normalized(); f=(f-n*f.dot(n)).normalized()
    L=.052+.026*top+.022*front-.024*low+random.uniform(-.008,.016)
    lock(c,n,f,L,.0125+.0035*top+random.uniform(-.002,.003)-.004*low,.42+.55*top+.45*front-.28*low+random.uniform(-.12,.25),random.uniform(-.7,.7))
# signature forelock
for x,dx,L,cu in ((-.012,.45,.088,.5),(.014,.75,.080,.7),(.034,.95,.070,.4),(-.034,-.25,.072,-.5),(-.052,-.65,.060,-.6),(.0,.1,.076,-.3)):
    h=bvh.ray_cast(V((x,-.3,1.795)),V((0,1,-.10)).normalized())
    if h[0] is not None: lock(h[0],h[1],(V((dx,-.55,.30))-h[1]*V((dx,-.55,.30)).dot(h[1])).normalized(),L,.0145,1.05,cu,7)
bmesh.ops.recalc_face_normals(hl,faces=hl.faces)
hb.faces.layers.int.new('part'); hl.faces.layers.int.new('part')
hair=to_obj(hl,'Locks'); capo=to_obj(hb,'Cap')
for g in list(capo.data.vertices): capo.vertex_groups[H].add([g.index],1.0,'REPLACE')

def join(lst,name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in lst: o.select_set(True)
    C.view_layer.objects.active=lst[0]; bpy.ops.object.join(); lst[0].name=name; lst[0].data.name=name; return lst[0]
def mat(name,**k):
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    for a,v in k.items(): b.inputs[a.replace('_',' ')].default_value=v
    m.use_backface_culling=False; return m

# ---------- outfit atlas ----------
outfit=join(objs,'Outfit'); me=outfit.data
for l in list(me.uv_layers): me.uv_layers.remove(l)
me.uv_layers.new(name='UVMap')
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(62),island_margin=0.0025,area_weight=0.3)
bpy.ops.uv.pack_islands(margin=0.0025,rotate=True); bpy.ops.object.mode_set(mode='OBJECT')
me.calc_loop_triangles()
nv=len(me.vertices); co=np.empty(nv*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
no=np.empty(nv*3); me.vertices.foreach_get('normal',no); no=no.reshape(-1,3)
nt=len(me.loop_triangles); tl=np.empty(nt*3,int); me.loop_triangles.foreach_get('loops',tl); tl=tl.reshape(-1,3)
tv=np.empty(nt*3,int); me.loop_triangles.foreach_get('vertices',tv); tv=tv.reshape(-1,3)
tp=np.empty(nt,int); me.loop_triangles.foreach_get('polygon_index',tp)
part=np.empty(len(me.polygons),int); me.attributes['part'].data.foreach_get('value',part)
uv=np.empty(len(me.loops)*2); me.uv_layers[0].data.foreach_get('uv',uv); uv=uv.reshape(-1,2)
P=np.zeros((TEX,TEX,3)); N=np.zeros((TEX,TEX,3)); K=-np.ones((TEX,TEX),int)
for t in range(nt):
    q=uv[tl[t]]*TEX; x0,y0=np.floor(q.min(0)-1.5).astype(int); x1,y1=np.ceil(q.max(0)+1.5).astype(int)
    x0,y0=max(x0,0),max(y0,0); x1,y1=min(x1,TEX-1),min(y1,TEX-1)
    if x1<x0 or y1<y0: continue
    X,Y=np.meshgrid(np.arange(x0,x1+1)+.5,np.arange(y0,y1+1)+.5)
    (ax,ay),(bx,by),(cx,cy)=q; d=(by-cy)*(ax-cx)+(cx-bx)*(ay-cy)
    if abs(d)<1e-9: continue
    a=((by-cy)*(X-cx)+(cx-bx)*(Y-cy))/d; b=((cy-ay)*(X-cx)+(ax-cx)*(Y-cy))/d; c=1-a-b
    e=1.3/ (math.sqrt(abs(d))+1e-6); m=(a>=-e)&(b>=-e)&(c>=-e); inside=(a>=0)&(b>=0)&(c>=0)
    sub=K[y0:y1+1,x0:x1+1]; m&=(inside|(sub<0))
    w=np.stack([a,b,c],-1)[m]
    P[y0:y1+1,x0:x1+1][m]=w@co[tv[t]]; N[y0:y1+1,x0:x1+1][m]=w@no[tv[t]]; sub[m]=part[tp[t]]
M=K>=0; p=P[M]; n=N[M]; k=K[M]; x,y,z=p.T; ax=abs(x)
col=np.zeros((len(k),3)); emi=np.zeros((len(k),3)); rgh=np.full(len(k),.8); met=np.zeros(len(k))
BLK=np.array([.105,.105,.12]); RED=np.array([.80,.055,.07]); DRED=np.array([.45,.03,.05]); WHT=np.array([.90,.90,.92]); GRY=np.array([.20,.20,.225]); GLOW=np.array([1.0,.16,.07])
AA=.0009
def band(d,w): return np.clip((w-np.abs(d))/AA,0,1)[:,None]
def step(d): return np.clip(d/AA,0,1)[:,None]
def put(mask,c,e=None,r=None,mt=None):
    global col,emi
    col[:]=col*(1-mask)+np.asarray(c)*mask
    emi[:]=emi*(1-mask)+(np.asarray(e) if e is not None else 0)*mask
    if r is not None: rgh[:]=rgh*(1-mask[:,0])+r*mask[:,0]
    if mt is not None: met[:]=met*(1-mask[:,0])+mt*mask[:,0]
def is_(*a): return np.isin(k,[PART[q] for q in a]).astype(float)[:,None]
weave=(np.sin(x*2600)*np.sin(z*2600)+np.sin(y*2600)*np.sin(z*2600))[:,None]*.5
put(is_('shirt'),[.17,.17,.19]); put(is_('jacket'),BLK,r=.55)
T=is_('jacket')*(ax<.225)[:,None]; A=is_('jacket')*(ax>=.225)[:,None]
F=(n[:,1]<0)[:,None]; Bk=(n[:,1]>=0)[:,None]
ch=z-(1.265+.62*ax)
put(T*F*step(ch)*step(.105-ch),RED,r=.5); put(T*F*band(ch+.010,.0035),WHT); put(T*F*band(ch-.052,.0022),[1,.35,.2],GLOW*1.2)
put(T*F*step(ch-.115),GRY*.75,r=.6)
chb=z-(1.36+.45*ax); put(T*Bk*step(chb),RED,r=.5); put(T*Bk*band(chb+.010,.0035),WHT)
# side panels, seams
sd=is_('jacket')*(ax<.21)[:,None]*(np.abs(n[:,0])>.80)[:,None]*step(1.24-z); put(sd,DRED)
put(T*band(z-1.045,.0014),BLK*.4); put(is_('jacket')*band(ax-.222,.0018),BLK*.35)
# billiard-inspired back emblem: ring, white disc, vine-V
r=np.hypot(x,z-1.285); em=T*Bk
put(em*step(.070-r),BLK*.7); put(em*band(r-.064,.005),RED,GLOW*.55); put(em*step(.048-r),WHT)
vv=np.abs(ax-(z-1.255)*.42); put(em*step(.044-r)*step(.0062-vv)*step(z-1.254)*step(1.316-z),RED*.9)
# sleeves
cy=.068; put(A*(n[:,2]>.15)[:,None]*band(y-cy,.024),RED,r=.5); put(A*(n[:,2]>.1)[:,None]*band(np.abs(y-cy)-.029,.0024),WHT)
put(A*band(ax-.60,.012),RED); put(A*band(np.abs(ax-.60)-.017,.0022),WHT); put(A*band(ax-.36,.0014),BLK*.4)
rib=(np.sin(np.where(ax>.5,np.arctan2(z-1.456,y-.066)*70,np.arctan2(y-.03,np.where(z<.3,ax-.114,x))*110)))[:,None]
put(is_('jrib'),GRY*.62); col+=is_('jrib')*rib*.028
put(is_('jrib')*band(np.where(ax>.5,ax-.688,np.where(z>.5,z-.962,z-.150)),.0045),RED)
put(is_('collar'),BLK*1.1); cd=(p-np.array(NP))@np.array(NN); put(is_('collar')*step(cd-.034),RED); 
fe=np.where((y<.03)&(ax<.13),np.abs(ax-(.016+.062*(z-.98)/.52)),1.0); put(is_('jacket')*step(.0055-fe),[.55,.56,.6],r=.35,mt=.8)
put(is_('panel'),[.15,.15,.17],r=.38,mt=.35)
put(is_('panel')*(ax>.2)[:,None]*(ax<.4)[:,None]*band(y-.071,.007),RED,GLOW*.8)
put(is_('panel')*(ax<.1)[:,None]*band(z-1.145,.005),RED,GLOW*.9); put(is_('panel')*(ax>.4)[:,None],DRED)
# pants
TAC=np.array([.19,.195,.225]); put(is_('pants'),TAC,r=.85)
put(is_('pants')*(np.abs(n[:,0])>.6)[:,None]*(ax>.12)[:,None]*band(y-.035,.0055),RED); put(is_('pants')*(np.abs(n[:,0])>.5)[:,None]*(ax>.12)[:,None]*band(np.abs(y-.035)-.0105,.0013),TAC*.45)
put(is_('pants')*band(z-.40,.0014),TAC*.4); put(is_('pants')*band(z-.795,.011),BLK*.8); put(is_('pants')*(n[:,1]<-.3)[:,None]*band(ax-.114,.0011)*step(.46-z),TAC*.5)
put(is_('pocket'),TAC*.72,r=.8); put(is_('pocket')*band(z-.735,.0016),TAC*.3); put(is_('pocket')*band(z-.72,.006)*band(y-.03,.012),RED)
put(is_('knee'),BLK*.95,r=.4,mt=.2); put(is_('knee')*band(np.abs(z-.54+.35*np.abs(ax-.114)),.0045),RED,GLOW*.5)
# sneakers
put(is_('shoe'),BLK*1.05,r=.5); toe=y+.092+.25*(z-.05); put(is_('shoe')*step(-toe),WHT*.92); put(is_('shoe')*band(toe,.0022),BLK*.4)
sw=(z-.050)-(.55*(y+.03)); put(is_('shoe')*(np.abs(n[:,0])>.45)[:,None]*step(y+.055)*step(.105-y)*band(sw-.012+.10*y,.010),RED)
put(is_('shoe')*step(y-.112),RED); put(is_('shoe')*band(y-.112,.0018),WHT); put(is_('shoe')*step(z-.148),GRY*.7)
put(is_('sole'),WHT*.95,r=.6); put(is_('sole')*step(.019-z),RED*.85); put(is_('sole')*step(y-.10)*band(z-.034,.0045),[1,.35,.2],GLOW*1.3)
put(is_('lace'),WHT*.95); put(is_('lace')*step(z-.170),RED)
# gloves
put(is_('glove'),BLK*.85,r=.45); G=is_('glove')
put(G*step(.722-ax),RED*.8); put(G*band(ax-.722,.0018),WHT)
for fn in ('index','middle','ring','pinky'):
    a0,b0=bones[fn+'_01_l'],bones[fn+'_03_l']; yy=a0.y+(b0.y-a0.y)*np.clip((ax-a0.x)/(b0.x-a0.x),-.2,1.6)
    put(G*(n[:,2]>.2)[:,None]*band(y-yy,.0024)*step(ax-(a0.x+.004)),[1,.35,.2],GLOW*1.6)
    for bn in ('_02_l','_03_l'): put(G*(n[:,2]>-.2)[:,None]*band(ax-bones[fn+bn].x,.0022)*step(.012-np.abs(y-yy)),RED*.8)
rp=np.hypot(ax-.772,y-.062); put(G*(n[:,2]<-.3)[:,None]*band(rp-.017,.0035),[1,.35,.2],GLOW*1.8); put(G*(n[:,2]<-.3)[:,None]*step(.009-rp),[1,.5,.3],GLOW*2)
put(is_('gring'),[.22,.22,.25],r=.3,mt=.7); wr=np.hypot(y-.066,z-1.456); put(is_('gring')*step(.712-ax)*band(ax-.700,.004),[1,.4,.25],GLOW*2)
put(is_('core'),[1,.45,.3],GLOW*2.2,r=.2)
# large-scale cloth variation
var=(np.sin(x*41+z*23)*np.sin(z*37-y*29)+.6*np.sin(x*87-z*61)*np.sin(y*73+z*49))[:,None]
cloth=is_('jacket','pants','shirt','pocket'); col*=1+cloth*(.07*var+.05*weave)
col=np.clip(col,0,1)
# ambient occlusion
def newimg(name,s,srgb=True):
    i=bpy.data.images.new(name,s,s); i.colorspace_settings.name='sRGB' if srgb else 'Non-Color'; return i
s=C.scene; s.render.engine='CYCLES'; s.cycles.samples=48
om=mat('OutfitBake'); me.materials.clear(); me.materials.append(om)
aoi=newimg('ao',1024,False); nd=om.node_tree.nodes.new('ShaderNodeTexImage'); nd.image=aoi; om.node_tree.nodes.active=nd
for o in bpy.data.objects:
    if o.type=='MESH' and o in (body,cap): o.hide_render=True
w=bpy.data.worlds.new('w'); s.world=w; w.light_settings.distance=0.12
bpy.ops.object.select_all(action='DESELECT'); outfit.select_set(True); C.view_layer.objects.active=outfit
ao=np.ones((TEX,TEX))
try:
    bpy.ops.object.bake(type='AO',margin=6)
    a=np.array(aoi.pixels[:]).reshape(1024,1024,4)[...,0]; ao=np.repeat(np.repeat(a,2,0),2,1)
    ao=(ao+np.roll(ao,1,0)+np.roll(ao,-1,0)+np.roll(ao,1,1)+np.roll(ao,-1,1))/5
except Exception as ex: print('AO bake failed',ex)
ALB=np.zeros((TEX,TEX,3)); ALB[...]=BLK; ALB[M]=col*(.42+.58*np.clip(ao[M]*1.15,0,1))[:,None]
EM=np.zeros((TEX,TEX,3)); EM[M]=np.clip(emi/2.2,0,1); OR=np.ones((TEX,TEX,3)); OR[M]=np.stack([np.clip(ao[M],0,1),rgh,met],-1)
def save(name,arr,srgb,down=1):
    if down>1: h=TEX//down; arr=arr.reshape(h,down,h,down,3).mean((1,3))
    i=newimg(name,arr.shape[0],srgb); i.pixels=np.concatenate([arr,np.ones(arr.shape[:2]+(1,))],-1).ravel().astype('f'); i.file_format='PNG'; i.pack(); return i
ia,ie,io=save('striker_outfit_albedo',ALB,True),save('striker_outfit_emission',EM,True,2),save('striker_outfit_orm',OR,False,2)
fm=mat('StrikerOutfit'); t=fm.node_tree; b=t.nodes['Principled BSDF']
def tex(i): q=t.nodes.new('ShaderNodeTexImage'); q.image=i; return q
t.links.new(tex(ia).outputs[0],b.inputs['Base Color']); t.links.new(tex(ie).outputs[0],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=2.2
sp=t.nodes.new('ShaderNodeSeparateColor'); t.links.new(tex(io).outputs[0],sp.inputs[0]); t.links.new(sp.outputs[1],b.inputs['Roughness']); t.links.new(sp.outputs[2],b.inputs['Metallic'])
me.materials.clear(); me.materials.append(fm)

# ---------- hair / eyes / skin materials ----------
hm=mat('StrikerHair',Base_Color=(.018,.013,.018,1),Roughness=.42)
for o in (hair,capo,brows): o.data.materials.clear(); o.data.materials.append(hm)
hair=join([hair,capo,brows],'Hair')
for a in list(hair.data.attributes):
    if a.name=='part': hair.data.attributes.remove(a)
for im in bpy.data.images:
    if im.name.startswith('T_Eye'):     # recolour iris to ember red
        q=np.array(im.pixels[:]).reshape(-1,4); mx=q[:,:3].max(1); mn=q[:,:3].min(1); sat=(mx-mn)/(mx+1e-5); mk=np.clip((sat-.25)*5,0,1)[:,None]
        q[:,:3]=q[:,:3]*(1-mk)+np.stack([np.clip(mx*1.9,0,1),mx*.35,mx*.16],-1)*mk; im.pixels=q.ravel().astype('f'); im.pack()
if 'part' in skin.data.attributes: skin.data.attributes.remove(skin.data.attributes['part'])
outfit.data.attributes.remove(outfit.data.attributes['part'])
for o in (body,cap): bpy.data.objects.remove(o)
for o in hairset:
    try:
        if o.type=='ARMATURE': bpy.data.objects.remove(o)
    except ReferenceError: pass
for o,nm in ((skin,'Skin'),(hair,'Hair'),(eyes,'Eyes'),(outfit,'Outfit')):
    o.name=nm; o.parent=arm; o.matrix_parent_inverse.identity(); o.matrix_world=Matrix()
    for m in list(o.modifiers): o.modifiers.remove(m)
    md=o.modifiers.new('Armature','ARMATURE'); md.object=arm
    # clean weights: limit to 4 + normalise
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); C.view_layer.objects.active=o
    bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL',limit=4); bpy.ops.object.vertex_group_normalize_all(group_select_mode='ALL',lock_active=False)
    o.data.calc_loop_triangles(); print('MESH',nm,len(o.data.vertices),'verts',len(o.data.loop_triangles),'tris')

# ---------- first-person arms (sleeves + gloves only) ----------
fpa=outfit.copy(); fpa.data=outfit.data.copy(); C.scene.collection.objects.link(fpa); fpa.name='FPArms'; fpa.data.name='FPArms'
b_=bmesh.new(); b_.from_mesh(fpa.data); bmesh.ops.delete(b_,geom=[f for f in b_.faces if abs(f.calc_center_median().x)<0.30],context='FACES'); b_.to_mesh(fpa.data); b_.free()
print('MESH FPArms',len(fpa.data.polygons))

# ---------- animations ----------
WANT={'UAL1':{'Idle_Loop':'Idle','Walk_Loop':'Walk','Jog_Fwd_Loop':'Run','Sprint_Loop':'Sprint','Jump_Start':'Jump','Jump_Loop':'Fall','Jump_Land':'Land','Crouch_Idle_Loop':'CrouchIdle','Crouch_Fwd_Loop':'CrouchWalk','Spell_Simple_Idle_Loop':'AimIdle','Spell_Simple_Shoot':'Attack','Spell_Simple_Enter':'Recharge','Hit_Chest':'Hit','Death01':'Eliminated','Punch_Cross':'PunchCross','Dance_Loop':'Dance','Roll':'Roll'},
      'UAL2':{'Idle_FoldArms_Loop':'IdleFoldArms','OverhandThrow':'Throw','Yes':'IdleYes','Melee_Hook':'Hook'}}
if arm.animation_data is None: arm.animation_data_create()
arm.animation_data.action=None
keep=[]
for lib,mp in WANT.items():
    before=set(bpy.data.actions); n0=load('animations/'+lib)
    for o in n0: bpy.data.objects.remove(o)
    for a in [a for a in bpy.data.actions if a not in before]:
        bn=a.name.split('.')[0]
        if bn in mp: a.name=mp[bn]; keep.append(a)
        else: bpy.data.actions.remove(a)
for a in bpy.data.actions[:]:
    if a not in keep: bpy.data.actions.remove(a)
for a in keep:
    tr=arm.animation_data.nla_tracks.new(); tr.name=a.name; st=tr.strips.new(a.name,int(a.frame_range[0]),a); st.name=a.name
    if hasattr(st,'action_slot') and a.slots: st.action_slot=a.slots[0]
    tr.mute=True
print('ACTIONS',len(keep),sorted(a.name for a in keep))
if len(sys.argv)>3:
    bpy.ops.wm.save_as_mainfile(filepath=sys.argv[3]+'/striker.blend')
for o in bpy.data.objects: o.select_set(o in (arm,skin,hair,eyes,outfit,fpa))
for tr in arm.animation_data.nla_tracks: tr.mute=False
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB',use_selection=True,export_animation_mode='NLA_TRACKS',export_yup=True,export_image_format='AUTO',export_optimize_animation_size=True,export_skins=True,export_influence_nb=4)
print('DONE')
