"""Writes characters/heroes/*.tres. All balance numbers live here and in the generated resources."""
import os,sys
O=sys.argv[1]
H={
'striker':dict(name='STRIKER',title='The Ember Break',role='Damage',accent=(1,.2,.14),desc='A street-pool prodigy whose orbs burn hotter with every shot. Red spheres, fire and shadow.',model='characters/striker/striker.glb',extra='animations/shared_male.glb',scale=1.0,weapon='orbs',
  clips={"aim":"AimIdle","attack":"Attack","attack_speed":1.7,"recharge":"Recharge","stance":""},emotes=['PunchCross','IdleYes','Hook','PowerUp'],lobby='Idle',fp=(.07,-1.72,.2),hit=(.36,1.8),hp=450,walk=6.0,sprint=9.0,crouch=3.0,jump=7.6,dmg=7,mob=7,diff=1,ult=(1300,8,.8),
  prim=('fire_orbs','Fireball','Red billiard orbs. 35 damage, 10 shots, 4 per second.','attack',0,0,{"ammo":10,"damage":35.0,"ghost_damage":55.0,"shots_per_second":4.0,"recharge_time":1.8,"speed":58.0}),
  passive=('overheat','Overheat','Each hit adds 2% attack speed, up to 20%. Lost after 4 seconds without a hit.','flame',{"per_hit":.02,"max_stacks":10,"reset_time":4.0}),
  ab=[('fire_dash','Fire Dash','Dash 12 m. 60 damage to every enemy crossed.','dash',7,.24,{"distance":12.0,"damage":60.0,"width":1.5}),('ricochet_orb','Ricochet','A heavy orb that bounces between enemies. 65 damage, up to 4 hits.','ricochet',10,0,{"damage":65.0,"max_hits":4,"bounce_range":14.0,"speed":34.0}),
      ('shadow_ghost','Shadow Ghost','10 seconds as a shadow: 60% faster, half damage taken, endless 55-damage orbs.','ghost',0,10,{"speed":1.6,"damage_taken":.5})]),
'hawk':dict(name='HAWK',title='The Long Whisper',role='Marksman',accent=(.2,1,.4),desc='A quiet archer who grew up on rooftops. One breath, one arrow.',model='characters/hawk/hawk.glb',extra='',scale=1.0,weapon='bow',
  clips={"aim":"BowIdle","attack":"BowRelease","attack_speed":1.4,"recharge":"","stance":""},emotes=['BowDraw','IdleFoldArms','IdleYes'],lobby='Idle',fp=(.02,-1.66,.28),hit=(.34,1.8),hp=380,walk=6.5,sprint=9.5,crouch=3.2,jump=8.0,dmg=9,mob=8,diff=3,ult=(1200,10,.9),
  prim=('energy_bow','Energy Bow','Hold to draw. 40 to 100 damage, 180 to the head.','bow',0,0,{"min_damage":40.0,"damage":100.0,"head_multiplier":1.8,"draw_time":.8,"min_speed":48.0,"speed":92.0,"gravity":7.0,"recover":.18}),
  passive=('high_ground','High Ground','15% more damage from at least 5 m above the target.','mountain',{"height":5.0,"bonus":.15}),
  ab=[('grappling_arrow','Grappling Arrow','Pulls you to the point it hits, up to 35 m away.','grapple',8,0,{"range":35.0,"pull_speed":27.0,"miss_cooldown":1.5}),('scanner_arrow','Scanner Arrow','Reveals enemies within 25 m for 6 seconds, even through walls.','scan',14,0,{"radius":25.0,"reveal_time":6.0}),
      ('perfect_aim','Perfect Aim','8 seconds of guided aim on visible enemies up to 100 m, with 60% faster draw. Swipe to change target.','target',0,8,{"range":100.0,"draw_speed":1.6})]),
'nova':dict(name='NOVA',title='The Bright Wall',role='Defensive Damage',accent=(1,.32,.64),desc='Ex rescue pilot in home-built armor. She holds the line and enjoys it.',model='characters/nova/nova.glb',extra='',scale=1.0,weapon='blaster',
  clips={"aim":"PistolIdle","attack":"PistolShoot","attack_speed":2.6,"recharge":"PistolReload","stance":""},emotes=['Dance','IdleYes','Transform','IdleFoldArms'],lobby='Idle',fp=(.06,-1.60,.16),hit=(.38,1.8),hp=750,walk=5.5,sprint=8.0,crouch=2.8,jump=7.4,dmg=6,mob=5,diff=2,ult=(1500,8,.8),
  prim=('pink_blaster','Pink Blaster','30 damage, 10 shots, 5 per second, 1.5 s reload.','blaster',0,0,{"ammo":10,"damage":30.0,"shots_per_second":5.0,"recharge_time":1.5,"speed":75.0}),
  passive=('energy_recovery','Energy Recovery','15 HP per second after 5 seconds without damage.','heart',{"delay":5.0,"per_second":15.0}),
  ab=[('energy_push','Energy Push','A wave that deals 70 damage and throws enemies back within 8 m.','push',9,0,{"radius":8.0,"damage":70.0,"force":14.0}),('pink_barrier','Pink Barrier','A 400 HP wall for 6 seconds. Stops enemy projectiles.','barrier',13,6,{"health":400.0}),
      ('absolute_shield','Absolute Shield','A 7 m dome with 1500 HP for 12 seconds. You can shoot out of it.','shield',0,12,{"radius":7.0,"health":1500.0})]),
'raven':dict(name='RAVEN',title='The Second Edge',role='Melee Tank',accent=(.62,.24,1),desc='A masked duelist who has never lost twice to the same enemy.',model='characters/raven/raven.glb',extra='',scale=1.07,weapon='blades',
  clips={"aim":"BladeIdle","attack":"Slash1","attack_speed":1.8,"recharge":"","stance":"BladeIdle"},emotes=['Slash3','Slash1','Deflect','Transform'],lobby='BladeIdle',fp=(0,-1.50,-.08),hit=(.42,1.92),hp=850,walk=5.8,sprint=8.5,crouch=2.9,jump=7.4,dmg=8,mob=6,diff=2,ult=(1600,10,.8),
  prim=('dual_blades','Dual Blades','Three-hit combo: 55, 65, 100 damage. 3.5 m reach.','blades',0,0,{"damages":[55.0,65.0,100.0],"range":3.5,"arc":130.0,"combo_reset":1.1}),
  passive=('warrior_instinct','Warrior Instinct','20% damage resistance below 30% health.','heart',{"threshold":.3,"resistance":.2}),
  ab=[('blade_rush','Blade Rush','Dash to an enemy up to 15 m away for 100 damage.','rush',8,.9,{"range":15.0,"damage":100.0,"speed":34.0,"cone":28.0}),('deflect','Deflect','Cross your swords for 2.5 seconds. Projectiles fly back at 70% damage.','deflect',12,2.5,{"reflect":.7}),
      ('phantom_blades','Phantom Blades','12 seconds of energy swords. Every swing sends a piercing 95-damage blade up to 60 m.','phantom',0,12,{"attack_speed":1.35,"speed":1.25,"wave_damage":95.0,"wave_range":60.0,"wave_targets":3})]),
}
def gd(v):
    if isinstance(v,dict): return '{'+', '.join(f'"{k}": {gd(x)}' for k,x in v.items())+'}'
    if isinstance(v,(list,tuple)): return '['+', '.join(gd(x) for x in v)+']'
    if isinstance(v,str): return '"'+v.replace('"','\\"')+'"'
    return repr(v)
for id_,h in H.items():
    ext=['[ext_resource type="Script" path="res://systems/hero_data.gd" id="hd"]','[ext_resource type="Script" path="res://abilities/ability_data.gd" id="ad"]',f'[ext_resource type="PackedScene" path="res://{h["model"]}" id="model"]',f'[ext_resource type="Texture2D" path="res://ui/avatars/{id_}.png" id="face"]']; subs=[]
    if h['extra']: ext.append(f'[ext_resource type="PackedScene" path="res://{h["extra"]}" id="extra"]')
    def ability(a,ult=False,passive=False):
        if passive: i,n,d,ic,p=a; cd=du=0
        else: i,n,d,ic,cd,du,p=a
        ext.append(f'[ext_resource type="Script" path="res://abilities/{i}.gd" id="s_{i}"]'); ext.append(f'[ext_resource type="Texture2D" path="res://ui/icons/{ic}.svg" id="i_{i}"]')
        subs.append(f'[sub_resource type="Resource" id="{i}"]\nscript = ExtResource("ad")\nid = "{i}"\ndisplay_name = {gd(n)}\ndescription = {gd(d)}\nicon = ExtResource("i_{i}")\ncooldown = {float(cd)}\nduration = {float(du)}\nis_ultimate = {"true" if ult else "false"}\nbehaviour = ExtResource("s_{i}")\nparams = {gd(p)}\n')
        return f'SubResource("{i}")'
    prim=ability(h['prim']); pas=ability(h['passive'],passive=True); ab=[ability(a,k==2) for k,a in enumerate(h['ab'])]
    c=h['accent']; f=h['fp']
    body=f'''[resource]
script = ExtResource("hd")
id = "{id_}"
display_name = "{h['name']}"
title = {gd(h['title'])}
description = {gd(h['desc'])}
role = "{h['role']}"
accent = Color({c[0]}, {c[1]}, {c[2]}, 1)
portrait = ExtResource("face")
model = ExtResource("model")
{'extra_animations = ExtResource("extra")' if h['extra'] else ''}
model_scale = {h['scale']}
weapon = "{h['weapon']}"
clips = {gd(h['clips'])}
emotes = [{', '.join(gd(e) for e in h['emotes'])}]
lobby_clip = "{h['lobby']}"
idles = {gd(dict(striker=["IdleFoldArms","IdleYes"],hawk=["IdleFoldArms","Interact"],nova=["IdleFoldArms","Dance"],raven=["IdleFoldArms"])[id_])}
movement = {gd(dict(striker={"lean":1.15,"sway":.015,"weight":15.0,"recoil":.05},hawk={"lean":1.35,"sway":.0,"weight":18.0,"recoil":.03},nova={"lean":.9,"sway":.03,"weight":12.0,"recoil":.07},raven={"lean":.65,"sway":.055,"weight":8.0,"recoil":.0})[id_])}
proportions = {gd(dict(striker={"Head":1.05,"hand_l":1.10,"hand_r":1.10,"spine_03":1.03,"neck_01":.99,"foot_l":1.06,"foot_r":1.06},hawk={"Head":1.05,"spine_03":.96,"neck_01":1.03,"thigh_l":1.0},nova={"Head":1.07,"hand_l":1.10,"hand_r":1.10,"foot_l":1.05,"foot_r":1.05},raven={"spine_03":1.13,"neck_01":.92,"Head":1.0,"upperarm_l":1.05,"upperarm_r":1.05,"foot_l":1.08,"foot_r":1.08,"thigh_l":1.0})[id_])}
lobby_light = {dict(striker=1.0,hawk=.62,nova=.4,raven=1.15)[id_]}
first_person_offset = Vector3({f[0]}, {f[1]}, {f[2]})
hit_radius = {h['hit'][0]}
hit_height = {h['hit'][1]}
max_health = {float(h['hp'])}
walk_speed = {h['walk']}
sprint_speed = {h['sprint']}
crouch_speed = {h['crouch']}
jump_velocity = {h['jump']}
damage_rating = {h['dmg']}
mobility_rating = {h['mob']}
difficulty = {h['diff']}
primary = {prim}
abilities = Array[ExtResource("ad")]([{', '.join(ab)}])
passive = {pas}
ult_damage_required = {float(h['ult'][0])}
ult_elimination_bonus = {float(h['ult'][1])}
ult_passive_per_second = {h['ult'][2]}
'''
    open(f'{O}/{id_}.tres','w').write('[gd_resource type="Resource" script_class="HeroData" format=3]\n\n'+'\n'.join(ext)+'\n\n'+'\n'.join(subs)+'\n'+body)
print('heroes',list(H))
