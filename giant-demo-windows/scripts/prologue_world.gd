extends "res://scripts/prehistoric_world.gd"
# 추락 프롤로그 전용 숲. 일반 공룡 시대 계곡보다 가로·세로 약 3.5배 넓다.
# 거인은 10cm 남짓에서 시작한다. 서쪽 추락 지점에는 작은 열매만 있고,
# 동쪽으로 갈수록 솔방울·통나무·소철·바위가 커지며 더 큰 동물이 산다.
# 한 단계 위 먹이는 다음 상대를 넘볼 만큼만 키워 준다.

# Layout below is written for a 120x84 forest and stretched by MAP_SCALE.
const MAP_SCALE := 1.5
const HALF := Vector2(60.,42.)*MAP_SCALE
const CRASH_SITE := Vector3(-52.,0.,14.)*MAP_SCALE
# World length of one unit, used for on-screen heights (a 1 kg giant stands 10 cm).
const METRES_PER_UNIT := .166
# Plants at true size everywhere (one unit = .166 m), not shrunk near the crash
# site: a 10 cm giant walks among horsetails and under ferns and trees.
const TREE_FERN_SCALE := 9.0 # about 4 m
const GINKGO_SCALE := 16.0 # about 9 m
const CONIFER_SCALE := 17.0 # about 11 m
const HORSETAIL_SCALE := 5.0 # .4 to 1 m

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

func _ready() -> void:
	rng.seed=72213
	big_ground()
	big_stream()
	borders()
	var kept:=rng.state
	rng.seed=90418
	volcano(Vector3(30.,-.5,-HALF.y-36.),3.)
	for i in 45:
		var at:=edge_point(4.)
		if camera_side(at): continue
		tree_fern(at,rng.randf_range(.8,1.2)*TREE_FERN_SCALE)
	for i in 22:
		var at:=edge_point(8.)
		if camera_side(at): continue
		ginkgo(at,rng.randf_range(.9,1.2)*GINKGO_SCALE)
	for i in 60:
		var z:=rng.randf_range(-HALF.y+2.,HALF.y-2.)
		var side:=-1. if i%2==0 else 1.
		var x:=river_x(z)+side*(river_width(z)+rng.randf_range(.2,.9))
		if absf(z-6.)<2.5: continue
		horsetail(Vector3(x,0,z),rng.randf_range(.8,1.3)*HORSETAIL_SCALE)
	rng.state=kept
	scatter_floor()
	glade_litter()
	var terrain:=MeshInstance3D.new()
	terrain.mesh=geometry.finish()
	add_child(terrain)
	walls()
	stock_forest()
	build_crater()

# The camera looks north-west from the south-east, so full-size trees stand
# only along the far edges where they frame the view instead of hiding the giant.
func camera_side(at:Vector3) -> bool:
	return at.z>HALF.y*.5 or at.x>HALF.x*.6 and at.z>-HALF.y*.3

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
	for i in 105:
		var p:=edge_point(5.)
		p.y=-.6
		geometry.bulb(p,Vector3(rng.randf_range(2.,5.),rng.randf_range(1.4,4.6),rng.randf_range(1.8,3.4)),Color("768375").lerp(Color("8e8c79"),rng.randf()),7,3,rng.randf())
	for i in 170:
		var at:=edge_point(6.)
		if camera_side(at): continue
		conifer(at,rng.randf_range(.75,1.2)*CONIFER_SCALE)

func scatter_floor() -> void:
	for i in 1600:
		var p:=Vector3(rng.randf_range(-HALF.x,HALF.x),.006,rng.randf_range(-HALF.y,HALF.y))
		if absf(river_x(p.z)-p.x)<river_width(p.z)*1.2: continue
		var tint:=floor_color(p.x,p.z).darkened(.19)
		for j in 3:
			var angle:=rng.randf_range(0,TAU)
			var u:=Vector3(cos(angle),0,sin(angle))
			var dist:=rng.randf_range(.055,.17)
			geometry.leaf(p+u*.035,p+u*dist+Vector3.UP*dist,.022,.021,tint)

# At 10 cm the floor needs detail at the giant's scale: grass blades,
# pebbles and fallen needles around the crash glade, thinning out eastward.
func glade_litter() -> void:
	var centre:=Vector2(CRASH_SITE.x,CRASH_SITE.z)
	for i in 2400:
		var p:=centre+Vector2.from_angle(rng.randf_range(0,TAU))*(3.+pow(rng.randf(),.8)*27.)
		if absf(river_x(p.y)-p.x)<river_width(p.y)*1.2: continue
		var at:=Vector3(p.x,.004,p.y)
		var tint:=floor_color(p.x,p.y)
		match i%4:
			0:
				geometry.bulb(at,Vector3(.05,.03,.04)*rng.randf_range(.6,1.6),Color("8b8676").lerp(Color("a49c84"),rng.randf()),5,2,rng.randf())
			1:
				var angle:=rng.randf_range(0,TAU)
				var u:=Vector3(cos(angle),0,sin(angle))
				geometry.tube(at,at+u*rng.randf_range(.12,.3),.008,.006,Color("6b5a3c"),3)
			_:
				for j in 4:
					var lean:=Vector3(rng.randf_range(-.4,.4),1.,rng.randf_range(-.4,.4)).normalized()
					var base:=at+Vector3(rng.randf_range(-.03,.03),0,rng.randf_range(-.03,.03))
					geometry.leaf(base,base+lean*rng.randf_range(.07,.16),.01,.008,tint.darkened(rng.randf_range(.12,.3)))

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

const HEFT_RATIO := 1.2

func place(kind:String,x:float,z:float,s:=1.0,visual:Mesh=null) -> void:
	super.place(kind,x,z,s,visual)
	# Fruit, cones and ferns can always be worn down, however large; wood and
	# rock only by a body that can move them.
	structures.back().heft_ratio=HEFT_RATIO if kind in ["log","stone","amber","cycad","bones"] else 1000.
	var prop=structures.back()
	prop.max_hp=maxf(4.,prop.max_hp)
	prop.hp=prop.max_hp

# Every prop is real size, and breaking it yields its real mass: a berry is a
# few centimetres and grams, a boulder a tonne or more. Bigger things simply lie
# further east, so each next meal fits the giant that reaches it.
# kind: [density kg/m3, share of the bounding box it fills]
const REAL_MASS := {"fruit":[950.,.35],"cone":[500.,.4],"fern":[300.,.01],"log":[700.,.5],
	"stone":[2600.,.5],"amber":[1100.,.5],"cycad":[600.,.3],"bones":[1800.,.2]}

func real_mass(box:Vector3, kind:String) -> float:
	var m:=box*METRES_PER_UNIT
	return m.x*m.y*m.z*float(REAL_MASS[kind][0])*float(REAL_MASS[kind][1])

# Place a prop by its real height in metres; length stretches logs into trunks.
func place_real(kind:String,x:float,z:float,height_m:float,length_m:=0.) -> void:
	var box:Vector3=Prop.DEFINITIONS[kind][1]
	var s:=height_m/METRES_PER_UNIT/box.y
	match kind:
		"fern":
			# An upright fern: fronds rise about as high as they spread.
			var h:=height_m/METRES_PER_UNIT
			var leaves:=Geometry.new()
			var tint:Color=plant_colors[rng.randi_range(0,3)]
			var offset:=rng.randf_range(-PI,PI)
			for i in 9:
				frond(Vector3.ZERO,offset+TAU*i/9,h*rng.randf_range(.42,.6),h*rng.randf_range(.66,.8),tint,leaves)
			place("fern",x,z,s,leaves.finish())
			structures.back().reshape_box(Vector3(1.1*h,h,1.1*h))
		"cycad":
			var crown:=Geometry.new()
			cycad(Vector3.ZERO,s/1.25,crown)
			place("cycad",x,z,s,crown.finish())
		_: place(kind,x,z,s)
	var prop=structures.back()
	if length_m>0.: prop.stretch_length(length_m/METRES_PER_UNIT/prop.size_box.x)
	prop.reward=real_mass(prop.size_box,kind)
	prop.set_meta("structure_mass",prop.reward)

func cluster(kind:String,center:Vector2,spread:Vector2,count:int,h_min:float,h_max:float,len_min:=0.,len_max:=0.) -> void:
	for i in count:
		var p:=free_spot(center*MAP_SCALE,spread*1.25)
		var h:=rng.randf_range(h_min,h_max)
		place_real(kind,p.x,p.y,h,rng.randf_range(len_min,len_max) if len_max>0. else 0.)

func stock_forest() -> void:
	# Heights and lengths in metres. Band 1, the crash glade (giant 7-16 cm):
	# berries and seed cones of a few centimetres under knee-high ferns.
	cluster("fruit",Vector2(-50,10),Vector2(3,3),12,.05,.08)
	cluster("fruit",Vector2(-46,18),Vector2(3,2),10,.05,.08)
	cluster("fern",Vector2(-48,6),Vector2(4,3),8,.25,.45)
	cluster("cone",Vector2(-44,13),Vector2(3,3),5,.06,.09)
	cluster("cone",Vector2(-49,20),Vector2(3,3),5,.07,.1)
	cluster("fruit",Vector2(-42,6),Vector2(3,3),10,.09,.13)
	# Band 2, toward the compsognathus (giant 16-33 cm): big fruit, araucaria
	# cones and fallen branches.
	cluster("fruit",Vector2(-38,2),Vector2(4,4),8,.14,.18)
	cluster("cone",Vector2(-34,-6),Vector2(4,4),8,.18,.25)
	cluster("log",Vector2(-30,6),Vector2(5,4),4,.08,.12,.8,1.2)
	cluster("fern",Vector2(-34,0),Vector2(6,6),8,.5,.9)
	# Band 3, raptor country (giant 33-74 cm): logs, young cycads and rocks.
	cluster("log",Vector2(-14,10),Vector2(6,6),5,.2,.3,1.5,2.5)
	cluster("cycad",Vector2(-10,-8),Vector2(7,6),6,.8,1.2)
	cluster("stone",Vector2(-6,28),Vector2(6,4),4,.35,.5)
	cluster("cone",Vector2(-18,-2),Vector2(5,5),5,.22,.28)
	# Band 4, the young dilophosaurus (giant .7-1.5 m): cycads, boulders, trunks, amber.
	cluster("cycad",Vector2(14,14),Vector2(6,8),5,1.5,2.)
	cluster("stone",Vector2(18,-12),Vector2(6,6),4,.7,.9)
	cluster("log",Vector2(8,-24),Vector2(6,5),3,.4,.5,3.,4.)
	place_real("amber",28.*MAP_SCALE,22.*MAP_SCALE,.12)
	# Band 5, the leader's ground (giant 1.5-3 m): tall cycads, big boulders, trunks.
	cluster("cycad",Vector2(42,8),Vector2(8,10),5,2.5,3.2)
	cluster("stone",Vector2(50,-30),Vector2(5,5),3,1.2,1.6)
	cluster("log",Vector2(36,-6),Vector2(6,6),2,.6,.75,5.,6.)
	place_real("amber",54.*MAP_SCALE,20.*MAP_SCALE,.18)
