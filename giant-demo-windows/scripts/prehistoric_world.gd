extends "res://scripts/destructible_field.gd"

const Geometry=preload("res://scripts/paleo_mesh.gd")
const Prop=preload("res://scripts/paleo_prop.gd")
signal structure_broken(point:Vector3, mass:float, beneficiary:Node, material:String)
signal structure_feedback(point:Vector3, dir:Vector2, force:float)

var rng:=RandomNumberGenerator.new()
var geometry:=Geometry.new()
var plant_colors:=[Color("587a46"),Color("709351"),Color("3c7661"),Color("8d9a50")]
var interior_trees: Array[Vector3]=[]

func _ready() -> void:
	rng.seed=36591
	ground()
	stream()
	valley_edges()
	period_flora()
	undergrowth()
	var terrain_builder:=geometry
	geometry=Geometry.new()
	bones(Vector3(-1.25,0,0),-.20,1.05)
	var fossil:=geometry.finish()
	geometry=terrain_builder
	footprints(Vector3(5.0,.024,-.9),Vector2(.88,-.46),5)
	var terrain:=MeshInstance3D.new()
	terrain.mesh=geometry.finish()
	add_child(terrain)
	for bounds in [[Vector3(0,-.54,0),Vector3(43,1,30)],[Vector3(-17.4,3,0),Vector3(1,7,26)],[Vector3(17.4,3,0),Vector3(1,7,26)],[Vector3(0,3,-12.5),Vector3(36,7,1)],[Vector3(0,3,12.5),Vector3(36,7,1)]]:
		var wall:=StaticBody3D.new()
		wall.collision_mask=0
		var box:=BoxShape3D.new()
		box.size=bounds[1]
		var collider:=CollisionShape3D.new()
		collider.shape=box
		wall.add_child(collider)
		add_child(wall)
		wall.position=bounds[0]
	place("fruit",-9.65,5.42)
	place("fruit",-12.4,3.7)
	place("cone",-8.40,3.65)
	place("fruit",-13.7,.65)
	place("cone",-6.45,6.38)
	place("cone",-8.2,-1.60)
	place("log",-4.5,.25)
	place("log",-10.0,-6.0)
	place("amber",1.55,4.4)
	place("log",1.85,-5.75)
	place("stone",5.35,6.63)
	place("stone",11.4,-8.4)
	place("amber",13.6,2.7)
	place("bones",11.55,-9.4,1.0,fossil)
	for tree in interior_trees:
		var crown:=Geometry.new()
		cycad(Vector3.ZERO,tree.y,crown)
		place("cycad",tree.x,tree.z,tree.y,crown.finish())
	for spec in fern_specs: place("fern",spec[0].x,spec[0].z,spec[1],spec[2])
	fern_specs.clear()
	for spec in bank_props: place(spec[0],spec[1].x,spec[1].z,spec[2],spec[3])
	bank_props.clear()
	build_crater()

var fern_specs:Array=[]
var bank_props:Array=[]

func place(kind:String,x:float,z:float,s:=1.0,visual:Mesh=null) -> void:
	var prop:=Prop.new()
	add_child(prop)
	prop.setup(kind,Vector3(x,0,z),rng.randf_range(-.66,.66),s,visual)
	prop.shattered.connect(func(item,point,collector): structure_broken.emit(point,item.reward,collector,item.material))
	prop.chipped.connect(func(point,direction,power): structure_feedback.emit(point,direction,power))
	structures.append(prop)

func river_x(z:float) -> float:
	return -4.0+z*.29+1.5*sin(z*.28)

func river_width(z:float) -> float:
	return .78+.26*cos(z*.47)+.10*sin(z*1.1)

func floor_color(x:float,z:float) -> Color:
	var grain:=.5+.5*sin(.25*x-.44*z+1.2*sin(x*.55))
	var turf:=Color("637e5e").lerp(Color("829562"),grain)
	var distance_to_water:=absf(x-river_x(z))
	var dry:=smoothstep(-4.0,7.7,x)*.83
	var dirt:=Color("b2986e").lerp(Color("baa782"),grain)
	var trail:=1.0-smoothstep(.50,2.5,absf(z-(2.3-2.9*sin(x*.16))))
	turf=turf.lerp(dirt,maxf(dry,trail*.71))
	return turf.lerp(Color("aaa273"),(1.0-smoothstep(.65,2.2,distance_to_water))*.70)

func ground() -> void:
	var cell:=1.75
	var rows: Array[PackedVector3Array]=[]
	for zi in 32:
		var row:=PackedVector3Array()
		for xi in 42:
			var x:float=(xi-21)*cell+rng.randf_range(-.38,.38)
			var z:float=(zi-16)*cell+rng.randf_range(-.38,.38)
			row.append(Vector3(x,-.048,z))
		rows.append(row)
	for z in rows.size()-1:
		for x in rows[z].size()-1:
			var a:=rows[z][x]
			var b:=rows[z][x+1]
			var c:=rows[z+1][x+1]
			var d:=rows[z+1][x]
			var center:Vector3=(a+c)*.5
			var tint:=floor_color(center.x,center.z)
			geometry.tri(a,b,c,tint.darkened(rng.randf_range(0,.036)),Vector3.UP)
			geometry.tri(a,c,d,tint.lightened(rng.randf_range(0,.025)),Vector3.UP)
	for i in 280:
		var p:=Vector3(rng.randf_range(-22,22),-.02,rng.randf_range(-17,17))
		var scale_:=rng.randf_range(.035,.14)
		geometry.tri(p,p+Vector3(scale_,0,scale_*.24),p+Vector3(scale_*.30,0,-scale_*.46),floor_color(p.x,p.z).darkened(.17),Vector3.UP)

func stream() -> void:
	var margin:=Color("c1b88c")
	var edge:=Color("86aea0")
	for i in 58:
		var z:=float(i-30)*.70
		var z2:=z+.70
		var x:=river_x(z)
		var x2:=river_x(z2)
		var w:=river_width(z)
		var w2:=river_width(z2)
		for strip in [[1.30,margin],[1.04,edge],[.82,Color("64a49a")],[.47,Color("57988d")]]:
			var width:float=strip[0]
			var tint:Color=strip[1]
			var y:=.004-.022*width
			geometry.quad(Vector3(x-w*width,y,z),Vector3(x+w*width,y,z),Vector3(x2+w2*width,y,z2),Vector3(x2-w2*width,y,z2),tint,Vector3.UP)
		if i%2==0:
			var p:=Vector3(x+rng.randf_range(-.42,.42),.013,z+.1)
			var length:=rng.randf_range(.16,.42)
			geometry.quad(p,p+Vector3(.022,0,0),p+Vector3(.06,0,length),p+Vector3(.047,0,length),Color("99c4ad"),Vector3.UP)
		if i%3==0:
			var p:=Vector3(x+w*1.06*(1 if i%2==0 else -1),-.012,z+.15)
			for j in 3:
				var ext:=rng.randf_range(.06,.17)
				var pebble:=Geometry.new()
				pebble.bulb(Vector3.ZERO,Vector3(ext,.060,ext*.85),Color("858c76"),6,3)
				bank_props.append(["stone",p+Vector3(rng.randf_range(-.25,.25),0,rng.randf_range(-.32,.32)),ext,pebble.finish()])
			for j in 5:
				var base:=p+Vector3(rng.randf_range(-.18,.18),0,rng.randf_range(-.16,.16))
				geometry.leaf(base,base+Vector3(rng.randf_range(-.12,.12),rng.randf_range(.18,.43),rng.randf_range(-.13,.13)),.025,.06,Color("777e43"))

func frond(base:Vector3,angle:float,length:float,lift:float,tint:Color,builder:Geometry=null) -> void:
	if builder==null: builder=geometry
	var ray:=Vector3(cos(angle),0,sin(angle))
	var side:=Vector3(-ray.z,0,ray.x)
	var step:=maxf(length*.022,.011)
	var last:=base
	for j in 6:
		var t:=float(j+1)/6
		var point:=base+ray*length*t+Vector3.UP*(sin(PI*t)*lift+t*lift*.15)
		builder.quad(last-side*step,last+side*step,point+side*step*(1-t),point-side*step*(1-t),tint.lightened(.13),Vector3.UP)
		if j<5:
			var fan:=sin(PI*(t+.08))*length*.22
			for sign_ in [-1.0,1.0]:
				var tip:Vector3=point+side*fan*sign_+ray*length*.23+Vector3.UP*fan*.21
				builder.leaf(point-ray*step,tip,length*.05,.027*length,tint)
		last=point

func fern(at:Vector3,s:float,tint:Color) -> void:
	var offset:=rng.randf_range(-PI,PI)
	for i in 7:
		frond(at,offset+TAU*i/7,s*rng.randf_range(.70,1.08),s*rng.randf_range(.36,.55),tint)
	geometry.tube(at,at+Vector3.UP*(s*.31),s*.048,s*.021,tint.darkened(.17),5)

func cycad(at:Vector3,s:float,builder:Geometry=null) -> void:
	if builder==null: builder=geometry
	var crown:=at+Vector3(.1,1.20,.06)*s
	builder.tube(at,crown,.22*s,.16*s,Color("675f43"),9)
	for j in 5:
		var p:=at.lerp(crown,(j+.65)/6)
		builder.tube(p,p+Vector3.UP*.07*s,.22*s,.17*s,Color("8a7350"),8)
	for i in 8:
		frond(crown,float(i)*TAU/8+.29,1.30*s, .44*s,Color("476f49") if i%3==0 else Color("61804a"),builder)
	for i in 4:
		var angle:=i*1.57
		builder.leaf(crown,crown+Vector3(cos(angle)*.54,.81,sin(angle)*.54)*s,.11*s,.14*s,Color("8d9b53"))

func conifer(at:Vector3,s:float) -> void:
	var end:=at+Vector3(.10,3.87,-.06)*s
	geometry.tube(at,end,.19*s,.06*s,Color("635b45"),8)
	for j in 5:
		var t:=j/5.0
		var base:=at+Vector3.UP*(1.1+2.69*t)*s
		var rad:float=(1.08-.77*t)*s
		for i in 7:
			var a:float=i*TAU/7+.38*j
			var dir:=Vector3(cos(a),0,sin(a))
			var tip:=base+dir*rad+Vector3.UP*(.09+.2*t)*s
			geometry.tube(base,tip,.07*s,.024*s,Color("675f44"),5)
			var off:=Vector3(-dir.z,0,dir.x)*rad*.46
			var peak:=base+Vector3.UP*(.64-.28*t)*s
			var hue:Color=Color("416753").lerp(Color("758d61"),t)
			geometry.tri(peak,tip+off,tip,hue,dir+Vector3.UP)
			geometry.tri(peak,tip,tip-off,hue.darkened(.09),dir+Vector3.UP)
			geometry.tri(base,tip,tip+off,hue.darkened(.18),dir-Vector3.UP)
	geometry.tube(at+Vector3(.075,3.51,-.046)*s,end+Vector3.UP*.16*s,.30*s,0.0,Color("768f66"),7)

func valley_edges() -> void:
	for i in 41:
		var x:=rng.randf_range(-31,30)
		var z:=rng.randf_range(-22,-14)
		var height:=rng.randf_range(1.4,4.9)
		var rock_tint:=Color("768375").lerp(Color("8e8c79"),rng.randf())
		geometry.bulb(Vector3(x,-.60,z),Vector3(rng.randf_range(2.1,5.2),height,rng.randf_range(1.9,3.2)),rock_tint,7,3,rng.randf())
	for i in 35:
		var x:=rng.randf_range(-23,26)
		var z:=rng.randf_range(-18,-12.6)
		conifer(Vector3(x,0,z),rng.randf_range(.68,1.32))
	for i in 14:
		var z:=rng.randf_range(-12.5,14)
		var x:=rng.randf_range(-21,-17.2)
		cycad(Vector3(x,0,z),rng.randf_range(.85,1.55))
	for spec in [[-14.4,-6.7,.93],[-13.7,-8.3,.78],[-16.5,1.0,1.20],[-7.5,-9.4,1.2],[-5.1,-10.5,1.4],[3.0,-9.7,.84],[15.6,-9.0,.86],[15.7,6.9,.70],[-15.2,9.3,.67],[-13.65,2.9,1.05],[-14.3,4.3,.72]]:
		interior_trees.append(Vector3(spec[0],spec[2],spec[1]))
	for i in 11:
		var p:=Vector3(16.5+rng.randf_range(0,1.9),-.15,-13+i*2.1)
		var outcrop:=Geometry.new()
		var extent:=Vector3(rng.randf_range(.7,1.6),rng.randf_range(.35,1.02),rng.randf_range(.6,1.48))
		outcrop.bulb(Vector3.ZERO,extent,Color("8d8a74"),7,3)
		bank_props.append(["stone",p,extent.x,outcrop.finish()])

func undergrowth() -> void:
	for patch in [[-13,7],[-14.4,-3],[-8.8,-4.8],[-4.2,8.3],[-3.1,-6.7],[1.0,.9],[4.6,-7.3],[7.6,4.1],[12.2,6.7],[14.6,-6.2],[-15,2.9],[-12.6,2.8],[-9.8,8.3],[-6.8,1.9]]:
		for j in 4:
			var p:=Vector3(patch[0]+rng.randf_range(-.93,.93),.004,patch[1]+rng.randf_range(-.83,.83))
			var terrain_builder:=geometry
			geometry=Geometry.new()
			var plant_size:=rng.randf_range(.28,.68)
			fern(Vector3.ZERO,plant_size,plant_colors[rng.randi_range(0,3)])
			var mesh:=geometry.finish()
			geometry=terrain_builder
			fern_specs.append([p,plant_size,mesh])
	# Fallen needles and fan-shaped ginkgo leaves put the smaller fighter in
	# scale, particularly before the player reaches the larger tree ferns.
	for j in 84:
		var patch:=Vector3(-13.25,0,3.45) if j%2==0 else Vector3(-7.5,0,.87)
		var base:=patch+Vector3(rng.randfn(0.,1.50),.016,rng.randfn(0.,1.22))
		var angle:=rng.randf()*TAU
		var dir:=Vector3(cos(angle),0,sin(angle))
		var side:=Vector3(-dir.z,0,dir.x)
		var length:=rng.randf_range(.09,.23)
		var mid:=base+dir*length
		var green:=Color("9a9958") if j%3!=0 else Color("a28555")
		geometry.tri(base,mid+side*length*.57,mid+dir*length*.06,green,Vector3.UP)
		geometry.tri(base,mid,mid-side*length*.62,green.darkened(.12),Vector3.UP)
	for i in 160:
		var p:=Vector3(rng.randf_range(-17,18),.006,rng.randf_range(-12,12))
		if absf(river_x(p.z)-p.x)<river_width(p.z)*1.1: continue
		var tint:=floor_color(p.x,p.z).darkened(.19)
		for j in 4:
			var angle:=rng.randf_range(0,TAU)
			var u:=Vector3(cos(angle),0,sin(angle))
			var dist:=rng.randf_range(.055,.17)
			geometry.leaf(p+u*.035,p+u*dist+Vector3.UP*dist,.022,.021,tint)

func bones(origin:Vector3,yaw:float,k:float) -> void:
	var orientation:=Basis(Vector3.UP,yaw)
	var ivory:=Color("dad0ac")
	for i in 7:
		var p:Vector3=origin+orientation*Vector3(i*.43*k,.08*k,.10*sin(.6*i)*k)
		geometry.bulb(p,Vector3(.21,.15,.22)*k,ivory.darkened(.12),6,3)
		if i==6: break
		for flank in [-1.,1.]:
			var mid:Vector3=p+orientation*Vector3(.08,.42,flank*(.47-.023*i))*k
			var end:Vector3=p+orientation*Vector3(.16,.90-.06*i,flank*(.55-.025*i))*k
			var tip:Vector3=end+orientation*Vector3(.13,.09,-flank*.10)*k
			geometry.tube(p,mid,.086*k,.071*k,ivory,6)
			geometry.tube(mid,end,.071*k,.052*k,ivory,6)
			geometry.tube(end,tip,.052*k,.013*k,ivory,6)

func footprints(start:Vector3,axis:Vector2,count:int) -> void:
	var track:=Vector3(axis.x,0,axis.y).normalized()
	var cross_axis:=Vector3(-track.z,0,track.x)
	for i in count:
		var p:=start+track*.91*i+cross_axis*(.22 if i%2==0 else -.22)
		var tint:=floor_color(p.x,p.z).darkened(.22)
		for toe in [-1.,0.,1.]:
			var dir:Vector3=(track+cross_axis*toe*.60).normalized()
			var side:=Vector3(-dir.z,0,dir.x)*.066
			geometry.tri(p-side,p+side,p+dir*(.34 if toe==0 else .29),tint,Vector3.UP)


func contact_structure(body:Node,point:Vector3,dir:Vector2,speed:float,source_mass:float,beneficiary:Node,kind:String) -> bool:
	if not body is Prop or body.broken or speed<=.01 or not is_instance_valid(beneficiary): return false
	var power:float=beneficiary.combat_power()
	if kind in ["rock","swing_body","shatter"]:
		power=10.0*pow(maxf(.01,source_mass)/100.,.48)*(1.+4.*clampf(speed/6.8,0.,1.))
	return body.touch(power,point,dir,beneficiary,kind)


func reset_structures() -> void:
	clear_hover()
	for prop in structures: prop.reset()

func step_structures(dt:float) -> void:
	for prop in structures: prop.tick(dt)


# --- Period flora and the prologue crater ----------------------------------
# Mesozoic plants only: horsetails on wet banks, tree ferns and ginkgo behind
# the conifers, and a smoking volcano on the horizon. All of it is scenery in
# the static valley mesh, outside the fighting floor or under knee height.

func horsetail(at:Vector3,s:float) -> void:
	for i in 9:
		var lean:=Vector3(rng.randf_range(-.12,.12),1.,rng.randf_range(-.12,.12)).normalized()
		var base:=at+Vector3(rng.randf_range(-.16,.16),0,rng.randf_range(-.16,.16))*s
		var height:=rng.randf_range(.45,.95)*s
		var segments:=5
		for j in segments:
			var a:=base+lean*height*float(j)/segments
			var b:=base+lean*height*float(j+1)/segments
			geometry.tube(a,b,.020*s,.017*s,Color("5f8a3f").lightened(.04*j),5)
			# Dark nodes and whorls of needle leaves at every joint.
			geometry.tube(b-lean*.012*s,b+lean*.012*s,.024*s,.024*s,Color("2f3b22"),5)
			if j>0 and j<segments-1:
				for k in 6:
					var angle:=TAU*k/6.+j
					var tip:=b+Vector3(cos(angle),-.35,sin(angle))*.13*s
					geometry.tube(b,tip,.006*s,.002*s,Color("6f9748"),3)
		geometry.tube(base+lean*height,base+lean*(height+.07*s),.022*s,.0,Color("7a6a3c"),5)

func tree_fern(at:Vector3,s:float) -> void:
	var crown:=at+Vector3(rng.randf_range(-.2,.2),2.6,rng.randf_range(-.2,.2))*s
	geometry.tube(at,crown,.17*s,.12*s,Color("4a3b2a"),8)
	for j in 7:
		var p:=at.lerp(crown,(j+.5)/7.)
		geometry.tube(p,p+Vector3.UP*.06*s,.19*s,.15*s,Color("5c4630"),8)
	for i in 11:
		frond(crown,i*TAU/11.+rng.randf()*.2,1.5*s,.18*s,Color("3f7448") if i%2 else Color("538a4f"))

func ginkgo(at:Vector3,s:float) -> void:
	var top:=at+Vector3(0,3.4,0)*s
	geometry.tube(at,top,.2*s,.08*s,Color("5d5240"),8)
	for i in 6:
		var start:=at.lerp(top,.35+.1*i)
		var angle:=i*2.4+rng.randf()
		var tip:=start+Vector3(cos(angle)*1.1,.6,sin(angle)*1.1)*s*(1.-.08*i)
		geometry.tube(start,tip,.07*s,.03*s,Color("5d5240"),5)
		# Fan-shaped leaves in loose clusters along each branch.
		for k in 9:
			var at_leaf:=start.lerp(tip,.3+.08*k)+Vector3(rng.randf_range(-.25,.25),rng.randf_range(-.1,.2),rng.randf_range(-.25,.25))*s
			var dir:=Vector3(rng.randf_range(-1,1),.3,rng.randf_range(-1,1)).normalized()
			var side:=Vector3(-dir.z,0,dir.x)*.13*s
			var hue:=Color("8fae4c").lerp(Color("c9b84a"),rng.randf()*.45)
			geometry.tri(at_leaf,at_leaf+dir*.2*s+side,at_leaf+dir*.2*s-side,hue,Vector3.UP)
			geometry.tri(at_leaf+dir*.2*s+side,at_leaf+dir*.24*s,at_leaf+dir*.2*s-side,hue.darkened(.1),Vector3.UP)

func volcano(at:Vector3,s:float) -> void:
	geometry.bulb(at,Vector3(9.,5.5,6.)*s,Color("5b5450"),10,4)
	geometry.tube(at+Vector3.UP*4.4*s,at+Vector3.UP*7.4*s,4.3*s,1.3*s,Color("4c4642"),10)
	geometry.tube(at+Vector3.UP*7.3*s,at+Vector3.UP*7.45*s,1.25*s,.9*s,Color("c8542a"),10)
	for i in 4:
		var puff:=at+Vector3(i*.9,8.3+i*1.5,-i*.5)*s
		geometry.bulb(puff,Vector3(1.4+i*.5,.9+i*.3,1.2+i*.4)*s,Color("9a9690").lightened(.06*i),7,3,i)

func period_flora() -> void:
	# Scenery draws from its own seed so interactive props keep their places.
	var kept:=rng.state
	rng.seed=90417
	volcano(Vector3(-6.,-.5,-31.),1.)
	for i in 9:
		tree_fern(Vector3(rng.randf_range(-22,22),0,rng.randf_range(-17.5,-13.2)),rng.randf_range(.85,1.25))
	for i in 5:
		ginkgo(Vector3(rng.randf_range(-24,24),0,rng.randf_range(-21,-16.5)),rng.randf_range(.9,1.3))
	# Horsetails crowd the wet banks of the stream, away from the crossing.
	for i in 26:
		var z:=rng.randf_range(-11.,11.5)
		var side:=-1. if i%2==0 else 1.
		var x:=river_x(z)+side*(river_width(z)+rng.randf_range(.15,.6))
		if absf(z-.4)<1.6: continue
		horsetail(Vector3(x,0,z),rng.randf_range(.75,1.2))
	rng.state=kept

var crater:Node3D

func build_crater() -> void:
	var kept:=rng.state
	var builder:=Geometry.new()
	var scorch:=Color("3b3229")
	for i in 18:
		var a:=TAU*i/18.
		var b:=TAU*(i+1)/18.
		var r1:=1.9+.25*sin(i*2.1)
		var r2:=1.9+.25*sin((i+1)*2.1)
		builder.tri(Vector3(0,.012,0),Vector3(cos(a)*r1,.012,sin(a)*r1),Vector3(cos(b)*r2,.012,sin(b)*r2),scorch.lightened(.04*(i%3)),Vector3.UP)
		# A raised rim of thrown-up earth.
		builder.quad(Vector3(cos(a)*r1,.012,sin(a)*r1),Vector3(cos(b)*r2,.012,sin(b)*r2),Vector3(cos(b)*(r2+.5),.0,sin(b)*(r2+.5)),Vector3(cos(a)*(r1+.5),.0,sin(a)*(r1+.5)),Color("6d5a3e"),Vector3.UP)
		builder.quad(Vector3(cos(a)*r1,.012,sin(a)*r1),Vector3(cos(b)*r2,.012,sin(b)*r2),Vector3(cos(b)*r2*1.04,.16,sin(b)*r2*1.04),Vector3(cos(a)*r1*1.04,.16,sin(a)*r1*1.04),Color("57472f"),Vector3.UP)
	# Embedded alien crystal stubs glow faintly in the scorch.
	for i in 7:
		var a:=rng.randf()*TAU
		var r:=rng.randf_range(.2,1.4)
		var base:=Vector3(cos(a)*r,0,sin(a)*r)
		builder.tube(base,base+Vector3(rng.randf_range(-.1,.1),rng.randf_range(.18,.42),rng.randf_range(-.1,.1)),.07,.0,Color("7fd8ee"),4)
	rng.state=kept
	crater=MeshInstance3D.new()
	crater.mesh=builder.finish()
	add_child(crater)
	crater.hide()

func show_crater(at:Vector3, visible_now:bool) -> void:
	if crater==null: return
	crater.position=Vector3(at.x,0,at.z)
	crater.visible=visible_now
