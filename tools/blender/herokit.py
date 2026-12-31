"""Shared hero construction kit: clothing cut from the CC0 body, lofted armour, position-painted
textures, authored poses and export. Used by build_heroes.py."""
import bpy, bmesh, math, random
import numpy as np
from mathutils import Vector as V, Matrix, Quaternion, noise
from mathutils.bvhtree import BVHTree
C = bpy.context
def vn(p, f, seed=0):
    """Vectorised value noise 0..1; f = frequency (scalar or per axis)."""
    q = np.asarray(p)*np.asarray(f, float)+17.3*(seed+1); i = np.floor(q).astype(np.int64); w = q-i; w = w*w*(3-2*w); r = 0
    def h(a, b, c): n = (a*374761393+b*668265263+c*2147483647+seed*1274126177) & 0xffffffff; n = ((n ^ (n >> 13))*1274126177) & 0xffffffff; return ((n ^ (n >> 16)) & 0xffff)/65535.
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1): r = r+h(i[:, 0]+a, i[:, 1]+b, i[:, 2]+c)*(w[:, 0] if a else 1-w[:, 0])*(w[:, 1] if b else 1-w[:, 1])*(w[:, 2] if c else 1-w[:, 2])
    return r
ss_ = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
ss = lambda a, b, x: (lambda t: t*t*(3-2*t))(max(0, min(1, (x-a)/(b-a))))
PARTS = ['shirt','suit','rib','collar','panel','plate','pants','boot','sole','glove','gaunt','ring','core','hood','cloth','strap','helm','weapon','blade','trim','quiver','skirt','grip','extra','jacket','jrib','collar2','pocket','knee','shoe','lace','gring','visor','zip','buckle','tech','fur']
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
        s.bvh = None; s.chains = {}; s.hair_chains = []
    def load(s, f):
        b = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=s.src+f+'.glb'); n = [o for o in bpy.data.objects if o not in b]
        for o in list(n):
            if o.name.startswith('Icosphere'): n.remove(o); bpy.data.objects.remove(o)
        return n
    # ---- extra bones: short chains moved by spring physics in the engine
    def chain(s, name, parent, pts):
        pts = [V(p) for p in pts]; bpy.ops.object.select_all(action='DESELECT'); s.arm.select_set(True); C.view_layer.objects.active = s.arm; bpy.ops.object.mode_set(mode='EDIT'); eb = s.arm.data.edit_bones; prev = eb[parent]
        for i, p in enumerate(pts):
            b = eb.new(f'{name}_{i}'); b.head = p; b.tail = pts[i+1] if i+1 < len(pts) else p+(p-pts[i-1]).normalized()*.03; b.parent = prev; prev = b
        bpy.ops.object.mode_set(mode='OBJECT')
        for i in range(len(pts)): s.VG.append(f'{name}_{i}'); s.VI[f'{name}_{i}'] = len(s.VG)-1
        s.chains[name] = (pts, parent); return name
    def cw(s, name, p, soft=.6, base=None):
        """Weights of point p along a spring chain; the first part still follows the parent bone."""
        pts, parent = s.chains[name]; best = None
        for i in range(len(pts)-1):
            d = pts[i+1]-pts[i]; f = max(0, min(1, (p-pts[i]).dot(d)/d.length_squared)); q = (p-pts[i]-d*f).length
            if best is None or q < best[0]: best = (q, i+f)
        t = best[1]; k = ss(0, soft, t); u = max(0, min(len(pts)-1.001, t-.35)); lo = int(u); fr = u-lo; w = {}
        for n, x in (base or {parent: 1.}).items(): w[n] = w.get(n, 0)+x*(1-k)
        for n, x in ((f'{name}_{lo}', (1-fr)*k), (f'{name}_{min(lo+1, len(pts)-1)}', fr*k)): w[n] = w.get(n, 0)+x
        return w
    def reweigh(s, bm, sel, fn):
        """Replaces the weights of selected vertices: fn(co, old {name: w}) -> {name: w}"""
        dl = bm.verts.layers.deform.verify()
        for v in bm.verts:
            if sel(v.co):
                w = fn(v.co, {s.VG[i]: x for i, x in v[dl].items()}); v[dl].clear()
                for n, x in w.items():
                    if x > .001: v[dl][s.VI[n]] = x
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
    def lock(s, bm, root, nrm, flow, L, w, lift, curl, seg=6, grav=.30, thick=.42, spring=.75, hug=0.):
        dl = bm.verts.layers.deform.verify(); ul = bm.loops.layers.uv.verify(); side = flow.cross(nrm).normalized(); p = root-nrm*.004; d = (flow+nrm*lift).normalized(); prev = None; shade = random.random()
        ch = min(s.hair_chains, key=lambda n: ((s.chains[n][0][0]+s.chains[n][0][1])/2-(root+d*L*.5)).length) if s.hair_chains else None
        for i in range(seg+1):
            t = i/seg; ww = w*(math.sin(min(1, t*2.2+.35)*math.pi/2))*(1-t**2.6)+.0004; up = side.cross(d).normalized(); th = ww*thick
            ring = [bm.verts.new(p+o) for o in (side*ww, side*ww*.55+up*th, up*th*1.45, -side*ww*.55+up*th, -side*ww, -up*th*.5)]
            k = spring*ss(.12, .85, t) if ch else 0
            for v in ring:
                v[dl][s.VI['Head']] = 1-k
                if ch: v[dl][s.VI[ch+'_0']] = k*(1-t*.7); v[dl][s.VI[ch+'_1']] = k*t*.7
            if prev:
                for q in range(6):
                    f = bm.faces.new((prev[q], prev[(q+1) % 6], ring[(q+1) % 6], ring[q]))
                    for l, (u, v_) in zip(f.loops, ((q, t-1/seg), (q+1, t-1/seg), (q+1, t), (q, t))): l[ul].uv = ((u/6+shade*5)*1.0, v_)
            prev = ring; p = p+d*(L/seg); d = (d-nrm*(lift*.55+.1)*(1.6/seg)+side*curl/seg+V((0, 0, -grav/seg))).normalized()
            h = s.bvh.find_nearest(p)
            if h[0] is not None:
                g_ = (p-h[0]).dot(h[1]); q_ = d.dot(h[1])
                if hug and q_ > 0 and p.z > h[0].z-.012: d = (d-h[1]*q_*hug).normalized()
                if g_ < .004: p = h[0]+h[1]*.004
                elif hug and g_ > .012+.010*t and p.z > h[0].z-.012: p -= h[1]*(g_-.012-.010*t)*hug*.7
        bm.faces.new(prev)
    def hair_obj(s, bm, parts, col):
        """Joins locks + scalp pieces into one Hair object. Pieces without strand uv get a neutral one."""
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); a = s.obj(bm, 'Locks', False); m = s.mat('HeroHair', Base_Color=(*col, 1), Roughness=.45); objs = [a]
        for q in parts:
            if isinstance(q, bmesh.types.BMesh):
                for f in q.faces: f.smooth = True
                q = s.obj(q, 'Cap', False)
                if not any(len(v.groups) for v in q.data.vertices): [q.vertex_groups[s.VI['Head']].add([v.index], 1., 'REPLACE') for v in q.data.vertices]
            objs.append(q)
        for o in objs:
            o.data.materials.clear(); o.data.materials.append(m)
            if not o.data.uv_layers: o.data.uv_layers.new(name='UVMap')
            o.data.uv_layers[0].name = 'UVMap'
        return s.join(objs, 'Hair')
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
    def raster(s, me, uv, T, part=None, curv=None):
        """Rest-pose position, normal, part id and curvature for every texel of the atlas."""
        me.calc_loop_triangles(); g = lambda seq, a, n, t=float: (lambda q: (seq.foreach_get(a, q), q)[1])(np.empty(n, t))
        nv, nt = len(me.vertices), len(me.loop_triangles); co = g(me.vertices, 'co', nv*3).reshape(-1, 3); no = g(me.vertices, 'normal', nv*3).reshape(-1, 3)
        tl = g(me.loop_triangles, 'loops', nt*3, int).reshape(-1, 3); tv = g(me.loop_triangles, 'vertices', nt*3, int).reshape(-1, 3); tp = g(me.loop_triangles, 'polygon_index', nt, int)
        P = np.zeros((T, T, 3), 'f'); N = np.zeros((T, T, 3), 'f'); K = -np.ones((T, T), 'i2'); CV = np.zeros((T, T), 'f'); I = np.zeros((T, T), 'i4')
        for t in range(nt):
            q = uv[tl[t]]*T; x0, y0 = np.floor(q.min(0)-1.5).astype(int); x1, y1 = np.ceil(q.max(0)+1.5).astype(int); x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, T-1), min(y1, T-1)
            if x1 < x0 or y1 < y0: continue
            X, Y = np.meshgrid(np.arange(x0, x1+1)+.5, np.arange(y0, y1+1)+.5); (ax, ay), (bx, by), (cx, cy) = q; d = (by-cy)*(ax-cx)+(cx-bx)*(ay-cy)
            if abs(d) < 1e-9: continue
            a = ((by-cy)*(X-cx)+(cx-bx)*(Y-cy))/d; b = ((cy-ay)*(X-cx)+(ax-cx)*(Y-cy))/d; c = 1-a-b; e = 1.3/(math.sqrt(abs(d))+1e-6)
            m = (a >= -e) & (b >= -e) & (c >= -e); ins = (a >= 0) & (b >= 0) & (c >= 0); sub = K[y0:y1+1, x0:x1+1]; m &= (ins | (sub < 0)); w = np.stack([a, b, c], -1)[m]
            P[y0:y1+1, x0:x1+1][m] = w@co[tv[t]]; N[y0:y1+1, x0:x1+1][m] = w@no[tv[t]]; sub[m] = part[tp[t]] if part is not None else 0
            if curv is not None: CV[y0:y1+1, x0:x1+1][m] = w@curv[tv[t]]
        return P, N, K, CV
    def curvature(s, me):
        """+ on ridges, - in creases, measured on welded geometry."""
        bm = bmesh.new(); bm.from_mesh(me); bm.normal_update(); r = np.zeros(len(bm.verts))
        for v in bm.verts:
            if v.link_edges: r[v.index] = sum(v.normal.dot((v.co-e.other_vert(v).co)/(e.calc_length()+1e-6)) for e in v.link_edges)/len(v.link_edges)
        bm.free(); return r
    @staticmethod
    def height_normal(H, P, M, k=1.0):
        """Tangent-space normal map from a height field given in metres."""
        def grad(ax):
            Hp, Hm, Pp, Pm, Mp, Mm = np.roll(H, -1, ax), np.roll(H, 1, ax), np.roll(P, -1, ax), np.roll(P, 1, ax), np.roll(M, -1, ax), np.roll(M, 1, ax)
            d = np.linalg.norm(Pp-Pm, axis=-1); ok = M & Mp & Mm & (d > 1e-6) & (d < .02); return np.where(ok, (Hp-Hm)/np.maximum(d, 2e-4), 0)
        n = np.stack([-grad(1)*k, -grad(0)*k, np.ones(H.shape)], -1); n[..., :2] = np.clip(n[..., :2], -1.6, 1.6); n /= np.linalg.norm(n, axis=-1, keepdims=True); return n*.5+.5
    def bake(s, prefix, paint, glow=None, base=(.1, .1, .12)):
        o = s.join(s.outfit, 'Outfit'); me = o.data; T = s.tex
        for l in list(me.uv_layers): me.uv_layers.remove(l)
        me.uv_layers.new(name='UVMap'); C.view_layer.objects.active = o; o.select_set(True)
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=.002, area_weight=.3); bpy.ops.uv.pack_islands(margin=.002, rotate=True); bpy.ops.object.mode_set(mode='OBJECT')
        part = np.empty(len(me.polygons), int); me.attributes['part'].data.foreach_get('value', part); uv = np.empty(len(me.loops)*2); me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2)
        P, N, K, CV = s.raster(me, uv, T, part, s.curvature(me)); M = K >= 0; pt = Paint(P[M].astype(float), N[M].astype(float), K[M]); pt.cv = CV[M]; paint(pt)
        img = lambda n, z, srgb: (lambda i: (setattr(i.colorspace_settings, 'name', 'sRGB' if srgb else 'Non-Color'), i)[1])(bpy.data.images.new(n, z, z))
        sc = C.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 48; bm_ = s.mat('Bake'); me.materials.clear(); me.materials.append(bm_); ai = img('ao', 1024, False)
        nd = bm_.node_tree.nodes.new('ShaderNodeTexImage'); nd.image = ai; bm_.node_tree.nodes.active = nd
        for q in bpy.data.objects: q.hide_render = q.type == 'MESH' and q is not o
        wd = bpy.data.worlds.new('w'); sc.world = wd; wd.light_settings.distance = .10; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); C.view_layer.objects.active = o
        bpy.ops.object.bake(type='AO', margin=6); a = np.array(ai.pixels[:]).reshape(1024, 1024, 4)[..., 0]; r_ = T//1024; ao = np.repeat(np.repeat(a, r_, 0), r_, 1)
        for _ in range(2): ao = (ao+np.roll(ao, 1, 0)+np.roll(ao, -1, 0)+np.roll(ao, 1, 1)+np.roll(ao, -1, 1))/5
        # worn, brighter ridges on hard parts; dirt in creases everywhere
        cv = np.clip(pt.cv*2.2, -1, 1)[:, None]; edge = np.clip(cv-.12, 0, 1)*pt.hard[:, None]; crease = np.clip(-cv-.10, 0, 1); shade = (.50+.50*np.clip(ao[M]*1.12, 0, 1))[:, None]*(1-.35*crease)*(1-.5*np.clip(pt.cav, 0, 1)[:, None])
        c = np.clip(pt.col, 0, 1); c = c+(np.minimum(c*1.9+.10, 1)-c)*edge*.75
        A = np.zeros((T, T, 3))+np.array(base); A[M] = np.clip(c*shade, 0, 1); E = np.zeros((T, T, 3)); E[M] = np.clip(pt.emi/2.2, 0, 1); O = np.ones((T, T, 3)); O[M] = np.stack([np.clip(ao[M], 0, 1), np.clip(pt.rgh-.12*edge[:, 0]+.1*crease[:, 0], .05, 1), pt.met], -1)
        HF = np.zeros((T, T)); HF[M] = pt.h; NM = s.height_normal(HF, P.astype(float), M)
        def save(n, arr, srgb, dn=1):
            if dn > 1: h = T//dn; arr = arr.reshape(h, dn, h, dn, 3).mean((1, 3))
            i = img(n, arr.shape[0], srgb); i.pixels = np.concatenate([arr, np.ones(arr.shape[:2]+(1,))], -1).ravel().astype('f'); i.file_format = 'PNG'; i.pack(); return i
        ia, ie, io, in_ = save(prefix+'_albedo', A, True), save(prefix+'_emission', E, True, 2), save(prefix+'_orm', O, False, 2), save(prefix+'_normal', NM, False)
        fm = s.mat('HeroOutfit'); t = fm.node_tree; b = t.nodes['Principled BSDF']; tx = lambda i: (lambda q: (setattr(q, 'image', i), q)[1])(t.nodes.new('ShaderNodeTexImage'))
        t.links.new(tx(ia).outputs[0], b.inputs['Base Color']); t.links.new(tx(ie).outputs[0], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 2.2
        sp = t.nodes.new('ShaderNodeSeparateColor'); t.links.new(tx(io).outputs[0], sp.inputs[0]); t.links.new(sp.outputs[1], b.inputs['Roughness']); t.links.new(sp.outputs[2], b.inputs['Metallic'])
        nm = t.nodes.new('ShaderNodeNormalMap'); t.links.new(tx(in_).outputs[0], nm.inputs['Color']); t.links.new(nm.outputs[0], b.inputs['Normal'])
        me.materials.clear(); me.materials.append(fm); s.outfit_obj = o; s.fm = fm; return o
    # ---- faces
    def opening(s, skin):
        """Upper and lower lid height per column of each eye, by ray casting."""
        from mathutils.bvhtree import BVHTree as B_
        def tree(o): b = bmesh.new(); b.from_mesh(o.data); t = B_.FromBMesh(b); b.free(); return t
        TS, TE = tree(skin), tree(s.eyes); vs = [v.co for v in s.eyes.data.vertices if v.co.x > 0]; s.eye_c = V([(min(v[i] for v in vs)+max(v[i] for v in vs))/2 for i in range(3)]); s.eye_r = max(v.x for v in vs)-s.eye_c.x; s.eye_c.y = min(v.y for v in vs)+s.eye_r
        up, lo = {}, {}
        for ix in range(-19, 20):
            hit = []
            for iz in range(-36, 37):
                o = V((s.eye_c.x+ix*.001, -.3, s.eye_c.z+iz*.0004)); a = TS.ray_cast(o, V((0, 1, 0))); d = TE.ray_cast(o, V((0, 1, 0)))
                if d[0] is not None and (a[0] is None or d[3] < a[3]): hit.append(o.z)
            if hit: up[ix], lo[ix] = max(hit), min(hit)
        ks = sorted(up); s.lid_u = lambda dx: float(np.interp(dx*1000, ks, [up[k] for k in ks])); s.lid_l = lambda dx: float(np.interp(dx*1000, ks, [lo[k] for k in ks])); s.lid_r = (ks[0]*.001, ks[-1]*.001)
    def lid(s, c, k):
        """Rolls the upper eyelid down over the eyeball by k (1 = closed, negative = wider open)."""
        sg = 1 if c.x > 0 else -1; dx = abs(c.x)-s.eye_c.x; e = s.eye_c
        if not (s.lid_r[0]-.004 < dx < s.lid_r[1]+.004) or c.y > e.y-.002: return c.copy()
        u, l = s.lid_u(dx), s.lid_l(dx); r = math.hypot(c.y-e.y, c.z-e.z)
        if r > s.eye_r*1.75: return c.copy()
        w = 1-ss(u+.0015, u+.012, c.z) if c.z > (u+l)/2-.0002 else 0
        if w <= 0: return c.copy()
        w *= ss(s.lid_r[0]-.004, s.lid_r[0]+.003, dx)*ss(s.lid_r[1]+.004, s.lid_r[1]-.003, dx); an = math.atan2(c.z-e.z, e.y-c.y); R = s.eye_r*1.02; au = math.asin(max(-1, min(1, (u-e.z)/R))); al = math.asin(max(-1, min(1, (l+.0004-e.z)/R)))
        an += (al-au)*k*w; return V((c.x, e.y-math.cos(an)*max(r, R), e.z+math.sin(an)*max(r, R)))
    def face(s, skin, brow_col, eye_open=.25, base={}, brow_scale=1.0, mouth=None):
        """Joins brows to the skin, sets the resting expression and adds shape keys for blinking and expressions."""
        fem = s.female; mz = 1.5856 if fem else 1.6237; my = -.084; bz = s.eye_c.z+.010
        for v in s.brows.data.vertices:
            if v.co.z > bz+.001: v.co.z = bz+.008+(v.co.z-bz-.008)*brow_scale
        s.brows.data.materials.clear(); s.brows.data.materials.append(s.mat('HeroBrow', Base_Color=(*brow_col, 1), Roughness=.6)); s.brows.data.uv_layers[0].name = skin.data.uv_layers[0].name
        o = s.join([skin, s.brows], 'Skin'); g = lambda d, r: math.exp(-(d/r)**2)
        def corner(c, ax): return g(abs(c.x)-ax, .012)*g(c.z-mz, .014)*g(c.y+.078, .03)
        def smile(c, k=1.0, side=0):
            w = corner(c, .026)*(1 if side == 0 or c.x*side > 0 else 0); q = 1 if c.x > 0 else -1; ch = g(abs(c.x)-.040, .016)*g(c.z-mz-.024, .016)*(c.y < -.03)*(1 if side == 0 or c.x*side > 0 else 0)
            return V((q*(.0045*w+.001*ch), .0015*w-.0025*ch, .0058*w+.0022*ch))*k
        def frown(c):
            w = corner(c, .024); b = g(abs(c.x)-.016, .017)*g(c.z-bz-.004, .013)*(c.y < -.05); return V((-(1 if c.x > 0 else -1)*.0022*b, -.0008*b, -.0042*w-.0046*b))
        def browup(c): b = g(abs(c.x)-.034, .028)*g(c.z-bz-.006, .014)*(c.y < -.04); return V((0, 0, .0056*b))
        def shout(c):
            f = ss(-.03, -.07, c.y); low = f*ss(mz+.0008, mz-.0012, c.z)*ss(mz-.075, mz-.03, c.z)*g(c.x, .045); u = f*ss(mz-.0008, mz+.001, c.z)*g(c.z-mz, .012)*g(c.x, .022); return V((0, .0012*low, -.0055*low+.0016*u))
        fns = {'Smile': smile, 'Frown': frown, 'BrowUp': browup, 'Shout': shout, 'Smirk': lambda c: smile(c, 1.15, 1)}
        co = [v.co.copy() for v in o.data.vertices]
        def rest(c):
            q = s.lid(c, -eye_open)
            for n, k in base.items(): q = q+fns[n](c)*k
            return q
        R = [rest(c) for c in co]
        for v, q in zip(o.data.vertices, R): v.co = q
        o.shape_key_add(name='Basis')
        kb = o.shape_key_add(name='Blink')
        for i, c in enumerate(co): kb.data[i].co = R[i]+(s.lid(c, 1.0)-s.lid(c, -eye_open))
        for n, f in fns.items():
            kb = o.shape_key_add(name=n)
            for i, c in enumerate(co): kb.data[i].co = R[i]+f(c)
        # eyes: small rotations as signed shapes
        e = s.eyes; ec = [v.co.copy() for v in e.data.vertices]; e.shape_key_add(name='Basis')
        for n, ax in (('LookX', (0, 0, 1)), ('LookY', (1, 0, 0))):
            kb = e.shape_key_add(name=n)
            for i, c in enumerate(ec):
                p = V((s.eye_c.x*(1 if c.x > 0 else -1), s.eye_c.y, s.eye_c.z)); kb.data[i].co = p+Quaternion(ax, math.radians(14))@(c-p)
        for q in (o, e):
            for kb in q.data.shape_keys.key_blocks[1:]: kb.value = 0.0
        return o
    def skin_paint(s, skin, prefix, fn, T=1024):
        """Crops the head out of the CC0 body texture at higher density and paints make-up, stubble and scars on it."""
        s.opening(skin); me = skin.data; im = next(i for i in bpy.data.images if 'uperhero' in i.name); w, h_ = im.size; src = np.array(im.pixels[:]).reshape(h_, w, 4)[..., :3]
        uv = np.empty(len(me.loops)*2); me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); a, b = uv.min(0)-.004, uv.max(0)+.004; k = (b-a).max(); nu = (uv-a)/k
        g = (np.arange(T)+.5)/T*k; X, Y = np.meshgrid((g+a[0])*w-.5, (g+a[1])*h_-.5); x0, y0 = np.floor(X).astype(int), np.floor(Y).astype(int); fx, fy = (X-x0)[..., None], (Y-y0)[..., None]; S = lambda i, j: src[np.clip(j, 0, h_-1), np.clip(i, 0, w-1)]
        A = S(x0, y0)*(1-fx)*(1-fy)+S(x0+1, y0)*fx*(1-fy)+S(x0, y0+1)*(1-fx)*fy+S(x0+1, y0+1)*fx*fy
        P, N, K, _ = s.raster(me, nu, T); M = K >= 0; t = Paint(P[M].astype(float), N[M].astype(float), K[M]); t.col = A[M].copy(); fn(t); A[M] = np.clip(t.col, 0, 1); HF = np.zeros((T, T)); HF[M] = t.h
        me.uv_layers[0].data.foreach_set('uv', nu.ravel()); out = []
        for n, arr, sr in ((prefix+'_skin', A, 'sRGB'), (prefix+'_skin_normal', s.height_normal(HF, P.astype(float), M), 'Non-Color')):
            i = bpy.data.images.new(n, T, T); i.colorspace_settings.name = sr; i.pixels = np.concatenate([arr, np.ones((T, T, 1))], -1).ravel().astype('f'); i.file_format = 'PNG'; i.pack(); out.append(i)
        m = s.mat('HeroSkin', Roughness=.52); tr = m.node_tree; b_ = tr.nodes['Principled BSDF']; q = tr.nodes.new('ShaderNodeTexImage'); q.image = out[0]; tr.links.new(q.outputs[0], b_.inputs['Base Color']); q = tr.nodes.new('ShaderNodeTexImage'); q.image = out[1]; nm = tr.nodes.new('ShaderNodeNormalMap'); tr.links.new(q.outputs[0], nm.inputs['Color']); tr.links.new(nm.outputs[0], b_.inputs['Normal'])
        me.materials.clear(); me.materials.append(m)
    def make_up(s, t, lip=(.62, .30, .27), lipk=.35, blush=.25, liner=.35, stubble=0, pores=1.0):
        """Shared face painting in rest-pose space."""
        e = s.eye_c; mz = 1.5856 if s.female else 1.6237; x, y, z, ax = t.x, t.y, t.z, t.ax; G = lambda d, r: np.exp(-(d/r)**2); fr = (y < -.02)
        L = G(np.maximum(np.abs(x)-.012, 0), .011)*np.where(z > mz, G(z-mz, .0056), G(z-mz, .0075))*(y < -.068); t.put((np.clip(L*1.5-.35, 0, 1)*lipk)[:, None], lip)
        t.mul((G(ax-.047, .017)*G(z-e.z+.032, .016)*fr*blush)[:, None], (1.0, .70, .66)); t.mul((G(x, .012)*G(z-(e.z-.034), .010)*(y < -.09)*blush*.8)[:, None], (1.0, .78, .74))
        dx = ax-e.x; u = np.interp(dx*1000, np.linspace(s.lid_r[0], s.lid_r[1], 30)*1000, [s.lid_u(q) for q in np.linspace(s.lid_r[0], s.lid_r[1], 30)]); inx = (dx > s.lid_r[0]-.003) & (dx < s.lid_r[1]+.005) & (y < e.y); t.mul((np.where(z > u-.001, G(z-u, .0032), 0)*inx*liner)[:, None], (.25, .18, .18)); t.mul((G(z-u-.004, .007)*inx*(z > u)*.35)[:, None], (.72, .60, .58))
        if stubble: q = G(np.maximum(np.abs(z-(mz-.02))-.016, 0), .012)*ss_(.0, -.03, y)*ss_(.004, -.0, z-mz-.016)*(1-np.clip(L*2, 0, 1)); t.mul((q*stubble*(.6+.8*vn(t.p, 900)))[:, None], (.55, .56, .60))
        t.col *= (1+.05*(vn(t.p, 60)-.5)+.05*(vn(t.p, 240)-.5))[:, None]; t.h += pores*(.00009*vn(t.p, 700)+.00012*vn(t.p, 330))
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
    def __init__(s, p, n, k): s.p, s.n, s.k = p, n, k; s.x, s.y, s.z = p.T; s.ax = abs(s.x); N = len(k); s.col = np.zeros((N, 3)); s.emi = np.zeros((N, 3)); s.rgh = np.full(N, .8); s.met = np.zeros(N); s.h = np.zeros(N); s.cav = np.zeros(N); s.hard = np.zeros(N); s.cv = np.zeros(N)
    def mul(s, m, c): s.col = s.col*(1-m+m*np.asarray(c))
    def seam(s, m, d, w=.0016, depth=.0009):
        """Stitched groove along the line d = 0."""
        q = np.exp(-(d/w)**2)*m[:, 0]; s.h -= q*depth; s.cav = np.maximum(s.cav, q*.8)
    def raise_(s, m, k): s.h += m[:, 0]*k
    def stitch(s, m, d, along, off=.0042, c=None):
        """Thread stitches beside a seam."""
        q = np.exp(-((np.abs(d)-off)/.0008)**2)*(np.sin(along*1100) > -.2)*m[:, 0]; s.h += q*.0005
        if c is not None: s.put((q > .4).astype(float)[:, None], c)
    def folds(s, parts, amp=1.0, axis='z', f=1.0, seed=0, where=None):
        """Fabric creases: contour lines of stretched noise, so they pinch and fade like real cloth."""
        m = s.is_(*parts)[:, 0]*(1 if where is None else where); lo, hi = 9*f, 34*f; fr = dict(z=(lo, lo, hi), x=(hi, lo, lo), d=(lo*1.6, lo*1.6, lo*1.6))[axis]; q = s.p+(.030*(vn(s.p, 11, 5)-.5))[:, None]
        n = vn(q, fr, seed); m2 = vn(q, tuple(z*1.9 for z in fr), seed+3); big = vn(s.p, 7, seed+9); cr = np.exp(-((n-.5)/.055)**2)*np.clip(big*2.2-.55, 0, 1); c2 = np.exp(-((m2-.5)/.06)**2)*np.clip(1.3-big*2, 0, 1)
        hgt = (n-.5)*.0042+(m2-.5)*.0014-cr*.0011-c2*.0005; s.h += m*hgt*amp; s.cav = np.maximum(s.cav, m*np.clip(cr*.42+c2*.22, 0, 1)*min(amp, 1)); s.col *= (1+m*(n-.5)*.22*min(amp, 1.2))[:, None]
    def weave(s, *parts):
        m = s.is_(*parts)[:, 0]; w = np.sin((s.x+s.z)*1500)*np.sin((s.x-s.z+s.y)*1500); s.h += m*w*.00010; s.col *= (1+m*w*.035)[:, None]
    def leather(s, *parts):
        m = s.is_(*parts)[:, 0]; n = vn(s.p, 380, 2); b = vn(s.p, 60, 4); s.h += m*(.00042*np.abs(n-.5)*2+.0010*b); s.col *= (1+m*((b-.5)*.32+(n-.5)*.14))[:, None]; s.rgh += m*(b-.5)*.25
    def metal(s, *parts, scratch=1.0):
        m = s.is_(*parts)[:, 0]; s.hard = np.maximum(s.hard, m); g = vn(s.p, 26, 3); l = vn(s.p, (900, 900, 45), 6); s.col *= (1+m*((g-.5)*.12))[:, None]; s.rgh += m*((g-.5)*.22+(l-.5)*.10*scratch); s.h += m*.00006*l*scratch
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
