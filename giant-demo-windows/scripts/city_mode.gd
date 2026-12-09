extends Node3D
# 현대 도시 파괴 데모: 군대(탱크·헬기·전투기)와 그 무기, 작살·그물 속박, 몸부림,
# 헬기 낚아채기, 웨이브 진행. 거인에게 닿는 모든 공격은 실제 관절 구(contact_pose)에
# 맞은 지점으로 판정하고, 피해는 Fighter의 기존 lose_mass / imbalance /
# record_joint_contact 로만 들어간다. 전역 판정으로 넘어뜨리지 않는다.

const Duel:=preload("res://scripts/duel.gd")
const Fighter:=preload("res://scripts/fighter.gd")
const MODE:=8
const START_MASS:=100.
const VIS:=3.4
const THROW_GRAVITY:=6.
const TANK_CAP:=20
const HELI_CAP:=34
const JET_CAP:=4
const LIMB_IDS:=["left_hand","right_hand","left_forearm","right_forearm","left_elbow","right_elbow","left_foot","right_foot","left_shin","right_shin","head"]

var game
var world
var fx
var player:Fighter
var units:Array[Dictionary]=[]
var shots:Array[Dictionary]=[]
var tethers:Array[Dictionary]=[]
var held:Dictionary={}
var flying:Array[Dictionary]=[]
var rng:=RandomNumberGenerator.new()
var clock:=0.
var wave:=0
var next_wave:=0.
var kills:={"tank":0,"heli":0,"jet":0}
var snatch_target:Dictionary={}
var snatch_left:=0.
var thrash_left:=0.
var thrash_pulse:=0.
var thrash_sign:=1.
var thrash_cool:=0.
var pull_clock:=0.
var pull_axis:=Vector2.ZERO
var previous_joints:Dictionary={}
var was_down:=false
var was_jumping:=false
var hint_clock:=0.
var active:=false
# K: filming mode keeps the giant from wasting away while a video is recorded.
var film_mode:=false
# Ending: once the giant stands this tall the government answers with a nuclear
# strike. The giant is blown apart and wakes again in the Jurassic (the prologue).
const NUKE_HEIGHT:=1000.
const NUKE_WARN:=2.5
const NUKE_FLIGHT:=3.0
const NUKE_CARD:=9.5
const NUKE_HANDOFF:=14.
var nuke_clock:=-1.
var nuke_from:=Vector3.ZERO
var nuke_at:=Vector3.ZERO
var nuke_size:=1.
var nuke_missile:Node3D
var nuke_puff:=0.
var nuke_handing_off:=false
# The blast front sweeps outward over a couple of seconds, breaking the city ring
# by ring (one pass at detonation sorts the buildings into rings).
const NUKE_RINGS:=48
const NUKE_FRONT_TIME:=2.4
var nuke_rings:Array=[]
var nuke_ring:=0
var overlay:CanvasLayer
var flash:ColorRect
var card:Label
var overlay_tween:Tween
const FILM_FLOOR:=.6
var mats:Dictionary={}
var meshes:Dictionary={}
var net_shader:=Shader.new()

func _ready() -> void:
	rng.seed=20261209
	_build_assets()

func begin(owner_game,city_world,player_fighter) -> void:
	clear()
	game=owner_game
	world=city_world
	player=player_fighter
	if fx==null:
		fx=preload("res://scripts/city_fx.gd").new()
		add_child(fx)
	world.fx=fx
	active=true
	clock=0.
	wave=0
	next_wave=0.
	kills={"tank":0,"heli":0,"jet":0}
	world.update_live(player.global_position,live_radius())

func clear() -> void:
	for u in units: if is_instance_valid(u.node): u.node.queue_free()
	for s in shots: if is_instance_valid(s.get("node")): s.node.queue_free()
	for t in tethers: if is_instance_valid(t.get("node")): t.node.queue_free()
	units.clear()
	shots.clear()
	tethers.clear()
	flying.clear()
	held={}
	snatch_target={}
	snatch_left=0.
	thrash_left=0.
	thrash_cool=0.
	previous_joints.clear()
	was_down=false
	if is_instance_valid(player):
		player.thrash_amount=0.
		player.display_mass_scale=1.
	if fx!=null: fx.clear()
	nuke_clock=-1.
	nuke_rings.clear()
	if is_instance_valid(nuke_missile): nuke_missile.queue_free()
	nuke_missile=null
	if overlay!=null and not nuke_handing_off:
		if overlay_tween: overlay_tween.kill()
		flash.color.a=0.
		card.modulate.a=0.
	nuke_handing_off=false
	active=false

func live_radius() -> float:
	return 2.6*player.size_factor+2.

# --- Assets ----------------------------------------------------------------------

func _mat(color:Color,unshaded:=false) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=.8
	if unshaded: m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func _box(size:Vector3) -> BoxMesh:
	var b:=BoxMesh.new()
	b.size=size
	return b

func _build_assets() -> void:
	mats={"olive":_mat(Color("5d6b3a")),"olive_dark":_mat(Color("434d2b")),"heli":_mat(Color("4b5a4f")),"rotor":_mat(Color("2a2d2b")),
		"jet":_mat(Color("8e989f")),"missile":_mat(Color("e9e6dc")),"flame":_mat(Color("ffb347"),true),"cable":_mat(Color("23262a")),"glass":_mat(Color("9cc4d6"))}
	var s:=VIS
	meshes={"hull":_box(Vector3(.11,.032,.06)*s),"turret":_box(Vector3(.05,.022,.042)*s),"barrel":_box(Vector3(.07,.008,.008)*s),
		"heli_body":_box(Vector3(.09,.045,.04)*s),"heli_nose":_box(Vector3(.03,.03,.034)*s),"tail":_box(Vector3(.09,.012,.012)*s),"rotor":_box(Vector3(.17,.003,.012)*s),
		"jet_body":_box(Vector3(.2,.022,.024)*s),"wing":_box(Vector3(.07,.005,.17)*s),"fin":_box(Vector3(.035,.04,.005)*s),
		"missile":_box(Vector3(.05,.009,.009)*s),"harpoon":_box(Vector3(.045,.006,.006)*s),"cable":CylinderMesh.new(),"net":SphereMesh.new()}
	var cable:CylinderMesh=meshes.cable
	cable.top_radius=.009
	cable.bottom_radius=.009
	cable.height=1.
	cable.radial_segments=4
	cable.rings=1
	var net:SphereMesh=meshes.net
	net.radial_segments=10
	net.rings=6
	net_shader.code="""
shader_type spatial;
render_mode cull_disabled, specular_disabled;
void fragment() {
	vec2 g = fract(UV * vec2(18.0, 10.0));
	if (g.x > 0.16 && g.y > 0.16) discard;
	ALBEDO = vec3(0.12, 0.13, 0.12);
}
"""
	var net_mat:=ShaderMaterial.new()
	net_mat.shader=net_shader
	mats["net"]=net_mat

func _part(parent:Node3D,mesh_id:String,mat_id:String,at:=Vector3.ZERO) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=meshes[mesh_id]
	m.material_override=mats[mat_id]
	m.position=at
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

# --- Spawning -------------------------------------------------------------------

func _road_line(v:float) -> float:
	return roundf(v/world.PITCH)*world.PITCH

func spawn_tank(at:Vector2) -> Dictionary:
	var node:=Node3D.new()
	add_child(node)
	_part(node,"hull","olive",Vector3(0,.016*VIS,0))
	var turret:=Node3D.new()
	turret.position=Vector3(-.005*VIS,.043*VIS,0)
	node.add_child(turret)
	_part(turret,"turret","olive_dark")
	_part(turret,"barrel","olive_dark",Vector3(.05*VIS,0,0))
	# Tanks drive on the street grid.
	var on_x:=rng.randf()<.5
	var p:=Vector2(at.x,_road_line(at.y)) if on_x else Vector2(_road_line(at.x),at.y)
	var u:={"kind":"tank","node":node,"turret":turret,"pos":Vector3(p.x,0,p.y),"axis":0 if on_x else 1,"hp":1.,"state":"move","cool":rng.randf_range(1.5,3.5),"radius":.07*VIS,"yaw":0.}
	node.position=u.pos
	units.append(u)
	return u

# Helicopter parts are built on first use so the other modes keep exactly
# the resources (and physics/render ids) they had before.
func _heli_assets() -> void:
	if meshes.has("heli_cabin"): return
	var s:=VIS
	var extra:={"heli_cabin":_box(Vector3(.062,.04,.036)*s),"heli_engine":_box(Vector3(.05,.016,.03)*s),"heli_boom":_box(Vector3(.10,.011,.011)*s),
		"heli_fin":_box(Vector3(.022,.034,.004)*s),"heli_stab":_box(Vector3(.014,.003,.04)*s),"heli_blade":_box(Vector3(.175,.002,.009)*s),
		"heli_mast":_box(Vector3(.006,.014,.006)*s),"heli_tail_rotor":_box(Vector3(.004,.034,.004)*s),"heli_skid":_box(Vector3(.075,.004,.004)*s),
		"heli_strut":_box(Vector3(.004,.016,.004)*s),"heli_wing":_box(Vector3(.022,.004,.07)*s),"heli_pod":_box(Vector3(.034,.009,.009)*s),
		"rotor_disc":CylinderMesh.new()}
	meshes.merge(extra)
	var disc:CylinderMesh=meshes.rotor_disc
	disc.top_radius=.175*s
	disc.bottom_radius=.175*s
	disc.height=.001*s
	disc.radial_segments=20
	disc.rings=1
	var blur:=_mat(Color(.12,.13,.12,.22),true)
	blur.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	blur.cull_mode=BaseMaterial3D.CULL_DISABLED
	mats["rotor_blur"]=blur
	mats["heli_dark"]=_mat(Color("343f37"))

func spawn_heli(at:Vector3,role:String) -> Dictionary:
	_heli_assets()
	var node:=Node3D.new()
	add_child(node)
	var airframe:=Node3D.new()
	node.add_child(airframe)
	var k:=VIS
	_part(airframe,"heli_cabin","heli")
	_part(airframe,"heli_nose","glass",Vector3(.042*k,.006*k,0)).scale=Vector3(1.,.8,.85)
	_part(airframe,"heli_engine","heli_dark",Vector3(-.008*k,.027*k,0))
	_part(airframe,"heli_boom","heli",Vector3(-.075*k,.008*k,0))
	_part(airframe,"heli_fin","heli",Vector3(-.122*k,.024*k,0))
	_part(airframe,"heli_stab","heli_dark",Vector3(-.112*k,.010*k,0))
	_part(airframe,"heli_mast","heli_dark",Vector3(0,.040*k,0))
	for side in [-1.,1.]:
		_part(airframe,"heli_skid","heli_dark",Vector3(.002*k,-.036*k,side*.022*k))
		_part(airframe,"heli_strut","heli_dark",Vector3(.018*k,-.027*k,side*.02*k))
		_part(airframe,"heli_strut","heli_dark",Vector3(-.016*k,-.027*k,side*.02*k))
		_part(airframe,"heli_wing","heli_dark",Vector3(-.004*k,-.004*k,side*.042*k))
		_part(airframe,"heli_pod","heli_dark",Vector3(.000*k,-.011*k,side*.066*k))
	var hub:=Node3D.new()
	hub.position=Vector3(0,.048*k,0)
	airframe.add_child(hub)
	for b in 4:
		var blade:=_part(hub,"heli_blade","rotor")
		blade.rotation.y=PI*.25*b
	_part(hub,"rotor_disc","rotor_blur")
	var tail_hub:=Node3D.new()
	tail_hub.position=Vector3(-.124*k,.030*k,.006*k)
	airframe.add_child(tail_hub)
	_part(tail_hub,"heli_tail_rotor","rotor")
	_part(tail_hub,"heli_tail_rotor","rotor").rotation.x=PI*.5
	var u:={"kind":"heli","node":node,"airframe":airframe,"rotors":[hub],"tail_rotor":tail_hub,"pos":at,"vel":Vector3.ZERO,"hp":1.,"state":"fly","role":role,
		"cool":rng.randf_range(1.,2.5),"radius":.07*VIS,"orbit":rng.randf()*TAU,"ring":rng.randf_range(3.,5.5),"alt":rng.randf_range(.75,1.25),
		"spin":0.,"yaw":0.,"heading":0.,"tethered":false,"stall":0.,"accel":Vector3.ZERO}
	node.position=at
	units.append(u)
	return u

func spawn_jet(from:Vector3,heading:Vector3) -> Dictionary:
	var node:=Node3D.new()
	add_child(node)
	_part(node,"jet_body","jet")
	_part(node,"wing","jet",Vector3(-.02*VIS,0,0))
	_part(node,"fin","jet",Vector3(-.08*VIS,.022*VIS,0))
	_part(node,"heli_nose","glass",Vector3(.06*VIS,.012*VIS,0))
	var u:={"kind":"jet","node":node,"pos":from,"vel":heading*15.,"hp":1.,"state":"fly","missiles":2,"cool":0.,"radius":.09*VIS}
	node.position=from
	_face(node,heading)
	units.append(u)
	return u

func _face(node:Node3D,dir:Vector3) -> void:
	if dir.length_squared()<.0001: return
	var flat:=Vector2(dir.x,dir.z)
	node.rotation=Vector3(0,-flat.angle(),atan2(dir.y,flat.length()))

func _ring_point(radius:float) -> Vector2:
	var a:=rng.randf()*TAU
	var p:Vector2=player.planar_position()+Vector2.RIGHT.rotated(a)*radius
	var edge:float=world.city_half-2.
	return Vector2(clampf(p.x,-edge,edge),clampf(p.y,-edge,edge))

func count(kind:String) -> int:
	var n:=0
	for u in units: if u.kind==kind and u.state not in ["dead","falling"]: n+=1
	return n

func start_wave() -> void:
	wave+=1
	var sf:float=player.size_factor
	match wave:
		1:
			for i in 6: spawn_tank(_ring_point(rng.randf_range(8.,12.)*sf))
			game.hud.say("도시 진입  ·  건물을 부수고 잔해를 밟아 흡수해 커져.  G 몸부림 · F 내려찍기",5.)
			next_wave=clock+10.
		2:
			for i in 6:
				var p:=_ring_point(9.*sf)
				spawn_heli(Vector3(p.x,2.2*sf,p.y),"harpoon")
			game.hud.say("헬기 접근  ·  작살 줄로 몸을 묶어. R로 낚아채거나 G 몸부림으로 날려 버려.",5.)
			next_wave=clock+16.
		3:
			for i in 8:
				if count("tank")<TANK_CAP: spawn_tank(_ring_point(rng.randf_range(8.,13.)*sf))
			next_wave=clock+12.
		4:
			_jet_strike(2)
			game.hud.say("전투기 미사일  ·  다리에 맞으면 크게 휘청이고, 휘청일 때 또 맞으면 쓰러져.",4.5)
			next_wave=clock+18.
		5:
			for i in 14: _swarm_heli()
			game.hud.say("헬기 편대  ·  줄이 늘어날수록 느려져. G를 눌러 몸부림쳐 끊어내.",5.)
			next_wave=clock+20.
		_:
			for i in mini(8,HELI_CAP-count("heli")): _swarm_heli()
			for i in maxi(0,mini(6,TANK_CAP-count("tank"))): spawn_tank(_ring_point(rng.randf_range(8.,13.)*sf))
			_jet_strike(mini(2+wave/5,3))
			next_wave=clock+20.

func _swarm_heli() -> void:
	var p:=_ring_point(rng.randf_range(10.,14.)*player.size_factor)
	spawn_heli(Vector3(p.x,2.4*player.size_factor,p.y),"harpoon")

func _jet_strike(n:int) -> void:
	for i in n:
		if count("jet")>=JET_CAP: return
		var a:=rng.randf()*TAU
		var start:Vector2=player.planar_position()+Vector2.RIGHT.rotated(a)*rng.randf_range(34.,42.)
		var aim:Vector2=player.planar_position()+Vector2(rng.randf_range(-2.,2.),rng.randf_range(-2.,2.))
		var dir:Vector2=(aim-start).normalized()
		var alt:float=3.6*player.size_factor+1.2+i*.4
		spawn_jet(Vector3(start.x,alt,start.y),Vector3(dir.x,0,dir.y))

# --- Player interaction ------------------------------------------------------------

func joints() -> Array[Dictionary]:
	return Duel.contact_pose(player)

func joint_named(id:String) -> Dictionary:
	return player.joint_sample(id)

func pick_target_joint(prefer:String) -> String:
	var options:Array
	match prefer:
		"legs": options=["left_thigh","right_thigh","left_knee","right_knee","left_shin","right_shin","hips"]
		"upper": options=["chest","abdomen","left_ribs","right_ribs","left_arm","right_arm","head"]
		"arms": options=["left_arm","right_arm","left_forearm","right_forearm","left_shoulder","right_shoulder","chest"]
		_: options=["chest","abdomen","hips","left_thigh","right_thigh","left_knee","right_knee","head","left_arm","right_arm"]
	return options[rng.randi()%options.size()]

# The R key: a helicopter within reach of the hand is snatched by a jab.
func try_snatch(screen:Vector2,camera:Camera3D) -> bool:
	if not held.is_empty() or player.eliminated() or player.grounded_target(): return false
	var origin:=camera.project_ray_origin(screen)
	var ray:=camera.project_ray_normal(screen)
	var chest:Vector3=player.global_position+Vector3.UP*1.9*player.size_factor
	var best:Dictionary={}
	var best_score:=INF
	for u in units:
		if u.kind=="tank" or u.state!="fly": continue
		var reach:float=chest.distance_to(u.pos)
		if reach>2.7*player.size_factor*player.reach_scale: continue
		var off:Vector3=u.pos-origin
		var miss:=(off-ray*off.dot(ray)).length()
		if miss>1.1*player.size_factor: continue
		var score:=miss+reach*.15
		if score<best_score:
			best_score=score
			best=u
	if best.is_empty(): return false
	snatch_target=best
	snatch_left=.55
	var dir:Vector2=Vector2(best.pos.x,best.pos.z)-player.planar_position()
	if dir.length()>.05: player.facing=dir.normalized()
	return true

func holding() -> bool:
	return not held.is_empty()

func crush_held() -> void:
	if held.is_empty(): return
	var u:=held
	held={}
	var hand:=joint_named("right_hand")
	var at:Vector3=u.pos
	fx.explosion(at,.45*player.size_factor)
	_kill(u,Vector3.ZERO,false)
	if not hand.is_empty():
		# Fuel and rotor blades bite the closing hand: a small, real chip.
		var lost:float=player.lose_mass(.25)
		player.record_joint_contact("right_hand",hand.center,Vector3.DOWN,.35)
		if lost>0.: game.field.flesh_burst(hand.center,player.facing,lost,player.size_factor)
	game.impact_feedback(player.facing,.5)
	game.hud.say("헬기를 손안에서 으깼어.",1.4)

func throw_held(aim:Vector3) -> void:
	if held.is_empty(): return
	var u:=held
	held={}
	# Aim at the aircraft nearest the cursor, if any, else at the ground point.
	var target:=aim
	var aimed:Dictionary={}
	var best:=2.5*player.size_factor
	for other in units:
		if other==u or other.kind=="tank" or other.state!="fly": continue
		var gap:=Vector2(other.pos.x-aim.x,other.pos.z-aim.z).length()
		if gap<best:
			best=gap
			target=other.pos
			aimed=other
	var speed:=12.+player.move_speed
	var path:Vector3=target-u.pos
	var flight:=clampf(path.length()/speed,.05,2.)
	if aimed.has("vel"):
		# Lead a moving aircraft by where it will be when the throw arrives.
		path+=Vector3(aimed.vel)*flight
		flight=clampf(path.length()/speed,.05,2.)
	u.state="thrown"
	u.vel=path/flight+Vector3.UP*THROW_GRAVITY*flight*.5
	u.spin=14.
	flying.append(u)
	player.enter_action("punch")
	game.play_sound(game.swish,-8,.8)

func thrash() -> bool:
	if player.eliminated() or thrash_cool>0.: return false
	thrash_left=1.2
	thrash_pulse=0.
	thrash_cool=1.5
	if tethers.is_empty(): game.hud.say("몸부림!",.8)
	return true

func snare_scale() -> float:
	var cables:=0
	var nets:=0
	for t in tethers:
		if t.kind=="net": nets+=1
		else: cables+=1
	return clampf(1.-.08*cables-.17*nets,.22,1.)

func speed_limit() -> float:
	return player.TOP_SPEED*snare_scale()

# --- Damage to the giant -------------------------------------------------------------

func hit_giant(hit:Dictionary,dir:Vector3,kind:String) -> void:
	if player.eliminated(): return
	var joint:String=hit.get("joint","chest")
	var part:String=hit.get("part","torso")
	var point:Vector3=hit.get("point",player.global_position)
	var axis:=Vector2(dir.x,dir.z)
	axis=axis.normalized() if axis.length_squared()>.0001 else -player.facing
	var heft:=sqrt(START_MASS/maxf(player.mass,1.))
	var amount:=0.
	var sway:=0.
	var strength:=0.
	match kind:
		"missile":
			amount=2.2
			sway={"legs":.62,"torso":.46,"head":.55}.get(part,.26)
			strength=1.2
		"shell":
			amount=.14
			sway={"legs":.10,"torso":.07,"head":.09}.get(part,.05)
			strength=.45
		"bullet":
			amount=.02
			strength=.08
		"crash":
			amount=.15
			sway=.12
			strength=.5
	var lost:float=player.lose_mass(amount)
	player.record_joint_contact(joint,point,dir.normalized(),strength)
	if sway>0.: player.imbalance(axis,sway*heft,part)
	if lost<=0.: return
	if kind in ["missile","crash"]:
		game._on_mass_hit(player,point,lost,-axis)
		game.field.flesh_burst(point,-axis,lost*2.,player.size_factor)
		game.impact_feedback(axis,1.1 if kind=="missile" else .5)
	else:
		game.field.flesh_burst(point,-axis,lost*(3. if kind=="shell" else 1.),player.size_factor*(.6 if kind=="bullet" else 1.))
		if kind=="shell": game.hud.add_hit_notice(player,point,lost)

# --- Main step -----------------------------------------------------------------------

func step(dt:float) -> void:
	if not active or player==null: return
	clock+=dt
	world.heft_reference=player.mass
	if player.state=="jump" and not was_jumping:
		# Cables tie the giant down: each taut line takes from the take-off.
		player.jump_entry_speed*=snare_scale()
	was_jumping=player.state=="jump"
	player.display_mass_scale=real_mass_kg()/maxf(player.mass,.001)
	player.thrash_amount=move_toward(player.thrash_amount,1. if thrash_left>0. else 0.,dt*(8. if thrash_left>0. else 3.))
	if nuke_clock<0. and height_meters()>=NUKE_HEIGHT: _begin_nuke()
	if nuke_clock>=0.: _step_nuke(dt)
	if not active: return
	if clock>=next_wave: start_wave()
	thrash_cool=maxf(0.,thrash_cool-dt)
	snatch_left=maxf(0.,snatch_left-dt)
	if snatch_left<=0.: snatch_target={}
	if film_mode and player.mass<START_MASS*FILM_FLOOR:
		player.mass=START_MASS*FILM_FLOOR
		player.refresh_size()
	world.collider_floor=.85*player.size_factor
	world.update_live(player.global_position,live_radius())
	var pose:=joints()
	var speeds:={}
	for j in pose:
		var before:Vector3=previous_joints.get(j.id,j.center)
		speeds[j.id]=(j.center-before)/maxf(dt,.0001)
		previous_joints[j.id]=j.center
	_crush_underfoot(pose)
	_step_thrash(dt)
	_step_units(dt,pose,speeds)
	_step_shots(dt)
	_step_tethers(dt)
	_step_air_collisions()
	_step_flying(dt)
	_step_held(dt,pose)
	_body_fall_crush(pose)
	fx.step(dt)

func _step_thrash(dt:float) -> void:
	if thrash_left<=0.: return
	thrash_left-=dt
	thrash_pulse-=dt
	if thrash_pulse>0.: return
	thrash_pulse=.12
	thrash_sign=-thrash_sign
	var side:=Vector2(-player.facing.y,player.facing.x)*thrash_sign
	var standing:bool=not player.grounded_target()
	if standing:
		# Wrenching the shoulders side to side rocks the giant's own balance.
		player.imbalance(side,.2,"torso")
		var arm:="left_hand" if thrash_sign>0. else "right_hand"
		var j:=joint_named(arm)
		if not j.is_empty(): player.record_joint_contact(arm,j.center,Vector3(side.x,.4,side.y),.7)
	for n in range(tethers.size()-1,-1,-1):
		var t:Dictionary=tethers[n]
		if t.kind!="net": continue
		t.hp-=1.
		if t.hp<=0.: _snap(n,true)

func _snap(n:int,yank:bool) -> void:
	var t:Dictionary=tethers[n]
	tethers.remove_at(n)
	if is_instance_valid(t.get("node")): t.node.queue_free()
	var h:Dictionary=t.get("heli",{})
	if not h.is_empty():
		h.tethered=false
		h.cool=rng.randf_range(3.,6.)
		if yank and h.state=="fly":
			# The torn cable whips the helicopter out of control; it keeps
			# whatever velocity the whip gave it and tumbles down.
			h.state="falling"
			h.spin=rng.randf_range(6.,10.)*(1. if rng.randf()<.5 else -1.)
			kills.heli=int(kills.get("heli",0))+1
	if t.kind=="net" and fx!=null and is_instance_valid(t.get("node")):
		fx.dust(t.node.global_position,Vector2.ZERO,.3,Color("2b2d2b"))

func _step_units(dt:float,pose:Array[Dictionary],speeds:Dictionary) -> void:
	var me:Vector2=player.planar_position()
	var sf:float=player.size_factor
	for n in range(units.size()-1,-1,-1):
		var u:Dictionary=units[n]
		if u.state=="dead":
			if is_instance_valid(u.node): u.node.queue_free()
			units.remove_at(n)
			continue
		match u.kind:
			"tank": _step_tank(u,dt,me,sf)
			"heli": _step_heli(u,dt,me,sf)
			"jet": _step_jet(u,dt,me,sf)
		if u.state in ["fly","move"]: _limb_contact(u,pose,speeds)

func _step_tank(u:Dictionary,dt:float,me:Vector2,sf:float) -> void:
	var p:=Vector2(u.pos.x,u.pos.z)
	var gap:=me-p
	var dist:=gap.length()
	if u.state=="move":
		if dist>7.5*sf:
			var along:int=u.axis
			var target:=_road_line(me.x) if along==0 else _road_line(me.y)
			var cur:float=p.x if along==0 else p.y
			if absf(target-cur)<.05:
				u.axis=1-along
			else:
				var step:=signf(target-cur)*minf(absf(target-cur),1.1*dt)
				if along==0: p.x+=step
				else: p.y+=step
				var heading:=Vector2(signf(target-cur),0) if along==0 else Vector2(0,signf(target-cur))
				u.yaw=lerp_angle(float(u.yaw),-heading.angle(),1.-exp(-dt*8.))
		u.pos=Vector3(p.x,0,p.y)
		u.node.position=u.pos
		u.node.rotation.y=u.yaw
		u.turret.rotation.y=lerp_angle(u.turret.rotation.y,-gap.angle()-float(u.yaw),1.-exp(-dt*4.))
		u.cool-=dt
		if u.cool<=0. and dist<10.*sf and not player.eliminated():
			u.cool=rng.randf_range(4.,7.)
			var muzzle:Vector3=u.turret.to_global(Vector3(.09*VIS,0,0))
			var target_id:=pick_target_joint("legs" if rng.randf()<.6 else "upper")
			var j:=joint_named(target_id)
			if not j.is_empty():
				var dir:Vector3=(j.center-muzzle).normalized()
				shots.append({"kind":"shell","pos":muzzle,"vel":dir*15.,"life":2.,"node":null})
				fx.explosion(muzzle,.05)
	elif u.state=="falling":
		u.state="dead"

# A helicopter is a heavy machine on a thrust budget: it can only change
# velocity so fast, tilts its whole airframe into the acceleration it asks
# for, and loses control for a moment when a cable yanks it harder than that.
func heli_max_accel(sf:float) -> float:
	return 3.2*sqrt(sf)

func _step_heli(u:Dictionary,dt:float,me:Vector2,sf:float) -> void:
	for r in u.rotors: r.rotation.y+=dt*(34. if u.state=="fly" else 9.)
	if is_instance_valid(u.get("tail_rotor")): u.tail_rotor.rotation.z+=dt*(60. if u.state=="fly" else 14.)
	match u.state:
		"fly":
			# Station keeping instead of circling: each machine holds a spot on
			# its own bearing around the giant, drifts there at a cruise speed
			# and slows to a hover on arrival. Once its cable bites it backs
			# away along that bearing to keep the line taut and tie the giant down.
			var out:=Vector2(u.pos.x-me.x,u.pos.z-me.y)
			if out.length()<.001: out=Vector2.RIGHT
			var here:=out.angle()
			if not u.has("bearing"): u.bearing=here
			u.bearing=lerp_angle(float(u.bearing),here,1.-exp(-dt*.15))
			var bearing:=Vector2.RIGHT.rotated(float(u.bearing))
			var bob:=sin(clock*.9+float(u.orbit)*5.)*.06*sf
			var goal:Vector3
			if u.tethered:
				var line:float=float(u.get("line",6.*sf))
				goal=Vector3(me.x,0,me.y)+Vector3(bearing.x,0,bearing.y)*(line+.4*sf)
				goal.y=(1.1+u.alt*.4)*sf+bob
			else:
				var standoff:float=u.ring*1.15*sf
				goal=Vector3(me.x,0,me.y)+Vector3(bearing.x,0,bearing.y)*standoff
				goal.y=(1.55+u.alt*.6)*sf+bob
			var cruise:=4.2*sqrt(sf)
			var want:Vector3=((goal-u.pos)*.9).limit_length(cruise)
			# Keep clear of the other machines in the swarm.
			for other in units:
				if other==u or other.kind!="heli" or other.state!="fly": continue
				var gap:Vector3=u.pos-Vector3(other.pos)
				var room:float=(float(u.radius)+float(other.radius))*2.6
				if gap.length()<room and gap.length()>.0001: want+=gap.normalized()*(room-gap.length())*4.
				if other.has("bearing") and u.has("bearing"):
					var apart:=angle_difference(float(other.bearing),float(u.bearing))
					if absf(apart)<.35: u.bearing=float(u.bearing)-signf(apart if apart!=0. else 1.)*.25*dt
			var accel:=Vector3.ZERO
			u.stall=maxf(0.,float(u.stall)-dt)
			if u.stall<=0.:
				accel=((want-Vector3(u.vel))*1.4).limit_length(heli_max_accel(sf))
			else:
				# Out of control: the rotor only partly holds it up.
				accel=Vector3.DOWN*4.5
			u.accel=Vector3(u.accel).lerp(accel,1.-exp(-dt*5.))
			u.vel+=accel*dt
			u.pos+=u.vel*dt
			var floor_y:float=world.height_at(u.pos.x,u.pos.z)+.04
			if u.pos.y<=floor_y:
				if u.stall>0. or Vector3(u.vel).length()>2.5*sqrt(sf):
					_crash(u)
					return
				u.pos.y=floor_y
				u.vel.y=maxf(0.,u.vel.y)
			u.node.position=u.pos
			_pose_heli(u,dt,me)
			u.cool-=dt
			if u.cool<=0. and u.stall<=0. and not player.eliminated():
				_heli_attack(u,sf)
		"falling":
			u.vel.y-=9.*dt
			u.vel.x*=1.-dt*.25
			u.vel.z*=1.-dt*.25
			u.pos+=u.vel*dt
			u.node.position=u.pos
			u.node.rotate_y(float(u.spin)*dt)
			if is_instance_valid(u.get("airframe")):
				u.airframe.rotation.z=lerpf(u.airframe.rotation.z,.9,dt*2.)
				u.airframe.rotation.x+=dt*float(u.spin)*.15
			if rng.randf()<.5: fx.smoke(u.pos,.07*sf,Color("3a3533"))
			if u.pos.y<=world.height_at(u.pos.x,u.pos.z)+.02:
				_crash(u)

# Nose toward the giant, airframe pitched and rolled into the acceleration,
# plus a wobble while it is out of control.
func _pose_heli(u:Dictionary,dt:float,me:Vector2) -> void:
	var look:=Vector2(me.x-u.pos.x,me.y-u.pos.z)
	if u.tethered: look=-look
	var flat_vel:=Vector2(u.vel.x,u.vel.z)
	var cruise:=1.6*sqrt(player.size_factor)
	if flat_vel.length()>cruise and float(u.stall)<=0.:
		look=look.normalized().lerp(flat_vel.normalized(),smoothstep(cruise,cruise*2.,flat_vel.length()))
	var target:=-look.angle()
	if float(u.stall)>0.:
		u.heading=float(u.heading)+float(u.get("spin",0.))*.2*dt+sin(clock*3.)*dt
	else:
		u.heading=float(u.heading)+clampf(angle_difference(float(u.heading),target),-1.3*dt,1.3*dt)
	u.node.rotation=Vector3(0,u.heading,0)
	if not is_instance_valid(u.get("airframe")): return
	var local:Vector3=u.node.global_basis.inverse()*Vector3(u.accel)
	var sf:float=player.size_factor
	var tilt:=heli_max_accel(sf)
	var pitch:=-clampf(local.x/tilt,-1.,1.)*.42
	var roll:=clampf(local.z/tilt,-1.,1.)*.42
	if u.stall>0.:
		pitch+=sin(clock*9.+float(u.orbit))*.5*minf(1.,float(u.stall))
		roll+=cos(clock*7.)*.6*minf(1.,float(u.stall))
	u.airframe.rotation=u.airframe.rotation.lerp(Vector3(roll,0,pitch),1.-exp(-dt*6.))

func _heli_attack(u:Dictionary,sf:float) -> void:
	var dist:float=u.pos.distance_to(player.global_position+Vector3.UP*1.6*sf)
	match u.role:
		"gun":
			u.cool=rng.randf_range(1.2,2.2)
			if dist>9.*sf: return
			var j:=joint_named(pick_target_joint("upper"))
			if j.is_empty(): return
			var aim:Vector3=j.center+Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1))*j.radius
			fx.tracer(u.pos,aim)
			if rng.randf()<.7: hit_giant({"joint":j.id,"part":j.part,"point":aim},aim-u.pos,"bullet")
		"harpoon":
			u.cool=rng.randf_range(1.6,3.)
			if u.tethered or dist>11.*sf: return
			var j:=joint_named(pick_target_joint("any"))
			if j.is_empty(): return
			var speed:=14.*sqrt(sf)
			var dir:Vector3=(j.center-u.pos).normalized()
			var node:=MeshInstance3D.new()
			node.mesh=meshes.harpoon
			node.material_override=mats.cable
			node.scale=Vector3.ONE*sqrt(sf)
			add_child(node)
			shots.append({"kind":"harpoon","pos":u.pos,"vel":dir*speed,"life":2.2,"node":node,"owner":u})
		"net":
			u.cool=rng.randf_range(6.,9.)
			if dist>7.*sf: return
			var j:=joint_named(pick_target_joint("arms" if rng.randf()<.5 else "upper"))
			if j.is_empty(): return
			var flight:=.75
			var gap:Vector3=j.center-u.pos
			var vel:=gap/flight+Vector3.UP*3.*flight*.5
			var node:=MeshInstance3D.new()
			node.mesh=meshes.net
			node.material_override=mats.net
			node.scale=Vector3.ONE*.12*sf
			add_child(node)
			shots.append({"kind":"net","pos":u.pos,"vel":vel,"life":1.6,"node":node,"owner":u,"gravity":3.})

func _step_jet(u:Dictionary,dt:float,me:Vector2,sf:float) -> void:
	match u.state:
		"fly":
			u.pos+=u.vel*dt
			u.node.position=u.pos
			var to_me:Vector3=Vector3(me.x,u.pos.y,me.y)-u.pos
			var ahead:float=to_me.dot(Vector3(u.vel).normalized())
			u.cool-=dt
			if u.missiles>0 and ahead>4. and to_me.length()<17. and u.cool<=0. and not player.eliminated():
				u.missiles-=1
				u.cool=.3
				var target_id:=pick_target_joint("legs" if rng.randf()<.45 else "any")
				var node:=Node3D.new()
				add_child(node)
				_part(node,"missile","missile")
				_part(node,"heli_nose","flame",Vector3(-.03*VIS,0,0)).scale=Vector3(.6,.3,.3)
				shots.append({"kind":"missile","pos":u.pos+Vector3.DOWN*.08,"vel":Vector3(u.vel).normalized()*8.+Vector3.DOWN*1.5,"life":6.,"node":node,"target":target_id,"trail":0.})
			if to_me.length()>52.: u.state="dead"
		"falling":
			u.vel.y-=9.*dt
			u.pos+=u.vel*dt
			u.node.position=u.pos
			u.node.rotate_x(dt*6.)
			if rng.randf()<.6: fx.smoke(u.pos,.08*sf,Color("3a3533"))
			if u.pos.y<=world.height_at(u.pos.x,u.pos.z)+.02: _crash(u)

func _limb_contact(u:Dictionary,pose:Array[Dictionary],speeds:Dictionary) -> void:
	var r:float=u.radius
	for j in pose:
		var gap:float=Vector3(j.center).distance_to(u.pos)
		if gap>float(j.radius)+r: continue
		var v:Vector3=speeds.get(j.id,Vector3.ZERO)
		if u.kind=="tank":
			# A sole or knee coming down on a tank flattens it.
			if j.part in ["legs","torso","arms","head"] and Vector3(j.center).y-float(j.radius)<.16*VIS*player.size_factor:
				u.node.scale=Vector3(1.3,.25,1.3)
				fx.explosion(u.pos+Vector3.UP*.05,.18)
				_kill(u,Vector3.ZERO,false)
				return
			continue
		if snatch_left>0. and snatch_target==u and j.id in ["right_hand","left_hand","right_forearm","left_forearm"]:
			held=u
			u.state="held"
			snatch_target={}
			snatch_left=0.
			game.hud.say("헬기를 낚아챘어  ·  좌클릭 으깨기 · 우클릭 던지기",2.)
			game.play_sound(game.ping,-6,.8)
			return
		if j.id in LIMB_IDS and v.length()>1.6:
			fx.explosion(u.pos,.25)
			_kill(u,v*.7+Vector3.UP*1.5,true)
			game.impact_feedback(Vector2(v.x,v.z).normalized(),.35)
			return
		if j.part in ["torso","head"] or v.length()<=1.6:
			# Flying into the body: the machine breaks and scratches the skin.
			hit_giant({"joint":j.id,"part":j.part,"point":j.center},u.pos-Vector3(j.center),"crash")
			fx.explosion(u.pos,.3)
			_kill(u,(u.pos-Vector3(j.center)).normalized()*2.,true)
			return

func _kill(u:Dictionary,fling:Vector3,falls:bool) -> void:
	if u.state in ["dead"]: return
	kills[u.kind]=int(kills.get(u.kind,0))+1
	for n in range(tethers.size()-1,-1,-1):
		if tethers[n].get("heli")==u: _snap(n,false)
	if falls and u.kind!="tank":
		u.state="falling"
		u.vel=fling
		u.spin=rng.randf_range(-12.,12.)
	else:
		u.state="dead"
		if u.kind!="tank" and is_instance_valid(u.node): u.node.hide()
		if u.kind=="tank":
			# Leave the flattened hull a moment, then remove it.
			var node:Node3D=u.node
			get_tree().create_timer(2.5).timeout.connect(func(): if is_instance_valid(node): node.queue_free())
			u.node=null

func _crash(u:Dictionary) -> void:
	var at:Vector3=u.pos
	fx.explosion(at,.35*player.size_factor)
	world.blast(at,.35,25.,player)
	u.state="dead"
	if is_instance_valid(u.node): u.node.hide()

func _step_shots(dt:float) -> void:
	var sf:float=player.size_factor
	for n in range(shots.size()-1,-1,-1):
		var s:Dictionary=shots[n]
		s.life-=dt
		if s.kind=="missile":
			var j:=joint_named(s.target)
			var speed:=minf(Vector3(s.vel).length()+dt*7.,13.)
			if not j.is_empty():
				var want:Vector3=(j.center-s.pos).normalized()
				var cur:Vector3=Vector3(s.vel).normalized()
				var turn:=cur.slerp(want,clampf(2.3*dt/maxf(.01,cur.angle_to(want)),0.,1.)) if cur.angle_to(want)>.001 else cur
				s.vel=turn*speed
			s.trail-=dt
			if s.trail<=0.:
				s.trail=.035
				fx.smoke(s.pos,.05,Color("b9b3a9"))
		if s.has("gravity"): s.vel.y-=float(s.gravity)*dt
		var start:Vector3=s.pos
		var stop:Vector3=start+Vector3(s.vel)*dt
		var radius:float=float({"missile":.06,"shell":.03,"harpoon":.03,"net":.16*sf}.get(s.kind,.03))
		var hit:Dictionary=game.field.projectile_hit(start,stop,[player],radius,[])
		if not hit.is_empty():
			_shot_hits(s,hit)
			if is_instance_valid(s.get("node")): s.node.queue_free()
			shots.remove_at(n)
			continue
		s.pos=stop
		if is_instance_valid(s.get("node")):
			s.node.position=stop
			_face(s.node,s.vel)
		var ground:float=world.height_at(stop.x,stop.z)
		if stop.y<=ground or s.life<=0.:
			if s.kind in ["missile","shell"]:
				fx.explosion(stop,.22 if s.kind=="missile" else .08)
				world.blast(stop,.35 if s.kind=="missile" else .12,30. if s.kind=="missile" else 8.,null)
			if is_instance_valid(s.get("node")): s.node.queue_free()
			shots.remove_at(n)

func _shot_hits(s:Dictionary,hit:Dictionary) -> void:
	var dir:Vector3=Vector3(s.vel).normalized()
	match s.kind:
		"missile":
			fx.explosion(hit.point,.4*player.size_factor)
			hit_giant(hit,dir,"missile")
			game.play_sound(game.rumble,-3,.7)
		"shell":
			fx.explosion(hit.point,.12*player.size_factor)
			hit_giant(hit,dir,"shell")
		"harpoon","net":
			var owner:Dictionary=s.get("owner",{})
			if s.kind=="harpoon" and (owner.is_empty() or owner.state!="fly"): return
			var j:=joint_named(hit.joint)
			if j.is_empty(): return
			var node:Node3D
			if s.kind=="harpoon":
				node=make_cable_node()
				owner.tethered=true
				hit_giant(hit,dir,"bullet")
			else:
				node=MeshInstance3D.new()
				node.mesh=meshes.net
				node.material_override=mats.net
			add_child(node)
			var offset:Vector3=(Vector3(hit.point)-Vector3(j.center))
			tethers.append({"kind":"cable" if s.kind=="harpoon" else "net","heli":owner if s.kind=="harpoon" else {},"joint":hit.joint,"offset":offset,
				"hp":2.2 if s.kind=="harpoon" else 3.4,"node":node,"length":maxf(1.5,Vector3(owner.get("pos",hit.point)).distance_to(hit.point)+.3)})
			if s.kind=="net": game.hud.say("그물에 걸렸어  ·  G 몸부림",1.6)

# Cables are real ropes: slack and sagging until they reach their length,
# then inextensible. Whatever velocity would carry the helicopter past the
# rope's end, relative to the moving hook point on the giant, is taken out
# along the rope and only the swing across it survives, so a machine on a
# taut line swings like a pendulum around the joint it is hooked into. A
# jerk larger than its thrust budget throws it out of control and it is
# whipped around on the line (into the ground, buildings or other machines);
# only an extreme jerk parts the cable.
const CABLE_SEGMENTS:=8
# Jerks are measured as the outward speed the rope cancels over the last
# ~0.15 s, in units of the machine's scale speed sqrt(size). A steady tow
# stays small (the machine's own thrust); a take-off, lunge or thrash piles
# it up: above STALL the machine loses control, above BREAK the cable parts.
const CABLE_STALL_SPEED:=1.4
const CABLE_BREAK_SPEED:=20.

func tether_anchor(t:Dictionary,j:Dictionary) -> Vector3:
	var anchor:Vector3=Vector3(j.center)+Vector3(t.offset).limit_length(float(j.radius))
	if player.thrash_amount>.01:
		# The thrashing arms and shoulders swing the hook point through a wide arc.
		var sf:float=player.size_factor
		var side:=Vector3(-player.facing.y,0,player.facing.x)
		var reach:=1.3 if String(t.joint).contains("arm") or String(t.joint).contains("hand") or String(t.joint).contains("shoulder") else .9
		var beat:=clock*15.+(2.3 if String(t.joint).begins_with("right") else 0.)
		anchor+=(side*sin(beat)+Vector3.UP*.45*cos(beat*1.3))*reach*sf*player.thrash_amount
	return anchor

func make_cable_node() -> Node3D:
	var node:=Node3D.new()
	for k in CABLE_SEGMENTS:
		var seg:=MeshInstance3D.new()
		seg.mesh=meshes.cable
		seg.material_override=mats.cable
		seg.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(seg)
	return node

# Rope shape: a sag that deepens with slack plus a travelling wave left by
# the last jerk, drawn as a chain of thin cylinders.
func _draw_cable(t:Dictionary,from:Vector3,to:Vector3,dt:float) -> void:
	var node:Node3D=t.node
	if not is_instance_valid(node): return
	var span:=to-from
	var dist:=maxf(span.length(),.0001)
	var slack:=maxf(0.,float(t.length)-dist)
	var sag:=sqrt(maxf(0.,float(t.length)*float(t.length)-dist*dist))*.5+dist*.015
	t.wave=float(t.get("wave",0.))*exp(-dt*3.5)
	var across:=span.cross(Vector3.UP)
	across=across.normalized() if across.length()>.0001 else Vector3.RIGHT
	var thick:=sqrt(player.size_factor)
	var prev:=from
	for k in CABLE_SEGMENTS:
		var u:=float(k+1)/CABLE_SEGMENTS
		var bend:=4.*u*(1.-u)
		var ripple:=sin(clock*22.-u*9.)*sin(PI*u)*float(t.wave)
		var point:=from+span*u+Vector3.DOWN*sag*bend+across*ripple
		if k==CABLE_SEGMENTS-1: point=to
		var piece:=point-prev
		var length:=maxf(piece.length(),.0001)
		var y:=piece/length
		var x:=y.cross(Vector3.FORWARD if absf(y.z)<.9 else Vector3.RIGHT).normalized()
		var seg:MeshInstance3D=node.get_child(k)
		seg.global_transform=Transform3D(Basis(x,y,x.cross(y)).scaled_local(Vector3(thick,length,thick)),prev+piece*.5)
		prev=point
	t.slack=slack

func _step_tethers(dt:float) -> void:
	var sf:float=player.size_factor
	pull_clock+=dt
	for n in range(tethers.size()-1,-1,-1):
		var t:Dictionary=tethers[n]
		var j:=joint_named(t.joint)
		if j.is_empty():
			_snap(n,false)
			continue
		var anchor:=tether_anchor(t,j)
		var anchor_vel:Vector3=(anchor-Vector3(t.get("last_anchor",anchor)))/maxf(dt,.0001)
		t.last_anchor=anchor
		if t.kind=="net":
			t.node.global_position=Vector3(j.center)
			t.node.scale=Vector3.ONE*float(j.radius)*2.5
			continue
		var h:Dictionary=t.heli
		if h.is_empty() or h.state!="fly":
			_snap(n,false)
			continue
		if player.thrash_amount>.5:
			# Thrashing winds the cable around the flailing limbs, taking up
			# the slack so the whip reaches the machine.
			t.length=maxf(.6*sf,float(t.length)*(1.-.5*dt))
		h.line=float(t.length)
		var d:Vector3=Vector3(h.pos)-anchor
		var dist:=maxf(d.length(),.0001)
		var dir:=d/dist
		var jerk:=0.
		if dist>=float(t.length):
			# Taut: hold the length and cancel the outward relative velocity.
			h.pos=anchor+dir*float(t.length)
			var outward:=(Vector3(h.vel)-anchor_vel).dot(dir)
			if outward>0.:
				h.vel=Vector3(h.vel)-dir*outward
				jerk=outward/sqrt(sf)
		t.impulse=float(t.get("impulse",0.))*exp(-dt/.15)+jerk
		jerk=float(t.impulse)
		t.peak=maxf(float(t.get("peak",0.))*exp(-dt*4.),jerk)
		if jerk>CABLE_STALL_SPEED:
			t.wave=minf(.35*sf,float(t.get("wave",0.))+jerk*.012*sf)
		if jerk>CABLE_BREAK_SPEED:
			# Only an extreme jerk parts the cable; the machine keeps the
			# velocity the whip gave it.
			_snap(n,true)
			continue
		if jerk>CABLE_STALL_SPEED:
			h.stall=maxf(float(h.stall),clampf(jerk*.12,.5,2.2))
		if dist>=float(t.length):
			pull_axis+=Vector2(dir.x,dir.z)*(.35+minf(jerk,6.)*.25)*dt
		_draw_cable(t,anchor,Vector3(h.pos),dt)
	if pull_clock>=.1:
		# Cable tension acts on the giant through the balance system at 10 Hz.
		if pull_axis.length()>.001 and not player.grounded_target():
			player.imbalance(pull_axis.normalized(),minf(pull_axis.length()*.55,.35)*sqrt(START_MASS/maxf(player.mass,1.)),"torso")
			player.recoil+=pull_axis*.5
		pull_axis=Vector2.ZERO
		pull_clock=0.

# Machines that touch each other in the air both go down, sharing momentum.
func _step_air_collisions() -> void:
	var air:Array[Dictionary]=[]
	for u in units:
		if u.kind=="heli" and u.state in ["fly","falling"]: air.append(u)
	for u in flying: air.append(u)
	for a in air.size():
		for b in range(a+1,air.size()):
			var p:Dictionary=air[a]
			var q:Dictionary=air[b]
			if p.state=="dead" or q.state=="dead": continue
			var gap:Vector3=Vector3(q.pos)-Vector3(p.pos)
			if gap.length()>float(p.radius)+float(q.radius): continue
			var closing:=(Vector3(p.vel)-Vector3(q.vel)).dot(gap.normalized())
			var wild:bool=p.state!="fly" or q.state!="fly" or float(p.get("stall",0.))>0. or float(q.get("stall",0.))>0.
			if closing<.4 and not wild: continue
			var mean:=(Vector3(p.vel)+Vector3(q.vel))*.5
			fx.explosion((Vector3(p.pos)+Vector3(q.pos))*.5,.3*player.size_factor)
			for pair in [[p,-gap],[q,gap]]:
				var u:Dictionary=pair[0]
				if u.state=="thrown": continue
				if u.state=="falling":
					u.vel=mean+Vector3(pair[1]).normalized()*1.5
				else:
					_kill(u,mean+Vector3(pair[1]).normalized()*1.5+Vector3.UP,true)

func _step_held(dt:float,pose:Array[Dictionary]) -> void:
	if held.is_empty(): return
	if player.eliminated() or player.grounded_target():
		var u:=held
		held={}
		u.state="falling"
		u.vel=Vector3.UP
		return
	var hand:=joint_named("right_hand")
	if hand.is_empty(): return
	held.pos=Vector3(hand.center)+Vector3.UP*float(hand.radius)*.6
	held.node.position=held.pos
	held.node.rotation.z=sin(clock*30.)*.2
	for r in held.rotors: r.rotation.y+=dt*6.

func _step_flying(dt:float) -> void:
	for n in range(flying.size()-1,-1,-1):
		var u:Dictionary=flying[n]
		u.vel.y-=THROW_GRAVITY*dt
		u.pos+=u.vel*dt
		u.node.position=u.pos
		u.node.rotate_y(float(u.spin)*dt)
		var done:=false
		for other in units:
			if other==u or other.state not in ["fly","move"]: continue
			if Vector3(other.pos).distance_to(u.pos)<float(other.radius)+float(u.radius)+.32*player.size_factor:
				fx.explosion(other.pos,.3)
				_kill(other,Vector3(u.vel)*.4,true)
				done=true
		if u.pos.y<=world.height_at(u.pos.x,u.pos.z)+.02:
			world.blast(u.pos,.5,60.,player)
			done=true
		if done:
			fx.explosion(u.pos,.4*player.size_factor)
			u.state="dead"
			if is_instance_valid(u.node): u.node.hide()
			flying.remove_at(n)

# A building that ends up inside the body's footprint (spawn, landing from a
# jump, growth) is trodden on by the nearest foot instead of trapping the capsule.
func _crush_underfoot(pose:Array[Dictionary]) -> void:
	if player.grounded_target() or player.eliminated(): return
	var reach:float=player.radius()*.95
	var c:Vector2=player.planar_position()
	for block in world.structures.duplicate():
		if block.broken or block.lifted: continue
		var half:Vector3=block.size_box*.5
		var gap:=Vector2(maxf(0.,absf(block.position.x-c.x)-half.x),maxf(0.,absf(block.position.z-c.y)-half.z))
		if gap.length()>=reach: continue
		var foot:Dictionary={}
		var best:=INF
		for j in pose:
			if j.part!="legs": continue
			var d:=Vector2(j.center.x-block.position.x,j.center.z-block.position.z).length()
			if d<best:
				best=d
				foot=j
		var point:Vector3=Vector3(block.position.x,minf(block.height,.2*player.size_factor),block.position.z)
		var dir:=Vector2(block.position.x-c.x,block.position.z-c.y)
		dir=dir.normalized() if dir.length_squared()>.0001 else player.facing
		if not foot.is_empty(): player.record_joint_contact(foot.id,point,Vector3.DOWN,.15)
		world.contact_structure(block,point,dir,4.,player.mass,player,"stomp")

# Falling flat crushes what is under the body, through each joint's contact sphere.
func _body_fall_crush(pose:Array[Dictionary]) -> void:
	var down:bool=player.state=="down"
	if down and not was_down:
		var power:=40.*pow(player.mass/100.,.48)
		for j in pose:
			if Vector3(j.center).y-float(j.radius)<.6*player.size_factor:
				world.blast(Vector3(j.center.x,0.,j.center.z),float(j.radius)*1.2,power,player)
		for u in units:
			if u.kind!="tank" or u.state!="move": continue
			for j in pose:
				if Vector2(u.pos.x-j.center.x,u.pos.z-j.center.z).length()<float(j.radius)*1.2:
					u.node.scale=Vector3(1.3,.25,1.3)
					_kill(u,Vector3.ZERO,false)
					break
	was_down=down

# Ground slam hook: tanks in reach are tossed, low helicopters shaken loose.
func quake(center:Vector3,radius:float) -> void:
	var flat:=Vector2(center.x,center.z)
	for u in units:
		if u.state not in ["fly","move"]: continue
		var gap:=Vector2(u.pos.x,u.pos.z).distance_to(flat)
		if gap>radius: continue
		var falloff:=1.-gap/radius
		if u.kind=="tank":
			fx.explosion(u.pos,.15)
			_kill(u,Vector3.ZERO,false)
		elif u.pos.y<2.2*player.size_factor and rng.randf()<falloff*1.2:
			var away:=(Vector2(u.pos.x,u.pos.z)-flat).normalized()
			_kill(u,Vector3(away.x,1.,away.y)*3.*falloff,true)
	world.blast(center,radius*.85,60.*pow(player.mass/100.,.48),player)

# --- Nuclear ending ----------------------------------------------------------------

func _overlay() -> void:
	if overlay!=null: return
	overlay=CanvasLayer.new()
	overlay.layer=50
	add_child(overlay)
	flash=ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter=Control.MOUSE_FILTER_IGNORE
	flash.color=Color(1,1,1,0)
	overlay.add_child(flash)
	card=Label.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	card.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	card.add_theme_font_size_override("font_size",30)
	card.add_theme_color_override("font_color",Color("f2ead8"))
	card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	card.modulate.a=0.
	overlay.add_child(card)

func nuking() -> bool:
	return nuke_clock>=0.

func _begin_nuke() -> void:
	_overlay()
	nuke_clock=0.
	next_wave=INF
	var sf:float=player.size_factor
	nuke_size=sf
	var side:=Vector2.from_angle(rng.randf()*TAU)
	nuke_from=player.global_position+Vector3(side.x*18.*sf,30.*sf,side.y*18.*sf)
	nuke_missile=Node3D.new()
	var body:=MeshInstance3D.new()
	var tube:=CylinderMesh.new()
	tube.top_radius=.05*sf
	tube.bottom_radius=.08*sf
	tube.height=1.2*sf
	body.mesh=tube
	body.material_override=_mat(Color("e9e6df"))
	body.rotation.z=-PI*.5
	nuke_missile.add_child(body)
	var nose:=MeshInstance3D.new()
	var cone:=CylinderMesh.new()
	cone.top_radius=0.
	cone.bottom_radius=.08*sf
	cone.height=.3*sf
	nose.mesh=cone
	nose.material_override=_mat(Color("c2412d"))
	nose.rotation.z=-PI*.5
	nose.position.x=.75*sf
	nuke_missile.add_child(nose)
	nuke_missile.hide()
	add_child(nuke_missile)
	game.hud.say("키 %s 돌파  ·  정부가 핵 공격을 승인했다.  하늘을 봐." % ("%.1f km" % (height_meters()/1000.)),NUKE_WARN+NUKE_FLIGHT)

func _step_nuke(dt:float) -> void:
	var before:=nuke_clock
	nuke_clock+=dt
	var t:=nuke_clock
	var sf:=nuke_size
	if t>=NUKE_WARN and t<NUKE_WARN+NUKE_FLIGHT:
		# The warhead falls on the giant's chest from high above.
		var target:=player.global_position+Vector3.UP*1.6*sf
		var k:=(t-NUKE_WARN)/NUKE_FLIGHT
		var at:=nuke_from.lerp(target,k*k)
		nuke_missile.show()
		nuke_missile.global_position=at
		var heading:=(target-nuke_from).normalized()
		_face(nuke_missile,heading)
		fx.smoke(at-heading*.6*sf,.25*sf,Color("d8d4cc"))
		fx.spark(at-heading*.7*sf,-heading*sf,.18*sf,Color("fff1b0"),.15)
	if before<NUKE_WARN+NUKE_FLIGHT and t>=NUKE_WARN+NUKE_FLIGHT: _detonate()
	var since:=t-(NUKE_WARN+NUKE_FLIGHT)
	if since>=0.:
		var front:=mini(NUKE_RINGS,ceili(since/NUKE_FRONT_TIME*NUKE_RINGS))
		while nuke_ring<front:
			world.blast_sweep=nuke_ring>=4
			for i in nuke_rings[nuke_ring]:
				var away:=Vector2(world.px[i]-nuke_at.x,world.pz[i]-nuke_at.z).normalized()
				world.break_building(i,Vector3(world.px[i],0.,world.pz[i]),null,away)
			nuke_ring+=1
		world.blast_sweep=false
	if since>=0. and since<6.:
		nuke_puff-=dt
		if nuke_puff<=0.:
			nuke_puff=.05
			fx.mushroom(nuke_at,2.2*sf,minf(1.,since/4.)*12.*sf)
		# The giant burns away in the heat: its body shrinks while it lies there.
		if player.mass>START_MASS*.8:
			player.mass*=exp(-dt*.35)
			player.refresh_size()
		player.stun_left=maxf(player.stun_left,1.)
	if before<NUKE_CARD and t>=NUKE_CARD:
		card.text="핵폭발 속에서 거인의 몸이 흩어졌다…\n\n\n1억 5천만 년 전  ·  쥬라기"
		if overlay_tween: overlay_tween.kill()
		overlay_tween=create_tween().set_parallel(true)
		overlay_tween.tween_property(flash,"color",Color(0,0,0,1),2.)
		overlay_tween.tween_property(card,"modulate:a",1.,1.5).set_delay(1.2)
	if t>=NUKE_HANDOFF:
		# Hand over after this physics step: the prologue rebuilds every body.
		nuke_handing_off=true
		active=false
		game.camera_bias=0.
		game.call_deferred("start_prologue")
		if overlay_tween: overlay_tween.kill()
		overlay_tween=create_tween().set_parallel(true)
		overlay_tween.tween_property(card,"modulate:a",0.,1.)
		overlay_tween.tween_property(flash,"color",Color(0,0,0,0),2.).set_delay(.6)

func _detonate() -> void:
	var sf:=nuke_size
	nuke_at=player.global_position+Vector3.UP*1.6*sf
	if is_instance_valid(nuke_missile): nuke_missile.hide()
	flash.color=Color(1,1,1,1)
	if overlay_tween: overlay_tween.kill()
	overlay_tween=create_tween()
	overlay_tween.tween_property(flash,"color",Color(1,.93,.8,0),2.2).set_ease(Tween.EASE_IN)
	fx.fireball(nuke_at,2.*sf)
	for u in units.duplicate():
		var away:=Vector2(u.pos.x-nuke_at.x,u.pos.z-nuke_at.z).normalized()
		_kill(u,Vector3(away.x,1.2,away.y)*6.,true)
	for t in tethers: if is_instance_valid(t.get("node")): t.node.queue_free()
	tethers.clear()
	held={}
	var reach:=10.*sf
	nuke_rings.clear()
	for i in NUKE_RINGS: nuke_rings.append(PackedInt32Array())
	for i in world.buildings_near(Vector3(nuke_at.x,0.,nuke_at.z),reach):
		var gap:=Vector2(world.px[i]-nuke_at.x,world.pz[i]-nuke_at.z).length()
		if gap<reach: nuke_rings[mini(NUKE_RINGS-1,int(gap/reach*NUKE_RINGS))].append(i)
	nuke_ring=0
	var fall_dir:=Vector2(player.global_position.x-nuke_from.x,player.global_position.z-nuke_from.z).normalized()
	player.fall(fall_dir if not fall_dir.is_zero_approx() else player.facing,6.)
	player.stun_left=8.
	game.camera_bias=maxf(game.camera_bias,22.)
	game.impact_feedback(fall_dir,1.6)
	game.hud.say("",.1)

func status_line() -> String:
	var line:="탱크 %d · 헬기 %d · 전투기 %d   ·   격파 %d" % [count("tank"),count("heli"),count("jet"),kills.tank+kills.heli+kills.jet]
	if film_mode: line+="   ·   촬영 모드"
	if not tethers.is_empty():
		line+="   ·   속박 %d (속도 %d%%)" % [tethers.size(),roundi(snare_scale()*100.)]
	return line

func city_line() -> String:
	return "파괴 %s / %s채 · 피해액 %s" % [_thousands(world.broken_count),_thousands(world.building_count),_won(world.damage_won)]

func perf_line() -> String:
	return "충돌 건물 %d · 강체 파편 %d/%d · 유닛 %d · 투사체 %d" % [world.live.size(),world.debris.size(),world.debris_limit,units.size(),shots.size()]

static func _thousands(n:int) -> String:
	var s:=str(n)
	var out:=""
	while s.length()>3:
		out=","+s.substr(s.length()-3)+out
		s=s.substr(0,s.length()-3)
	return s+out

static func _won(v:float) -> String:
	if v>=1e12: return "%.1f조 원" % (v/1e12)
	return "%d억 원" % roundi(v/1e8)

# What a body of the drawn height really weighs: a 70 kg, 1.75 m person
# scaled up in all three dimensions.
func real_mass_kg() -> float:
	return 70.*pow(height_meters()/1.75,3.)

func height_meters() -> float:
	return player.size_factor*3.248*world.METERS_PER_UNIT
