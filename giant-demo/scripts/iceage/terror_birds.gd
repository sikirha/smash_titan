extends Node3D
# Terror birds: the helicopters of the Ice Age. They circle over the giant at twice
# its height, mark a spot, let a stone go and fly off for the next one. Blocking or
# stepping out of the circle saves the giant; a stone thrown roughly their way
# brings them down.

const Model := preload("res://scripts/dino_visual.gd")
const SPAN := 4.4               # metres from wing tip to wing tip
const FALL := 12.

var stage
var birds := []                 # {node, wings, neck, at, vel, state, t, hp, stone, phase, goal}
var wanted := 0
var back := 0.                  # seconds until the next one arrives
var rng := RandomNumberGenerator.new()
var felled := 0
var mat := StandardMaterial3D.new()
var blob:Mesh

func _init() -> void:
	rng.seed=99
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=1.
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED

func clear() -> void:
	for b in birds:
		b.node.queue_free()
		b.shade.queue_free()
	birds.clear()
	back=2.

func _mesh(host:Node3D,s) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=s.surface.commit()
	m.material_override=mat
	host.add_child(m)
	return m

func _build() -> Dictionary:
	var node:=Node3D.new()
	add_child(node)
	var coat:=Color("#5b5f70")
	var pale:=Color("#cfc9bd")
	var s:=Model.BodySurface.new()
	s.loft([Vector4(-.95,.05,.05,.03),Vector4(-.60,.02,.20,.16),Vector4(-.15,.0,.30,.29),Vector4(.25,.04,.27,.28),Vector4(.52,.12,.15,.18)],coat,pale,12)
	for i in 5: s.fin(Vector3((i-2)*.05,.04,-.80),Vector3((i-2)*.14+.05,.03,-1.45),Vector3((i-2)*.14-.05,.03,-1.45),.02,coat.darkened(.2+.1*(i%2)))
	_mesh(node,s)
	var neck:=Node3D.new()
	node.add_child(neck)
	neck.position=Vector3(0,.14,.45)
	var n:=Model.BodySurface.new()
	n.loft([Vector4(-.05,0,.15,.17),Vector4(.22,.06,.11,.12),Vector4(.42,.12,.12,.13)],coat,pale,10)
	# Axe of a beak on a big head, a crest behind.
	n.loft([Vector4(.36,.14,.12,.13),Vector4(.50,.16,.15,.17),Vector4(.66,.14,.13,.16)],pale.darkened(.05),pale,10)
	n.loft([Vector4(.62,.14,.10,.15),Vector4(.84,.13,.07,.12),Vector4(1.02,.05,.045,.08),Vector4(1.08,-.03,.02,.04)],Color("#d98a33"),Color("#b56a22"),9)
	for e:float in [-1.,1.]:
		n.lentil(Vector3(e*.135,.20,.55),Vector3(.02,.035,.035),Color("#f3c33c"))
		n.lentil(Vector3(e*.150,.20,.56),Vector3(.012,.017,.017),Color("#16120e"))
	for i in 5: n.limb(Vector3(0,.28,.48-.05*i),Vector3(0,.44-.02*i,.30-.09*i),.03,.004,Color("#b5402e"),1.,5)
	_mesh(neck,n)
	var wings:=[]
	for e:float in [-1.,1.]:
		var inner:=Node3D.new()
		node.add_child(inner)
		inner.position=Vector3(e*.18,.14,.15)
		var w:=Model.BodySurface.new()
		_wing(w,e,1.0,.95,.70,coat,6)
		_mesh(inner,w)
		var outer:=Node3D.new()
		inner.add_child(outer)
		outer.position=Vector3(e*1.0,0,.0)
		var o:=Model.BodySurface.new()
		_wing(o,e,1.05,.70,.18,coat.darkened(.15),6)
		_mesh(outer,o)
		wings.append([inner,outer,e])
	var legs:=Node3D.new()
	node.add_child(legs)
	legs.position=Vector3(0,-.22,-.05)
	var l:=Model.BodySurface.new()
	for e:float in [-1.,1.]:
		l.limb(Vector3(e*.13,.05,0),Vector3(e*.15,-.25,-.05),.09,.05,coat,1.,7)
		l.limb(Vector3(e*.15,-.25,-.05),Vector3(e*.13,-.52,.06),.04,.03,Color("#c9a04a"),1.,6)
		for t in 3: l.limb(Vector3(e*.13,-.52,.06),Vector3(e*(.13+(t-1)*.08),-.62,.18),.025,.006,Color("#c9a04a"),1.,5)
	_mesh(legs,l)
	var stone:=MeshInstance3D.new()
	stone.mesh=stage.world._food_mesh("pebble","mineral")
	node.add_child(stone)
	stone.position=Vector3(0,-.92,.10)
	var shade:=MeshInstance3D.new()
	var disc:=CylinderMesh.new()
	disc.top_radius=1.
	disc.bottom_radius=1.
	disc.height=.01
	disc.radial_segments=16
	var dark:=StandardMaterial3D.new()
	dark.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_color=Color(.15,.20,.32,.30)
	disc.material=dark
	shade.mesh=disc
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shade)
	return {"node":node,"wings":wings,"neck":neck,"stone":stone,"shade":shade,"hp":1.,"state":"come","t":0.,"phase":rng.randf()*TAU,"vel":Vector3.ZERO,"turn":1. if rng.randf()<.5 else -1.,"r":.30,"goal":Vector3.ZERO,"runs":0}

# Long feathers fanned along the trailing edge.
func _wing(s,e:float,long:float,chord:float,tip:float,col:Color,count:int) -> void:
	s.limb(Vector3.ZERO,Vector3(e*long,0,0),.075,.050,col,.7,7)
	for i in count:
		var k:=float(i)/count
		var k2:=float(i+1)/count+.06
		var c:=lerpf(chord,tip,k)
		s.fin(Vector3(e*long*k,0,.05),Vector3(e*long*k2,0,.05),Vector3(e*long*(k+k2)*.5+e*.05,-.02,-c),.012,col.lightened(.10*(i%2)))

func high() -> float:
	return clampf(1.95*stage.hero.h,2.7,6.2)

func _come(b:Dictionary) -> void:
	var a:=PI+rng.randf()*PI
	b.node.position=stage.hero.position+Vector3(cos(a)*26.,high()+5.,sin(a)*26.)
	b.state="come"
	b.t=0.
	b.r=clampf(.15*stage.hero.h,.22,.42)
	b.stone.scale=Vector3.ONE*b.r
	b.stone.show()

func step(dt:float) -> void:
	back-=dt
	if birds.size()<wanted and back<=0. and stage.hero.alive():
		var b:=_build()
		_come(b)
		birds.append(b)
		back=6.
	for b in birds: _fly(b,dt)
	_struck()
	for b in birds:
		if b.state=="gone":
			b.node.queue_free()
			b.shade.queue_free()
	var n:=birds.size()
	birds=birds.filter(func(b): return b.state!="gone")
	if birds.size()<n: back=22.

func _fly(b:Dictionary,dt:float) -> void:
	var hero=stage.hero
	b.t+=dt
	b.phase+=dt*(7. if b.state!="glide" else 2.5)
	var at:Vector3=b.node.position
	var over:Vector3=hero.position+Vector3.UP*high()
	var want:=Vector3.ZERO
	var busy:bool=birds.any(func(o): return o!=b and o.state in ["aim","drop"])
	match b.state:
		"come","circle":
			# Rounds the giant until it is its turn.
			# The eye looks in from +z: the ring lies on the far side, never in front of it.
			var ring:float=1.5*hero.h+2.2
			var off:Vector3=at-over-Vector3(0,0,-ring-.8*hero.h)
			off.y=0.
			var out:=off.normalized() if off.length()>.1 else Vector3.RIGHT
			want=out.cross(Vector3.UP)*b.turn*7.+out*(ring-off.length())*1.6
			want.y=(over.y+.6-at.y)*1.8
			if b.state=="come" and off.length()<ring*1.6:
				b.state="circle"
				b.t=0.
			if b.state=="circle" and b.t>2.4+rng.randf()*.02 and not busy and hero.on_feet() and stage.scene=="" and hero.fresh<=0.:
				b.state="aim"
				b.t=0.
		"aim":
			var time:=sqrt(2.*over.y/FALL)
			var spot:Vector3=hero.position+Vector3(hero.vel.x,0,hero.vel.y)*.55*(time+.5)
			spot.z=minf(spot.z,hero.position.z+.8*hero.h)
			b.goal=spot if b.t<.1 else b.goal.lerp(spot,1.-exp(-3.*dt))
			var to:Vector3=Vector3(b.goal.x,over.y,b.goal.z)-at
			want=to.limit_length(1.)*minf(11.+hero.vel.length(),to.length()*5.)
			if Vector2(to.x,to.z).length()<.5+.1*hero.h or b.t>3.:
				b.state="drop"
				b.t=0.
				b.goal=Vector3(at.x,0,at.z) if b.t>3. else Vector3(b.goal.x,0,b.goal.z)
				stage.game.stomp_marks.append({"at":b.goal,"r":b.r*2.6,"left":.55+time,"total":.55+time})
				stage.sound.play("growl",at,.6,1.)
		"drop":
			want=Vector3(b.goal.x-at.x,over.y-at.y,b.goal.z-at.z)*5.
			if b.t>=.55:
				# It lands where the circle is, however the bird has drifted.
				var from:Vector3=b.stone.global_position
				var fall:=sqrt(2.*maxf(.3,from.y-hero.h)/FALL)
				stage.world.drop_stone(from,Vector3((b.goal.x-from.x)/fall,0,(b.goal.z-from.z)/fall),b.r)
				stage.sound.play("whoosh",at,1.,.7)
				b.stone.hide()
				b.state="away"
				b.t=0.
				b.runs+=1
				b.goal=Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*PI)
		"away":
			want=b.goal*11.+Vector3.UP*1.2
			if b.t>4.5: _come(b)
		"hit":
			b.vel.y-=16.*dt
			b.node.position+=b.vel*dt
			b.node.rotate_object_local(Vector3.FORWARD,9.*dt)
			if b.node.position.y<.35: _crash(b)
	if b.state!="hit" and b.state!="gone":
		b.vel=b.vel.lerp(want,1.-exp(-3.2*dt))
		b.node.position+=b.vel*dt
		var flat:=Vector2(b.vel.x,b.vel.z)
		var yaw:float=atan2(flat.x,flat.y) if flat.length()>.8 and b.state!="drop" else b.node.rotation.y
		var turn:=angle_difference(b.node.rotation.y,yaw)
		b.node.rotation=Vector3(-clampf(b.vel.y*.05,-.4,.4),b.node.rotation.y+turn*(1.-exp(-5.*dt)),lerpf(b.node.rotation.z,-clampf(turn*1.2,-.7,.7),1.-exp(-4.*dt)))
	var flap:=sin(b.phase)
	var hover:=1.5 if b.state in ["aim","drop"] else 1.
	for w in b.wings:
		w[0].rotation.z=w[2]*(.12+.42*flap*hover)
		w[1].rotation.z=w[2]*(-.10+.40*sin(b.phase-.9)*hover)
	b.neck.rotation.x=.25 if b.state in ["aim","drop"] else .05
	b.shade.position=Vector3(b.node.position.x,.05,b.node.position.z)
	b.shade.scale=Vector3(1.1,1.,1.1)

# Anything thrown that comes near one brings it down.
func _struck() -> void:
	for p in stage.game.props:
		if p.thrower==null or p.thrower!=stage.hero or p.resting: continue
		for b in birds:
			if b.state in ["hit","gone"] or p.position.distance_to(b.node.position)>1.0+p.r+.2*stage.hero.h: continue
			knock(b,p.vel)
			p.vel*=.3
	var hero=stage.hero
	if hero.beam_on:
		for b in birds:
			if b.state in ["hit","gone"]: continue
			var q:=Geometry3D.get_closest_point_to_segment(b.node.position,hero.head_point(),hero.beam_end)
			if q.distance_to(b.node.position)<.9: knock(b,Vector3.UP)

func knock(b:Dictionary,push:Vector3) -> void:
	b.state="hit"
	b.vel=push.limit_length(6.)+Vector3.UP*2.
	if b.stone.visible:
		stage.world.drop_stone(b.stone.global_position,Vector3.ZERO,b.r)
		b.stone.hide()
	felled+=1
	stage.hero.say("테러버드를 떨어뜨렸다!","good")
	stage.sound.play("crunch",b.node.position,1.,1.)
	for k in 14: stage.world.chips(b.node.position,.10,Color("#5b5f70"),1,Vector2.from_angle(k))

func _crash(b:Dictionary) -> void:
	b.state="gone"
	var at:Vector3=b.node.position
	stage.world.dust(Vector3(at.x,.1,at.z),1.2)
	stage.sound.play("land",at,.8,.8)
	var worth:float=minf(.10*stage.hero.prime,60.)
	for k in 4:
		var p=stage.world.spawn_morsel("meat",Vector3(at.x,.3,at.z),.09*stage.hero.h,worth/4.,"protein")
		p.kick(Vector2.from_angle(k*1.6)*.6*stage.hero.h,1.4*stage.hero.h)

# The nearest bird roughly where a throw goes, for the throw to follow.
func in_the_way(from:Vector3,dir:Vector2,reach:float):
	var best=null
	var score:=INF
	for b in birds:
		if b.state in ["hit","gone"]: continue
		var to:=Vector2(b.node.position.x-from.x,b.node.position.z-from.z)
		if to.length()>reach: continue
		var off:=absf(dir.angle_to(to)) if to.length()>1. else 0.
		if off>.60: continue
		if off+to.length()/reach<score:
			score=off+to.length()/reach
			best=b
	return best
