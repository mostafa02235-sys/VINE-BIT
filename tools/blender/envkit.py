"""Small hard-surface modelling kit. Coordinates are Godot-style: x right, y up, z towards the camera."""
import bpy,bmesh,math,json,os
from mathutils import Vector as V, Matrix, noise
class Kit:
    def __init__(s,name,uv=0.25): s.name=name; s.uv=uv; s.parts=[]; s.cols=[]; s.mats=[]
    def _mi(s,m):
        if m not in s.mats: s.mats.append(m)
        return s.mats.index(m)
    def add(s,bm,mat,xf=None,smooth=False,uv=None):
        """bm is in Godot coords; material index stored, cube-projected UVs in metres."""
        if xf is not None: bm.transform(xf)
        bm.normal_update(); mi=s._mi(mat); u=bm.loops.layers.uv.verify(); k=uv or s.uv
        if uv!=-1:
            for f in bm.faces:
                n=f.normal; a=max(range(3),key=lambda i:abs(n[i]))
                for l in f.loops:
                    p=l.vert.co; l[u].uv=((p.z if n.x<0 else -p.z)*k,p.y*k) if a==0 else ((p.x*k,p.z*k) if a==1 else ((p.x if n.z>0 else -p.x)*k,p.y*k))
        for f in bm.faces: f.material_index=mi; f.smooth=smooth
        me=bpy.data.meshes.new('t'); bm.to_mesh(me); bm.free(); s.parts.append(me)
    def col(s,c,sz,rot=(0,0,0)): s.cols.append([*[round(x,3) for x in c],*[round(x,3) for x in sz],*[round(x,2) for x in rot]])
    def box(s,x0,x1,y0,y1,z0,z1,mat,bev=.04,col=True,rot=None,seg=2):
        bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); sz=(x1-x0,y1-y0,z1-z0); c=((x0+x1)/2,(y0+y1)/2,(z0+z1)/2)
        for v in bm.verts: v.co=V((v.co.x*sz[0],v.co.y*sz[1],v.co.z*sz[2]))
        b=min(bev,min(sz)*.45)
        if b>0: bmesh.ops.bevel(bm,geom=bm.edges[:],offset=b,segments=seg,profile=.6,affect='EDGES')
        m=Matrix.Translation(c)
        if rot: m=m@Matrix.Rotation(math.radians(rot[1]),4,'Y')@Matrix.Rotation(math.radians(rot[0]),4,'X')@Matrix.Rotation(math.radians(rot[2]),4,'Z')
        s.add(bm,mat,m); 
        if col: s.col(c,sz,rot or (0,0,0))
    def tube(s,pts,r,mat,n=10,caps=True,uv=None):
        bm=bmesh.new(); R=[]; pts=[V(p) for p in pts]; rr=r if isinstance(r,(list,tuple)) else [r]*len(pts); a=None
        for i,p in enumerate(pts):
            d=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized(); a=(d.cross(V((0,1,0)) if abs(d.y)<.95 else V((1,0,0))) if a is None else a-d*a.dot(d)).normalized(); b=d.cross(a)
            R.append([bm.verts.new(p+a*math.cos(t)*rr[i]+b*math.sin(t)*rr[i]) for t in [2*math.pi*k/n for k in range(n)]])
        for A,B in zip(R,R[1:]):
            for k in range(n): bm.faces.new((A[k],A[(k+1)%n],B[(k+1)%n],B[k]))
        if caps: bm.faces.new(R[0][::-1]); bm.faces.new(R[-1])
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces); s.add(bm,mat,None,True,uv)
    def lathe(s,prof,mat,c=(0,0,0),n=32,axis='Y',uv=None,smooth=True):
        """prof: [(radius,height)]"""
        bm=bmesh.new(); R=[]
        for r,h in prof: R.append([bm.verts.new((r*math.cos(t),h,r*math.sin(t))) for t in [2*math.pi*k/n for k in range(n)]] if r>1e-4 else [bm.verts.new((0,h,0))])
        for A,B in zip(R,R[1:]):
            for k in range(n):
                q=[A[k%len(A)],A[(k+1)%len(A)],B[(k+1)%len(B)],B[k%len(B)]]; w=[]
                for v in q:
                    if v not in w: w.append(v)
                if len(w)>2: bm.faces.new(w)
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces); m=Matrix.Translation(c)
        if axis=='Z': m=m@Matrix.Rotation(math.pi/2,4,'X')
        if axis=='X': m=m@Matrix.Rotation(-math.pi/2,4,'Z')
        s.add(bm,mat,m,smooth,uv)
    def torus(s,c,R,r,mat,n=40,m=8,axis='Y',arc=1.0):
        P=[]; 
        for i in range(n+1):
            a=2*math.pi*arc*i/n; q=V((R*math.cos(a),0,R*math.sin(a))) if axis=='Y' else (V((R*math.cos(a),R*math.sin(a),0)) if axis=='Z' else V((0,R*math.cos(a),R*math.sin(a))))
            P.append(V(c)+q)
        s.tube(P,r,mat,m,arc<1)
    def wall(s,ax,at,a0,a1,y0,y1,th,mat,ops=(),trim='metal_dark',glass=True):
        """Wall along axis 'x' (constant z=at) or 'z' with openings (a,b,ya,yb,kind) kind: 'door'|'win'."""
        def bx(a,b,ya,yb,m,bev=0,t=th,col=True,off=0):
            if b-a<.01 or yb-ya<.01: return
            if ax=='x': s.box(a,b,ya,yb,at-t/2+off,at+t/2+off,m,bev,col)
            else: s.box(at-t/2+off,at+t/2+off,ya,yb,a,b,m,bev,col)
        cur=a0
        for a,b,ya,yb,k in sorted(ops):
            bx(cur,a,y0,y1,mat); bx(a,b,y0,ya,mat); bx(a,b,yb,y1,mat); cur=b; T=th+.12
            for q in ((a-.09,a+.03),(b-.03,b+.09)): bx(q[0],q[1],ya-(.0 if k=='door' else .09),yb+.09,trim,.02,T,False)
            bx(a-.09,b+.09,yb-.03,yb+.12,trim,.02,T,False)
            if k=='win':
                bx(a-.09,b+.09,ya-.12,ya+.03,trim,.02,T+.08,False)
                if glass:
                    bx(a,b,ya,yb,'glass',0,.05); nm=max(1,round((b-a)/1.6))
                    for i in range(1,nm): q=a+(b-a)*i/nm; bx(q-.03,q+.03,ya,yb,trim,.01,.1,False)
        bx(cur,a1,y0,y1,mat)
    def stairs(s,x,z,y0,y1,w,run,d,mat='concrete',rail=True):
        """d: direction of ascent 'x+','x-','z+','z-'; (x,z) = centre of the bottom edge."""
        n=max(2,round((y1-y0)/.18)); H=y1-y0; dx,dz={'x+':(1,0),'x-':(-1,0),'z+':(0,1),'z-':(0,-1)}[d]
        for i in range(n):
            a,b=run*i/n,run*(i+1)/n; top=y0+H*(i+1)/n; bot=max(y0,top-.55)
            if dx: xs=sorted((x+dx*a,x+dx*b)); s.box(xs[0],xs[1]+.02,bot,top,z-w/2,z+w/2,mat,.015,False,seg=1)
            else: zs=sorted((z+dz*a,z+dz*b)); s.box(x-w/2,x+w/2,bot,top,zs[0],zs[1]+.02,mat,.015,False,seg=1)
        L=math.hypot(run,H); ang=math.degrees(math.atan2(H,run)); t=.3; mx,mz=x+dx*run/2,z+dz*run/2; my=(y0+y1)/2
        ca,sa=math.cos(math.radians(ang)),math.sin(math.radians(ang)); c=(mx+dx*sa*t/2,my-ca*t/2+.04,mz+dz*sa*t/2)
        if dx: s.col(c,(L,t,w),(0,0,ang*dx))
        else: s.col(c,(w,t,L),(-ang*dz,0,0))
        if rail:
            for q in (-1,1):
                o=q*(w/2-.05); P=[(x+(o if dz else 0),y0+1.0,z+(o if dx else 0)),(x+dx*run+(o if dz else 0),y1+1.0,z+dz*run+(o if dx else 0))]
                s.tube(P,.035,'metal_dark',8)
                for k in range(0,5): t2=k/4; p=V(P[0]).lerp(V(P[1]),t2); s.tube([p-V((0,1.0,0)),p],.025,'metal_dark',6)
                if dx: s.col((mx,my+.5,z+o),(L,1.0,.08),(0,0,ang*dx))
                else: s.col((x+o,my+.5,mz),(.08,1.0,L),(-ang*dz,0,0))
    def rail(s,p0,p1,y,h=1.05,glow=False):
        a,b=V((p0[0],y,p0[1])),V((p1[0],y,p1[1])); L=(b-a).length; n=max(1,round(L/2)); up=V((0,h,0))
        s.tube([a+up,b+up],.04,'metal_dark',8); s.tube([a+up*.5,b+up*.5],.02,'glow_green' if glow else 'metal_dark',6)
        for i in range(n+1): p=a.lerp(b,i/n); s.tube([p,p+up],.03,'metal_dark',6)
        c=(a+b)/2+up/2; s.col(c,(L,h,.08),(0,math.degrees(math.atan2(-(b-a).z,(b-a).x)),0))
    def finish(s,outdir,smooth_angle=35):
        bm=bmesh.new()
        me=bpy.data.meshes.new(s.name)
        for p in s.parts: bm.from_mesh(p)
        for v in bm.verts: v.co=V((v.co.x,-v.co.z,v.co.y))
        bm.normal_update(); bm.to_mesh(me); bm.free()
        for m in s.mats: me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        o=bpy.data.objects.new(s.name,me); bpy.context.scene.collection.objects.link(o)
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth_angle))
        bpy.ops.export_scene.gltf(filepath=f'{outdir}/{s.name}.glb',export_format='GLB',use_selection=True,export_apply=True,export_yup=True,export_materials='EXPORT',export_animations=False)
        me.calc_loop_triangles(); print('KIT',s.name,len(me.loop_triangles),'tris',len(s.cols),'colliders',s.mats); bpy.data.objects.remove(o)
        return s.cols
