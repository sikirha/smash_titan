extends "res://scripts/prehistoric_world.gd"
# 추락 프롤로그 전용 숲. 일반 공룡 시대 계곡보다 가로·세로 약 2.6배 넓다.
# 서쪽 추락 지점에서 시작해 열매 숲, 개울, 동쪽 볏공룡 영역으로 갈수록 큰 동물이 산다.
# 식물이 주는 질량은 일반 계곡보다 훨씬 적어서 천천히 자란다.

const HALF := Vector2(44.,30.)
const REWARD_SCALE := .22
const CRASH_SITE := Vector3(-34.,0.,9.)

func _init() -> void:
	half_extent=HALF

func river_x(z:float) -> float:
	return 2.+z*.22+3.2*sin(z*.13)

func river_width(z:float) -> float:
	return 1.15+.35*cos(z*.31)+.12*sin(z*.9)

func floor_color(x:float,z:float) -> Color:
	var grain:=.5+.5*sin(.21*x-.37*z+1.2*sin(x*.31))
	var turf:=Color("5f7c58").lerp(Color("7f9560"),grain)
	var dirt:=Color("b0966c").lerp(Color("baa782"),grain)
	var trail:=1.0-smoothstep(.6,2.8,absf(z-(6.-5.*sin(x*.07))))
	var dry:=smoothstep(14.,40.,x)*.7
	turf=turf.lerp(dirt,maxf(dry,trail*.65))
	return turf.lerp(Color("aaa273"),(1.0-smoothstep(.9,2.8,absf(x-river_x(z))))*.70)

func place(kind:String,x:float,z:float,s:=1.0,visual:Mesh=null) -> void:
	super.place(kind,x,z,s,visual)
	var prop=structures.back()
	prop.reward*=REWARD_SCALE

func _ready() -> void:
	rng.seed=72213
	big_ground()
	big_stream()
	borders()
	var kept:=rng.state
	rng.seed=90418
	volcano(Vector3(10.,-.5,-HALF.y-22.),1.5)
	for i in 26: tree_fern(edge_point(3.),rng.randf_range(.9,1.4))
	for i in 12: ginkgo(edge_point(6.),rng.randf_range(1.,1.4))
	for i in 60:
		var z:=rng.randf_range(-HALF.y+2.,HALF.y-2.)
		var side:=-1. if i%2==0 else 1.
		var x:=river_x(z)+side*(river_width(z)+rng.randf_range(.2,.9))
		if absf(z-6.)<2.5: continue
		horsetail(Vector3(x,0,z),rng.randf_range(.8,1.3))
	rng.state=kept
	scatter_floor()
	var terrain:=MeshInstance3D.new()
	terrain.mesh=geometry.finish()
	add_child(terrain)
	walls()
	stock_forest()
	build_crater()

func edge_point(depth:float) -> Vector3:
	# Somewhere in the band just outside the playable rectangle.
	var along:=rng.randf_range(-1.,1.)
	match rng.randi_range(0,3):
		0: return Vector3(along*(HALF.x+depth),0,-HALF.y-rng.randf_range(1.,depth+2.))
		1: return Vector3(along*(HALF.x+depth),0,HALF.y+rng.randf_range(1.,depth+2.))
		2: return Vector3(-HALF.x-rng.randf_range(1.,depth+2.),0,along*HALF.y)
		_: return Vector3(HALF.x+rng.randf_range(1.,depth+2.),0,along*HALF.y)

func big_ground() -> void:
	var cell:=2.4
	var nx:=int((HALF.x+14.)*2./cell)
	var nz:=int((HALF.y+14.)*2./cell)
	var rows: Array[PackedVector3Array]=[]
	for zi in nz:
		var row:=PackedVector3Array()
		for xi in nx:
			row.append(Vector3((xi-nx*.5)*cell+rng.randf_range(-.5,.5),-.048,(zi-nz*.5)*cell+rng.randf_range(-.5,.5)))
		rows.append(row)
	for z in rows.size()-1:
		for x in rows[z].size()-1:
			var a:=rows[z][x]
			var b:=rows[z][x+1]
			var c:=rows[z+1][x+1]
			var d:=rows[z+1][x]
			var tint:=floor_color((a.x+c.x)*.5,(a.z+c.z)*.5)
			geometry.tri(a,b,c,tint.darkened(rng.randf_range(0,.036)),Vector3.UP)
			geometry.tri(a,c,d,tint.lightened(rng.randf_range(0,.025)),Vector3.UP)

func big_stream() -> void:
	var steps:=int(HALF.y*2./.9)+8
	for i in steps:
		var z:=-HALF.y-3.+i*.9
		var z2:=z+.9
		var x:=river_x(z)
		var x2:=river_x(z2)
		var w:=river_width(z)
		var w2:=river_width(z2)
		for strip in [[1.30,Color("c1b88c")],[1.04,Color("86aea0")],[.82,Color("64a49a")],[.47,Color("57988d")]]:
			var width:float=strip[0]
			var y:=.004-.022*width
			geometry.quad(Vector3(x-w*width,y,z),Vector3(x+w*width,y,z),Vector3(x2+w2*width,y,z2),Vector3(x2-w2*width,y,z2),strip[1],Vector3.UP)

func borders() -> void:
	for i in 70:
		var p:=edge_point(5.)
		p.y=-.6
		geometry.bulb(p,Vector3(rng.randf_range(2.,5.),rng.randf_range(1.4,4.6),rng.randf_range(1.8,3.4)),Color("768375").lerp(Color("8e8c79"),rng.randf()),7,3,rng.randf())
	for i in 90: conifer(edge_point(4.),rng.randf_range(.75,1.4))

func scatter_floor() -> void:
	for i in 700:
		var p:=Vector3(rng.randf_range(-HALF.x,HALF.x),.006,rng.randf_range(-HALF.y,HALF.y))
		if absf(river_x(p.z)-p.x)<river_width(p.z)*1.2: continue
		var tint:=floor_color(p.x,p.z).darkened(.19)
		for j in 3:
			var angle:=rng.randf_range(0,TAU)
			var u:=Vector3(cos(angle),0,sin(angle))
			var dist:=rng.randf_range(.055,.17)
			geometry.leaf(p+u*.035,p+u*dist+Vector3.UP*dist,.022,.021,tint)

func walls() -> void:
	for bounds in [[Vector3(0,-.54,0),Vector3(HALF.x*2.+12.,1,HALF.y*2.+12.)],
			[Vector3(-HALF.x-.4,3,0),Vector3(1,7,HALF.y*2.+2.)],[Vector3(HALF.x+.4,3,0),Vector3(1,7,HALF.y*2.+2.)],
			[Vector3(0,3,-HALF.y-.4),Vector3(HALF.x*2.+2.,7,1)],[Vector3(0,3,HALF.y+.4),Vector3(HALF.x*2.+2.,7,1)]]:
		var wall:=StaticBody3D.new()
		wall.collision_mask=0
		var box:=BoxShape3D.new()
		box.size=bounds[1]
		var collider:=CollisionShape3D.new()
		collider.shape=box
		wall.add_child(collider)
		add_child(wall)
		wall.position=bounds[0]

func clear_of_water(x:float,z:float) -> bool:
	return absf(river_x(z)-x)>river_width(z)*1.6

func free_spot(center:Vector2,spread:Vector2) -> Vector2:
	for attempt in 12:
		var p:=center+Vector2(rng.randfn(0.,spread.x),rng.randfn(0.,spread.y))
		p=p.clamp(-HALF+Vector2(1.5,1.5),HALF-Vector2(1.5,1.5))
		if clear_of_water(p.x,p.y) and p.distance_to(Vector2(CRASH_SITE.x,CRASH_SITE.z))>3.: return p
	return center

func stock_forest() -> void:
	# Fruit groves near the crash, then thinner, larger food further east.
	for grove in [[Vector2(-30,2),7],[Vector2(-27,15),6],[Vector2(-38,-4),5],[Vector2(-20,-10),6],[Vector2(-14,12),5],[Vector2(-6,-18),5],[Vector2(12,14),4],[Vector2(24,-14),3]]:
		for i in int(grove[1]):
			var p:=free_spot(grove[0],Vector2(2.6,2.2))
			place("fruit" if i%3!=2 else "cone",p.x,p.y,rng.randf_range(.8,1.05))
	for i in 36:
		var p:=free_spot(Vector2(rng.randf_range(-40,38),rng.randf_range(-26,26)),Vector2(1,1))
		var terrain_builder:=geometry
		geometry=Geometry.new()
		var plant_size:=rng.randf_range(.3,.7)
		fern(Vector3.ZERO,plant_size,plant_colors[rng.randi_range(0,3)])
		var mesh:=geometry.finish()
		geometry=terrain_builder
		place("fern",p.x,p.y,plant_size,mesh)
	for i in 24:
		var p:=free_spot(Vector2(rng.randf_range(-42,40),rng.randf_range(-27,27)),Vector2(1,1))
		var size:=rng.randf_range(.8,1.5)
		var crown:=Geometry.new()
		cycad(Vector3.ZERO,size,crown)
		place("cycad",p.x,p.y,size,crown.finish())
	for spec in [[-24,-3],[-10,4],[6,-6],[18,9],[30,-2],[-36,-18]]:
		place("log",spec[0],spec[1],rng.randf_range(.9,1.2))
	for spec in [[-18,20],[8,22],[26,16],[34,-20],[-2,-24]]:
		place("stone",spec[0],spec[1],rng.randf_range(.8,1.1))
	place("amber",20.,-22.)
	place("amber",-12.,25.)
