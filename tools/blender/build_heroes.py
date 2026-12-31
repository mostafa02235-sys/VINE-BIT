"""Builds STRIKER, HAWK, NOVA and RAVEN. Run: python3 build_heroes.py <cc0_assets_dir> <characters_dir> <hero> [preview_dir]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from herokit import *
SRC, OUT, WHO = sys.argv[1:4]; PREV = sys.argv[4] if len(sys.argv) > 4 else None
LOCO = {'Idle_Loop': 'Idle', 'Walk_Loop': 'Walk', 'Jog_Fwd_Loop': 'Run', 'Sprint_Loop': 'Sprint', 'Jump_Start': 'Jump', 'Jump_Loop': 'Fall', 'Jump_Land': 'Land', 'Crouch_Idle_Loop': 'CrouchIdle', 'Crouch_Fwd_Loop': 'CrouchWalk', 'Hit_Chest': 'Hit', 'Death01': 'Eliminated', 'Punch_Cross': 'PunchCross'}
LOCO2 = {'Slide_Start': 'SlideStart', 'Slide_Loop': 'Slide', 'Slide_Exit': 'SlideExit', 'Hit_Knockback': 'Knockback'}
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
def tidy(bm, edges, co, no, harm=3):
    """Smooths a cut opening: keeps it on its plane and low-passes the radius, so hems and necklines are clean curves."""
    vs = list({v for e in edges for v in e.verts}); no = V(no).normalized(); co = V(co)
    if len(vs) < 8: return
    c = sum((v.co for v in vs), V())/len(vs); a = no.orthogonal().normalized(); b = no.cross(a); h = sum((v.co-co).dot(no) for v in vs)/len(vs)
    th = np.array([math.atan2((v.co-c).dot(b), (v.co-c).dot(a)) for v in vs]); r = np.array([math.hypot((v.co-c).dot(b), (v.co-c).dot(a)) for v in vs])
    X = np.stack([np.ones(len(vs))]+[f(k*th) for k in range(1, harm+1) for f in (np.cos, np.sin)], 1); r2 = X@np.linalg.lstsq(X, r, rcond=None)[0]; pc = co+no*((c-co).dot(no))
    for v, t, q in zip(vs, th, r2): v.co = c-no*((c-co).dot(no))+no*h+a*math.cos(t)*q+b*math.sin(t)*q
def nopelvis(h):
    """Hem weights: long tops hang from the pelvis instead of being dragged by the thighs."""
    def f(c, w):
        r = {}
        for n, x in w.items(): n = 'pelvis' if n.startswith('thigh') else n; r[n] = r.get(n, 0)+x
        return r
    return f
def hang(h, names, soft=.8):
    """Mixes the nearest of several chains into cloth weights."""
    np_ = nopelvis(h)
    def f(c, w):
        b = np_(c, w); n = min(names, key=lambda n: min((c-(h.chains[n][0][i]+h.chains[n][0][i+1])/2).length for i in range(len(h.chains[n][0])-1))); return h.cw(n, c, soft, b)
    return f
def strap(h, name, parent, p0, p1, part='strap', w=.012, buckle=True):
    """Loose webbing strap with a metal tip on its own spring chain."""
    p0, p1 = V(p0), V(p1); pts = [p0, p0.lerp(p1, .5), p1]; h.chain(name, parent, pts); W = lambda p: h.cw(name, p, .3)
    h.tube([p0.lerp(p1, i/8) for i in range(9)], w, part, W, 6, flat=.22); d = (p1-p0).normalized(); h.tube([p1-d*.012, p1-d*.010, p1+d*.012, p1+d*.014], [w*.6, w*1.25, w*1.15, w*.5], 'buckle', W, 8, flat=.4)
def buckle(h, c, sz, w, part='buckle', rot=None):
    """Frame + tongue."""
    x, y, z = sz; h.box(c, (x, y, z), part, w, .004, rot); h.box(V(c)+V((0, -y*.45, 0)), (x*.55, y*.5, z*.42), 'strap', w, .002, rot)
def sw(p, i, deg): p.turn(i, (0, 0, 1), deg)

# =====================================================================================  STRIKER
def striker():
    h = Hero(SRC, False, 7); NP, NN = V((0, 0.02, 1.523)), V((0, -0.40, 0.916)); B = h.B; hx, hz = B['hand_l'].x, B['hand_l'].z; fx = B['foot_l'].x; K = np.array
    h.chain('JackL', 'spine_01', [(.105, -.105, 1.09), (.115, -.125, 1.00), (.118, -.135, .895)]); h.chain('JackR', 'spine_01', [(-.105, -.105, 1.09), (-.115, -.125, 1.00), (-.118, -.135, .895)]); h.chain('JackB', 'spine_01', [(0, .150, 1.09), (0, .170, 1.00), (0, .175, .895)])
    h.chain('HairF', 'Head', [(.01, -.075, 1.800), (.02, -.115, 1.805), (.03, -.145, 1.775)]); h.chain('HairB', 'Head', [(0, .06, 1.825), (0, .115, 1.810), (0, .155, 1.765)]); h.chain('HairL', 'Head', [(.072, .02, 1.790), (.100, .025, 1.765), (.112, .03, 1.715)]); h.chain('HairR', 'Head', [(-.072, .02, 1.790), (-.100, .025, 1.765), (-.112, .03, 1.715)]); h.hair_chains = ['HairF', 'HairB', 'HairL', 'HairR']
    h.iris((1.9, .35, .16)); skin = skin_head(h, NP, NN, .075)
    # shirt
    bm = h.bm(3); h.cut(bm, (0, 0, .93), (0, 0, -1)); h.cut(bm, (.17, 0, 0), (1, 0, 0)); h.cut(bm, (-.17, 0, 0), (-1, 0, 0)); h.cut(bm, (0, .03, 0), (0, 1, 0)); h.cut(bm, NP+V((0, 0, .004)), NN); h.offset(bm, lambda c: .007); h.setpart(bm, 'shirt')
    e = h.bedges(bm, lambda c: (c-NP).dot(NN) > -.012); e = h.extrude(bm, e, lambda c: c+V((0, -.003, .014)), 'shirt'); h.extrude(bm, e, lambda c: c+V((0, .008, -.002)), 'shirt'); h.obj(bm, 'Shirt')
    # oversized jacket
    bm = h.bm(14); h.cut(bm, (0, 0, .930), (0, 0, -1)); h.cut(bm, (.668, 0, 0), (1, 0, 0)); h.cut(bm, (-.668, 0, 0), (-1, 0, 0)); h.cut(bm, NP-V((0, 0, .004)), NN); h.reweigh(bm, lambda c: abs(c.x) < .24 and c.z < 1.12, hang(h, ['JackL', 'JackR', 'JackB']))
    def jo(c):
        ax = abs(c.x)
        if ax < .23: z = c.z; t = .034+.022*ss(1.26, 1.06, z)-.012*ss(.985, .93, z)-.014*ss(1.38, 1.5, z); return t+.005*noise.noise(c*13)
        t = .029+.013*ss(.42, .60, ax)-.018*ss(.620, .668, ax); return t+.0055*math.sin(ax*88+c.z*18)*(math.exp(-((ax-.47)/.06)**2)+.9*math.exp(-((ax-.615)/.04)**2))+.003*noise.noise(c*16)
    h.offset(bm, jo); h.setpart(bm, 'jacket'); fr = lambda c: c.y < 0 and abs(c.x) < .17; a0, z0, a1, z1 = .020, .92, .082, 1.50; edge = lambda c: a0+(a1-a0)*(c.z-z0)/(z1-z0)
    for q in (1, -1): h.cut(bm, (q*a0, 0, z0), V((q*(z1-z0), 0, -(a1-a0))).normalized(), fr, False)
    h.drop(bm, lambda c: c.y < 0 and abs(c.x) < edge(c)-1e-4); isf = lambda c: c.y < .01 and abs(abs(c.x)-edge(c)) < .004
    e = h.bedges(bm, lambda c: c.z < .945 and abs(c.x) < .3); sc = lambda k, dz: (lambda c: V((c.x*k, .02+(c.y-.02)*k, c.z+dz)))
    for k, dz in ((1.030, -.006), (1.02, -.024), (1.0, -.024), (.95, -.004), (.93, .03)): e = h.extrude(bm, e, sc(k, dz), 'jrib')
    for q in (1, -1):
        e = h.bedges(bm, lambda c: c.x*q > .664); cc = V((0, .066, 1.456))
        for k, dx in ((1.12, .002), (1.12, .022), (1.05, .008), (.86, 0), (.82, -.02)): e = h.extrude(bm, e, lambda c: V((c.x+q*dx, cc.y+(c.y-cc.y)*k, cc.z+(c.z-cc.z)*k)), 'jrib')
    e = h.bedges(bm, lambda c: (c-NP).dot(NN) > -.03 and abs(c.x) < .2 and not isf(c)); col = lambda k, up: (lambda c: V((c.x*k, .02+(c.y-.02)*k, c.z))+NN*up)
    for k, up in ((.985, .016), (1.0, .026), (1.05, .026), (1.07, .008), (.95, 0), (.90, -.035), (.88, -.035)): e = h.extrude(bm, e, col(k, up), 'collar')
    e = h.bedges(bm, lambda c: c.y < .02 and abs(c.x) < .125 and .87 < c.z < 1.62); e = h.extrude(bm, e, lambda c: c+V((-.005 if c.x > 0 else .005, .006, 0))); h.extrude(bm, e, lambda c: c+V((.007 if c.x > 0 else -.007, .012, 0))); bm.normal_update()
    for q in (1, -1):
        h.panel(bm, [((q*.205, 0, 0), (-q, 0, 0)), ((q*.335, 0, 0), (q, 0, 0)), ((0, .010, 0), (0, -1, 0)), ((0, .134, 0), (0, 1, 0)), ((0, 0, 1.470), (0, 0, -1))], lambda c, q=q: .17 < c.x*q < .37 and c.z > 1.44, .014, 'panel', .008)
        h.panel(bm, [((q*.385, 0, 0), (-q, 0, 0)), ((q*.445, 0, 0), (q, 0, 0)), ((0, .020, 0), (0, -1, 0)), ((0, .122, 0), (0, 1, 0)), ((0, 0, 1.465), (0, 0, -1))], lambda c, q=q: .36 < c.x*q < .47 and c.z > 1.44, .009, 'panel', .006)
        for za, zb, hh in ((1.215, 1.292, .009), (1.268, 1.296, .015)): h.panel(bm, [((q*.092, 0, 0), (-q, 0, 0)), ((q*.158, 0, 0), (q, 0, 0)), ((0, 0, za), (0, 0, -1)), ((0, 0, zb), (0, 0, 1))], lambda c, q=q: c.y < .0 and .08 < c.x*q < .175 and 1.19 < c.z < 1.32, hh, 'pocket', .005)
        h.panel(bm, [((q*.095, 0, 0), V((-q, 0, -.5)).normalized()), ((q*.165, 0, 0), V((q, 0, .4)).normalized()), ((0, 0, .985), (0, 0, -1)), ((0, 0, 1.075), (0, 0, 1))], lambda c, q=q: c.y < 0 and .06 < c.x*q < .19 and .96 < c.z < 1.1, .008, 'pocket', .005)
    h.panel(bm, [((.060, 0, 0), V((1, 0, .25)).normalized()), ((-.060, 0, 0), V((-1, 0, .25)).normalized()), ((0, 0, 1.075), (0, 0, -1)), ((0, 0, 1.180), (0, 0, 1))], lambda c: c.y > .05 and 1.03 < c.z < 1.24 and abs(c.x) < .12, .011, 'panel', .007); h.obj(bm, 'Jacket')
    for q in (1, -1): h.tube([(q*(edge(V((0, 0, z)))+.004), h_y, z) for z, h_y in ((1.46, -.108), (1.40, -.128), (1.30, -.150), (1.20, -.160), (1.10, -.165), (1.00, -.166), (.93, -.160))], .0045, 'zip', lambda p: hang(h, ['JackL', 'JackR'])(p, {'spine_03': ss(1.15, 1.3, p.z), 'spine_01': 1-ss(1.15, 1.3, p.z)}) if p.z < 1.12 else {'spine_03': ss(1.15, 1.3, p.z), 'spine_02': 1-ss(1.15, 1.3, p.z)}, 6)
    # cargo pants, pockets, knee armour, hanging strap, belt
    P = h.bm(10); h.cut(P, (0, 0, 1.03), (0, 0, 1)); h.cut(P, (0, 0, .165), (0, 0, -1)); h.drop(P, lambda c: abs(c.x) > .3); sx = {v: (1 if v.co.x > 0 else -1) for v in P.verts if v.co.z < .86 and abs(v.co.x) > 1e-4}
    h.offset(P, lambda c: .015+.017*ss(.95, .8, c.z)*ss(.52, .62, c.z)+.026*ss(.42, .30, c.z)*ss(.165, .22, c.z)+.008*ss(.5, .42, c.z)+.005*math.sin(c.z*85+c.y*20)*(math.exp(-((c.z-.24)/.05)**2)+.7*math.exp(-((c.z-.47)/.04)**2)+.6*math.exp(-((c.z-.86)/.04)**2))+.003*noise.noise(c*15))
    for v, q in sx.items():
        if v.co.x*q < .004: v.co.x = .004*q
    h.setpart(P, 'pants')
    for q in (1, -1):
        e = h.bedges(P, lambda c: c.z < .18 and c.x*q > 0)
        for k, dz in ((1.05, -.004), (1.05, -.018), (1.0, -.02), (.88, -.002), (.85, .02)): e = h.extrude(P, e, lambda c: V((q*.114+(c.x-q*.114)*k, .085+(c.y-.085)*k, c.z+dz)), 'jrib')
        for za, zb, hh in ((.600, .768, .016), (.728, .776, .023)): h.panel(P, [((0, 0, za), (0, 0, -1)), ((0, 0, zb), (0, 0, 1)), ((0, -.035, 0), (0, -1, 0)), ((0, .090, 0), (0, 1, 0)), ((q*.160, 0, 0), (-q, 0, 0))], lambda c, q=q: c.x*q > .145 and .54 < c.z < .87, hh, 'pocket', .006)
        h.panel(P, [((0, 0, .475), (0, 0, -1)), ((0, 0, .60), (0, 0, 1)), ((q*.06, 0, 0), V((-q, 0, -.12)).normalized()), ((q*.168, 0, 0), V((q, 0, -.12)).normalized()), ((0, 0, 0), (0, 1, 0))], lambda c, q=q: c.x*q > .02 and c.y < .02 and .4 < c.z < .7, .015, 'knee', .009)
        h.panel(P, [((0, 0, .505), V((0, 0, -1))), ((0, 0, .570), (0, 0, 1)), ((q*.085, 0, 0), V((-q, 0, -.3)).normalized()), ((q*.143, 0, 0), V((q, 0, -.3)).normalized()), ((0, 0, 0), (0, 1, 0))], lambda c, q=q: c.x*q > .02 and c.y < .0 and .4 < c.z < .7, .008, 'panel', .006)
        k = 'thigh_l' if q > 0 else 'thigh_r'; h.ring_z([(.655, .098, .100, q*.112, .030), (.657, .103, .105, q*.112, .030), (.677, .103, .105, q*.112, .030), (.679, .098, .100, q*.112, .030)], 'strap', {k: 1}, n=28, caps=(False, False)); buckle(h, (q*.112, -.078, .667), (.032, .012, .030), {k: 1})
    h.obj(P, 'Pants'); belt(h, .955, (.176, .134)); buckle(h, (0, -.128, .955), (.060, .020, .046), {'pelvis': 1})
    strap(h, 'StrapA', 'pelvis', (.150, -.098, .945), (.165, -.135, .700)); strap(h, 'StrapB', 'pelvis', (-.128, -.112, .945), (-.135, -.150, .765), w=.009)
    # gloves with metal knuckle guard, finger plates, palm core and energy conduits
    g = h.bm(0); h.drop(g, lambda c: abs(c.x) < .6)
    for q in (1, -1): h.cut(g, (q*.682, 0, 0), (-q, 0, 0), lambda c: c.x*q > .5)
    h.offset(g, lambda c: .0050+.004*ss(.73, .69, abs(c.x))); h.setpart(g, 'glove'); h.obj(g, 'Gloves')
    for q, S in ((1, '_l'), (-1, '_r')):
        W = {'hand'+S: 1.}; h.box((q*.772, .060, hz+.022), (.060, .070, .012), 'tech', W, .005); h.box((q*.812, .058, hz+.0215), (.018, .080, .014), 'tech', W, .005); h.ring_x(q, [(.688, .049, .045, .066, hz), (.692, .053, .049, .066, hz), (.714, .052, .048, .066, hz), (.718, .047, .043, .066, hz)], 'tech', {'hand'+S: .5, 'lowerarm'+S: .5}, caps=(False, False), n=24, square=.85)
        h.ring_x(q, [(.699, .0545, .0505, .066, hz), (.701, .056, .052, .066, hz), (.705, .056, .052, .066, hz), (.707, .0545, .0505, .066, hz)], 'core', {'hand'+S: .5, 'lowerarm'+S: .5}, caps=(False, False), n=24, square=.85)
        h.loft([[(q*.772+r*math.cos(a), .060+r*math.sin(a), hz+.027+zz) for a in [2*math.pi*m/18 for m in range(18)]] for r, zz in ((.017, 0), (.017, .004), (.014, .007), (.013, .004), (.012, .004), (.010, .010), (.004, .012))], lambda c: 'core' if c.z > hz+.0325 and abs(c.x-q*.772) < .0125 and abs(c.y-.060) < .0125 else 'gring', W, name='Core')
        for fn in ('index', 'middle', 'ring', 'pinky'):
            for a_, b_, wn in (('_01', '_02', '_01'), ('_02', '_03', '_02')):
                pa, pb = B[fn+a_+S], B[fn+b_+S]; m_ = pa.lerp(pb, .55); L = (pb-pa).length; h.box(m_+V((0, 0, .0125)), (L*.62, .0135, .0055), 'tech', {fn+wn+S: 1}, .002)
    sneakers(h)
    def paint(t):
        BLK, RED, DRED, WHT, GRY, GLOW, TAC = K([.085, .085, .100]), K([.74, .045, .055]), K([.34, .022, .035]), K([.86, .86, .89]), K([.20, .20, .225]), K([1., .15, .06]), K([.125, .130, .155]); HOT = K([1, .35, .2]); is_, put, band, step = t.is_, t.put, t.band, t.step; x, y, z, ax, n = t.x, t.y, t.z, t.ax, t.n; F, Bk = (n[:, 1] < 0)[:, None], (n[:, 1] >= 0)[:, None]
        put(is_('shirt'), [.15, .15, .17], r=.9); put(is_('shirt')*band(np.mod(z, .012)-.006, .0010), [.10, .10, .115]); J = is_('jacket'); put(J, BLK, r=.62); T = J*(ax < .225)[:, None]; A = J*(ax >= .225)[:, None]
        ch = z-(1.300+.62*ax); put(T*F*step(ch)*step(.080-ch), RED, r=.55); put(T*F*band(ch+.010, .0030), WHT*.9); put(T*F*band(ch-.040, .0032), HOT, GLOW*1.9, r=.3); put(T*F*step(ch-.090), GRY*.62, r=.65)
        chb = z-(1.375+.45*ax); put(T*Bk*step(chb), RED*.95, r=.55); put(T*Bk*band(chb+.010, .0030), WHT*.9); put(T*Bk*band(chb+.026, .0024), HOT, GLOW*1.5); put(J*(ax < .21)[:, None]*(np.abs(n[:, 0]) > .80)[:, None]*step(1.24-z), DRED)
        r = np.hypot(x, z-1.285); em = T*Bk; put(em*step(.072-r), BLK*.6, r=.4); put(em*band(r-.066, .0045), HOT, GLOW*1.6); put(em*step(.049-r), WHT, r=.5); vv = np.abs(ax-(z-1.255)*.42); put(em*step(.045-r)*step(.0062-vv)*step(z-1.254)*step(1.316-z), RED*.9)
        put(A*(n[:, 2] > .15)[:, None]*band(y-.068, .022), RED, r=.55); put(A*(n[:, 2] > .1)[:, None]*band(np.abs(y-.068)-.030, .0022), HOT, GLOW*1.7); put(A*band(ax-.595, .014), GRY*.6); put(A*band(np.abs(ax-.595)-.019, .0022), WHT*.9)
        rib = np.sin(np.where(ax > .5, np.arctan2(z-1.456, y-.066)*34, np.arctan2(y-.03, np.where(z < .3, ax-.114, x))*np.where(z < .3, 30, 62))); R_ = is_('jrib'); put(R_, GRY*.55, r=.9); t.h += R_[:, 0]*rib*.0011; t.col *= (1+R_[:, 0]*rib*.22)[:, None]; put(R_*band(np.where(ax > .5, ax-.690, np.where(z > .5, z-.900, z-.150)), .0040), RED)
        put(is_('collar'), BLK*1.05, r=.7); cd = (t.p-K(NP))@K(NN); put(is_('collar')*step(cd-.044), RED, r=.6); put(is_('collar')*band(cd-.040, .0022), HOT, GLOW*1.2); put(is_('zip'), [.42, .43, .47], r=.3, mt=.9); t.h += is_('zip')[:, 0]*np.sin(z*1500)*.0006
        put(is_('panel'), [.135, .135, .155], r=.42, mt=.55); put(is_('panel')*(ax > .2)[:, None]*(ax < .37)[:, None]*(z > 1.3)[:, None]*band(y-.071, .0065), HOT, GLOW*2.0); put(is_('panel')*(ax > .37)[:, None]*(z > 1.3)[:, None], DRED*1.3); put(is_('panel')*(ax < .1)[:, None]*(z > 1.)[:, None]*(np.minimum(np.abs(z-1.110), np.abs(z-1.140)) < .0042)[:, None], HOT, GLOW*1.8)
        put(is_('pants'), TAC, r=.92); side = (np.abs(n[:, 0]) > .55)[:, None]*(ax > .12)[:, None]; put(is_('pants')*side*band(y-.035, .0060), RED*.9); put(is_('pocket'), TAC*1.12, r=.88); put(is_('pocket')*(z > .95)[:, None], BLK*1.25, r=.66); put(is_('pocket')*(z < .95)[:, None]*band(z-.735, .008)*band(y-.030, .013), RED); put(is_('pocket')*(z > 1.2)[:, None]*band(z-1.281, .0028), HOT, GLOW*1.2)
        put(is_('knee'), BLK*1.15, r=.45, mt=.35); put(is_('panel')*(z < .7)[:, None], [.17, .17, .19], r=.35, mt=.7); put(is_('panel')*(z < .7)[:, None]*band(np.abs(z-.545+.35*np.abs(ax-.114)), .0036), HOT, GLOW*1.5); put(is_('strap'), [.055, .055, .062], r=.85); put(is_('strap')*(z < .94)[:, None]*(z > .69)[:, None]*(y < -.09)[:, None]*band(np.mod(z, .05)-.025, .003), RED); put(is_('buckle'), [.40, .41, .45], r=.28, mt=.95)
        # sneakers
        put(is_('shoe'), BLK*1.1, r=.6); toe = y+.092+.25*(z-.05); put(is_('shoe')*step(-toe), WHT*.95, r=.45); sw_ = (z-.056)-(.55*(y+.03)); put(is_('shoe')*(np.abs(n[:, 0]) > .45)[:, None]*step(y+.055)*step(.105-y)*band(sw_-.014+.10*y, .009), HOT, GLOW*1.3); put(is_('shoe')*step(y-.110), RED); put(is_('shoe')*step(z-.150), GRY*.6)
        put(is_('sole'), WHT*.92, r=.55); put(is_('sole')*step(.017-z), RED*.75); put(is_('sole')*band(z-.040, .0045)*(y > .02)[:, None], HOT, GLOW*2.0); put(is_('lace'), WHT*.92, r=.8); put(is_('trim'), [.17, .17, .19], r=.38, mt=.6); put(is_('trim')*band(np.mod(y+z, .02)-.010, .0022), RED)
        # gloves
        G = is_('glove'); put(G, BLK*.8, r=.55); put(G*step(.724-ax), RED*.75); put(is_('tech'), [.30, .31, .35], r=.27, mt=.95); put(is_('gring'), [.18, .18, .21], r=.3, mt=.9); put(is_('core'), [1, .45, .3], GLOW*2.2, r=.2)
        for fn in ('index', 'middle', 'ring', 'pinky'):
            a0_, b0_ = B[fn+'_01_l'], B[fn+'_03_l']; yy = a0_.y+(b0_.y-a0_.y)*np.clip((ax-a0_.x)/(b0_.x-a0_.x), -.2, 1.6); put(G*band(np.abs(y-yy)-.0085, .0016)*step(ax-(a0_.x+.004)), HOT, GLOW*1.5)
        rp = np.hypot(ax-.772, y-.062); put(G*(n[:, 2] < -.3)[:, None]*band(rp-.017, .0035), HOT, GLOW*1.8); put(G*(n[:, 2] < -.3)[:, None]*step(.009-rp), [1, .5, .3], GLOW*2)
        # surface relief
        t.folds(['jacket'], 1.0, 'z', 1.0, 1, (ax < .24)); t.folds(['jacket'], 1.35, 'x', .9, 2, (ax >= .24)); t.folds(['pants'], 1.5, 'z', .9, 3); t.folds(['pocket'], .5, 'd', 1, 4); t.folds(['shirt'], .7, 'z', 1, 5); t.weave('pants', 'pocket', 'shirt', 'strap'); t.leather('jacket', 'glove', 'collar'); t.metal('panel', 'knee', 'tech', 'buckle', 'gring', 'zip'); t.leather('shoe')
        for d, a_ in ((z-1.045, x), (ax-.222, y*3+z), (ax-.36, y+z)): t.seam(J, d); t.stitch(J, d, a_, c=GRY*1.1)
        t.seam(T*F, ch-.080); t.seam(is_('pants'), z-.40); t.stitch(is_('pants'), z-.40, x+y, c=TAC*1.9); t.seam(is_('pants')*side, y-.047); t.stitch(is_('pants')*side, y-.047, z, c=TAC*1.9); t.seam(is_('pants'), z-.800); t.seam(is_('pants')*F, ax-.114, .0014); t.seam(is_('shoe'), toe); t.stitch(is_('shoe'), toe, x+z, c=GRY); t.seam(is_('panel')*(ax > .2)[:, None], np.abs(y-.071)-.030, .0012); t.seam(is_('panel')*(z < .7)[:, None], z-.525, .0012)
    of = h.bake('striker_outfit', paint)
    # messy layered hair
    hb = h.scalp(); hl = bmesh.new(); crown = V((.012, .055, 1.83)); seeds = []; tries = 0
    while len(seeds) < 150 and tries < 9000:
        tries += 1; c, n = random.choice(h.scalp_pts)
        if c.z < 1.660 or n.length < .5 or any((c-q).length < .0118 for q, _ in seeds): continue
        seeds.append((c, n))
    seeds.sort(key=lambda q: q[0].z)
    for c, n in seeds:
        f = c-crown; f -= n*f.dot(n); f = f.normalized() if f.length > 1e-4 else V((0, -1, 0)); f = (f+V((random.uniform(-.4, .4), random.uniform(-.3, .3), random.uniform(-.1, .3)))).normalized(); f = (f-n*f.dot(n)).normalized(); front = ss(-.03, -.075, c.y)*ss(1.70, 1.76, c.z); top = ss(1.76, 1.80, c.z); low = ss(1.74, 1.69, c.z)
        if front > .3: f = (f+V((.55, -.35, .25))).normalized(); f = (f-n*f.dot(n)).normalized()
        h.lock(hl, c, n, f, .056+.030*top+.024*front-.026*low+random.uniform(-.008, .016), .0125+.0035*top+random.uniform(-.002, .003)-.004*low, .42+.60*top+.45*front-.28*low+random.uniform(-.12, .25), random.uniform(-.7, .7), 7)
    for x, dx, L, cu in ((-.012, .45, .094, .5), (.014, .75, .086, .7), (.034, .95, .074, .4), (-.034, -.25, .076, -.5), (-.052, -.65, .062, -.6), (0, .1, .080, -.3), (.024, .4, .090, -.2)):
        r = h.bvh.ray_cast(V((x, -.3, 1.795)), V((0, 1, -.10)).normalized())
        if r[0] is not None: d = V((dx, -.55, .30)); h.lock(hl, r[0], r[1], (d-r[1]*d.dot(r[1])).normalized(), L, .0145, 1.05, cu, 8)
    hair = h.hair_obj(hl, [hb], (.018, .013, .018))
    def sp(t): h.make_up(t, lipk=.30, blush=.30, stubble=.35); e = h.eye_c; m = (np.abs((t.x-(e.x+.012))-.25*(t.z-e.z-.014)) < .0016)*(t.x > 0)*(np.abs(t.z-e.z-.016) < .009)*(t.y < -.03); t.mul(m[:, None].astype(float), (1.12, .98, .95))
    h.skin_paint(skin, 'striker', sp); skin = h.face(skin, (.02, .015, .02), eye_open=.30, base={'Smirk': .75, 'Frown': .22})
    fp = h.first_person(.30); h.bind([(skin, 'Skin'), (hair, 'Hair'), (h.eyes, 'Eyes'), (of, 'Outfit'), (fp, 'FPArms')])
    h.import_clips({'UAL1': {**LOCO, 'Spell_Simple_Idle_Loop': 'AimIdle', 'Spell_Simple_Shoot': 'Attack', 'Spell_Simple_Enter': 'Recharge', 'Dance_Loop': 'Dance', 'Roll': 'Roll'}, 'UAL2': {**LOCO2, 'Idle_FoldArms_Loop': 'IdleFoldArms', 'OverhandThrow': 'Throw', 'Yes': 'IdleYes', 'Melee_Hook': 'Hook'}})
    return h, [skin, hair, h.eyes, of, fp]
def sneakers(h):
    fx = h.B['foot_l'].x
    def ol(q, z, f, b, w, n=30):
        r = []; H = (b-f)/2; cy = (b+f)/2
        for i in range(n):
            a = 2*math.pi*i/n; ca, sa = math.cos(a), math.sin(a); ey = math.copysign(abs(ca)**.82, ca); ex = math.copysign(abs(sa)**.82, sa); y = cy-ey*H; t = (b-y)/(b-f+1e-6); hw = w*(.80+.30*ss(.35, .78, t)-.10*ss(.85, 1, t)); toe = .012*ss(.3, 1, t)*ss(.12, .05, z); r.append((q*(fx+toe)+q*ex*hw*(1.04 if ex > 0 else 1), y, z+.012*ss(.80, 1, t)*ss(.06, 0, z)))
        return r
    for q in (1, -1):
        w = h.foot_w(q); S = '_l' if q > 0 else '_r'
        h.loft([ol(q, *k) for k in ((0, -.150, .146, .046), (.004, -.162, .156, .053), (.020, -.166, .160, .056), (.022, -.160, .153, .051), (.028, -.160, .153, .051), (.031, -.167, .162, .057), (.050, -.163, .160, .056), (.056, -.152, .150, .048))], 'sole', w, name='Sole')
        up = [(.050, -.153, .146, .048), (.062, -.152, .146, .0485), (.072, -.140, .145, .0475), (.082, -.114, .144, .0465), (.092, -.078, .144, .0455), (.102, -.046, .144, .0445), (.113, -.021, .145, .0435), (.126, -.007, .147, .0435), (.142, .002, .149, .044), (.158, .006, .152, .0455), (.166, .007, .152, .0455), (.167, .015, .145, .040), (.143, .021, .138, .035)]
        h.loft([ol(q, *k) for k in up], 'shoe', w, caps=(False, False), name='Shoe')
        for k in range(5):
            z = .080+.0145*k; y = [-.114, -.080, -.049, -.024, -.010][k]; h.tube([(q*.120+u*.027, y+.004+.012*u*u, z+.0128-.016*u*u) for u in [-1+j/4 for j in range(9)]], .0038, 'lace', w, 6)
        h.box((q*.120, -.018, .150), (.036, .012, .040), 'lace', w, .005, Quaternion((1, 0, 0), -.45)); h.box((q*fx, .152, .110), (.044, .016, .060), 'trim', {'foot'+S: 1}, .006); h.box((q*fx, .158, .035), (.060, .020, .030), 'trim', {'foot'+S: 1}, .006)
        for sd in (1, -1): h.box((q*fx+sd*.050, .045, .072), (.010, .080, .026), 'trim', {'foot'+S: 1}, .004, Quaternion((1, 0, 0), .15))

# =====================================================================================  HAWK
def hawk():
    h = Hero(SRC, False, 3); NP, NN = neck_plane(h); B = h.B; hx, hz = B['hand_l'].x, B['hand_l'].z; h.iris((.45, 1.5, .55)); h.skin_tone((1.10, 1.06, 1.04, .92))
    h.chain('FlapF', 'pelvis', [(.0, -.125, .93), (.0, -.150, .83), (.0, -.158, .70)]); h.chain('FlapL', 'pelvis', [(.150, .03, .93), (.190, .03, .83), (.200, .03, .70)]); h.chain('FlapR', 'pelvis', [(-.150, .03, .93), (-.190, .03, .83), (-.200, .03, .70)]); h.chain('FlapB', 'pelvis', [(0, .150, .93), (0, .175, .83), (0, .185, .70)]); h.chain('Hood', 'Head', [(0, .10, 1.800), (0, .165, 1.755), (0, .195, 1.660)])
    skin = skin_head(h, NP, NN); sk = bmesh.new(); sk.from_mesh(skin.data); h.drop(sk, lambda c: c.z < 1.485 and c.y < .05); sk.to_mesh(skin.data); sk.free()
    bm = suit_top(h, NP, NN, 9, lambda c: (.010+.009*ss(1.16, 1.04, c.z)*ss(.93, 1.0, c.z) if abs(c.x) < .23 else .007+.004*math.sin(abs(c.x)*85+c.z*20)*math.exp(-((abs(c.x)-.47)/.06)**2))+.003*noise.noise(c*15), bottom=.90, neck=.012)
    e = h.bedges(bm, lambda c: c.z < .905 and abs(c.x) < .3); sc = lambda k, dz: (lambda c: V((c.x*k, .02+(c.y-.02)*k, c.z+dz)))
    ed = list(e); tidy(bm, ed, (0, 0, .90), (0, 0, 1), 2); fl = lambda c: .5+.5*math.cos(4*math.atan2(c.x, -(c.y-.02)))      # split skirt: long flaps front, back and sides
    for k, dz, dl in ((1.07, -.05, .0), (1.05, -.05, -.02), (1.03, -.035, -.055), (1.0, -.02, -.06), (.975, -.002, 0), (.98, .05, .04), (.97, .05, .05)): e = h.extrude(bm, e, (lambda k, dz, dl: lambda c: V((c.x*k, .02+(c.y-.02)*k, c.z+dz+dl*fl(c)**2.2)))(k, dz, dl), 'skirt')
    h.reweigh(bm, lambda c: abs(c.x) < .26 and c.z < .925, hang(h, ['FlapF', 'FlapL', 'FlapR', 'FlapB'], .7))
    f = lambda c: c.y < 0 and 1.16 < c.z < 1.46 and abs(c.x) < .2
    for q in (1, -1): h.panel(bm, [((q*.022, 0, 0), V((-q, 0, -.10)).normalized()), ((q*.150, 0, 0), V((q, 0, .1)).normalized()), ((0, 0, 1.24), V((q*.45, 0, -1)).normalized()), ((0, 0, 1.425), V((q*.25, 0, 1)).normalized())], lambda c, q=q: f(c) and c.x*q > .005, .012, 'plate', .007)
    h.panel(bm, [((.10, 0, 0), V((1, 0, .2)).normalized()), ((-.10, 0, 0), V((-1, 0, .2)).normalized()), ((0, 0, 1.17), (0, 0, -1)), ((0, 0, 1.40), (0, 0, 1))], lambda c: c.y > .04 and 1.1 < c.z < 1.45 and abs(c.x) < .16, .010, 'plate', .007)
    h.obj(bm, 'Tunic')
    # layered mantle over the shoulders, chest harness, scarf roll at the neck
    mb = h.bm(16); h.cut(mb, (0, 0, 1.335), (0, 0, -1)); h.cut(mb, (.262, 0, 0), (1, 0, -.35)); h.cut(mb, (-.262, 0, 0), (-1, 0, -.35)); h.cut(mb, NP+NN*.004, NN); h.offset(mb, lambda c: .026+.004*math.sin(math.atan2(c.x, c.y)*9)*ss(1.44, 1.34, c.z)); h.setpart(mb, 'cloth')
    lo = lambda c: (c-NP).dot(NN) < -.02; e = h.bedges(mb, lo)
    for k, dz in ((1.02, -.010), (1.01, -.006), (.94, .004), (.93, .03)): e = h.extrude(mb, e, (lambda k, dz: lambda c: V((c.x*k, .03+(c.y-.03)*k, c.z+dz-.030*max(0, math.sin(math.atan2(c.x, -c.y)*7))*(dz < 0))))(k, dz), 'cloth')
    h.obj(mb, 'Mantle')
    R = [[V((math.sin(a)*(.098+.018*math.cos(b))+0, .022-math.cos(a)*(.100+.018*math.cos(b)), 1.500+.040*math.cos(a)*-.6+.019*math.sin(b)+.004*math.sin(a*5+b))) for b in [2*math.pi*j/10 for j in range(10)]] for a in [2*math.pi*i/36 for i in range(37)]]; h.loft(R, 'cloth', lambda p: {'spine_03': .7, 'neck_01': .3}, caps=(False, False), name='Scarf')
    for q in (1, -1):
        h.tube([(q*.115, .115, 1.42), (q*.128, .02, 1.475), (q*.110, -.105, 1.420), (q*.070, -.152, 1.31), (q*.040, -.150, 1.20)], .014, 'strap', {'spine_03': 1.}, 6, flat=.42); buckle(h, (q*.088, -.146, 1.355), (.034, .012, .026), {'spine_03': 1.})
        for i in range(3): h.box((q*(.060+.040*i), -.150+.012*i, 1.075), (.030, .026, .058), 'pocket', {'spine_01': .6, 'spine_02': .4}, .005)
    strap(h, 'StrapA', 'pelvis', (-.160, -.070, .945), (-.180, -.110, .70), w=.009); strap(h, 'StrapB', 'pelvis', (-.172, -.030, .945), (-.196, -.050, .745), w=.009)
    # hood: CC0 hood mesh, repainted; draped cape strips are animated in the engine
    ho = next(o for o in h.load('outfits/Male_Ranger') if o.type == 'MESH' and 'Hood' in o.name); b2 = bmesh.new(); b2.from_mesh(ho.data); bmesh.ops.remove_doubles(b2, verts=b2.verts, dist=1e-5); bmesh.ops.smooth_vert(b2, verts=b2.verts, factor=.3, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    for v in b2.verts: v.co = V((v.co.x*1.02, .02+(v.co.y-.02)*1.0, v.co.z+.004))
    b2.faces.layers.int.new('part'); h.setpart(b2, 'hood'); ho_o = h.obj(b2, 'Hood')
    for g_ in list(ho_o.vertex_groups): pass
    hm2 = bmesh.new(); hm2.from_mesh(ho_o.data); dl_ = hm2.verts.layers.deform.verify()
    for v in hm2.verts:
        k = ss(.075, .15, v.co.y)*ss(1.60, 1.68, v.co.z)
        if k > .01:
            w = h.cw('Hood', v.co, .8, {'Head': 1.}); v[dl_].clear()
            for n, x in w.items():
                if x > .001: v[dl_][h.VI[n]] = x*k
            v[dl_][h.VI['Head']] = v[dl_].get(h.VI['Head'], 0)+1-k
    hm2.to_mesh(ho_o.data); hm2.free()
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
    h.box((gx+.030, .03, gz), (.020, .120, .020), 'tech', W, .005); h.tube([(gx+.036, .03, gz-.004), (gx+.150, .03, gz-.004), (gx+.165, .03, gz-.004)], [.007, .007, .012], 'tech', W, 8); h.ring_x(1, [(gx+.004, .020, .020, .030, gz+.050), (gx+.004, .024, .024, .030, gz+.050), (gx+.012, .024, .024, .030, gz+.050), (gx+.012, .020, .020, .030, gz+.050)], 'core', W, caps=(False, False))
    for q in (1, -1):
        h.box((gx+.022, .03+q*.145, gz+.016), (.034, .030, .010), 'tech', W, .003); h.box((gx+.040, .03+q*.285, gz), (.030, .036, .034), 'tech', W, .006); h.tube([(gx+.040, .03+q*.285, gz-.022), (gx+.040, .03+q*.285, gz+.022)], .008, 'trim', W, 8)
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
        put(is_('quiver'), BR*.7, r=.6); put(is_('quiver')*band(z-1.44, .008), GL*.7, GL*.5); put(is_('quiver')*band(z-1.10, .01), BL*1.5); put(is_('weapon'), BL*1.8, r=.35, mt=.6); put(is_('grip'), DK, r=.8); put(is_('blade'), K([.24, .28, .27]), r=.25, mt=.8); put(is_('core'), GL, GL*2.2, r=.2); 
        CL = is_('cloth'); put(CL, G2*.82, r=.95); put(CL*band(z-1.352, .004)*step(1.45-z), GL*.55, GL*.35); put(is_('pocket'), BR*.75, r=.65); put(is_('pocket')*band(z-1.088, .0022), BR*.35); put(is_('buckle'), K([.36, .36, .33]), r=.3, mt=.95); put(is_('tech'), K([.15, .17, .17]), r=.32, mt=.85); put(is_('tech')*band(np.mod(y, .024)-.012, .0016), GL*.8, GL*.8)
        t.folds(['suit'], .9, 'z', 1, 1, (ax < .23)); t.folds(['suit'], 1.2, 'x', 1, 2, (ax >= .23)); t.folds(['pants'], 1.1, 'z', 1, 3); t.folds(['hood'], .9, 'd', .8, 4); t.folds(['cloth'], 1.3, 'd', .9, 5); t.folds(['skirt'], .8, 'd', .9, 6); t.weave('suit', 'pants', 'hood', 'skirt', 'cloth', 'strap'); t.leather('boot', 'glove', 'gaunt', 'quiver', 'pocket', 'strap'); t.metal('plate', 'trim', 'blade', 'weapon', 'tech', 'buckle')
        S_ = is_('suit'); t.seam(S_, ax-.222); t.stitch(S_, ax-.222, y+z, c=G2*1.3); t.seam(S_*(n[:, 1] < -.2)[:, None], x); t.stitch(S_*(n[:, 1] < -.2)[:, None]*step(1.3-z), x, z, c=G2*1.3); t.seam(is_('hood'), x); t.stitch(is_('hood'), x, y+z, c=G2*1.6); t.seam(is_('pants'), z-.80); t.seam(is_('pants')*(np.abs(n[:, 0]) > .6)[:, None], y-.035); t.stitch(is_('pants')*(np.abs(n[:, 0]) > .6)[:, None], y-.035, z, c=DK*3); t.seam(is_('skirt'), z-.845); t.stitch(is_('skirt'), z-.845, x*2+y, c=G2*1.4)
    # nocked arrow and string are drawn by the engine; markers keep the anchor data in one place
    of = h.bake('hawk_outfit', paint)
    hb = h.scalp(); hl = bmesh.new()
    for x, dx, L, cu, z_ in [(-.034+.0075*i, .25+.08*i+random.uniform(-.2, .2), random.uniform(.046, .070), random.uniform(-.2, .7), 1.781+random.uniform(-.005, .003)) for i in range(10)]+[(-.022+.011*i, .5, .050, .5, 1.773) for i in range(4)]:
        q = h.bvh.ray_cast(V((x, -.3, z_)), V((0, 1, -.10)).normalized())
        if q[0] is not None: d = V((dx, -.35, -.25)); h.lock(hl, q[0], q[1], (d-q[1]*d.dot(q[1])).normalized(), L, .0115, .34, cu, 7, .45)
    hair = h.hair_obj(hl, [hb], (.085, .045, .024))
    def sp(t):
        h.make_up(t, lipk=.25, blush=.22, stubble=.75); m = np.exp(-((t.x+.052+.35*(t.z-1.655))/.0013)**2)*(np.abs(t.z-1.655) < .014)*(t.y < -.03); t.mul(m[:, None], (1.22, .90, .86)); t.h -= m*.0006
    h.skin_paint(skin, 'hawk', sp); skin = h.face(skin, (.075, .040, .022), eye_open=.12, base={'Frown': .55}); h.eyes.name = 'Eyes'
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
    h.import_clips({'UAL1': {**LOCO, 'Roll': 'Roll', 'Interact': 'Interact'}, 'UAL2': {**LOCO2, 'Idle_FoldArms_Loop': 'IdleFoldArms', 'Yes': 'IdleYes'}})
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
    h.chain('HairL', 'Head', [(.080, .02, 1.70), (.096, .02, 1.635), (.098, .015, 1.565)]); h.chain('HairR', 'Head', [(-.080, .02, 1.70), (-.096, .02, 1.635), (-.098, .015, 1.565)]); h.chain('HairB', 'Head', [(0, .105, 1.70), (0, .125, 1.635), (0, .120, 1.565)]); h.chain('HairF', 'Head', [(.02, -.080, 1.735), (.045, -.100, 1.700), (.062, -.098, 1.650)]); h.hair_chains = ['HairL', 'HairR', 'HairB', 'HairF']
    skin = skin_head(h, NP, NN, .03)
    bm = suit_top(h, NP, NN, 7, lambda c: .011+.004*ss(1.15, 1.05, c.z), bottom=.885, neck=.018)
    e = h.bedges(bm, lambda c: (c-NP).dot(NN) > 0 and abs(c.x) < .2)
    tidy(bm, e, NP+NN*.018, NN, 2)
    for k, up in ((1.03, .016), (1.07, .004), (.96, -.004), (.95, -.03)): e = h.extrude(bm, e, (lambda k, up: lambda c: V((c.x*k, .02+(c.y-.02)*k, c.z))+NN*up)(k, up), 'collar')
    F = lambda c: c.y < .02 and 1.05 < c.z < 1.46 and abs(c.x) < .19
    h.panel(bm, [((.152, 0, 0), V((1, 0, .05)).normalized()), ((-.152, 0, 0), V((-1, 0, .05)).normalized()), ((0, 0, 1.175), V((0, 0, -1))), ((0, 0, 1.415), (0, 0, 1)), ((0, .005, 0), (0, 1, 0))], F, .020, 'plate', .010)
    h.panel(bm, [((.058, 0, 0), V((1, 0, -.25)).normalized()), ((-.058, 0, 0), V((-1, 0, -.25)).normalized()), ((0, 0, 1.00), (0, 0, -1)), ((0, 0, 1.150), (0, 0, 1))], lambda c: c.y < 0 and .97 < c.z < 1.17 and abs(c.x) < .1, .010, 'plate', .006)
    h.panel(bm, [((.115, 0, 0), V((1, 0, .2)).normalized()), ((-.115, 0, 0), V((-1, 0, .2)).normalized()), ((0, 0, 1.15), (0, 0, -1)), ((0, 0, 1.40), (0, 0, 1))], lambda c: c.y > .05 and 1.1 < c.z < 1.44 and abs(c.x) < .16, .018, 'plate', .009)
    h.obj(bm, 'Suit')
    P = pants(h, 7, lambda c: .009-.006*ss(.46, .41, c.z), .385)
    for q in (1, -1):
        h.panel(P, [((0, 0, .60), V((0, 0, -1))), ((0, 0, .80), V((q*.25, 0, 1)).normalized()), ((q*.055, 0, 0), (-q, 0, 0)), ((0, .045, 0), (0, 1, 0))], lambda c, q=q: c.x*q > .03 and c.y < .06 and .55 < c.z < .87, .015, 'plate', .008)
        h.panel(P, [((0, 0, .47), (0, 0, -1)), ((0, 0, .575), (0, 0, 1)), ((q*.058, 0, 0), V((-q, 0, -.15)).normalized()), ((q*.162, 0, 0), V((q, 0, -.15)).normalized()), ((0, 0, 0), (0, 1, 0))], lambda c, q=q: c.x*q > .02 and c.y < .02 and .4 < c.z < .7, .018, 'plate', .008)
        h.panel(P, [((0, 0, .865), (0, 0, -1)), ((0, 0, .945), (0, 0, 1)), ((q*.115, 0, 0), (-q, 0, 0))], lambda c, q=q: c.x*q > .08 and .83 < c.z < .98, .016, 'plate', .008)
    h.obj(P, 'Legs'); h.obj(gloves(h), 'Gloves'); h.boots(top=.40, sole=.058, shaft=.064, chunky=1.05); belt(h, .985, (.150, .118), 'trim'); h.box((0, -.108, .985), (.060, .026, .050), 'core', {'pelvis': 1}); h.box((0, -.102, .985), (.082, .024, .066), 'tech', {'pelvis': 1}, .006)
    for q in (1, -1):
        h.box((q*.150, .03, .905), (.030, .105, .120), 'plate', {'pelvis': .7, ('thigh_l' if q > 0 else 'thigh_r'): .3}, .010, Quaternion((0, 1, 0), q*-.20)); h.box((q*.166, .03, .905), (.012, .060, .070), 'tech', {'pelvis': .7, ('thigh_l' if q > 0 else 'thigh_r'): .3}, .005, Quaternion((0, 1, 0), q*-.20)); h.tube([(q*.100, .112, .985), (q*.110, .118, .93)], .022, 'tech', {'pelvis': 1}, 10)
        h.box((q*.128, -.075, 1.395), (.030, .030, .040), 'tech', {'spine_03': 1}, .005); h.box((q*.075, .137, 1.40), (.050, .030, .040), 'plate', {'spine_03': 1}, .008)
    for q, S in ((1, '_l'), (-1, '_r')):
        h.ring_x(q, [(hx-.225, .038, .036, .056, hz), (hx-.215, .052, .050, .056, hz), (hx-.17, .062, .060, .055, hz), (hx-.07, .060, .058, .054, hz), (hx-.045, .054, .052, .053, hz), (hx-.040, .058, .056, .053, hz), (hx-.015, .055, .053, .053, hz), (hx-.008, .040, .038, .053, hz)], 'gaunt', {'lowerarm'+S: 1}, caps=(False, False), square=.8, n=24)
        h.box((q*(hx-.13), .055, hz+.062), (.115, .042, .020), 'plate', {'lowerarm'+S: 1}, .007); h.box((q*(hx-.13), .055, hz+.072), (.085, .014, .010), 'core', {'lowerarm'+S: 1}, .003)
        h.box((q*(hx+.058), .045, hz+.024), (.062, .060, .014), 'plate', {'hand'+S: 1}, .005)
        h.shell((q*(B['upperarm_l'].x+.022), .053, hz+.004), (.100, .092, .092), 'plate', {'upperarm'+S: .7, 'clavicle'+S: .3}, a0=-10, tilt=q*20); h.shell((q*(B['upperarm_l'].x+.066), .054, hz-.020), (.086, .080, .078), 'trim', {'upperarm'+S: 1}, a0=-4, tilt=q*32)
        for i in range(4): h.box((q*(hx-.185+.034*i), .055, hz-.060), (.022, .050, .010), 'tech', {'lowerarm'+S: 1}, .003)
        h.ring_x(q, [(hx-.098, .0615, .0595, .054, hz), (hx-.096, .064, .062, .054, hz), (hx-.086, .064, .062, .054, hz), (hx-.084, .0615, .0595, .054, hz)], 'core', {'lowerarm'+S: 1}, caps=(False, False), square=.8, n=24)
        for fn in ('index', 'middle', 'ring', 'pinky'): pa, pb = B[fn+'_01'+S], B[fn+'_02'+S]; h.box(pa.lerp(pb, .5)+V((0, 0, .011)), ((pb-pa).length*.62, .013, .006), 'plate', {fn+'_01'+S: 1}, .002)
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
        put(is_('weapon'), WH*.95, r=.3, mt=.1); put(is_('weapon')*band(-x-(hx+.10), .010), PK); put(is_('grip'), DK, r=.8); put(is_('core'), GL, GL*2.2, r=.2); 
        put(is_('tech'), K([.20, .19, .25]), r=.32, mt=.85); put(is_('tech')*(z > 1.12)[:, None]*(z < 1.16)[:, None]*band(z-1.140, .0030), HP, GL*1.2)
        t.folds(['suit'], .55, 'z', 1.2, 1, (ax < .22)); t.folds(['suit'], .8, 'x', 1.1, 2, (ax >= .22)); t.folds(['pants'], .75, 'z', 1.1, 3); t.metal('plate', 'gaunt', 'boot', 'trim', 'tech', 'weapon', scratch=.6); t.leather('glove', 'grip', 'sole'); hx_ = np.sin(x*420)*np.sin(z*420+x*210); SU = is_('suit', 'pants')[:, 0]; t.h += SU*np.clip(hx_, -.2, .6)*.00035; t.col *= (1+SU*np.clip(hx_, -.2, .6)*.12)[:, None]
        t.seam(fr, z-1.262-.32*ax, .0013, .0012); t.seam(fr*step(z-1.262), x, .0013, .0012); t.seam(fr, ax-.108-.25*(z-1.30), .0012, .0011); t.seam(chest*(y > 0)[:, None], z-1.30, .0012, .0011); t.seam(chest*(y > 0)[:, None], ax-.045, .0012, .0011); t.seam(th, z-.668-.2*(ax-.05), .0013, .0012); t.seam(th, z-.735, .0011, .0010); t.seam(is_('boot'), y+.075+.25*(z-.05), .0013, .0012); t.seam(is_('boot'), z-.255, .0012, .0011); t.seam(is_('boot')*(y < .03)[:, None], ax-fx-.018, .0011, .0009); t.seam(is_('gaunt'), ax-(hx-.045), .0012, .0011); t.seam(is_('gaunt'), ax-(hx-.13), .0012, .0011); t.seam(sh, y-.053, .0012, .0011)
        put(is_('plate', 'collar', 'suit', 'trim')*(ax < .045)[:, None]*(y > .02)[:, None]*(z > .88)[:, None]*(z < 1.03)[:, None], DK*1.25, r=.6)
        # rivets
        for (rx, rz) in ((.128, 1.255), (.128, 1.385), (.030, 1.395)): d = np.hypot(ax-rx, z-rz); t.h += fr[:, 0]*np.exp(-(d/.0026)**4)*.0012; t.cav = np.maximum(t.cav, fr[:, 0]*np.exp(-((d-.0042)/.0010)**2)*.7)
    of = h.bake('nova_outfit', paint, None, (.6, .5, .6))
    # chin-length bob: strands combed from a side parting over the scalp, tips curling in
    hb = h.scalp('Hair_BuzzedFemale'); hl = bmesh.new(); px = .022; seeds = []; tries = 0
    while len(seeds) < 215 and tries < 12000:
        tries += 1; c, n = random.choice(h.scalp_pts)
        if c.z < 1.632 or (c.y < -.045 and c.z < 1.700) or n.length < .5 or any((c-q).length < .0098 for q, _ in seeds): continue
        seeds.append((c, n))
    seeds.sort(key=lambda q: q[0].z)
    for c, n in seeds:
        sd = 1 if c.x > px else -1; f = V((sd*.85, .22 if c.y > -.02 else -.10, -.35)) if c.z > 1.700 else V((sd*.15*(c.y < .06), .12, -1)); 
        if c.y > .06: f = V((c.x*4, .8 if c.z > 1.70 else .1, -.75))
        f = (f+V((random.uniform(-.12, .12), random.uniform(-.12, .12), 0))); f = (f-n*f.dot(n)).normalized(); L = max(.030, min(.215, (c.z-1.567)*1.18+.030))+random.uniform(-.014, .010); seg = 6+int(L/.03)
        h.lock(hl, c, n, f, L, .0165+random.uniform(-.003, .003), .10+random.uniform(-.04, .06), random.uniform(-.12, .12), seg, 1.5+random.uniform(0, .5), .34, hug=.9)
    for x, dx, L, cu in ((.018, -.50, .092, -.15), (.008, -.62, .104, -.12), (-.004, -.70, .112, -.08), (-.017, -.72, .118, -.02), (-.030, -.62, .120, .04), (.028, .55, .098, .12), (.038, .62, .108, .06), (.048, .55, .112, .0)):
        q = h.bvh.ray_cast(V((x, -.3, 1.742)), V((0, 1, -.10)).normalized())
        if q[0] is not None: d = V((dx, -.12, -.80)); h.lock(hl, q[0], q[1], (d-q[1]*d.dot(q[1])).normalized(), L, .0135, .26, cu, 9, .9, hug=.35)
    hair = h.hair_obj(hl, [hb], (.86, .13, .38))
    def sp(t):
        h.make_up(t, lip=(.80, .26, .36), lipk=.62, blush=.42, liner=.75); f_ = (vn(t.p, 420, 8) > .80)*np.exp(-((t.ax-.030)/.022)**2)*np.exp(-((t.z-h.eye_c.z+.026)/.011)**2)*(t.y < -.04); t.mul((f_*.35)[:, None], (.78, .58, .48))
    h.skin_paint(skin, 'nova', sp); skin = h.face(skin, (.40, .06, .17), eye_open=.32, base={'Smile': .55, 'BrowUp': .15}, brow_scale=.72); fp = h.first_person(.26); h.bind([(skin, 'Skin'), (hair, 'Hair'), (h.eyes, 'Eyes'), (of, 'Outfit'), (fp, 'FPArms')])
    h.import_clips({'UAL1': {**LOCO, 'Pistol_Idle_Loop': 'PistolIdle', 'Pistol_Shoot': 'PistolShoot', 'Pistol_Reload': 'PistolReload', 'Spell_Simple_Shoot': 'SpellShoot', 'Dance_Loop': 'Dance'}, 'UAL2': {**LOCO2, 'Yes': 'IdleYes', 'Idle_FoldArms_Loop': 'IdleFoldArms'}})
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
    h.chain('TailL', 'Head', [(.022, .125, 1.735), (.034, .190, 1.690), (.040, .215, 1.600), (.042, .215, 1.500)]); h.chain('TailR', 'Head', [(-.022, .125, 1.735), (-.034, .190, 1.690), (-.040, .215, 1.600), (-.042, .215, 1.500)]); h.chain('TassF', 'pelvis', [(0, -.128, .945), (0, -.150, .85), (0, -.158, .70)]); h.chain('TassB', 'pelvis', [(0, .165, .945), (0, .190, .83), (0, .205, .62)]); h.hair_chains = ['TailL', 'TailR']
    skin = skin_head(h, NP, NN); hb_ = bmesh.new(); hb_.from_mesh(skin.data); h.drop(hb_, lambda c: c.z > 1.615); hb_.to_mesh(skin.data); hb_.free()
    bpy.data.objects.remove(h.eyes); h.eyes = None
    bm = suit_top(h, NP, NN, 5, lambda c: .013+.012*ss(.22, .32, abs(c.x))*ss(.66, .58, abs(c.x))+.008*ss(1.30, 1.42, c.z)*ss(.05, .15, abs(c.x)), bottom=.95, neck=.055)
    h.panel(bm, [((.175, 0, 0), V((1, 0, .1)).normalized()), ((-.175, 0, 0), V((-1, 0, .1)).normalized()), ((0, 0, 1.235), (0, 0, -1)), ((0, 0, 1.455), (0, 0, 1)), ((0, -.005, 0), (0, 1, 0))], lambda c: c.y < .02 and 1.2 < c.z < 1.49 and abs(c.x) < .21, .026, 'plate', .012)
    for i, (z0, z1, w) in enumerate(((1.155, 1.222, .125), (1.080, 1.143, .115), (1.005, 1.068, .110))): h.panel(bm, [((w, 0, 0), (1, 0, 0)), ((-w, 0, 0), (-1, 0, 0)), ((0, 0, z0), (0, 0, -1)), ((0, 0, z1), (0, 0, 1))], lambda c: c.y < 0 and .98 < c.z < 1.235 and abs(c.x) < .15, .015, 'plate', .008)
    h.panel(bm, [((.165, 0, 0), V((1, 0, .1)).normalized()), ((-.165, 0, 0), V((-1, 0, .1)).normalized()), ((0, 0, 1.19), (0, 0, -1)), ((0, 0, 1.46), (0, 0, 1))], lambda c: c.y > .05 and 1.15 < c.z < 1.5 and abs(c.x) < .2, .024, 'plate', .012); h.obj(bm, 'Suit')
    # layered helmet: base shell, raised brow, cheek and crown plates, one continuous visor, vented respirator
    prof = [(1.572, .066, -.074, .078), (1.590, .078, -.100, .094), (1.615, .087, -.120, .106), (1.645, .094, -.130, .116), (1.675, .099, -.130, .122), (1.700, .102, -.125, .126), (1.725, .104, -.125, .128), (1.755, .103, -.117, .128), (1.785, .096, -.098, .120), (1.812, .081, -.070, .103), (1.835, .058, -.034, .078), (1.850, .030, .000, .048), (1.856, .004, .020, .028)]
    pz = [q[0] for q in prof]; zs_ = [1.572+(1.856-1.572)*math.sin(i/30*math.pi/2) for i in range(31)]; ip = lambda k, z: float(np.interp(z, pz, [q[k] for q in prof])); hm_ = bmesh.new(); pl_ = hm_.faces.layers.int.new('part'); dl_ = hm_.verts.layers.deform.verify(); rows = []
    sm = lambda k, z: (ip(k, z-.010)+2*ip(k, z)+ip(k, z+.010))/4 if z < 1.845 else ip(k, z)
    for z_ in zs_:
        rx, f_, b_ = sm(1, z_), sm(2, z_), sm(3, z_); row = []
        for i in range(56):
            a = 2*math.pi*i/56; c_, s_ = math.cos(a), math.sin(a); yc = .012; ry = (b_-yc) if c_ > 0 else (yc-f_); v = hm_.verts.new((rx*math.copysign(abs(s_)**.92, s_), yc+ry*math.copysign(abs(c_)**(1.0 if c_ > 0 else 1.08), c_), z_)); v[dl_][h.VI['Head']] = 1.; row.append(v)
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(56): hm_.faces.new((a[i], a[(i+1) % 56], b[(i+1) % 56], b[i]))
    hm_.faces.new(rows[-1]); bmesh.ops.recalc_face_normals(hm_, faces=hm_.faces); hm_.normal_update(); h.setpart(hm_, 'helm'); ok = lambda c: True
    h.panel(hm_, [((.030, 0, 0), V((1, 0, 0))), ((-.030, 0, 0), V((-1, 0, 0))), ((0, 0, 1.738), V((0, -.5, -1)).normalized()), ((0, .115, 0), (0, 1, 0))], lambda c: c.z > 1.70 and abs(c.x) < .06, .012, 'plate', .006)
    for q in (1, -1):
        h.panel(hm_, [((q*.038, 0, 0), (-q, 0, 0)), ((0, 0, 1.732), V((q*-.55, 0, -1)).normalized()), ((0, .060, 0), (0, 1, 0)), ((0, 0, 1.790), V((q*.6, 0, 1)).normalized())], lambda c, q=q: c.x*q > .02 and c.z > 1.68 and c.y < .09, .010, 'plate', .006)
        h.panel(hm_, [((q*.046, 0, 0), V((-q, 0, -.45)).normalized()), ((0, 0, 1.688), V((q*.40, 0, 1)).normalized()), ((0, .030, 0), V((0, 1, .3)).normalized()), ((0, 0, 1.600), (0, 0, -1))], lambda c, q=q: c.x*q > .02 and 1.58 < c.z < 1.72 and c.y < .06, .013, 'plate', .006)
        h.panel(hm_, [((0, .050, 0), (0, -1, 0)), ((0, .112, 0), (0, 1, 0)), ((0, 0, 1.640), (0, 0, -1)), ((0, 0, 1.725), (0, 0, 1)), ((q*.045, 0, 0), (-q, 0, 0))], lambda c, q=q: c.x*q > .03 and .03 < c.y < .13 and 1.6 < c.z < 1.75, .010, 'trim', .006)
    e = h.bedges(hm_, ok); e = h.extrude(hm_, e, lambda c: V((c.x*1.06, .02+(c.y-.02)*1.06, c.z-.014)), 'trim'); h.extrude(hm_, e, lambda c: V((c.x*.84, .02+(c.y-.02)*.84, c.z)), 'trim'); hs = hm_.copy(); W = {'Head': 1.}; TH = BVHTree.FromBMesh(hs); h.obj(hm_, 'Helmet')
    def on(x, z, off): q = TH.ray_cast(V((x*2.2, -.35, z)), (V((x*.35, .03, z))-V((x*2.2, -.35, z))).normalized()); return q[0]+q[1]*off
    vis = []; frm = []; N_ = 30
    for i in range(N_+1):
        x = -.098+.196*i/N_; u = abs(x)/.098; zc = 1.698+.020*u; hh = .0125*(1-.35*u)*(1-u**9)+.0008
        for lst, g_, dp in ((vis, 0, .0050), (frm, .0055, .0025)): p0, p1 = on(x, zc+hh+g_, dp), on(x, zc-hh*.75-g_, dp); m_ = on(x, zc+hh*.12, dp+.0035); o_ = (m_-V((0, .03, zc))).normalized()*.012; lst.append([p0-o_, p0, m_, p1, p1-o_])
    h.loft(vis, 'visor', W, caps=(True, True), name='Visor'); h.loft(frm, 'tech', W, caps=(True, True), name='VisorFrame')
    h.loft([[on(x_*k_, z_, d_) for x_, z_ in ((-.030, 1.668), (0, 1.676), (.030, 1.668), (.036, 1.640), (.024, 1.612), (-.024, 1.612), (-.036, 1.640))] for k_, d_ in ((1.0, -.004), (1.0, .010), (.86, .018), (.80, .018))], 'tech', W, caps=(False, True), name='Respirator')
    for i in range(3): h.box(on(0, 1.655-.014*i, .0215), (.040-.006*i, .008, .0055), 'core' if i == 1 else 'trim', W, .0015)
    for q in (1, -1):
        h.tube([on(q*.052, 1.632, .010), on(q*.052, 1.632, .026)], [.015, .013], 'tech', W, 14); h.tube([on(q*.052, 1.632, .024), on(q*.052, 1.632, .029)], [.008, .007], 'core', W, 12)
        h.tube([(q*.078, -.020, 1.772), (q*.104, .010, 1.795), (q*.124, .070, 1.822), (q*.134, .150, 1.860), (q*.126, .225, 1.920)], [.018, .019, .015, .010, .0012], 'trim', W, 6, flat=.50); h.box((q*.104, .035, 1.690), (.016, .060, .050), 'tech', W, .006); h.box((q*.113, .035, 1.690), (.006, .034, .012), 'core', W, .002); h.tube([(q*.092, .060, 1.752), (q*.112, .110, 1.765), (q*.118, .175, 1.790)], [.013, .011, .001], 'plate', W, 6, flat=.5)
    h.loft([[V((math.sin(a)*r_*1.02, .030+math.cos(a)*r_*1.08, z_)) for a in [math.radians(-100+200*i/18) for i in range(19)]] for r_, z_ in ((.094, 1.612), (.112, 1.590), (.120, 1.566), (.112, 1.564), (.096, 1.590))], 'plate', {'Head': .5, 'neck_01': .5}, closed=False, caps=(False, False), name='NeckGuard')
    h.ring_z([(1.500, .108, .106, 0, .028), (1.502, .118, .116, 0, .028), (1.535, .108, .106, 0, .026), (1.556, .096, .096, 0, .024), (1.557, .090, .090, 0, .024)], 'tech', {'spine_03': .5, 'neck_01': .5}, n=30, caps=(False, False))
    P = pants(h, 6, lambda c: .013+.008*ss(.95, .8, c.z)*ss(.5, .62, c.z), .26)
    for q in (1, -1):
        h.panel(P, [((0, 0, .60), (0, 0, -1)), ((0, 0, .80), V((q*.2, 0, 1)).normalized()), ((q*.055, 0, 0), (-q, 0, 0)), ((0, .06, 0), (0, 1, 0))], lambda c, q=q: c.x*q > .03 and c.y < .08 and .55 < c.z < .86, .018, 'plate', .010); h.panel(P, [((0, 0, .47), (0, 0, -1)), ((0, 0, .585), (0, 0, 1)), ((q*.055, 0, 0), V((-q, 0, -.15)).normalized()), ((q*.17, 0, 0), V((q, 0, -.15)).normalized()), ((0, 0, 0), (0, 1, 0))], lambda c, q=q: c.x*q > .02 and c.y < .02 and .4 < c.z < .7, .024, 'plate', .010)
    h.obj(P, 'Legs'); h.obj(gloves(h, .006), 'Gloves'); h.boots(top=.40, sole=.055, shaft=.075, wid=1.08, chunky=1.08); belt(h, .972, (.180, .136)); h.box((0, -.128, .972), (.075, .026, .060), 'trim', {'pelvis': 1}, .010)
    for a in range(-4, 5):   # armoured tassets hanging from the belt
        if a == 0: continue
        t = a*.33; c = V((math.sin(t)*.196, .022-math.cos(t)*.152, .890)); h.box(c+V((math.sin(t)*.012, -math.cos(t)*.012, .034)), (.060, .010, .070), 'plate', {'pelvis': .7, ('thigh_l' if a > 0 else 'thigh_r'): .3}, .006, Quaternion((0, 0, 1), t)@Quaternion((1, 0, 0), .16)); c.z = .868; h.box(c, (.056, .012, .150), 'skirt', {'pelvis': .55, ('thigh_l' if a > 0 else 'thigh_r'): .45}, .006, Quaternion((0, 0, 1), t)@Quaternion((1, 0, 0), .10))
    for nm, yy, L_, wd in (('TassF', -.134, .27, .060), ('TassB', .170, .37, .110)):      # hanging battle cloth, front and back
        sg = 1 if yy > 0 else -1; rows = [[V((wd*(u-.5)*(1+.25*j/12), yy+sg*(.040*(j/12)**.7+.006*math.cos(u*9+j*.2)+o*.004), .952-L_*j/12-(.045*(1-abs(2*u-1)) if j == 12 else 0))) for u, o in [(i/10, 1) for i in range(11)]+[(1-i/10, -1) for i in range(11)]] for j in range(13)]; h.loft(rows, 'cloth', lambda p, nm=nm: h.cw(nm, p, .5), name=nm)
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
        put(is_('glove'), BK*1.1, r=.5); put(is_('gaunt'), BK*1.3, r=.3, mt=.5); put(is_('gaunt')*band(ax-(hx-.04), .004), GL, GL*1.2); put(is_('gaunt')*band(ax-(hx-.175), .008), PU); put(is_('grip'), DP*.7, r=.85); put(is_('grip')*band(np.mod(y+z*2, .022)-.011, .003), PU); put(is_('blade'), ST, r=.16, mt=.9); put(is_('core'), GL, GL*2.2, r=.2)
        put(is_('visor'), K([.75, .35, 1.]), GL*2.2, r=.08); put(is_('visor')*step(np.abs(ax-.012)-.0), K([.85, .5, 1.]), GL*2.2); put(is_('tech'), K([.16, .155, .19]), r=.34, mt=.85); CL = is_('cloth'); put(CL, DP*1.25, r=.95); put(CL*(np.abs(ax-np.where(y > 0, .050, .026)) < .003)[:, None]*(z < .93)[:, None], PU*1.2); em = np.abs(z-(np.where(y > 0, .74, .80))+.8*ax); put(CL*band(em, .0040)*step(np.where(y > 0, .040, .020)-ax), GL, GL*.9)
        t.folds(['suit'], .8, 'z', 1.1, 1, (ax < .22)); t.folds(['suit'], .9, 'x', 1.1, 2, (ax >= .22)); t.folds(['pants'], 1.0, 'z', 1, 3); t.folds(['cloth'], 1.1, 'd', .7, 4); t.weave('suit', 'pants', 'cloth'); t.leather('glove', 'boot', 'grip', 'strap'); t.metal('plate', 'helm', 'trim', 'gaunt', 'skirt', 'tech', 'blade')
        PL = is_('plate'); t.seam(fr, z-1.318-.45*ax, .0014, .0013); t.seam(fr, ax-.125, .0013, .0012); t.seam(fr, x, .0013, .0012); t.seam(bk, x, .0013, .0012); t.seam(bk, z-1.27, .0013, .0012); t.seam(th, ax-fx, .0012, .0010); t.seam(sh, y-.062, .0013, .0012); t.seam(is_('gaunt'), ax-(hx-.12), .0013, .0012); t.seam(is_('gaunt'), z-1.470, .0012, .0010); t.seam(is_('helm'), z-1.80, .0012, .0010); t.seam(is_('boot'), z-.255, .0014, .0012); t.seam(is_('blade'), z-1.426, .0020, .0016)
        for (rx, rz) in ((.150, 1.270), (.150, 1.420), (.060, 1.430)): d = np.hypot(ax-rx, z-rz); t.h += ch[:, 0]*np.exp(-(d/.0032)**4)*.0014; t.cav = np.maximum(t.cav, ch[:, 0]*np.exp(-((d-.0050)/.0012)**2)*.7)
    of = h.bake('raven_outfit', paint, None)
    hb = h.scalp(); hb.free(); hl = bmesh.new()     # long warrior tail
    h.ring_z([(0, 0, 0, 0, 0)]*2, 'trim', {'Head': 1}, n=3, name='x') if False else None
    for i in range(46):
        a = random.uniform(-.9, .9); rt = V((math.sin(a)*.045, .118+.02*math.cos(a*2), 1.735+random.uniform(-.03, .035))); h.lock(hl, rt, V((math.sin(a)*.4, .9, .15)).normalized(), V((math.sin(a)*.35, .25, -.85)).normalized(), random.uniform(.24, .40), random.uniform(.009, .014), .75, random.uniform(-.25, .25), 10, .5, spring=.95)
    hair = h.hair_obj(hl, [h.brows], (.055, .022, .095)); fp = h.first_person(.45); h.bind([(skin, 'Skin'), (hair, 'Hair'), (of, 'Outfit'), (fp, 'FPArms')])
    h.import_clips({'UAL1': {**LOCO, 'Sword_Idle': 'SwordIdleSrc', 'Roll': 'Roll'}, 'UAL2': {**LOCO2, 'Sword_Regular_A': 'SrcA', 'Sword_Regular_B': 'SrcB', 'Sword_Regular_C': 'SrcC', 'Sword_Block': 'SrcBlock', 'Idle_FoldArms_Loop': 'IdleFoldArms', 'Yes': 'IdleYes'}})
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
h, objs = {'striker': striker, 'hawk': hawk, 'nova': nova, 'raven': raven}[WHO]()
keep = set(objs)
for o in [o for o in bpy.data.objects if o not in keep and o is not h.arm]: bpy.data.objects.remove(o)
os.makedirs(f'{OUT}/{WHO}', exist_ok=True)
h.export(f'{OUT}/{WHO}/{WHO}.glb', objs, f'{PREV}/{WHO}.blend' if PREV else None); print('DONE', WHO)
