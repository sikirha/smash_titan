extends MultiMeshInstance3D
# Cars and buses. They keep to the streets around the giant, turn and race off when it
# comes near, and are trodden flat or fly off by the dozen. One mesh, light data; the
# ones left behind are set down again on a street ahead.

const City := preload("res://scripts/modern/city_shapes.gd")
const Geo := preload("res://scripts/paleo_mesh.gd")
const COUNT := 380
const PITCH := 110.
const GONE_AT := 300.           # height from which nobody makes out a car any more
const PAINTS := [Color(.92,.92,.92),Color(.16,.17,.19),Color(.55,.58,.62),Color(.75,.16,.14),Color(.18,.34,.62),Color(.93,.74,.20),Color(.86,.84,.78),Color(.95,.55,.15)]

class Car:
	var at := Vector2.ZERO
	var y := 0.
	var dir := Vector2(0,1)
	var speed := 0.
	var top := 13.
	var state := "drive"         # drive, flee, fly, flat, out
	var vel := Vector3.ZERO
	var spin := 0.
	var t := 0.
	var long := 1.
	var side := 5.6

var stage
var list := []
var rng := RandomNumberGenerator.new()
var turn := 0
var crushed := 0

func _init() -> void:
	rng.seed=1886

func build() -> void:
	var g:=Geo.new()
	City.car(g)
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_colors=true
	multimesh.mesh=g.finish()
	multimesh.instance_count=COUNT
	custom_aabb=AABB(Vector3(-4000,-20,-4000),Vector3(8000,500,8000))
	for i in COUNT:
		var c:=Car.new()
		c.long=2.3 if i%9==0 else 1.
		c.top=rng.randf_range(11.,17.)
		list.append(c)
		multimesh.set_instance_color(i,PAINTS[rng.randi()%PAINTS.size()] if c.long<2. else Color(.25,.55,.35))

func restart() -> void:
	crushed=0
	for c in list: _settle(c,rng.randf_range(80.,900.))

# On a street somewhere `far` metres from the giant.
func _settle(c:Car,far:float) -> void:
	for i in 6:
		var at:Vector2=stage.hero.at()+Vector2.from_angle(rng.randf()*TAU)*far
		var lane:=(at/PITCH-Vector2(.5,.5)).round()*PITCH+Vector2(.5,.5)*PITCH
		c.side=5.6 if rng.randf()<.5 else 8.6
		if rng.randf()<.5:
			c.dir=Vector2(0,1. if rng.randf()<.5 else -1.)
			at.x=lane.x-c.dir.y*c.side
		else:
			c.dir=Vector2(1. if rng.randf()<.5 else -1.,0)
			at.y=lane.y+c.dir.x*c.side
		c.at=at
		c.y=0.
		c.t=0.
		c.speed=c.top
		c.state="drive"
		if fits(at): return
	c.state="out"
	c.t=rng.randf()*3.

func fits(at:Vector2) -> bool:
	return at.distance_to(stage.world.DOWN)<2300. and stage.world.dry(at)>16. and not stage.world._kept_free(at,10.)

func step(dt:float) -> void:
	var hero=stage.hero
	var h:float=hero.h
	visible=h<GONE_AT
	if not visible: return
	turn=(turn+1)%8
	var here:Vector2=hero.at()
	var span:=maxf(900.,5.5*h)
	var feet:=[]
	if hero.on_feet():
		for s in ["foot_l","foot_r"]:
			var p:Vector3=hero.rig.point(s)
			if p.y-hero.position.y<.13*h: feet.append(Vector2(p.x,p.z))
	var wide:=.07*h+1.6
	for i in list.size():
		var c:Car=list[i]
		c.t+=dt
		match c.state:
			"drive","flee":
				if i%8==turn: _think(c,here,h,span)
				var top:=c.top if c.state=="drive" else c.top*2.4
				c.speed=move_toward(c.speed,top,dt*16.)
				c.at+=c.dir*c.speed*dt
				for f in feet:
					if absf(c.at.x-f.x)<wide and absf(c.at.y-f.y)<wide:
						c.state="flat"
						c.t=0.
						crushed+=1
						stage.crushed_car(c.at)
						break
			"fly":
				c.vel.y-=22.*dt
				c.at+=Vector2(c.vel.x,c.vel.z)*dt
				c.y+=c.vel.y*dt
				c.spin+=dt*7.
				if c.y<=0.:
					c.y=0.
					c.state="flat"
					c.t=0.
					if rng.randf()<.35: stage.army.fx.explosion(Vector3(c.at.x,1.,c.at.y),4.)
			"flat":
				if c.t>18. or c.at.distance_to(here)>span: _settle(c,rng.randf_range(.7,1.)*span)
			"out":
				if c.t>4.: _settle(c,rng.randf_range(.7,1.)*span)
		_draw(i,c)

func _think(c:Car,here:Vector2,h:float,span:float) -> void:
	var off:=c.at-here
	var d:=off.length()
	if d>span*1.1:
		_settle(c,rng.randf_range(.75,1.)*span)
		return
	if d<4.*h and c.state=="drive" and stage.scene=="":
		c.state="flee"
		if off.dot(c.dir)<0.:
			c.dir=-c.dir
			c.speed=0.
	elif d>7.*h: c.state="drive"
	if not fits(c.at+c.dir*40.):
		c.dir=-c.dir

func _draw(i:int,c:Car) -> void:
	if c.state=="out":
		multimesh.set_instance_transform(i,Transform3D(Basis().scaled(Vector3.ZERO),Vector3.ZERO))
		return
	var b:=Basis(Vector3.UP,atan2(c.dir.x,c.dir.y))
	var size:=Vector3(1.25,1.25 if c.long<2. else 2.1,1.25*c.long)*1.25
	if c.state=="flat": size.y*=.22
	elif c.state=="fly": b=b*Basis(Vector3(1,.3,.2).normalized(),c.spin)
	multimesh.set_instance_transform(i,Transform3D(b*Basis.from_scale(size),Vector3(c.at.x,c.y,c.at.y)))

func struck(at:Vector3,r:float,dir:Vector2) -> void:
	if not visible or at.y-r>12.: return
	var here:=Vector2(at.x,at.z)
	for c in list:
		if not c.state in ["drive","flee"]: continue
		var off:Vector2=c.at-here
		if absf(off.x)>r+3. or absf(off.y)>r+3.: continue
		var way:=(off.normalized()+dir).normalized()
		c.state="fly"
		c.t=0.
		c.vel=Vector3(way.x*rng.randf_range(15.,45.),rng.randf_range(16.,38.),way.y*rng.randf_range(15.,45.))
		crushed+=1
