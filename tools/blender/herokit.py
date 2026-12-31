"""Shared hero construction kit: clothing cut from the CC0 body, lofted armour, position-painted
textures, authored poses and export. Used by build_heroes.py."""
import bpy, bmesh, math, random
import numpy as np
from mathutils import Vector as V, Matrix, Quaternion, noise
from mathutils.bvhtree import BVHTree
C = bpy.context
ss = lambda a, b, x: (lambda t: t*t*(3-2*t))(max(0, min(1, (x-a)/(b-a))))
PARTS = ['shirt','suit','rib','collar','panel','plate','pants','boot','sole','glove','gaunt','ring','core','hood','cloth','strap','helm','weapon','blade','trim','quiver','skirt','grip','extra']
PART = {k: i for i, k in enumerate(PARTS)}

class Hero:
    def __init__(s, src, female, seed=1, tex=2048):
        s.src, s.female, s.tex = src.rstrip('/')+'/', female, tex; random.seed(seed)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        base = s.load('characters/Superhero_'+('Female' if female else 'Male'))
        s.arm = next(o for o in base if o.type == 'ARMATURE'); s.arm.name = 'Armature'
        s.body = next(o for o in base if o.type == 'MESH' and 'uper' in o.name); s.brows = bpy.data.objects['Eyebrows']; s.eyes = bpy.data.objects['Eyes']
        s.VG = [g.name for g in s.body.vertex_groups]; s.VI = {n: i for i, n in enumerate(s.VG)}
        s.B = {b.name: b.head_local.copy() for b in s.arm.data.bones}; s.outfit = []; s.fp = []; s.extra_objs = []
        s.bvh = None
    def load(s, f):
        b = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=s.src+f+'.glb'); n = [o for o in bpy.data.objects if o not in b]
        for o in list(n):
            if o.name.startswith('Icosphere'): n.remove(o); bpy.data.objects.remove(o)
        return n
    # ---- cloth cut from the body
    def bm(s, smooth=0):
        bm = bmesh.new(); bm.from_mesh(s.body.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        for _ in range(smooth): bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        bm.normal_update(); bm.faces.layers.int.new('part'); return bm
    def cut(s, bm, co, no, filt=None, clear=True):
        if filt:
            fs = [f for f in bm.faces if filt(f.calc_center_median())]; geom = list({v for f in fs for v in f.verts})+list({e for f in fs for e in f.edges})+fs
        else: geom = bm.verts[:]+bm.edges[:]+bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=no, clear_outer=clear, dist=1e-5)
    def drop(s, bm, fn): bmesh.ops.delete(bm, geom=[f for f in bm.faces if fn(f.calc_center_median())], context='FACES')
    def setpart(s, bm, n, fs=None):
        l = bm.faces.layers.int['part']
        for f in (fs or bm.faces): f[l] = PART[n]
    def offset(s, bm, fn):
        bm.normal_update(); d = [(v, v.normal.copy()*fn(v.co)) for v in bm.verts]
        for v, o in d: v.co += o
        bm.normal_update()
    def bedges(s, bm, fn): return [e for e in bm.edges if e.is_boundary and fn((e.verts[0].co+e.verts[1].co)/2)]
    def extrude(s, bm, edges, mv, part=None):
        r = bmesh.ops.extrude_edge_only(bm, edges=edges)['geom']; vs = [g for g in r if isinstance(g, bmesh.types.BMVert)]
        for v in vs: v.co = mv(v.co.copy())
        if part: s.setpart(bm, part, [g for g in r if isinstance(g, bmesh.types.BMFace)])
        vs = set(vs); return [g for g in r if isinstance(g, bmesh.types.BMEdge) and g.verts[0] in vs and g.verts[1] in vs]
    def panel(s, bm, planes, filt, h, part, bev=.006):
        zs = [co[2] for co, no in planes if abs(no[2]) > .8]; mid = sum(zs)/len(zs) if zs else 0   # tilted side planes pivot at the panel's own height
        planes = [(V((co[0], co[1], mid)) if co[2] == 0 and abs(no[2]) < .8 else V(co), V(no)) for co, no in planes]
        for co, no in planes: s.cut(bm, co, no, filt, False)
        fs = [f for f in bm.faces if filt(f.calc_center_median()) and all((f.calc_center_median()-V(co)).dot(V(no)) < 0 for co, no in planes)]
        if not fs: print('EMPTY PANEL', part, planes[0]); return
        s.setpart(bm, part, fs); r = bmesh.ops.extrude_face_region(bm, geom=fs)['geom']; bmesh.ops.delete(bm, geom=fs, context='FACES_ONLY'); bm.normal_update()
        nf = [g for g in r if isinstance(g, bmesh.types.BMFace)]; vs = [g for g in r if isinstance(g, bmesh.types.BMVert)]; sf = set(nf)
        ns = {v: sum((f.normal for f in v.link_faces if f in sf), V()).normalized() for v in vs}
        for v in vs: v.co += ns[v]*h
        bm.normal_update(); bmesh.ops.inset_region(bm, faces=nf, thickness=bev, depth=bev*.45, use_even_offset=False)
        sv = set(vs); s.setpart(bm, part, [f for f in bm.faces if any(v in sv for v in f.verts)])
    def obj(s, bm, name, outfit=True):
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        for f in bm.faces: f.smooth = True
        me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(name, me); C.scene.collection.objects.link(o)
        for n in s.VG: o.vertex_groups.new(name=n)
        if outfit: s.outfit.append(o)
        return o
    # ---- lofts. weights: dict or fn(point)->dict
    def loft(s, rings, part, w, closed=True, caps=(True, True), name='Loft', bevel=0, outfit=True):
        bm = bmesh.new(); pl = bm.faces.layers.int.new('part'); dl = bm.verts.layers.deform.verify(); R = []
        wf = w if callable(w) else (lambda p: w); pf = part if callable(part) else (lambda c: part)
        for r in rings:
            row = []
            for p in r:
                v = bm.verts.new(p)
                for n, x in wf(V(p)).items():
                    if x > .001: v[dl][s.VI[n]] = x
                row.append(v)
            R.append(row)
        N = len(R[0]); mk = lambda vs: bm.faces.new(vs)
        for a, b in zip(R, R[1:]):
            for i in range(N if closed else N-1): mk((a[i], a[(i+1) % N], b[(i+1) % N], b[i]))
        if caps[0]: mk(R[0][::-1])
        if caps[1]: mk(R[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel: bmesh.ops.bevel(bm, geom=[e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > .6], offset=bevel, segments=2, profile=.6, affect='EDGES')
        for f in bm.faces: f[pl] = PART[pf(f.calc_center_median())]
        return s.obj(bm, name, outfit)
    def ring_x(s, side, prof, part, w, n=20, square=1.0, **k):
        """prof: (x, ry, rz, cy, cz) sections along the arm."""
        f = lambda c: math.copysign(abs(c)**square, c)
        return s.loft([[(side*x, cy+ry*f(math.cos(2*math.pi*i/n)), cz+rz*f(math.sin(2*math.pi*i/n))) for i in range(n)] for x, ry, rz, cy, cz in prof], part, w, **k)
    def ring_z(s, prof, part, w, n=24, square=1.0, **k):
        """prof: (z, rx, ry, cx, cy)"""
        f = lambda c: math.copysign(abs(c)**square, c)
        return s.loft([[(cx+rx*f(math.cos(2*math.pi*i/n)), cy+ry*f(math.sin(2*math.pi*i/n)), z) for i in range(n)] for z, rx, ry, cx, cy in prof], part, w, **k)
    def tube(s, pts, r, part, w, n=8, flat=1.0, **k):
        pts = [V(p) for p in pts]; rr = r if isinstance(r, (list, tuple)) else [r]*len(pts); a = None; R = []
        for i, p in enumerate(pts):
            d = (pts[min(i+1, len(pts)-1)]-pts[max(i-1, 0)]).normalized(); a = (d.orthogonal() if a is None else a-d*a.dot(d)).normalized(); b = d.cross(a)
            R.append([p+a*math.cos(t)*rr[i]+b*math.sin(t)*rr[i]*flat for t in [2*math.pi*j/n for j in range(n)]])
        return s.loft(R, part, w, **k)
    def box(s, c, sz, part, w, bevel=.006, rot=None, **k):
        x, y, z = [q/2 for q in sz]; m = rot.to_matrix() if rot else Matrix.Identity(3); c = V(c)
        return s.loft([[c+m@V(p) for p in ((-x, -y, q), (x, -y, q), (x, y, q), (-x, y, q))] for q in (-z, z)], part, w, bevel=bevel, **k)
    def shell(s, c, r, part, w, a0=-20, a1=90, n=18, m=8, tilt=0, squash=1.0, **k):
        """Dome armour plate (pauldron): ellipsoid cap opened downwards, with an inner lip."""
        R = []; q = Quaternion((0, 1, 0), math.radians(tilt)); c = V(c)
        rows = [(a0+(a1-a0)*i/m, 1.0) for i in range(m)]; rows = [(a0, .90)]+rows
        for a, kf in rows:
            a = math.radians(a); R.append([c+q@V((r[0]*kf*math.cos(a)*math.cos(t), r[1]*kf*math.cos(a)*math.sin(t), r[2]*kf*math.sin(a))) for t in [2*math.pi*j/n for j in range(n)]])
        return s.loft(R, part, w, caps=(False, True), **k)
    # ---- feet
    def foot_w(s, sd):
        S = '_l' if sd > 0 else '_r'; by = s.B['ball_l'].y
        def w(p):
            b = ss(by+.025, by-.03, p.y)*ss(.09, .06, p.z); c = ss(.10, .17, p.z); return {'ball'+S: b*(1-c), 'foot'+S: (1-b)*(1-c), 'calf'+S: c}
        return w
    def boots(s, top=.34, sole=.045, wid=1.0, shaft=.062, flare=.008, chunky=1.0):
        fx = s.B['foot_l'].x; dy = s.B['foot_l'].y-.088; L = .97 if s.female else 1.0
        def ol(sd, z, f, b, w, n=26):
            r = []; f = f*L+dy; b = b*L+dy; H = (b-f)/2; cy = (b+f)/2
            for i in range(n):
                a = 2*math.pi*i/n; ca, sa = math.cos(a), math.sin(a); ey = math.copysign(abs(ca)**.82, ca); ex = math.copysign(abs(sa)**.82, sa); y = cy-ey*H; t = (b-y)/(b-f)
                hw = w*wid*(.80+.30*ss(.35, .78, t)-.10*ss(.85, 1, t)); toe = .012*ss(.3, 1, t)*ss(.12, .05, z)
                r.append((sd*(fx+toe)+sd*ex*hw*(1.04 if ex > 0 else 1), y, z+.010*ss(.8, 1, t)*ss(.05, 0, z)))
            return r
        for sd in (1, -1):
            c = chunky; w = s.foot_w(sd)
            s.loft([ol(sd, *q) for q in ((0, -.150, .142, .046*c), (.004, -.160, .150, .052*c), (sole*.4, -.163, .152, .054*c), (sole*.45, -.158, .147, .050*c), (sole*.55, -.158, .147, .050*c), (sole*.6, -.163, .153, .054*c), (sole*.93, -.160, .150, .053*c), (sole, -.150, .142, .046*c))], 'sole', w, name='Sole')
            z0 = sole-.004
            up = [(z0, -.152, .144, .047), (z0+.016, -.150, .144, .0475), (z0+.030, -.138, .143, .0465), (z0+.042, -.112, .142, .0455), (z0+.054, -.078, .142, .0445), (z0+.066, -.048, .142, .0435), (z0+.080, -.022, .143, .043), (z0+.096, -.006, .146, .0435)]
            R = [ol(sd, *q) for q in up]; n = 26
            m = 7
            for i in range(m+1):
                t = i/m; z = z0+.115+(top-z0-.115)*t; rr = shaft*(.80+.34*ss(.0, .75, t)); cy = s.B['foot_l'].y-.012+.012*math.sin(t*3)
                if i == m: rr += flare
                R.append([(sd*fx+sd*math.copysign(abs(math.sin(a))**.95, math.sin(a))*rr, cy-math.cos(a)*rr*1.08, z) for a in [2*math.pi*j/n for j in range(n)]])
            R.append([(sd*fx+(x-sd*fx)*.86, cy+(y-cy)*.86, z-.004) for x, y, z in R[-1]]); R.append([(sd*fx+(x-sd*fx)*.94, cy+(y-cy)*.94, z-.04) for x, y, z in R[-1]])
            s.loft(R, 'boot', w, caps=(False, False), name='Boot')
    # ---- hair
    def scalp(s, f='Hair_Buzzed'):
        o = next(o for o in s.load('hair/'+f) if o.type == 'MESH'); hb = bmesh.new(); hb.from_mesh(o.data); bmesh.ops.remove_doubles(hb, verts=hb.verts, dist=1e-5); hb.normal_update()
        for v in hb.verts: v.co += v.normal*.003
        s.bvh = BVHTree.FromBMesh(hb); s.scalp_pts = [(v.co.copy(), v.normal.copy()) for v in hb.verts if v.normal.z > -.5]; return hb
    def lock(s, bm, root, nrm, flow, L, w, lift, curl, seg=6, grav=.30):
        dl = bm.verts.layers.deform.verify(); H = s.VI['Head']; side = flow.cross(nrm).normalized(); p = root-nrm*.004; d = (flow+nrm*lift).normalized(); prev = None
        for i in range(seg+1):
            t = i/seg; ww = w*(math.sin(min(1, t*2.2+.35)*math.pi/2))*(1-t**2.6)+.0004; up = side.cross(d).normalized(); ring = [bm.verts.new(p+o) for o in (side*ww, up*ww*.5, -side*ww, -up*ww*.3)]
            for v in ring: v[dl][H] = 1.0
            if prev:
                for k in range(4): bm.faces.new((prev[k], prev[(k+1) % 4], ring[(k+1) % 4], ring[k]))
            prev = ring; p = p+d*(L/seg); d = (d-nrm*(lift*.55+.1)*(1.6/seg)+side*curl/seg+V((0, 0, -grav/seg))).normalized()
            h = s.bvh.find_nearest(p)
            if h[0] is not None and (p-h[0]).dot(h[1]) < .004: p = h[0]+h[1]*.004
        bm.faces.new(prev)
    def join(s, lst, name):
        bpy.ops.object.select_all(action='DESELECT')
        for o in lst: o.select_set(True)
        C.view_layer.objects.active = lst[0]
        if len(lst) > 1: bpy.ops.object.join()
        lst[0].name = name; lst[0].data.name = name; return lst[0]
    def mat(s, name, **k):
        m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
        for a, v in k.items(): b.inputs[a.replace('_', ' ')].default_value = v
        m.use_backface_culling = False; return m
    # ---- atlas painting: paint(P) gets rest-pose positions/normals for every texel
    def bake(s, prefix, paint, glow, base=(.1, .1, .12)):
        o = s.join(s.outfit, 'Outfit'); me = o.data; T = s.tex
        for l in list(me.uv_layers): me.uv_layers.remove(l)
        me.uv_layers.new(name='UVMap'); C.view_layer.objects.active = o; o.select_set(True)
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=.0025, area_weight=.3); bpy.ops.uv.pack_islands(margin=.0025, rotate=True); bpy.ops.object.mode_set(mode='OBJECT')
        me.calc_loop_triangles(); g = lambda seq, a, n, t=float: (lambda q: (seq.foreach_get(a, q), q)[1])(np.empty(n, t))
        nv, nt = len(me.vertices), len(me.loop_triangles); co = g(me.vertices, 'co', nv*3).reshape(-1, 3); no = g(me.vertices, 'normal', nv*3).reshape(-1, 3)
        tl = g(me.loop_triangles, 'loops', nt*3, int).reshape(-1, 3); tv = g(me.loop_triangles, 'vertices', nt*3, int).reshape(-1, 3); tp = g(me.loop_triangles, 'polygon_index', nt, int)
        part = g(me.attributes['part'].data, 'value', len(me.polygons), int); uv = g(me.uv_layers[0].data, 'uv', len(me.loops)*2).reshape(-1, 2)
        P = np.zeros((T, T, 3)); N = np.zeros((T, T, 3)); K = -np.ones((T, T), int)
        for t in range(nt):
            q = uv[tl[t]]*T; x0, y0 = np.floor(q.min(0)-1.5).astype(int); x1, y1 = np.ceil(q.max(0)+1.5).astype(int); x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, T-1), min(y1, T-1)
            if x1 < x0 or y1 < y0: continue
            X, Y = np.meshgrid(np.arange(x0, x1+1)+.5, np.arange(y0, y1+1)+.5); (ax, ay), (bx, by), (cx, cy) = q; d = (by-cy)*(ax-cx)+(cx-bx)*(ay-cy)
            if abs(d) < 1e-9: continue
            a = ((by-cy)*(X-cx)+(cx-bx)*(Y-cy))/d; b = ((cy-ay)*(X-cx)+(ax-cx)*(Y-cy))/d; c = 1-a-b; e = 1.3/(math.sqrt(abs(d))+1e-6)
            m = (a >= -e) & (b >= -e) & (c >= -e); ins = (a >= 0) & (b >= 0) & (c >= 0); sub = K[y0:y1+1, x0:x1+1]; m &= (ins | (sub < 0)); w = np.stack([a, b, c], -1)[m]
            P[y0:y1+1, x0:x1+1][m] = w@co[tv[t]]; N[y0:y1+1, x0:x1+1][m] = w@no[tv[t]]; sub[m] = part[tp[t]]
        M = K >= 0; pt = Paint(P[M], N[M], K[M]); paint(pt)
        img = lambda n, z, srgb: (lambda i: (setattr(i.colorspace_settings, 'name', 'sRGB' if srgb else 'Non-Color'), i)[1])(bpy.data.images.new(n, z, z))
        sc = C.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 40; bm_ = s.mat('Bake'); me.materials.clear(); me.materials.append(bm_); ai = img('ao', 1024, False)
        nd = bm_.node_tree.nodes.new('ShaderNodeTexImage'); nd.image = ai; bm_.node_tree.nodes.active = nd
        for q in bpy.data.objects: q.hide_render = q.type == 'MESH' and q is not o
        wd = bpy.data.worlds.new('w'); sc.world = wd; wd.light_settings.distance = .12; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); C.view_layer.objects.active = o
        bpy.ops.object.bake(type='AO', margin=6); a = np.array(ai.pixels[:]).reshape(1024, 1024, 4)[..., 0]; r_ = T//1024; ao = np.repeat(np.repeat(a, r_, 0), r_, 1); ao = (ao+np.roll(ao, 1, 0)+np.roll(ao, -1, 0)+np.roll(ao, 1, 1)+np.roll(ao, -1, 1))/5
        A = np.zeros((T, T, 3))+np.array(base); A[M] = np.clip(pt.col, 0, 1)*(.42+.58*np.clip(ao[M]*1.15, 0, 1))[:, None]; E = np.zeros((T, T, 3)); E[M] = np.clip(pt.emi/2.2, 0, 1); O = np.ones((T, T, 3)); O[M] = np.stack([np.clip(ao[M], 0, 1), pt.rgh, pt.met], -1)
        def save(n, arr, srgb, dn=1):
            if dn > 1: h = T//dn; arr = arr.reshape(h, dn, h, dn, 3).mean((1, 3))
            i = img(n, arr.shape[0], srgb); i.pixels = np.concatenate([arr, np.ones(arr.shape[:2]+(1,))], -1).ravel().astype('f'); i.file_format = 'PNG'; i.pack(); return i
        ia, ie, io = save(prefix+'_albedo', A, True), save(prefix+'_emission', E, True, 2), save(prefix+'_orm', O, False, 2)
        fm = s.mat('HeroOutfit'); t = fm.node_tree; b = t.nodes['Principled BSDF']; tx = lambda i: (lambda q: (setattr(q, 'image', i), q)[1])(t.nodes.new('ShaderNodeTexImage'))
        t.links.new(tx(ia).outputs[0], b.inputs['Base Color']); t.links.new(tx(ie).outputs[0], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 2.2
        sp = t.nodes.new('ShaderNodeSeparateColor'); t.links.new(tx(io).outputs[0], sp.inputs[0]); t.links.new(sp.outputs[1], b.inputs['Roughness']); t.links.new(sp.outputs[2], b.inputs['Metallic'])
        me.materials.clear(); me.materials.append(fm); s.outfit_obj = o; s.fm = fm; return o
    def iris(s, rgb):
        for im in bpy.data.images:
            if im.name.startswith('T_Eye'):
                q = np.array(im.pixels[:]).reshape(-1, 4); mx = q[:, :3].max(1); mn = q[:, :3].min(1); mk = np.clip(((mx-mn)/(mx+1e-5)-.25)*5, 0, 1)[:, None]
                q[:, :3] = q[:, :3]*(1-mk)+np.stack([np.clip(mx*c, 0, 1) for c in rgb], -1)*mk; im.pixels = q.ravel().astype('f'); im.pack()
    def skin_tone(s, mul):
        for im in bpy.data.images:
            if 'uperhero' in im.name:
                q = np.array(im.pixels[:]).reshape(-1, 4); q[:, :3] = np.clip(q[:, :3]**mul[3]*np.array(mul[:3]), 0, 1); im.pixels = q.ravel().astype('f'); im.pack()
    # ---- rig binding
    def bind(s, objs):
        for o, nm in objs:
            o.name = nm; o.data.name = nm; o.parent = s.arm; o.matrix_parent_inverse.identity(); o.matrix_world = Matrix()
            for m in list(o.modifiers): o.modifiers.remove(m)
            o.modifiers.new('Armature', 'ARMATURE').object = s.arm
            if 'part' in o.data.attributes: o.data.attributes.remove(o.data.attributes['part'])
            bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); C.view_layer.objects.active = o
            bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL', limit=4); bpy.ops.object.vertex_group_normalize_all(group_select_mode='ALL', lock_active=False)
            o.data.calc_loop_triangles(); print('MESH', nm, len(o.data.loop_triangles), 'tris')
    def first_person(s, x0):
        o = s.outfit_obj; f = o.copy(); f.data = o.data.copy(); C.scene.collection.objects.link(f); f.name = 'FPArms'; f.data.name = 'FPArms'
        b = bmesh.new(); b.from_mesh(f.data); 
        # clean cut through the sleeve, then a lid so nobody looks into a hollow arm
        for sgn in (1, -1): bmesh.ops.bisect_plane(b, geom=b.verts[:]+b.edges[:]+b.faces[:], plane_co=(sgn*x0, 0, 0), plane_no=(1, 0, 0), dist=1e-5)
        bmesh.ops.delete(b, geom=[q for q in b.faces if abs(q.calc_center_median().x) < x0], context='FACES')
        bmesh.ops.holes_fill(b, edges=[e for e in b.edges if e.is_boundary and all(abs(abs(v.co.x)-x0) < 1e-3 for v in e.verts)], sides=0)
        b.to_mesh(f.data); b.free(); return f
    # ---- animation
    def import_clips(s, want):
        ad = s.arm.animation_data or s.arm.animation_data_create(); ad.action = None; s.clips = []
        for lib, mp in want.items():
            before = set(bpy.data.actions)
            for o in s.load('animations/'+lib): bpy.data.objects.remove(o)
            for a in [a for a in bpy.data.actions if a not in before]:
                bn = a.name.split('.')[0]
                if bn in mp: a.name = mp[bn]; s.clips.append(a)
                else: bpy.data.actions.remove(a)
        for a in s.clips: s.track(a)
    def track(s, a):
        ad = s.arm.animation_data; tr = ad.nla_tracks.new(); tr.name = a.name; st = tr.strips.new(a.name, int(a.frame_range[0]), a); st.name = a.name
        if hasattr(st, 'action_slot') and a.slots: st.action_slot = a.slots[0]
        tr.mute = True
    def solo(s, n):
        for t in s.arm.animation_data.nla_tracks: t.mute = t.name != n
    def grab(s, clip, frame, bones=None):
        """Local pose (matrix_basis rotations) of a clip frame."""
        s.solo(clip); C.scene.frame_set(frame); C.view_layer.update(); r = {b.name: (b.matrix_basis.to_quaternion(), b.location.copy()) for b in s.arm.pose.bones if bones is None or bones(b.name)}; s.solo(''); return r
    def author(s, name, keys, base):
        """keys: [(frame, pose_fn)]. Each pose starts from `base`, then pose_fn(P) edits it through a Poser."""
        s.solo(''); act = bpy.data.actions.new(name); ad = s.arm.animation_data; ad.action = act; last = {}
        for fr, fn in keys:
            for b in s.arm.pose.bones: b.rotation_mode = 'QUATERNION'; q, l = base.get(b.name, (Quaternion(), V())); b.rotation_quaternion = q; b.location = l; b.scale = (1, 1, 1)
            C.view_layer.update(); fn(Poser(s))
            for b in s.arm.pose.bones:
                q = b.rotation_quaternion.copy()
                if b.name in last and last[b.name].dot(q) < 0: q.negate(); b.rotation_quaternion = q
                last[b.name] = q; b.keyframe_insert('rotation_quaternion', frame=fr); b.keyframe_insert('location', frame=fr)
        ad.action = None; s.clips.append(act); s.track(act)
        for b in s.arm.pose.bones: b.matrix_basis = Matrix()
    def export(s, out, objs, blend=None):
        s.solo('')
        if blend: bpy.ops.wm.save_as_mainfile(filepath=blend)
        for o in bpy.data.objects: o.select_set(o in objs or o is s.arm)
        for tr in s.arm.animation_data.nla_tracks: tr.mute = False
        bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_animation_mode='NLA_TRACKS', export_yup=True, export_optimize_animation_size=True, export_skins=True, export_influence_nb=4)
        print('CLIPS', len(s.clips), sorted(a.name for a in s.clips))

class Poser:
    """Edits a pose in armature space (x = hero's left, -y = forward, z = up)."""
    def __init__(p, h): p.h = h; p.pb = h.arm.pose.bones
    def turn(p, bone, axis, deg):
        b = p.pb[bone]; m = b.matrix.copy(); r = Matrix.Rotation(math.radians(deg), 4, V(axis)); b.matrix = Matrix.Translation(m.translation)@r@Matrix.Translation(-m.translation)@m; C.view_layer.update()
    def point(p, bone, child, d):
        b = p.pb[bone]; cur = (p.pb[child].head-b.head).normalized(); q = cur.rotation_difference(V(d).normalized()); m = b.matrix.copy(); b.matrix = Matrix.Translation(m.translation)@q.to_matrix().to_4x4()@Matrix.Translation(-m.translation)@m; C.view_layer.update()
    def reach(p, side, target, pole):
        """Two-bone IK: puts the wrist at `target`, elbow bending towards `pole`."""
        S = '_'+side; a, b, c = p.pb['upperarm'+S].head.copy(), p.pb['lowerarm'+S].head.copy(), p.pb['hand'+S].head.copy(); L1, L2 = (b-a).length, (c-b).length; t = V(target); d = t-a; L = min(d.length, (L1+L2)*.999); dn = d.normalized()
        x = (L1*L1-L2*L2+L*L)/(2*L); y = math.sqrt(max(L1*L1-x*x, 0)); pn = V(pole); pn = (pn-dn*pn.dot(dn)).normalized(); el = a+dn*x+pn*y
        p.point('upperarm'+S, 'lowerarm'+S, el-a); p.point('lowerarm'+S, 'hand'+S, a+dn*L-p.pb['lowerarm'+S].head)
    def hand(p, side, fingers, thumb):
        """Orients a hand: `fingers` = direction the knuckles point, `thumb` = direction of the thumb side (grip axis)."""
        S = '_'+side; b = p.pb['hand'+S]; rest = p.h.arm.data.bones['hand'+S].matrix_local.to_3x3(); sg = 1 if side == 'l' else -1
        f = V(fingers).normalized(); t = V(thumb); t = (t-f*t.dot(f)).normalized(); src = Matrix((V((sg, 0, 0)), V((0, -1, 0)), V((sg, 0, 0)).cross(V((0, -1, 0))))).transposed(); dst = Matrix((f, t, f.cross(t))).transposed()
        r = dst@src.inverted()@rest; m = r.to_4x4(); m.translation = b.matrix.translation; b.matrix = m; C.view_layer.update()

class Paint:
    AA = .0009
    def __init__(s, p, n, k): s.p, s.n, s.k = p, n, k; s.x, s.y, s.z = p.T; s.ax = abs(s.x); N = len(k); s.col = np.zeros((N, 3)); s.emi = np.zeros((N, 3)); s.rgh = np.full(N, .8); s.met = np.zeros(N)
    def band(s, d, w): return np.clip((w-np.abs(d))/s.AA, 0, 1)[:, None]
    def step(s, d): return np.clip(d/s.AA, 0, 1)[:, None]
    def is_(s, *a): return np.isin(s.k, [PART[q] for q in a]).astype(float)[:, None]
    def put(s, m, c, e=None, r=None, mt=None):
        s.col = s.col*(1-m)+np.asarray(c)*m; s.emi = s.emi*(1-m)+(np.asarray(e) if e is not None else 0)*m
        if r is not None: s.rgh = s.rgh*(1-m[:, 0])+r*m[:, 0]
        if mt is not None: s.met = s.met*(1-m[:, 0])+mt*m[:, 0]
    def cloth(s, *parts):
        x, y, z = s.x, s.y, s.z; v = (np.sin(x*41+z*23)*np.sin(z*37-y*29)+.6*np.sin(x*87-z*61)*np.sin(y*73+z*49))[:, None]; w = (np.sin(x*2600)*np.sin(z*2600)+np.sin(y*2600)*np.sin(z*2600))[:, None]*.5
        s.col *= 1+s.is_(*parts)*(.07*v+.05*w)
    def wear(s, *parts):
        x, y, z = s.x, s.y, s.z; v = (np.sin(x*63+z*31)*np.sin(z*47-y*39)*np.sin(y*91+x*21))[:, None]; s.col *= 1+s.is_(*parts)*.09*v
