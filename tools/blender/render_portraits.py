"""Renders the hero portraits used by the menus. Run: python3 render_portraits.py <blend_dir> <out_dir>"""
import bpy, sys, math
from mathutils import Vector as V
for who, clip, fr, bg, tz, ang, d in (('striker', 'Idle', 5, (.30, .03, .03), 1.66, -20, 1.25), ('hawk', 'Idle', 5, (.03, .22, .08), 1.67, 24, 1.30), ('nova', 'Idle', 5, (.45, .08, .25), 1.60, -22, 1.25), ('raven', 'BladeIdle', 5, (.13, .04, .28), 1.64, 24, 1.45)):
    bpy.ops.wm.open_mainfile(filepath=f'{sys.argv[1]}/{who}.blend'); a = bpy.data.objects['Armature']; s = bpy.context.scene
    for o in bpy.data.objects: o.hide_render = o.name == 'FPArms'
    for t in a.animation_data.nla_tracks: t.mute = t.name != clip
    s.frame_set(fr); s.render.engine = 'CYCLES'; s.cycles.samples = 56; s.cycles.use_denoising = False; s.render.resolution_x, s.render.resolution_y = 384, 480; s.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('p'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (*bg, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .55
    for rot, e, col in (((.9, .1, .5), 3.2, (1, .96, .9)), ((-1.0, 0, 2.6), 3.0, tuple(min(1, c*4+.2) for c in bg))):
        l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'SUN')); l.data.energy = e; l.data.color = col; l.rotation_euler = rot; s.collection.objects.link(l)
    c = bpy.data.objects.new('c', bpy.data.cameras.new('c')); s.collection.objects.link(c); s.camera = c; r = math.radians(ang); t = V((0, 0, tz-.02)); c.location = t+V((math.sin(r)*d*.8, -math.cos(r)*d*.8, .02)); c.rotation_euler = (t-c.location).to_track_quat('-Z', 'Y').to_euler(); c.data.lens = 48
    s.render.filepath = f'{sys.argv[2]}/{who}.png'; bpy.ops.render.render(write_still=True)
