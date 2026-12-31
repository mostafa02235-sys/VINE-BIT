"""Builds HAWK, NOVA and RAVEN. Run: python3 build_heroes.py <cc0_assets_dir> <characters_dir> <hero> [preview_dir]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from herokit import *
SRC, OUT, WHO = sys.argv[1:4]; PREV = sys.argv[4] if len(sys.argv) > 4 else None
LOCO = {'Idle_Loop': 'Idle', 'Walk_Loop': 'Walk', 'Jog_Fwd_Loop': 'Run', 'Sprint_Loop': 'Sprint', 'Jump_Start': 'Jump', 'Jump_Loop': 'Fall', 'Jump_Land': 'Land', 'Crouch_Idle_Loop': 'CrouchIdle', 'Crouch_Fwd_Loop': 'CrouchWalk', 'Hit_Chest': 'Hit', 'Death01': 'Eliminated', 'Punch_Cross': 'PunchCross'}
GRIP = lambda n: any(n.startswith(f) for f in ('index', 'middle', 'ring', 'pinky', 'thumb'))
fing = lambda S: {'hand'+S: 1.0}

def neck_plane(h): z = h.B['neck_01'].z; return V((0, .02, z+.003)), V((0, -.40, .916))
def skin_head(h, NP, NN, low=.045):
    bm = h.bm(); h.cut(bm, NP-V((0, 0, low)), -NN); h.drop(bm, lambda c: abs(c.x) > .15); o = h.obj(bm, 'Skin', False); o.data.materials.append(h.body.data.materials[0]); return o
def suit_top(h, NP, NN, smooth, off, part='suit', wrist=-.03, bottom=.96, neck=0.0):
    bm = h.bm(smooth); w = h.B['hand_l'].x+wrist; h.cut(bm, (0, 0, bottom), (0, 0, -1)); h.cut(bm, (w, 0, 0), (1, 0, 0)); h.cut(bm, (-w, 0, 0), (-1, 0, 0)); h.cut(bm, NP+NN*neck, NN); h.offset(bm, off); h.setpart(bm, part); return bm
def pants(h, smooth, off, low):
    bm = h.bm(smooth); h.cut(bm, (0, 0, 1.03), (0, 0, 1)); h.cut(bm, (0, 0, low), (0, 0, -1)); h.drop(bm, lambda c: abs(c.x) > .3); sx = {v: (1 if v.co.x > 0 else -1) for v in bm.verts if v.co.z < .86 and abs(v.co.x) > 1e-4}; h.offset(bm, off)
    for v, q in sx.items():
        if v.co.x*q < .004: v.co.x = .004*q
    h.setpart(bm, 'pants'); return bm
def gloves(h, t=.0045, back=.02):
    w = h.B['hand_l'].x-back; bm = h.bm(0); h.drop(bm, lambda c: abs(c.x) < w-.08)
    for q in (1, -1): h.cut(bm, (q*w, 0, 0), (-q, 0, 0), lambda c: c.x*q > .4)
    h.offset(bm, lambda c: t); h.setpart(bm, 'glove'); return bm
def belt(h, z, r, part='strap'): 
    return h.ring_z([(z-.022, r[0], r[1], 0, .022), (z-.020, r[0]+.006, r[1]+.006, 0, .022), (z+.020, r[0]+.006, r[1]+.006, 0, .022), (z+.022, r[0], r[1], 0, .022)], part, {'pelvis': 1.0}, n=32, caps=(False, False))
def sw(p, i, deg): p.turn(i, (0, 0, 1), deg)

# =====================================================================================  HAWK
def hawk():
    h = Hero(SRC, False, 3); NP, NN = neck_plane(h); B = h.B; hx, hz = B['hand_l'].x, B['hand_l'].z; h.iris((.45, 1.5, .55)); h.skin_tone((1.10, 1.06, 1.04, .92))
    skin = skin_head(h, NP, NN); sk = bmesh.new(); sk.from_mesh(skin.data); h.drop(sk, lambda c: c.z < 1.485 and c.y < .05); sk.to_mesh(skin.data); sk.free()
    bm = suit_top(h, NP, NN, 9, lambda c: (.013+.010*ss(1.16, 1.04, c.z)*ss(.93, 1.0, c.z) if abs(c.x) < .23 else .010+.004*math.sin(abs(c.x)*85+c.z*20)*math.exp(-((abs(c.x)-.47)/.06)**2))+.003*noise.noise(c*15), bottom=.90, neck=.012)
    e = h.bedges(bm, lambda c: c.z < .905 and abs(c.x) < .3); sc = lambda k, dz: (lambda c: V((c.x*k, .02+(c.y-.02)*k, c.z+dz)))
    for k, dz in ((1.06, -.05), (1.05, -.05), (.97, -.002), (.96, .05)): e = h.extrude(bm, e, sc(k, dz), 'skirt')
    f = lambda c: c.y < 0 and 1.16 < c.z < 1.46 and abs(c.x) < .2
    for q in (1, -1): h.panel(bm, [((q*.022, 0, 0), V((-q, 0, -.10)).normalized()), ((q*.150, 0, 0), V((q, 0, .1)).normalized()), ((0, 0, 1.24), V((q*.45, 0, -1)).normalized()), ((0, 0, 1.425), V((q*.25, 0, 1)).normalized())], lambda c, q=q: f(c) and c.x*q > .005, .012, 'plate', .007)
    h.panel(bm, [((.10, 0, 0), V((1, 0, .2)).normalized()), ((-.10, 0, 0), V((-1, 0, .2)).normalized()), ((0, 0, 1.17), (0, 0, -1)), ((0, 0, 1.40), (0, 0, 1))], lambda c: c.y > .04 and 1.1 < c.z < 1.45 and abs(c.x) < .16, .010, 'plate', .007)
    h.obj(bm, 'Tunic')
    # hood: CC0 hood mesh, repainted; draped cape strips are animated in the engine
    ho = next(o for o in h.load('outfits/Male_Ranger') if o.type == 'MESH' and 'Hood' in o.name); b2 = bmesh.new(); b2.from_mesh(ho.data); bmesh.ops.remove_doubles(b2, verts=b2.verts, dist=1e-5); bmesh.ops.smooth_vert(b2, verts=b2.verts, factor=.3, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    for v in b2.verts: v.co = V((v.co.x*1.02, .02+(v.co.y-.02)*1.0, v.co.z+.004))
    b2.faces.layers.int.new('part'); h.setpart(b2, 'hood'); h.obj(b2, 'Hood')
    P = pants(h, 9, lambda c: .010+.010*ss(.95, .8, c.z)*ss(.5, .62, c.z)+.003*math.sin(c.z*85+c.y*20)*(math.exp(-((c.z-.47)/.05)**2)+.6*math.exp(-((c.z-.86)/.05)**2)), .24)
    for q in (1, -1):
        h.panel(P, [((0, 0, .62), (0, 0, -1)), ((0, 0, .74), (0, 0, 1)), ((0, -.03, 0), (0, -1, 0)), ((0, .08, 0), (0, 1, 0)), ((q*.16, 0, 0), (-q, 0, 0))], lambda c, q=q: c.x*q > .14 and .55 < c.z < .85, .016, 'strap', .007)
        h.panel(P, [((0, 0, .47), (0, 0, -1)), ((0, 0, .59), (0, 0, 1)), ((q*.065, 0, 0), V((-q, 0, -.12)).normalized()), ((q*.163, 0, 0), V((q, 0, -.12)).normalized()), ((0, 0, 0), (0, 1, 0))], lambda c, q=q: c.x*q > .02 and c.y < .02 and .4 < c.z < .7, .012, 'plate', .008)
    h.obj(P, 'Pants'); h.obj(gloves(h), 'Gloves'); h.boots(top=.38, shaft=.066); belt(h, .965, (.172, .128)); h.box((0, -.118, .965), (.055, .022, .048), 'trim', {'pelvis': 1})
    for q, S in ((1, '_l'), (-1, '_r')):
        h.ring_x(q, [(hx-.19, .050, .048, .068, hz), (hx-.185, .056, .054, .068, hz), (hx-.10, .050, .048, .067, hz), (hx-.03, .042, .039, .066, hz), (hx-.022, .036, .034, .066, hz)], 'gaunt', {'lowerarm'+S: 1}, caps=(False, False), square=.9)
        h.box((q*(hx-.11), .066, hz+.052), (.13, .040, .014), 'plate', {'lowerarm'+S: 1}, .005)
    h.shell((B['upperarm_l'].x+.018, .062, hz+.006), (.098, .092, .086), 'plate', {'upperarm_l': .7, 'clavicle_l': .3}, a0=-4, tilt=22); h.shell((B['upperarm_l'].x+.055, .062, hz-.018), (.088, .083, .080), 'trim', {'upperarm_l': 1}, a0=0, tilt=32)
    # quiver with glowing arrows
    q0, q1 = V((-.10, .19, 1.50)), V((.085, .175, 1.03)); d = (q1-q0).normalized(); wq = {'spine_03': 1.0}
    h.tube([q0-d*.002, q0, q0+d*.02, q0+d*.4, q1, q1+d*.012], [.040, .052, .046, .043, .040, .030], 'quiver', wq, 16); h.tube([(-.13, .10, 1.50), (-.11, -.03, 1.47), (-.02, -.135, 1.33), (.09, -.125, 1.18), (.165, -.02, 1.07), (.12, .11, 1.03)], .013, 'strap', wq, 6, flat=.5)
    for i in range(5):
        o = V((math.cos(i*1.257)*.022, 0, math.sin(i*1.257)*.018)); a = q0+o; h.tube([a+d*.15, a-d*.10], .0045, 'weapon', wq, 5); h.tube([a-d*.045, a-d*.05, a-d*.11, a-d*.125], [.002, .014, .012, .002], 'core', wq, 4, flat=.25)
    # mechanical bow in the left fist (grip axis = y, string towards the body)
    gx, gz = hx+.088, hz-.030; W = {'hand_l': 1.0}
    h.tube([(gx, .11, gz), (gx, .085, gz), (gx, .0, gz), (gx, -.03, gz)], [.013, .017, .016, .017], 'grip', W, 10)
    for q in (1, -1):
        cy = .03; Y = lambda t: cy+q*t
        h.tube([(gx, Y(.06), gz), (gx+.018, Y(.13), gz), (gx+.045, Y(.22), gz), (gx+.040, Y(.30), gz)], [.018, .021, .019, .017], 'weapon', W, 8, flat=.62)
        h.tube([(gx+.040, Y(.29), gz), (gx+.030, Y(.42), gz), (gx-.020, Y(.56), gz), (gx-.085, Y(.655), gz)], [.017, .015, .012, .009], 'blade', W, 6, flat=.45)
        h.tube([(gx+.062, Y(.10), gz), (gx+.078, Y(.24), gz), (gx+.050, Y(.40), gz), (gx-.004, Y(.55), gz)], [.004, .0065, .006, .003], 'core', W, 6)
        for r, prt in ((.030, 'trim'), (.017, 'core')): h.loft([[(gx-.085+rr*math.cos(a), Y(.655)+rr*math.sin(a), gz+zz) for a in [2*math.pi*i/16 for i in range(16)]] for rr, zz in ((r*.8, -.010-(.004 if prt == 'core' else 0)), (r, -.006), (r, .006), (r*.8, .010+(.004 if prt == 'core' else 0)))], prt, W)
    h.tube([(gx-.004, .03, gz+.016), (gx-.004, .03, gz+.030)], [.010, .008], 'core', W, 10)
    K = np.array
    def paint(t):
        G1, G2, DK, BL, GL, BR = K([.085, .20, .125]), K([.13, .30, .18]), K([.055, .075, .07]), K([.07, .08, .085]), K([.18, 1., .34]), K([.23, .165, .11]); is_, put, band, step = t.is_, t.put, t.band, t.step; x, y, z, ax, n = t.x, t.y, t.z, t.ax, t.n
        put(is_('suit'), G1, r=.8); arm = is_('suit')*(ax > .225)[:, None]; put(arm, DK*1.5); put(is_('suit')*band(ax-.222, .0018), DK*.5); put(is_('suit')*(n[:, 1] < -.2)[:, None]*band(x, .0016)*step(1.5-z), DK*.4); put(arm*(n[:, 2] > .1)[:, None]*band(y-.066, .010), G2); put(is_('suit')*(ax < .2)[:, None]*band(z-1.13, .010), BR); put(is_('suit')*(np.abs(n[:, 0]) > .8)[:, None]*(ax < .21)[:, None]*step(1.26-z), DK*1.4)
        put(is_('skirt'), G1*.8); put(is_('skirt')*band(z-.812, .006), GL*.6, GL*.6); put(is_('skirt')*(n[:, 1] < 0)[:, None]*band(ax-.055, .0025), DK*.4)
        put(is_('hood'), G1*1.02, r=.85); put(is_('hood')*step(.0-(y+.055)-(1.70-z)*.12), G2*1.05); put(is_('hood')*band(y+.055+(1.70-z)*.12, .0028), GL*.8, GL*.55); put(is_('hood')*band(x, .0016), DK*.6)
        put(is_('plate'), BL*1.7, r=.38, mt=.45); put(is_('plate')*(y < -.03)[:, None]*(z > 1.)[:, None]*band(z-1.335-.35*ax, .0035), GL, GL*1.0); put(is_('plate')*(y > .05)[:, None]*(ax < .12)[:, None]*(z > 1.)[:, None]*band(np.abs(z-1.27)+ax*.9-.055, .005), GL, GL*1.0); put(is_('plate')*(ax > .4)[:, None]*band(y-.066, .004), GL, GL*1.1); put(is_('plate')*(z < .7)[:, None]*band(np.abs(z-.53+.3*np.abs(ax-.114)), .004), GL*.8, GL*.5)
        put(is_('trim'), K([.30, .33, .33]), r=.3, mt=.8); put(is_('pants'), DK*1.75, r=.85); put(is_('pants')*(np.abs(n[:, 0]) > .6)[:, None]*(ax > .12)[:, None]*band(y-.035, .005), G2); put(is_('strap'), BR, r=.6); put(is_('strap')*band(z-.70, .003), BR*.5)
        put(is_('boot'), BR*.62, r=.55); put(is_('boot')*band(z-.30, .010), BL*1.4); put(is_('boot')*band(z-.20, .010), BL*1.4); put(is_('boot')*step(-(y+.085)-.25*(z-.05)), BL*1.5); put(is_('sole'), BL*.9); put(is_('sole')*band(z-.026, .003), GL*.7, GL*.4)
        put(is_('glove'), BR*.55, r=.6); put(is_('glove')*step(ax-(hx+.125)), DK*1.2); put(is_('gaunt'), BR*.8, r=.55); put(is_('gaunt')*band(ax-(hx-.045), .006), BL*1.5); put(is_('gaunt')*band(ax-(hx-.17), .006), BL*1.5)
        put(is_('quiver'), BR*.7, r=.6); put(is_('quiver')*band(z-1.44, .008), GL*.7, GL*.5); put(is_('quiver')*band(z-1.10, .01), BL*1.5); put(is_('weapon'), BL*1.8, r=.35, mt=.6); put(is_('grip'), DK, r=.8); put(is_('blade'), K([.24, .28, .27]), r=.25, mt=.8); put(is_('core'), GL, GL*2.2, r=.2); t.cloth('suit', 'pants', 'hood', 'skirt')
    # nocked arrow and string are drawn by the engine; markers keep the anchor data in one place
    of = h.bake('hawk_outfit', paint, None)
    hb = h.scalp(); hl = bmesh.new(); hl.faces.layers.int.new('part'); hb.faces.layers.int.new('part')
    for x, dx, L, cu in ((-.045, .2, .070, .5), (-.025, .5, .078, .6), (-.005, .8, .080, .7), (.02, 1., .076, .5), (.045, 1.1, .066, .2), (-.062, -.3, .058, -.2), (.063, .7, .055, .1), (-.015, .1, .066, -.3), (.034, .5, .070, .4)):
        r = h.bvh.ray_cast(V((x, -.3, 1.790)), V((0, 1, -.10)).normalized())
        if r[0] is not None: h.lock(hl, r[0], r[1], (V((dx, -.5, .1))-r[1]*V((dx, -.5, .1)).dot(r[1])).normalized(), L, .0135, .55, cu)
    bmesh.ops.recalc_face_normals(hl, faces=hl.faces); a, c = h.obj(hl, 'Locks', False), h.obj(hb, 'Cap', False); [c.vertex_groups[h.VI['Head']].add([v.index], 1., 'REPLACE') for v in c.data.vertices]
    hm = h.mat('HeroHair', Base_Color=(.10, .052, .026, 1), Roughness=.5)
    for o in (a, c, h.brows): o.data.materials.clear(); o.data.materials.append(hm)
    hair = h.join([a, c, h.brows], 'Hair')
    # cape strips: uv.y = sway amount
    cb = bmesh.new(); cu = cb.loops.layers.uv.new('UVMap'); cl = cb.verts.layers.deform.verify()
    for x0, x1, L, dy in ((-.150, .150, .44, 0), (-.165, -.055, .56, .010), (.055, .165, .56, .010)):
        nx, nz = 6, 9; g = [[cb.verts.new((x0+(x1-x0)*(i/nx)*1.0+(x0+(x1-x0)*(i/nx))*.18*(j/nz), .150+dy+.045*(1-abs(2*i/nx-1)**2)*.6+.055*(j/nz)+.012*math.sin(i*2.1+j*.4), 1.455-L*(j/nz)+(.05*(abs(2*i/nx-1)) if j == nz else 0))) for i in range(nx+1)] for j in range(nz+1)]
        for r in g:
            for v in r: v[cl][h.VI['spine_03']] = 1.
        for j in range(nz):
            for i in range(nx):
                f = cb.faces.new((g[j][i], g[j][i+1], g[j+1][i+1], g[j+1][i])); f.smooth = True
                for l, (u, w_) in zip(f.loops, ((i, j), (i+1, j), (i+1, j+1), (i, j+1))): l[cu].uv = (u/nx, w_/nz)
    cape = h.obj(cb, 'Cape', False); cape.data.materials.append(h.mat('HeroCloth', Base_Color=(.05, .13, .075, 1), Roughness=.9))
    fp = h.first_person(.30); h.bind([(skin, 'Skin'), (hair, 'Hair'), (h.eyes, 'Eyes'), (of, 'Outfit'), (cape, 'Cape'), (fp, 'FPArms')])
    # ---- clips: archery authored here
    h.import_clips({'UAL1': {**LOCO, 'Roll': 'Roll', 'Interact': 'Interact'}, 'UAL2': {'Idle_FoldArms_Loop': 'IdleFoldArms', 'Yes': 'IdleYes'}})
    base = h.grab('Idle', 5); fist = h.grab('PunchCross', 1, GRIP); sh = V((B['upperarm_l'].x, 0, hz))
    def stance(p, draw, lift=0., recoil=0.):
        for n, (q, l) in fist.items(): p.pb[n].rotation_quaternion = q
        C.view_layer.update(); sw(p, 'spine_02', -24); sw(p, 'spine_03', -30); sw(p, 'neck_01', 24); sw(p, 'Head', 28)
        L = V((.10, -.70-recoil*.02, 1.47+lift)); p.reach('l', L, (.6, .1, -.5)); fw = (0, -1, 0); p.hand('l', fw, (.18, 0, 1))
        a0, a1 = V((.045, -.43, 1.44+lift)), V((-.085, -.07, 1.555)); R = a0.lerp(a1, draw); p.reach('r', R, (-.9, .55, .25)); p.hand('r', (.10, -1, .02), (.25, 0, 1))
    h.author('BowIdle', [(1, lambda p: stance(p, 0, -.06)), (31, lambda p: stance(p, 0, -.05)), (60, lambda p: stance(p, 0, -.06))], base)
    h.author('BowDraw', [(1, lambda p: stance(p, 0, -.06)), (8, lambda p: stance(p, .30)), (16, lambda p: stance(p, .82)), (20, lambda p: stance(p, 1.))], base)
    def rel(p, k): stance(p, 1.0-.15*k, 0, k); p.reach('r', V((-.085-.13*k, -.07+.10*k, 1.555-.02*k)), (-.9, .55, .25)); p.hand('r', (.2, -1, .15*k), (.25, 0, 1))
    h.author('BowRelease', [(1, lambda p: rel(p, 0)), (3, lambda p: rel(p, 1)), (8, lambda p: rel(p, .7)), (16, lambda p: stance(p, .1)), (22, lambda p: stance(p, 0, -.06))], base)
    def focus(p, k): stance(p, 1., .02*k); p.turn('spine_03', (1, 0, 0), 5*k)
    h.author('Transform', [(1, lambda p: stance(p, 0, -.06)), (8, lambda p: stance(p, .2, .25)), (16, lambda p: focus(p, 1)), (26, lambda p: focus(p, 0))], base)
    return h, [skin, hair, h.eyes, of, cape, fp]

# =====================================================================================  NOVA
def nova():
    h = Hero(SRC, True, 5); NP, NN = neck_plane(h); B = h.B; hx, hz = B['hand_l'].x, B['hand_l'].z; h.iris((1.6, .45, 1.1)); h.skin_tone((1.16, 1.10, 1.08, .88)); fx = B['foot_l'].x
    skin = skin_head(h, NP, NN, .03)
    bm = suit_top(h, NP, NN, 7, lambda c: .011+.004*ss(1.15, 1.05, c.z), bottom=.95, neck=.018)
    e = h.bedges(bm, lambda c: (c-NP).dot(NN) > 0 and abs(c.x) < .2)
    for k, up in ((1.0, .016), (1.05, .006), (.93, -.006)): e = h.extrude(bm, e, (lambda k, up: lambda c: V((c.x*k, .02+(c.y-.02)*k, c.z))+NN*up)(k, up), 'collar')
    F = lambda c: c.y < .02 and 1.05 < c.z < 1.46 and abs(c.x) < .19
    h.panel(bm, [((.152, 0, 0), V((1, 0, .05)).normalized()), ((-.152, 0, 0), V((-1, 0, .05)).normalized()), ((0, 0, 1.175), V((0, 0, -1))), ((0, 0, 1.415), (0, 0, 1)), ((0, .005, 0), (0, 1, 0))], F, .020, 'plate', .010)
    h.panel(bm, [((.058, 0, 0), V((1, 0, -.25)).normalized()), ((-.058, 0, 0), V((-1, 0, -.25)).normalized()), ((0, 0, 1.00), (0, 0, -1)), ((0, 0, 1.150), (0, 0, 1))], lambda c: c.y < 0 and .97 < c.z < 1.17 and abs(c.x) < .1, .010, 'plate', .006)
    h.panel(bm, [((.115, 0, 0), V((1, 0, .2)).normalized()), ((-.115, 0, 0), V((-1, 0, .2)).normalized()), ((0, 0, 1.15), (0, 0, -1)), ((0, 0, 1.40), (0, 0, 1))], lambda c: c.y > .05 and 1.1 < c.z < 1.44 and abs(c.x) < .16, .018, 'plate', .009)
    h.obj(bm, 'Suit')
    P = pants(h, 7, lambda c: .009, .30)
    for q in (1, -1):
        h.panel(P, [((0, 0, .60), V((0, 0, -1))), ((0, 0, .80), V((q*.25, 0, 1)).normalized()), ((q*.055, 0, 0), (-q, 0, 0)), ((0, .045, 0), (0, 1, 0))], lambda c, q=q: c.x*q > .03 and c.y < .06 and .55 < c.z < .87, .015, 'plate', .008)
        h.panel(P, [((0, 0, .47), (0, 0, -1)), ((0, 0, .575), (0, 0, 1)), ((q*.058, 0, 0), V((-q, 0, -.15)).normalized()), ((q*.162, 0, 0), V((q, 0, -.15)).normalized()), ((0, 0, 0), (0, 1, 0))], lambda c, q=q: c.x*q > .02 and c.y < .02 and .4 < c.z < .7, .018, 'plate', .008)
        h.panel(P, [((0, 0, .865), (0, 0, -1)), ((0, 0, .945), (0, 0, 1)), ((q*.115, 0, 0), (-q, 0, 0))], lambda c, q=q: c.x*q > .08 and .83 < c.z < .98, .016, 'plate', .008)
    h.obj(P, 'Legs'); h.obj(gloves(h), 'Gloves'); h.boots(top=.40, sole=.058, shaft=.064, chunky=1.05); belt(h, .985, (.150, .118), 'trim'); h.box((0, -.108, .985), (.060, .026, .050), 'core', {'pelvis': 1})
    for q, S in ((1, '_l'), (-1, '_r')):
        h.ring_x(q, [(hx-.225, .038, .036, .056, hz), (hx-.215, .052, .050, .056, hz), (hx-.17, .062, .060, .055, hz), (hx-.07, .060, .058, .054, hz), (hx-.045, .054, .052, .053, hz), (hx-.040, .058, .056, .053, hz), (hx-.015, .055, .053, .053, hz), (hx-.008, .040, .038, .053, hz)], 'gaunt', {'lowerarm'+S: 1}, caps=(False, False), square=.8, n=24)
        h.box((q*(hx-.13), .055, hz+.062), (.115, .042, .020), 'plate', {'lowerarm'+S: 1}, .007); h.box((q*(hx-.13), .055, hz+.072), (.085, .014, .010), 'core', {'lowerarm'+S: 1}, .003)
        h.box((q*(hx+.058), .045, hz+.024), (.062, .060, .014), 'plate', {'hand'+S: 1}, .005)
        h.shell((q*(B['upperarm_l'].x+.022), .053, hz+.004), (.100, .092, .092), 'plate', {'upperarm'+S: .7, 'clavicle'+S: .3}, a0=-10, tilt=q*20); h.shell((q*(B['upperarm_l'].x+.066), .054, hz-.020), (.086, .080, .078), 'trim', {'upperarm'+S: 1}, a0=-4, tilt=q*32)
        w = h.foot_w(q); h.ring_z([(.405, .058, .064, q*fx, .066), (.41, .070, .076, q*fx, .066), (.435, .074, .080, q*fx, .064), (.450, .064, .070, q*fx, .062)], 'plate', {('calf_l' if q > 0 else 'calf_r'): 1}, caps=(False, False)); h.box((q*fx, -.020, .30), (.052, .024, .15), 'plate', {('calf_l' if q > 0 else 'calf_r'): 1}, .008); h.box((q*fx, -.031, .30), (.012, .010, .11), 'core', {('calf_l' if q > 0 else 'calf_r'): 1}, .003)
    h.box((0, .150, 1.29), (.13, .055, .15), 'trim', {'spine_03': 1}, .015)
    for q in (1, -1): h.tube([(q*.045, .175, 1.23), (q*.045, .182, 1.25), (q*.045, .182, 1.33), (q*.045, .175, 1.35)], [.014, .020, .020, .014], 'core', {'spine_03': 1}, 12)
    # blaster in the right fist: grip along y, barrel along the knuckles
    gx, gz = -(hx+.078), hz-.026; W = {'hand_r': 1.0}
    h.tube([(gx+.012, .085, gz), (gx, .04, gz), (gx-.004, -.02, gz)], [.016, .018, .019], 'grip', W, 10)
    TM = Matrix.Rotation(math.radians(-11.6), 3, 'Z'); TL = lambda p: V((gx, 0, 0))+TM@(V(p)-V((gx, 0, 0)))   # barrel follows the aim line of the pistol clips
    def bar(prof, y, part, z=gz, n=16, sq=.75): 
        f = lambda c: math.copysign(abs(c)**sq, c); h.loft([[TL((gx-dx, y+ry*f(math.cos(2*math.pi*i/n)), z+rz*f(math.sin(2*math.pi*i/n)))) for i in range(n)] for dx, ry, rz in prof], part, W)
    bar(((-.075, .016, .014), (-.068, .032, .024), (.02, .036, .027), (.10, .034, .027), (.115, .030, .024)), -.046, 'weapon'); bar(((.115, .022, .018), (.120, .026, .021), (.215, .026, .021), (.22, .020, .016)), -.050, 'plate'); bar(((.10, .012, .012), (.255, .012, .012), (.262, .008, .008)), -.050, 'core', sq=1.0); bar(((.215, .030, .025), (.222, .034, .028), (.246, .034, .028), (.252, .026, .021)), -.050, 'trim')
    bar(((-.05, .006, .008), (-.045, .010, .012), (.085, .010, .012), (.09, .006, .008)), -.088, 'core'); h.box((gx-.045, .000, gz), (.030, .020, .022), 'plate', W, .005)
    K = np.array
    def paint(t):
        WH, PK, HP, DK, GL = K([.88, .86, .90]), K([.95, .42, .66]), K([.98, .22, .55]), K([.115, .10, .14]), K([1., .22, .62]); is_, put, band, step = t.is_, t.put, t.band, t.step; x, y, z, ax, n = t.x, t.y, t.z, t.ax, t.n
        put(is_('suit'), DK*1.25, r=.6); put(is_('suit')*(ax > .15)[:, None]*(n[:, 2] > .1)[:, None]*band(y-.055, .012), PK*.9); put(is_('suit')*(np.abs(n[:, 0]) > .6)[:, None]*(ax < .2)[:, None]*step(1.3-z), PK*.85); put(is_('suit')*(np.abs(n[:, 0]) > .6)[:, None]*(ax < .2)[:, None]*band(np.mod(z, .03)-.015, .0012), DK); put(is_('collar'), WH); put(is_('collar')*band((t.p-K(NP))@K(NN)-.030, .003), HP, GL*.8)
        put(is_('plate'), WH, r=.32, mt=.05); chest = is_('plate')*(z > 1.17)[:, None]*(ax < .17)[:, None]; fr = chest*(y < 0)[:, None]
        put(fr*step(1.262+.32*ax-z), PK); put(fr*band(z-1.262-.32*ax, .0028), DK); put(fr*band(x, .0022)*step(z-1.262), DK*2); rr = np.hypot(x, z-1.345); put(fr*step(.034-rr), DK*1.5); put(fr*band(rr-.026, .0045), HP, GL*1.4); put(fr*step(.013-rr), HP, GL*1.8); put(fr*band(z-1.300-.32*ax, .003)*step(ax-.045), PK); put(chest*(y > 0)[:, None]*band(ax-.082, .006), PK)
        put(is_('plate')*(z < 1.16)[:, None]*(z > .98)[:, None]*(ax < .1)[:, None]*band(np.mod(z, .05)-.025, .0018), PK); th = is_('plate')*(z < .87)[:, None]*(z > .58)[:, None]; put(th*step(.655+.2*(ax-.05)-z), PK); put(th*band(z-.668-.2*(ax-.05), .003), DK); put(is_('plate')*(z < .59)[:, None]*(z > .46)[:, None]*band(z-.525+.3*np.abs(ax-fx), .0045), HP, GL*.7); sh = is_('plate')*(ax > .15)[:, None]*(ax < .32)[:, None]*(z > 1.3)[:, None]; put(sh*band(z-1.435, .004), HP, GL*.7); put(sh*step(1.424-z), PK)
        put(is_('trim'), PK*.95, r=.3, mt=.25); put(is_('pants'), DK*1.3, r=.6); put(is_('pants')*(np.abs(n[:, 0]) > .5)[:, None]*(ax > .1)[:, None]*band(y-.035, .008), PK*.9)
        put(is_('boot'), WH, r=.35); put(is_('boot')*step(-(y+.075)-.25*(z-.05)), PK); put(is_('boot')*band(y+.075+.25*(z-.05), .0025), DK); put(is_('boot')*band(z-.175, .009), DK*1.4); put(is_('boot')*band(z-.205, .003), HP, GL*.7); put(is_('boot')*step(y-.105)*step(.16-z), PK); put(is_('sole'), DK*1.3); put(is_('sole')*band(z-.030, .004), HP, GL*1.2)
        put(is_('glove'), DK*1.3, r=.5); put(is_('glove')*step(ax-(hx+.125)), PK*.9); put(is_('gaunt'), WH, r=.3, mt=.05); put(is_('gaunt')*step(ax-(hx-.045)), PK); put(is_('gaunt')*band(ax-(hx-.075), .0035), HP, GL*1.4); put(is_('gaunt')*band(ax-(hx-.175), .003), DK)
        put(is_('weapon'), WH*.95, r=.3, mt=.1); put(is_('weapon')*band(-x-(hx+.10), .010), PK); put(is_('grip'), DK, r=.8); put(is_('core'), GL, GL*2.2, r=.2); t.wear('plate', 'gaunt', 'boot')
    of = h.bake('nova_outfit', paint, None, (.6, .5, .6))
    ho = next(o for o in h.load('hair/Hair_Long') if o.type == 'MESH')
    for v in ho.data.vertices:      # chin-length bob with a slightly fuller crown
        c = v.co; k = ss(1.70, 1.62, c.z)
        if c.z < 1.63: c.z = 1.63-(1.63-c.z)*.50
        c.x *= 1.0+.05*k; c.y = .01+(c.y-.01)*(1.0+.03*k)
    hm = h.mat('HeroHair', Base_Color=(.90, .16, .42, 1), Roughness=.42)
    hb = h.scalp('Hair_BuzzedFemale'); hl = bmesh.new()
    for x, dx, L, cu in ((-.030, .55, .080, .5), (-.008, .8, .084, .6), (.016, 1., .078, .5), (.038, 1.1, .070, .3), (-.048, -.2, .064, -.1)):
        r = h.bvh.ray_cast(V((x, -.3, 1.735)), V((0, 1, -.10)).normalized())
        if r[0] is not None: h.lock(hl, r[0], r[1], (V((dx, -.4, .15))-r[1]*V((dx, -.4, .15)).dot(r[1])).normalized(), L, .0135, .6, cu)
    hb.free(); bmesh.ops.recalc_face_normals(hl, faces=hl.faces); a = h.obj(hl, 'Locks', False)
    for o in (a, ho, h.brows): o.data.materials.clear(); o.data.materials.append(hm)
    hair = h.join([a, ho, h.brows], 'Hair'); fp = h.first_person(.26); h.bind([(skin, 'Skin'), (hair, 'Hair'), (h.eyes, 'Eyes'), (of, 'Outfit'), (fp, 'FPArms')])
    h.import_clips({'UAL1': {**LOCO, 'Pistol_Idle_Loop': 'PistolIdle', 'Pistol_Shoot': 'PistolShoot', 'Pistol_Reload': 'PistolReload', 'Spell_Simple_Shoot': 'SpellShoot', 'Dance_Loop': 'Dance'}, 'UAL2': {'Yes': 'IdleYes', 'Idle_FoldArms_Loop': 'IdleFoldArms'}})
    base = h.grab('Idle', 5); fist = h.grab('PistolIdle', 3, lambda n: GRIP(n) and n.endswith('_r'))
    def arms(p, lx, ly, lz, rx, ry, rz, bend=0, open_=True):
        for n, (q, l) in fist.items(): p.pb[n].rotation_quaternion = q
        C.view_layer.update(); p.turn('spine_02', (1, 0, 0), bend); p.turn('spine_03', (1, 0, 0), bend); p.reach('l', (lx, ly, lz), (.8, .4, -.4)); p.reach('r', (rx, ry, rz), (-.8, .4, -.4))
    h.author('Push', [(1, lambda p: arms(p, .22, -.20, 1.25, -.22, -.20, 1.25, 0)), (5, lambda p: arms(p, .30, .02, 1.30, -.30, .02, 1.30, -8)), (9, lambda p: arms(p, .26, -.56, 1.32, -.26, -.56, 1.32, 12)), (15, lambda p: arms(p, .30, -.54, 1.33, -.30, -.54, 1.33, 9)), (24, lambda p: arms(p, .22, -.20, 1.25, -.22, -.20, 1.25, 0))], base)
    h.author('Deploy', [(1, lambda p: arms(p, .20, -.18, 1.20, -.24, -.12, 1.10)), (6, lambda p: arms(p, .12, -.12, 1.02, -.24, -.10, 1.08, 14)), (11, lambda p: arms(p, .10, -.55, 1.42, -.24, -.10, 1.10, 2)), (22, lambda p: arms(p, .11, -.55, 1.40, -.24, -.10, 1.10, 2)), (30, lambda p: arms(p, .20, -.18, 1.20, -.24, -.12, 1.10))], base)
    h.author('Transform', [(1, lambda p: arms(p, .20, -.18, 1.15, -.20, -.18, 1.15)), (8, lambda p: arms(p, .06, -.24, 1.12, -.06, -.24, 1.12, 16)), (15, lambda p: arms(p, .52, -.05, 1.70, -.52, -.05, 1.70, -10)), (30, lambda p: arms(p, .50, -.06, 1.72, -.50, -.06, 1.72, -9)), (40, lambda p: arms(p, .20, -.18, 1.15, -.20, -.18, 1.15))], base)
    return h, [skin, hair, h.eyes, of, fp]

# =====================================================================================  RAVEN
def raven():
    h = Hero(SRC, False, 9); NP, NN = neck_plane(h); B = h.B; hx, hz = B['hand_l'].x, B['hand_l'].z; fx = B['foot_l'].x; h.iris((1.1, .5, 1.6))
    skin = skin_head(h, NP, NN); hb_ = bmesh.new(); hb_.from_mesh(skin.data); h.drop(hb_, lambda c: c.z > 1.615); hb_.to_mesh(skin.data); hb_.free()
    bpy.data.objects.remove(h.eyes); h.eyes = None
    bm = suit_top(h, NP, NN, 5, lambda c: .012, bottom=.95, neck=.055)
    h.panel(bm, [((.175, 0, 0), V((1, 0, .1)).normalized()), ((-.175, 0, 0), V((-1, 0, .1)).normalized()), ((0, 0, 1.235), (0, 0, -1)), ((0, 0, 1.455), (0, 0, 1)), ((0, -.005, 0), (0, 1, 0))], lambda c: c.y < .02 and 1.2 < c.z < 1.49 and abs(c.x) < .21, .026, 'plate', .012)
    for i, (z0, z1, w) in enumerate(((1.155, 1.222, .125), (1.080, 1.143, .115), (1.005, 1.068, .110))): h.panel(bm, [((w, 0, 0), (1, 0, 0)), ((-w, 0, 0), (-1, 0, 0)), ((0, 0, z0), (0, 0, -1)), ((0, 0, z1), (0, 0, 1))], lambda c: c.y < 0 and .98 < c.z < 1.235 and abs(c.x) < .15, .015, 'plate', .008)
    h.panel(bm, [((.165, 0, 0), V((1, 0, .1)).normalized()), ((-.165, 0, 0), V((-1, 0, .1)).normalized()), ((0, 0, 1.19), (0, 0, -1)), ((0, 0, 1.46), (0, 0, 1))], lambda c: c.y > .05 and 1.15 < c.z < 1.5 and abs(c.x) < .2, .024, 'plate', .012); h.obj(bm, 'Suit')
    # helmet mask
    hm_ = h.bm(16); h.cut(hm_, NP+NN*.065, -NN); h.drop(hm_, lambda c: abs(c.x) > .15 or c.z < 1.55); h.offset(hm_, lambda c: .022); h.setpart(hm_, 'helm')
    e = h.bedges(hm_, lambda c: True); e = h.extrude(hm_, e, lambda c: V((c.x*1.05, .02+(c.y-.02)*1.05, c.z-.012)), 'trim'); h.extrude(hm_, e, lambda c: V((c.x*.86, .02+(c.y-.02)*.86, c.z)), 'trim'); h.obj(hm_, 'Helmet'); W = {'Head': 1.}
    for q in (1, -1):
        h.tube([(q*.078, .02, 1.745), (q*.112, .055, 1.785), (q*.128, .13, 1.835), (q*.120, .215, 1.865)], [.020, .020, .013, .002], 'trim', W, 8, flat=.55); h.tube([(q*.088, -.02, 1.655), (q*.104, .02, 1.665), (q*.108, .07, 1.690)], [.008, .016, .004], 'plate', W, 8)
        h.tube([(q*.022, -.121, 1.703), (q*.045, -.116, 1.709), (q*.070, -.098, 1.722)], [.0045, .0085, .003], 'core', W, 8, flat=.7)
    h.box((0, -.125, 1.645), (.052, .024, .060), 'plate', W, .010)
    P = pants(h, 6, lambda c: .013+.008*ss(.95, .8, c.z)*ss(.5, .62, c.z), .26)
    for q in (1, -1):
        h.panel(P, [((0, 0, .60), (0, 0, -1)), ((0, 0, .80), V((q*.2, 0, 1)).normalized()), ((q*.055, 0, 0), (-q, 0, 0)), ((0, .06, 0), (0, 1, 0))], lambda c, q=q: c.x*q > .03 and c.y < .08 and .55 < c.z < .86, .018, 'plate', .010); h.panel(P, [((0, 0, .47), (0, 0, -1)), ((0, 0, .585), (0, 0, 1)), ((q*.055, 0, 0), V((-q, 0, -.15)).normalized()), ((q*.17, 0, 0), V((q, 0, -.15)).normalized()), ((0, 0, 0), (0, 1, 0))], lambda c, q=q: c.x*q > .02 and c.y < .02 and .4 < c.z < .7, .024, 'plate', .010)
    h.obj(P, 'Legs'); h.obj(gloves(h, .006), 'Gloves'); h.boots(top=.40, sole=.055, shaft=.075, wid=1.08, chunky=1.08); belt(h, .972, (.180, .136)); h.box((0, -.128, .972), (.075, .026, .060), 'trim', {'pelvis': 1}, .010)
    for a in range(-4, 5):   # armoured tassets hanging from the belt
        if a == 0: continue
        t = a*.33; c = V((math.sin(t)*.190, .022-math.cos(t)*.146, .875)); h.box(c, (.056, .012, .150), 'skirt', {'pelvis': .55, ('thigh_l' if a > 0 else 'thigh_r'): .45}, .006, Quaternion((0, 0, 1), t)@Quaternion((1, 0, 0), .10))
    for q, S in ((1, '_l'), (-1, '_r')):
        ux = B['upperarm_l'].x; w1 = {'upperarm'+S: .7, 'clavicle'+S: .3}
        h.shell((q*(ux+.020), .062, hz+.012), (.130, .118, .110), 'plate', w1, a0=-12, tilt=q*16); h.shell((q*(ux+.066), .062, hz-.006), (.118, .108, .100), 'trim', {'upperarm'+S: 1}, a0=-8, tilt=q*26); h.shell((q*(ux+.108), .064, hz-.024), (.102, .094, .088), 'plate', {'upperarm'+S: 1}, a0=-6, tilt=q*36)
        h.tube([(q*(ux+.01), .062, hz+.115), (q*(ux+.055), .066, hz+.165), (q*(ux+.115), .072, hz+.200)], [.020, .013, .002], 'trim', w1, 8)
        h.ring_x(q, [(hx-.215, .044, .042, .070, hz), (hx-.205, .060, .058, .070, hz), (hx-.12, .060, .058, .068, hz), (hx-.02, .049, .046, .066, hz), (hx-.012, .040, .038, .066, hz)], 'gaunt', {'lowerarm'+S: 1}, caps=(False, False), square=.82, n=22); h.box((q*(hx-.11), .068, hz+.062), (.15, .034, .022), 'plate', {'lowerarm'+S: 1}, .008)
        k = 'calf_l' if q > 0 else 'calf_r'; h.box((q*fx, -.022, .30), (.066, .030, .19), 'plate', {k: 1}, .010); h.box((q*(hx+.062), .058, hz+.026), (.070, .072, .016), 'plate', {'hand'+S: 1}, .006)
        # sword: grip along y, blade towards the thumb side
        gx, gz = q*(hx+.086), hz-.030; W = {'hand'+S: 1.}
        h.tube([(gx, .150, gz), (gx, .140, gz), (gx, .13, gz), (gx, -.035, gz)], [.010, .020, .013, .014], 'grip', W, 10); h.box((gx, -.046, gz), (.036, .026, .100), 'trim', W, .007); h.tube([(gx, -.040, gz+.03), (gx, -.075, gz+.052)], [.012, .003], 'trim', W, 6)
        def bl(sc, prt, zz=0): return [[(gx+u*sc[0]*wd, y, gz+zz+v*sc[1]*wd) for u, v in ((-1, 0), (0, .5), (1, 0), (0, -.5))] for y, wd in ((-.058, 1.), (-.10, .95), (-.55, .90), (-.88, .80), (-.98, .45), (-1.04, .02))]
        # blade edge lies in the swing plane (z at rest)
        R = [[(gx+v*.011*wd, y, gz+u*.030*wd-.030*(1-wd)) for u, v in ((-1, 0), (-.3, 1), (1, 0), (-.3, -1))] for y, wd in ((-.058, 1.), (-.12, .94), (-.55, .88), (-.86, .80), (-.96, .50), (-1.03, .03))]; h.loft(R, 'blade', W, name='Blade')
        R = [[(gx+v*.0055, y, gz-.033*wd-.030*(1-wd)+u*.0065) for u, v in ((-1, 0), (0, 1), (1, 0), (0, -1))] for y, wd in ((-.075, 1.), (-.12, .94), (-.55, .88), (-.86, .80), (-.96, .50), (-1.035, .03))]; h.loft(R, 'core', W, name='Edge')
    K = np.array
    def paint(t):
        BK, PU, DP, ST, GL = K([.115, .108, .140]), K([.36, .15, .58]), K([.13, .07, .20]), K([.34, .33, .40]), K([.62, .20, 1.]); is_, put, band, step = t.is_, t.put, t.band, t.step; x, y, z, ax, n = t.x, t.y, t.z, t.ax, t.n
        put(is_('suit'), DP*1.1, r=.7); put(is_('suit')*band(np.mod(z+ax*.3, .028)-.014, .0012), BK*.6); put(is_('suit')*(ax > .225)[:, None]*(n[:, 2] > .1)[:, None]*band(y-.066, .013), PU)
        put(is_('plate'), BK*1.35, r=.30, mt=.55); ch = is_('plate')*(z > 1.23)[:, None]*(ax < .19)[:, None]*(z < 1.5)[:, None]; fr = ch*(y < 0)[:, None]; put(fr*band(z-1.300-.45*ax, .0045), GL, GL*1.5); put(fr*step(z-1.318-.45*ax), PU*.85, r=.35); put(fr*band(x, .003), BK*.6); r = np.hypot(x, (z-1.285)); put(fr*step(.020-r), GL, GL*2.); bk = ch*(y > 0)[:, None]; w = np.abs(z-1.36+.9*np.abs(ax-.055)); put(bk*band(w, .006)*step(.13-ax), GL, GL*1.3)
        ab = is_('plate')*(z < 1.225)[:, None]*(z > 1.0)[:, None]; put(ab*band(x, .002), BK*.5); th = is_('plate')*(z < .87)[:, None]*(z > .46)[:, None]; put(th*band(z-.70+.35*np.abs(ax-fx), .0045), GL, GL*.9); put(th*band(z-.53+.35*np.abs(ax-fx), .0045), GL, GL*.9); sh = is_('plate')*(ax > .17)[:, None]*(ax < .45)[:, None]*(z > 1.3)[:, None]; put(sh*band(z-1.452, .0045), GL, GL*1.0)
        put(is_('trim'), PU, r=.3, mt=.5); put(is_('helm'), BK*1.2, r=.28, mt=.5); put(is_('helm')*(y < -.02)[:, None]*step(1.690-.10*ax-z), BK*.75); put(is_('helm')*(y < -.02)[:, None]*band(z-1.690+.10*ax, .002), PU); put(is_('helm')*(n[:, 1] < -.2)[:, None]*band(np.mod(z, .013)-.0065, .0018)*step(1.655-z)*step(.055-ax), BK*.35); put(is_('helm')*band(ax-.052, .0022)*step(z-1.74), PU, GL*.5)
        put(is_('pants'), BK*1.5, r=.85); put(is_('strap'), BK*.9, r=.5); put(is_('strap')*band(z-.972, .003), PU, GL*.4); put(is_('skirt'), BK*1.3, r=.32, mt=.5); put(is_('skirt')*band(z-.825, .0045), GL, GL*.9); put(is_('boot'), BK*1.15, r=.45, mt=.2); put(is_('boot')*step(-(y+.075)-.25*(z-.05)), PU*.9); put(is_('boot')*band(z-.19, .010), PU*.8); put(is_('sole'), BK*.7); put(is_('sole')*band(z-.030, .0035), GL, GL*.8)
        put(is_('glove'), BK*1.1, r=.5); put(is_('gaunt'), BK*1.3, r=.3, mt=.5); put(is_('gaunt')*band(ax-(hx-.04), .004), GL, GL*1.2); put(is_('gaunt')*band(ax-(hx-.175), .008), PU); put(is_('grip'), DP*.7, r=.85); put(is_('grip')*band(np.mod(y+z*2, .022)-.011, .003), PU); put(is_('blade'), ST, r=.16, mt=.9); put(is_('core'), GL, GL*2.2, r=.2); t.cloth('suit', 'pants'); t.wear('plate', 'helm', 'blade')
    of = h.bake('raven_outfit', paint, None)
    hb = h.scalp(); hb.free(); hl = bmesh.new()     # warrior tail from under the helmet
    for i in range(26):
        a = random.uniform(-.9, .9); rt = V((math.sin(a)*.045, .118+.02*math.cos(a*2), 1.735+random.uniform(-.03, .035))); h.lock(hl, rt, V((math.sin(a)*.4, .9, .15)).normalized(), V((math.sin(a)*.35, .25, -.85)).normalized(), random.uniform(.22, .34), .015, .75, random.uniform(-.25, .25), 8, .5)
    bmesh.ops.recalc_face_normals(hl, faces=hl.faces); a = h.obj(hl, 'Tail', False); hm = h.mat('HeroHair', Base_Color=(.045, .022, .075, 1), Roughness=.42)
    for o in (a, h.brows): o.data.materials.clear(); o.data.materials.append(hm)
    hair = h.join([a, h.brows], 'Hair'); fp = h.first_person(.45); h.bind([(skin, 'Skin'), (hair, 'Hair'), (of, 'Outfit'), (fp, 'FPArms')])
    h.import_clips({'UAL1': {**LOCO, 'Sword_Idle': 'SwordIdleSrc', 'Roll': 'Roll'}, 'UAL2': {'Sword_Regular_A': 'SrcA', 'Sword_Regular_B': 'SrcB', 'Sword_Regular_C': 'SrcC', 'Sword_Block': 'SrcBlock', 'Idle_FoldArms_Loop': 'IdleFoldArms', 'Yes': 'IdleYes'}})
    base = h.grab('SwordIdleSrc', 5); idle = h.grab('Idle', 5); fist = h.grab('PunchCross', 1, GRIP)
    for n in ('root', 'pelvis', 'thigh_l', 'calf_l', 'foot_l', 'ball_l', 'thigh_r', 'calf_r', 'foot_r', 'ball_r', 'spine_01', 'spine_02', 'spine_03', 'neck_01', 'Head'): base[n] = idle[n]
    base.update(fist)
    def pose(p, R, Rf, Rt, L, Lf, Lt, yaw=0, lean=0):
        """wrist targets + knuckle and blade directions for both swords"""
        for n in ('spine_01', 'spine_02', 'spine_03'): sw(p, n, yaw/3); p.turn(n, (1, 0, 0), lean/3)
        sw(p, 'neck_01', -yaw*.45); sw(p, 'Head', -yaw*.45); p.reach('r', R, (-.7, .5, -.5)); p.hand('r', Rf, Rt); p.reach('l', L, (.7, .5, -.5)); p.hand('l', Lf, Lt)
    G = lambda p, b=0: pose(p, (-.27, -.24, 1.20+b), (.15, -1, .1), (-.25, -.75, .62), (.27, -.20, 1.12+b), (-.15, -1, .1), (.35, -.70, .55), 0, 4)
    h.author('BladeIdle', [(1, lambda p: G(p)), (31, lambda p: G(p, .012)), (60, lambda p: G(p))], base)
    # 1: right diagonal cut, 2: left cross cut, 3: both blades overhead smash
    h.author('Slash1', [(1, lambda p: G(p)), (4, lambda p: pose(p, (-.42, .08, 1.62), (-.3, -.3, 1), (-.5, .65, .6), (.26, -.24, 1.12), (-.15, -1, .1), (.35, -.7, .55), -34, 0)), (8, lambda p: pose(p, (.02, -.58, 1.28), (.2, -1, -.1), (.55, -.85, -.1), (.30, -.10, 1.08), (-.1, -1, 0), (.5, -.6, .5), 22, 10)), (11, lambda p: pose(p, (.26, -.38, 1.02), (.8, -.6, -.3), (.9, .1, -.45), (.32, .0, 1.05), (0, -1, 0), (.6, -.4, .5), 40, 12)), (18, lambda p: G(p))], base)
    h.author('Slash2', [(1, lambda p: pose(p, (.10, -.36, 1.06), (.5, -.9, -.2), (.7, -.4, -.4), (.36, .06, 1.50), (.3, -.4, .9), (.6, .5, .6), 28, 4)), (4, lambda p: pose(p, (.02, -.36, 1.08), (.4, -.9, -.2), (.5, -.6, -.3), (.42, .08, 1.62), (.3, -.3, 1), (.5, .65, .6), 34, 0)), (8, lambda p: pose(p, (-.22, -.20, 1.10), (0, -1, 0), (-.4, -.7, .5), (-.02, -.58, 1.28), (-.2, -1, -.1), (-.55, -.85, -.1), -22, 10)), (11, lambda p: pose(p, (-.32, -.02, 1.08), (0, -1, 0), (-.5, -.6, .5), (-.26, -.38, 1.02), (-.8, -.6, -.3), (-.9, .1, -.45), -40, 12)), (18, lambda p: G(p))], base)
    h.author('Slash3', [(1, lambda p: G(p)), (6, lambda p: pose(p, (-.20, .02, 1.86), (0, .1, 1), (-.1, 1, .35), (.20, .02, 1.86), (0, .1, 1), (.1, 1, .35), 0, -16)), (11, lambda p: pose(p, (-.13, -.60, 1.22), (0, -1, -.4), (.10, -.8, -.45), (.13, -.60, 1.22), (0, -1, -.4), (-.10, -.8, -.45), 0, 24)), (15, lambda p: pose(p, (-.12, -.50, .98), (0, -.8, -.7), (.10, -.6, -.75), (.12, -.50, .98), (0, -.8, -.7), (-.10, -.6, -.75), 0, 28)), (26, lambda p: G(p))], base)
    X = lambda p, k=0: pose(p, (-.17, -.44-k, 1.16), (.1, -1, .1), (.62, -.12, .78), (.17, -.49-k, 1.16), (-.1, -1, .1), (-.62, -.12, .78), 0, 5)
    h.author('Deflect', [(1, lambda p: G(p)), (5, lambda p: X(p)), (30, lambda p: X(p, .015)), (60, lambda p: X(p))], base)
    h.author('Rush', [(1, lambda p: G(p)), (4, lambda p: pose(p, (-.34, .22, 1.08), (-.2, .2, -1), (-.2, .9, .1), (.34, .22, 1.08), (.2, .2, -1), (.2, .9, .1), 0, 26)), (12, lambda p: pose(p, (-.34, .24, 1.08), (-.2, .2, -1), (-.2, .9, .1), (.34, .24, 1.08), (.2, .2, -1), (.2, .9, .1), 0, 28)), (15, lambda p: pose(p, (.18, -.52, 1.20), (.6, -.8, 0), (.8, -.5, 0), (-.18, -.52, 1.20), (-.6, -.8, 0), (-.8, -.5, 0), 0, 14)), (24, lambda p: G(p))], base)
    h.author('Transform', [(1, lambda p: G(p)), (8, lambda p: X(p, -.05)), (16, lambda p: pose(p, (-.50, -.02, 1.74), (-.6, 0, .8), (-.35, -.1, 1), (.50, -.02, 1.74), (.6, 0, .8), (.35, -.1, 1), 0, -14)), (30, lambda p: pose(p, (-.50, -.03, 1.75), (-.6, 0, .8), (-.35, -.1, 1), (.50, -.03, 1.75), (.6, 0, .8), (.35, -.1, 1), 0, -13)), (40, lambda p: G(p))], base)
    for a in [a for a in h.clips if a.name.startswith('Src') or a.name == 'SwordIdleSrc']:
        tr = h.arm.animation_data.nla_tracks[a.name]; h.arm.animation_data.nla_tracks.remove(tr); h.clips.remove(a); bpy.data.actions.remove(a)
    return h, [skin, hair, of, fp]

def shared():
    """Clips for heroes built on the male base that have no authored set of their own (STRIKER)."""
    h = Hero(SRC, False, 1); h.import_clips({'UAL1': {'Idle_Loop': 'Idle_', 'Punch_Cross': 'P_'}}); base = h.grab('Idle_', 5); fist = h.grab('P_', 1, GRIP); base.update(fist)
    def pose(p, r, l, lean=0, dr=(0, -1, 0), dl=(0, -1, 0), yaw=0, head=0):
        for n in ('spine_01', 'spine_02', 'spine_03'): sw(p, n, yaw/3); p.turn(n, (1, 0, 0), lean/3)
        p.turn('Head', (1, 0, 0), head); sw(p, 'Head', -yaw*.8); p.reach('r', r, (-.8, .4, -.4)); p.reach('l', l, (.8, .4, -.4)); p.hand('r', dr, (.3, 0, 1)); p.hand('l', dl, (-.3, 0, 1))
    rest = lambda p: pose(p, (-.28, -.10, .98), (.28, -.10, .98)); burst = lambda p, k=0: pose(p, (-.66, .06, 1.30+k), (.66, .06, 1.30+k), -20, (-1, -.2, .1), (1, -.2, .1), 0, -16)
    h.author('PowerUp', [(1, rest), (8, lambda p: pose(p, (.10, -.30, 1.22), (-.10, -.30, 1.22), 34, (.6, -.6, .5), (-.6, -.6, .5), 0, 18)), (15, burst), (22, lambda p: burst(p, .02)), (32, burst), (42, rest)], base)
    h.author('DashPose', [(1, rest), (4, lambda p: pose(p, (-.38, .38, 1.12), (.38, .38, 1.12), 34, (-.2, .9, -.2), (.2, .9, -.2), 0, -24)), (12, lambda p: pose(p, (-.38, .40, 1.12), (.38, .40, 1.12), 36, (-.2, .9, -.2), (.2, .9, -.2), 0, -24)), (20, rest)], base)
    h.author('BigThrow', [(1, rest), (5, lambda p: pose(p, (-.52, .22, 1.50), (.20, -.46, 1.42), -6, (-.3, .3, 1), (0, -1, 0), -38)), (9, lambda p: pose(p, (-.02, -.62, 1.44), (.32, .02, 1.14), 14, (0, -1, 0), (0, -1, 0), 30)), (13, lambda p: pose(p, (.14, -.56, 1.26), (.34, .10, 1.10), 18, (.3, -1, -.2), (0, -1, 0), 38)), (22, rest)], base)
    for a in [a for a in h.clips if a.name.endswith('_')]: h.arm.animation_data.nla_tracks.remove(h.arm.animation_data.nla_tracks[a.name]); h.clips.remove(a); bpy.data.actions.remove(a)
    for im in bpy.data.images: im.scale(4, 4)
    h.bind([(h.eyes, 'Eyes')]); return h, [h.eyes]

if WHO == 'shared':
    h, objs = shared(); keep = set(objs)
    for o in [o for o in bpy.data.objects if o not in keep and o is not h.arm]: bpy.data.objects.remove(o)
    h.export(f'{OUT}/shared_male.glb', objs, f'{PREV}/shared.blend' if PREV else None); print('DONE shared'); sys.exit()
h, objs = {'hawk': hawk, 'nova': nova, 'raven': raven}[WHO]()
keep = set(objs)
for o in [o for o in bpy.data.objects if o not in keep and o is not h.arm]: bpy.data.objects.remove(o)
os.makedirs(f'{OUT}/{WHO}', exist_ok=True)
h.export(f'{OUT}/{WHO}/{WHO}.glb', objs, f'{PREV}/{WHO}.blend' if PREV else None); print('DONE', WHO)
