extends Node3D
# Whatever the country sends against the giant: tanks on the streets, helicopters with
# harpoon cables, fighter jets, missile trucks. They grow with the giant (`bulk`), so
# that they stay worth looking at: the army keeps rolling out something bigger.
#   tank      drives along the streets, aims for a moment, shoots straight
#   heli      circles at chest height, shoots, then fastens a cable that slows the giant;
#             Q shakes the cables off with everything on them, R reels one in
#   jet       comes in high and lays bombs (red circles), or low, straight at the chest:
#             a fist or Q brings it down
#   launcher  stays far off and sends missiles into red circles
# All of them can be trodden on, struck, thrown at and picked up (war_prop.gd).

const City := preload("res://scripts/modern/city_shapes.gd")
const Geo := preload("res://scripts/paleo_mesh.gd")
const Fx := preload("res://scripts/city_fx.gd")
const WarProp := preload("res://scripts/modern/war_prop.gd")

const NAMES := {"tank":"전차","heli":"헬기","jet":"전투기","launcher":"미사일 발사대"}
const REACH := {"tank":5.4,"heli":5.,"jet":7.,"launcher":6.6}   # half a length, metres before `bulk`
const PITCH := 110.
const FLIES := ["heli","jet"]
const PARTS := ["hand_l","hand_r","neck","knee_l","knee_r"]
const MOST_CABLES := 4
# How many of each stay around, by chapter; the ones of the goal come on top.
const STANDING := [{},{"tank":2},{"tank":4},{"tank":3,"heli":2},{"tank":3,"heli":2,"jet":1},{"heli":1,"jet":1},{"tank":4,"heli":4,"jet":3,"launcher":2}]

class Unit extends RefCounted:
	var kind := "tank"
	var node:Node3D
	var part:Node3D             # turret, rotor or rack
	var position := Vector3.ZERO
	var vel := Vector3.ZERO
	var yaw := 0.
	var h := 5.                 # shown to the HUD like any rival's height
	var r := 5.
	var state := "come"
	var t := 0.
	var wait := 2.
	var goal := false           # counts for the chapter
	var turn := 1.
	var cable := ""             # part of the giant it is tied to
	var low := false            # a jet on its way to the chest
	var done := false
	var aim := Vector2.ZERO
	func at() -> Vector2: return Vector2(position.x,position.z)
	func alive() -> bool: return not state in ["flung","dead"]

var stage
var fx := Fx.new()
var units := []
var shells := []                # straight shots on their way
var falls := []                 # what comes down in the red circles
var ropes := {}                 # unit -> its cable mesh
var back := {}                  # kind -> seconds until the next one is sent
var rng := RandomNumberGenerator.new()
var meshes := {}
var mat := StandardMaterial3D.new()
var gun_gap := 0.
var yank := 0.
var downed := 0

func _init() -> void:
	rng.seed=1950
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.8
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED

func _ready() -> void:
	add_child(fx)
	# Seen as large as houses here: rounder puffs than in the old demo.
	for mm in [fx.lit,fx.glow]:
		mm.mesh.radial_segments=12
		mm.mesh.rings=6
	for n in ["tank_hull","tank_turret","heli_body","heli_rotor","jet","launcher_hull","launcher_rack","missile"]:
		var g:=Geo.new()
		Callable(City,n).call(g)
		meshes[n]=g.finish()

func clear() -> void:
	for u in units: u.node.queue_free()
	for f in falls: f.node.queue_free()
	for u in ropes: ropes[u].queue_free()
	units.clear()
	shells.clear()
	falls.clear()
	ropes.clear()
	back.clear()
	fx.clear()
	yank=0.
	downed=0

func bulk() -> float:
	return 1.5*maxf(1.,pow(stage.hero.h/60.,.85))

func count(kind:String,goal:=false) -> int:
	return units.filter(func(u): return u.kind==kind and u.alive() and (u.goal or not goal)).size()

func goals() -> Array:
	return units.filter(func(u): return u.goal and u.alive())

# --- bringing them in --------------------------------------------------------------------------

func _mesh(host:Node3D,name:String,at:=Vector3.ZERO) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=meshes[name]
	m.material_override=mat
	m.position=at
	host.add_child(m)
	return m

func send(kind:String,goal:=false) -> Unit:
	var u:=Unit.new()
	u.kind=kind
	u.goal=goal
	u.node=Node3D.new()
	add_child(u.node)
	match kind:
		"tank":
			_mesh(u.node,"tank_hull")
			u.part=_mesh(u.node,"tank_turret",Vector3(0,2.,-.2))
		"heli":
			_mesh(u.node,"heli_body")
			u.part=_mesh(u.node,"heli_rotor",Vector3(0,2.4,1.4))
		"jet": _mesh(u.node,"jet")
		"launcher":
			_mesh(u.node,"launcher_hull")
			u.part=_mesh(u.node,"launcher_rack",Vector3(0,2.6,-1.6))
	u.turn=1. if rng.randf()<.5 else -1.
	u.wait=rng.randf_range(1.2,3.5)
	_place(u)
	units.append(u)
	_show(u)
	return u

# From the far side of the picture, where the player sees them come.
func _place(u:Unit) -> void:
	var hero=stage.hero
	var far:float={"tank":maxf(6.*hero.h,300.),"launcher":maxf(7.*hero.h,380.),"heli":8.*hero.h,"jet":13.*hero.h}[u.kind]
	var best:Vector2=hero.at()+Vector2(0,-far)
	for i in 14:
		var a:=-PI*.5+rng.randf_range(-1.,1.)*(1.1 if i<9 else PI)
		var at:Vector2=hero.at()+Vector2.from_angle(a)*far*rng.randf_range(.85,1.15)
		if u.kind in FLIES:
			best=at
			break
		at=_corner(at)
		if at.length()>stage.edge-60. or stage.world.dry(at)<14.: continue
		best=at
		break
	if not u.kind in FLIES: best=best.limit_length(stage.edge-40.)
	u.position=Vector3(best.x,high(u),best.y)
	u.yaw=atan2(hero.position.x-best.x,hero.position.z-best.y)
	u.state="come"
	u.t=0.

func _corner(at:Vector2) -> Vector2:
	return ((at/PITCH-Vector2(.5,.5)).round()+Vector2(.5,.5))*PITCH

func high(u:Unit) -> float:
	var h:float=stage.hero.h
	match u.kind:
		"heli": return (.84+.10*sin(u.turn*3.+stage.stats.time*.7))*h
		"jet": return (.70 if u.low else 1.75)*h
	return 0.

# --- one tick ------------------------------------------------------------------------------------------

func calm() -> bool:
	return stage.scene!="" or stage.lesson>=0 or not stage.hero.alive() or stage.result!=""

func step(dt:float) -> void:
	fx.step(dt)
	gun_gap-=dt
	if not calm() and stage.busy_chapter(): _reinforce(dt)
	for u in units:
		u.t+=dt
		match u.state:
			"dead": pass
			"flung": _flung(u,dt)
			_:
				match u.kind:
					"tank": _tank(u,dt)
					"heli": _heli(u,dt)
					"jet": _jet(u,dt)
					"launcher": _launcher(u,dt)
		if u.state!="dead": _show(u)
	_contacts()
	_cables(dt)
	_fly_shells(dt)
	_fly_falls(dt)
	for u in units:
		if u.state=="dead" and is_instance_valid(u.node) and u.node.get_parent()==self: u.node.queue_free()
	units=units.filter(func(u): return u.state!="dead")

func _reinforce(dt:float) -> void:
	# Nobody meddles in the duel with the robot.
	if stage.chapter==5 and stage.ready_told: return
	var want:Dictionary=STANDING[mini(stage.chapter,STANDING.size()-1)]
	for kind in want:
		if units.filter(func(u): return u.kind==kind and u.alive() and not u.goal).size()>=want[kind]: continue
		back[kind]=float(back.get(kind,1.))-dt
		if back[kind]>0.: continue
		back[kind]=rng.randf_range(4.,7.)*stage.patience()
		send(kind)

func _show(u:Unit) -> void:
	var s:=bulk()
	u.r=REACH[u.kind]*s
	u.h=2.2*s*({"tank":1.5,"heli":2.2,"jet":2.,"launcher":2.2}[u.kind])
	u.node.position=u.position
	if u.state!="flung": u.node.basis=Basis.from_euler(Vector3(u.node.rotation.x,u.yaw,u.node.rotation.z))
	u.node.scale=Vector3.ONE*s
	if u.kind=="heli": u.part.rotate_object_local(Vector3.UP,.62)

func _steer(u:Unit,to:Vector2,dt:float,rate:=4.) -> void:
	if to.length()>.01: u.yaw=lerp_angle(u.yaw,atan2(to.x,to.y),1.-exp(-rate*dt))

func _tank(u:Unit,dt:float) -> void:
	var hero=stage.hero
	var h:float=hero.h
	var to:Vector2=hero.at()-u.at()
	var d:=to.length()
	# Along the streets: first one way, then the other.
	if u.state!="aim" and (d>4.6*h or d<2.6*h or u.state=="come" and d>4.*h):
		var goal:=_corner(hero.at()-to.normalized()*3.8*h)
		var way:=goal-u.at()
		var axis:=Vector2(signf(way.x),0) if absf(way.x)>4. and (u.turn>0. or absf(way.y)<4.) else Vector2(0,signf(way.y))
		var left:=absf(way.x) if axis.y==0. else absf(way.y)
		if way.length()>4.:
			var by:=axis*minf(left,maxf(20.,.34*h)*dt)
			u.position+=Vector3(by.x,0,by.y)
			_steer(u,axis,dt,6.)
	else: u.state="stand" if u.state=="come" else u.state
	u.part.rotation.y=lerp_angle(u.part.rotation.y,atan2(to.x,to.y)-u.yaw,1.-exp(-5.*dt))
	if calm(): return
	u.wait-=dt
	if u.state!="aim" and u.wait<=0. and gun_gap<=0. and d<6.5*h:
		u.state="aim"
		u.t=0.
		gun_gap=.62*stage.patience()
	if u.state!="aim": return
	var muzzle:Vector3=u.position+Vector3(to.x,0,to.y).normalized()*8.6*bulk()+Vector3.UP*2.8*bulk()
	if u.t<.55: fx.spark(muzzle,Vector3.ZERO,.5*bulk()*u.t*2.,Color("#ff8a3a"),.05)
	if u.t<.7: return
	u.state="stand"
	u.wait=rng.randf_range(3.2,5.)*stage.patience()
	_shoot(muzzle,2.4,.030*h)
	fx.explosion(muzzle,1.6*bulk())
	stage.sound.play("heavy",muzzle,h*.6,.7)

func _shoot(from:Vector3,harm:float,size:float) -> void:
	var hero=stage.hero
	var h:float=hero.h
	var time:=clampf(from.distance_to(hero.position)/(7.5*h),.25,.9)
	var goal:Vector3=hero.chest_point()+Vector3(hero.vel.x,0,hero.vel.y)*time*rng.randf_range(.3,1.)+Vector3(rng.randf_range(-1,1),rng.randf_range(-1.6,.8),rng.randf_range(-1,1))*.13*h
	shells.append({"from":from,"to":goal,"t":0.,"time":time,"harm":harm,"size":size})

func _fly_shells(dt:float) -> void:
	var hero=stage.hero
	for s in shells:
		s.t+=dt
		var k:float=s.t/s.time
		var at:Vector3=s.from.lerp(s.to,k)
		fx.spark(at,Vector3.ZERO,s.size,Color("#ffd98a"),.07)
		if k<1.: continue
		s.done=true
		var spot:=Geometry3D.get_closest_point_to_segment(at,hero.position+Vector3.UP*.08*hero.h,hero.head_point())
		fx.explosion(at,.055*hero.h)
		if hero.alive() and spot.distance_to(at)<hero.radius()+.05*hero.h:
			var way:Vector3=s.to-s.from
			strike(s.harm,Vector2(way.x,way.z).normalized(),at,.16)
	shells=shells.filter(func(s): return not s.has("done"))

# Harm to the giant from anything that is not a fist.
func strike(harm:float,dir:Vector2,at:Vector3,force:float) -> void:
	var hero=stage.hero
	if calm() or hero.state in ["ko"] or hero.grace>0.: return
	if hero.bracing():
		stage.game.note("block",hero,.4+force*.5,at)
		hero.hurt_by(null,harm*.15,dir)
		return
	hero.take_blow("chest",dir,force,at)
	hero.hurt_by(null,harm,dir)
	hero.unbalance(dir*force*2.4)

# --- helicopters ------------------------------------------------------------------------------------------

func _heli(u:Unit,dt:float) -> void:
	var hero=stage.hero
	var h:float=hero.h
	var off:Vector2=u.at()-hero.at()
	var out:=off.normalized() if off.length()>.1 else Vector2(0,-1)
	var ring:=(1.45 if u.cable!="" else 1.95)*h
	var want:=out.orthogonal()*u.turn*.55*h+out*(ring-off.length())*1.5
	# The eye looks in from the south: nobody hovers in front of it.
	if off.y>.5*h and u.cable=="": want+=Vector2(0,-1.)*h*1.2
	if u.cable!="": want=want*.4+out*.12*h*sin(u.t*3.)
	for o in units:
		if o!=u and o.kind=="heli" and o.at().distance_to(u.at())<.8*h: want+=(u.at()-o.at()).normalized()*.5*h
	want=want.limit_length((2.6 if off.length()>3.*h else .8)*h)
	var goal:=Vector3(want.x,(high(u)-u.position.y)*1.8,want.y)
	u.vel=u.vel.lerp(goal,1.-exp(-2.6*dt))
	u.position+=u.vel*dt
	_steer(u,-off,dt,3.4)
	u.node.rotation.x=lerpf(u.node.rotation.x,clampf(-u.vel.dot(Vector3(out.x,0,out.y))/h*.35,-.4,.4),.1)
	u.node.rotation.z=lerpf(u.node.rotation.z,clampf(-u.vel.dot(Vector3(out.y,0,-out.x))/h*.45,-.45,.45),.1)
	if calm() or off.length()>3.2*h: return
	u.wait-=dt
	if u.state=="fire":
		if u.t>.8:
			u.state="stand"
			u.wait=rng.randf_range(2.6,4.4)*stage.patience()
			return
		if fposmod(u.t,.11)<dt:
			var aim:Vector3=hero.chest_point()+Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1))*.12*h
			fx.tracer(u.position,aim)
			for k in 3: fx.spark(u.position.lerp(aim,rng.randf()),(aim-u.position)*.3,.012*h,Color("#fff1b0"),.07)
			if u.t>.5: strike(.32,-out,aim,.02)
		return
	if u.wait>0.: return
	if u.cable=="" and ropes.size()<MOST_CABLES and rng.randf()<.55 and off.length()<2.6*h and stage.chapter>=2:
		_tie(u)
		return
	u.state="fire"
	u.t=0.

func _tie(u:Unit) -> void:
	var hero=stage.hero
	u.wait=rng.randf_range(3.,5.)
	if hero.bracing():
		stage.game.note("block",hero,.5,hero.chest_point())
		return
	var free:=PARTS.filter(func(p): return not ropes.keys().any(func(o): return o.cable==p))
	if free.is_empty(): return
	u.cable=free[rng.randi()%free.size()]
	var m:=MeshInstance3D.new()
	var c:=CylinderMesh.new()
	c.top_radius=.5
	c.bottom_radius=.5
	c.height=1.
	c.radial_segments=6
	m.mesh=c
	var paint:=StandardMaterial3D.new()
	paint.albedo_color=Color("#d9dde0")
	paint.metallic=.4
	paint.emission_enabled=true
	paint.emission=Color("#3c4043")
	m.material_override=paint
	add_child(m)
	ropes[u]=m
	stage.sound.play("whip",u.position,stage.hero.h*.3,1.2)
	if ropes.size()==1: hero.say("줄이 걸렸다!","bad")
	stage.tied()

# Share of the speed that is left to the giant.
func drag() -> float:
	return maxf(.45,1.-.14*ropes.size())

func _cables(dt:float) -> void:
	var hero=stage.hero
	for u in ropes.keys():
		if not u.alive() or u.cable=="": 
			ropes[u].queue_free()
			ropes.erase(u)
			continue
		var a:Vector3=u.position+Vector3.DOWN*.5*bulk()
		var b:Vector3=hero.rig.point(u.cable)
		var way:=b-a
		if way.length()>3.4*hero.h or not hero.alive():
			u.cable=""
			continue
		var y:=way.normalized()
		var x:=y.cross(Vector3.UP).normalized() if absf(y.y)<.98 else Vector3.RIGHT
		var thick:float=.0075*hero.h
		ropes[u].transform=Transform3D(Basis(x*thick,y*way.length(),x.cross(y)*thick),(a+b)*.5)
	if ropes.is_empty() or calm():
		yank=0.
		return
	yank=yank+dt if hero.state=="brace" else 0.
	if yank>.32: shake_off()

# Q: hauls on every cable at once. What hangs on them comes along.
func shake_off() -> void:
	var hero=stage.hero
	var n:=0
	yank=0.
	for u in ropes.keys():
		n+=1
		var out:Vector2=(u.at()-hero.at()).normalized()
		fling(u,Vector3(-out.x,0,-out.y).rotated(Vector3.UP,rng.randf_range(.5,1.1)*u.turn)*2.4*hero.h+Vector3.UP*.7*hero.h)
	hero.say("낚아챘다! ×%d" % n if n>1 else "낚아챘다!","good")
	stage.sound.play("crack",hero.position,hero.h*.4,1.6)
	stage.camera.kick(.6)

# --- jets ------------------------------------------------------------------------------------------------------

func _jet(u:Unit,dt:float) -> void:
	var hero=stage.hero
	var h:float=hero.h
	if u.state=="away":
		u.node.visible=false
		if u.t<u.wait or calm(): return
		u.low=rng.randf()<(.62 if u.goal else .45)
		u.done=false
		_place(u)
		u.node.visible=true
	var flat:=Vector2(sin(u.yaw),cos(u.yaw))
	var to:Vector2=hero.at()-u.at()
	var ahead:=to.dot(flat)
	if ahead>1.6*h: _steer(u,to+hero.vel*.5,dt,2.2)
	u.position+=Vector3(flat.x,0,flat.y)*(2.5 if u.low else 3.1)*h*dt
	u.position.y=lerpf(u.position.y,high(u),1.-exp(-2.*dt))
	u.node.rotation.z=.25*sin(u.t*1.7)
	fx.spark(u.position-Vector3(flat.x,0,flat.y)*10.*bulk(),Vector3.ZERO,1.2*bulk(),Color("#ffb060"),.10)
	if not u.done and not calm():
		if u.low:
			if ahead<2.8*h and ahead>.5*h and rng.randf()<dt*22.: fx.tracer(u.position,hero.chest_point())
			if ahead<.32*h: _pass(u,to,flat)
		elif ahead<2.7*h:
			u.done=true
			var mid:Vector2=hero.at()+hero.vel*.8
			for i in 4: drop(mid+flat*(-.95+.62*i)*h,.29*h,1.05+.16*i,6.,u.position+Vector3(flat.x,0,flat.y)*.3*i*h)
			stage.sound.play("whoosh",u.position,h*.5,2.)
	if ahead<-7.*h:
		u.state="away"
		u.t=0.
		u.wait=rng.randf_range(1.,3.)*stage.patience()

# Straight at the chest: whoever swings or stands firm wins.
func _pass(u:Unit,to:Vector2,flat:Vector2) -> void:
	u.done=true
	var hero=stage.hero
	stage.sound.play("whoosh",u.position,hero.h*.4,2.5)
	if absf(to.dot(flat.orthogonal()))>.42*hero.h: return
	if hero.state in ["punch","kick","arm","slam"] or hero.state=="hold" and (hero.move_name!="" or hero.spin>0.):
		hero.say("쳐냈다!","good")
		fling(u,Vector3(flat.x,0,flat.y).rotated(Vector3.UP,.8*u.turn)*2.*hero.h+Vector3.UP*.5*hero.h)
		stage.camera.kick(.5)
	elif hero.bracing():
		hero.say("막아 냈다!","good")
		stage.game.note("block",hero,1.2,u.position)
		wreck(u)
	else: strike(5.5,flat,hero.chest_point(),.9)

# --- missiles --------------------------------------------------------------------------------------------------------

func _launcher(u:Unit,dt:float) -> void:
	var hero=stage.hero
	var to:Vector2=hero.at()-u.at()
	_steer(u,to,dt,.8)
	u.part.rotation.x=-.75
	if calm(): return
	u.wait-=dt
	if u.wait>0. or to.length()>16.*hero.h: return
	u.wait=rng.randf_range(4.2,6.)*stage.patience()
	var top:Vector3=u.position+Vector3.UP*7.*bulk()
	fx.explosion(top,2.*bulk())
	stage.sound.play("whoosh",top,hero.h*.5,1.6)
	for i in 1 if stage.chapter<5 else 2: drop(hero.at()+hero.vel*1.2*rng.randf_range(.4,1.)+Vector2.from_angle(rng.randf()*TAU)*(.25+.5*i)*hero.h,.31*hero.h,2.1+.25*i,8.,top)

# Something comes down on `at` in `time` seconds; the red circle shows where.
func drop(at:Vector2,r:float,time:float,harm:float,from:Vector3) -> void:
	var node:=MeshInstance3D.new()
	node.mesh=meshes.missile
	node.material_override=mat
	add_child(node)
	node.scale=Vector3.ONE*r*.10
	node.position=from
	falls.append({"node":node,"from":from,"to":Vector3(at.x,0,at.y),"t":0.,"time":time,"r":r,"harm":harm})
	stage.game.stomp_marks.append({"at":Vector3(at.x,0,at.y),"r":r,"left":time,"total":time})

func _fly_falls(dt:float) -> void:
	for f in falls:
		f.t+=dt
		var k:float=minf(1.,f.t/f.time)
		var before:Vector3=f.node.position
		f.node.position=f.from.lerp(f.to,k)+Vector3.UP*4.*k*(1.-k)*minf(f.from.distance_to(f.to)*.35,1.6*stage.hero.h)
		var way:Vector3=f.node.position-before
		if way.length()>.01 and absf(way.normalized().y)<.995: f.node.look_at(f.node.position-way,Vector3.UP)
		if fposmod(f.t,.05)<dt: fx.smoke(f.node.position,f.r*.10,Color("#c9c6c0"))
		if k<1.: continue
		f.done=true
		f.node.queue_free()
		burst(f.to,f.r,f.harm,false)
	falls=falls.filter(func(f): return not f.has("done"))

# An explosion on the ground. `mine`: set off by the giant, so it spares the giant.
func burst(at:Vector3,r:float,harm:float,mine:bool) -> void:
	var hero=stage.hero
	var world=stage.world
	var flat:=Vector2(at.x,at.z)
	fx.explosion(at+Vector3.UP*.25*r,.62*r)
	world.dust(at+Vector3.UP*.1*r,.7*r)
	stage.game.note("boom",world.house_mark({"h":r*3.,"at":flat}),1.,at)
	for t in world.near(flat,r):
		if t.down or t.fall>=0. or t.has("train") or world.offset(t,flat).length()>r+t.r: continue
		world.hurt(t,1.1*pow(2.4*r/t.tough,2.),(t.at-flat).normalized(),hero if mine else null)
	if stage.people!=null: stage.people.struck(Vector3(at.x,.5,at.z),r,3.,Vector2.ZERO,null)
	stage.traffic.struck(at,r,Vector2.ZERO)
	if mine:
		for u in units: if u.alive() and u.position.distance_to(at)<r+u.r: fling(u,(u.position-at).normalized()*hero.h+Vector3.UP*hero.h)
		for b in stage.beasts:
			if b.alive() and b.at().distance_to(flat)<r+b.radius() and b.grace<=0.:
				b.unbalance((b.at()-flat).normalized()*1.4)
				b.hurt_by(hero,harm,(b.at()-flat).normalized())
		return
	if not hero.alive() or hero.state in ["held","ko"] or calm(): return
	var off:Vector2=hero.at()-flat
	if off.length()>r+hero.radius()*.5 or hero.lift>.5*hero.h: return
	strike(harm,off.normalized() if off.length()>.02*hero.h else -hero.facing,hero.chest_point(),1.)

# --- what the giant does to them ------------------------------------------------------------------------------------------------

# Knocked off its wheels or out of the sky; it blows up wherever it comes down.
func fling(u:Unit,speed:Vector3) -> void:
	if not u.alive(): return
	u.state="flung"
	u.t=0.
	u.vel=speed
	u.cable=""
	_count(u)
	fx.explosion(u.position,.8*u.r)

func _count(u:Unit) -> void:
	downed+=1
	stage.wrecked(u)

func _flung(u:Unit,dt:float) -> void:
	var h:float=stage.hero.h
	u.vel.y-=2.6*h*dt
	u.position+=u.vel*dt
	u.node.rotate(Vector3(u.vel.z,.3*h,-u.vel.x).normalized(),7.*dt)
	u.node.scale=Vector3.ONE*bulk()
	if fposmod(u.t,.06)<dt: fx.smoke(u.position,.35*u.r,Color("#3a3634"))
	for o in units:
		if o!=u and o.alive() and o.position.distance_to(u.position)<o.r+u.r:
			fling(o,u.vel*.6+Vector3.UP*.4*h)
			stage.hero.say("두 대를 한꺼번에!","good")
	if u.position.y>.3*u.r or u.t<.1: return
	_leave(u)
	burst(Vector3(u.position.x,0,u.position.z),1.5*u.r,5.,true)

func wreck(u:Unit) -> void:
	if not u.alive(): return
	u.cable=""
	_count(u)
	_leave(u)
	fx.explosion(u.position,1.3*u.r)
	stage.game.note("boom",stage.world.house_mark({"h":u.r*2.,"at":u.at()}),.7,u.position)

# Scrap to eat.
func _leave(u:Unit) -> void:
	u.state="dead"
	stage.world.spill(Vector3(u.position.x,minf(u.position.y,.4*stage.hero.h),u.position.z),.12*stage.hero.h,.030*stage.hero.prime,"mineral",0.,Color("#8d8f7a"),3)

# Fists, stamps, slams, thrown and swung things all arrive here.
func struck(at:Vector3,r:float,dir:Vector2) -> bool:
	var h:float=stage.hero.h
	var hit:=false
	for u in units:
		if not u.alive() or u.state=="away": continue
		var air:bool=u.kind in FLIES
		var gap:float=u.at().distance_to(Vector2(at.x,at.z))-u.r*.7-r-(.20*h if air else 0.)
		if gap>0. or air and u.position.y>1.35*h: continue
		hit=true
		fling(u,Vector3(dir.x,0,dir.y)*rng.randf_range(1.5,2.4)*h+Vector3.UP*rng.randf_range(.7,1.2)*h)
	return hit

func _contacts() -> void:
	var hero=stage.hero
	var h:float=hero.h
	if hero.on_feet():
		for side in ["foot_l","foot_r"]:
			var p:Vector3=hero.rig.point(side)
			if p.y-hero.position.y>.13*h: continue
			for u in units:
				if u.alive() and not u.kind in FLIES and u.at().distance_to(Vector2(p.x,p.z))<.075*h+u.r*.6:
					wreck(u)
					hero.say("밟았다!","good")
					stage.camera.kick(.3)
	var swings:bool=hero.state in ["punch","kick","arm","dive","slam"] or hero.state=="hold" and (hero.spin>0. or hero.move_name!="")
	if swings:
		for joint in ["hand_l","hand_r","foot_r"]:
			var p:Vector3=hero.rig.point(joint)
			for u in units:
				if u.alive() and u.state!="away" and u.position.distance_to(p)<.15*h+u.r*.8: fling(u,Vector3(hero.facing.x,0,hero.facing.y)*2.*h+Vector3.UP*.8*h)
	if hero.beam_on:
		for u in units:
			if u.alive() and u.state!="away" and Geometry3D.get_closest_point_to_segment(u.position,hero.head_point(),hero.beam_end).distance_to(u.position)<.09*h+u.r: fling(u,Vector3.UP*.5*h)
	for p in stage.game.props:
		if p.gone or p.held_by!=null or p.thrower!=hero or p.resting: continue
		for u in units:
			if u.alive() and u.state!="away" and u.position.distance_to(p.position)<u.r+p.r+.08*h:
				fling(u,p.vel*.5+Vector3.UP*.4*h)
				if p.has_method("burst"): p.burst(Vector2(p.vel.x,p.vel.z))
				break

# What R would take: near enough for the hands, or on the end of a cable.
func reach_choice(who) -> Dictionary:
	var best:={}
	var score:=INF
	var cursor:=Vector2(who.intent.aim.x,who.intent.aim.z)
	for u in units:
		if not u.alive() or u.state=="away" or u.r>.42*who.h: continue
		var to:Vector2=u.at()-who.at()
		var gap:float=maxf(0.,to.length()-u.r*.6-who.radius())/who.h
		if gap>(2.4 if u.cable!="" else (.95 if u.kind=="heli" else .60)): continue
		var off:float=absf(who.aim_dir().angle_to(to))
		if off>1.3 and gap>.25: continue
		var s:float=gap*.6+.5*off+.25*minf(4.,cursor.distance_to(u.at())/who.h)
		if s<score:
			score=s
			best={"unit":u,"score":s,"dir":to.normalized()}
	return best

func seize(u:Unit,who):
	var p:=WarProp.new()
	u.cable=""
	_count(u)
	u.state="dead"
	remove_child(u.node)
	p.seize(u,who,stage)
	return p

# The nearest machine roughly where a throw goes; the throw follows it.
func in_the_way(from:Vector3,dir:Vector2,reach:float):
	var best=null
	var score:=INF
	for u in units:
		if not u.alive() or u.state=="away": continue
		var to:Vector2=u.at()-Vector2(from.x,from.z)
		var off:=absf(dir.angle_to(to))
		if to.length()>reach or off>.65: continue
		var s:=off+to.length()/reach
		if s<score:
			score=s
			best=u
	return best
