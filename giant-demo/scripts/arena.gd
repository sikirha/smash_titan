extends "res://scripts/destructible_field.gd"

const Structure := preload("res://scripts/structure.gd")
signal structure_broken(point:Vector3, mass:float, beneficiary:Node, material:String)
signal structure_feedback(point:Vector3, dir:Vector2, force:float)
var brush := SurfaceTool.new()
var rng := RandomNumberGenerator.new()
var sand := Color("a18e70")
var stone := Color("b39d79")
var teal := Color("467c70")
var brick := Color("a87855")
var pillars: Array[Structure] = []
var huts: Array[Structure] = []
var houses: Array[Structure] = []
var palette := StandardMaterial3D.new()

func _ready() -> void:
	rng.seed=10358
	brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ground()
	_processional_road()
	
	_pyramid(Vector3(1,-.3,-25),7.0,4.8)
	
	palette.vertex_color_use_as_albedo=true
	palette.vertex_color_is_srgb=true
	palette.roughness=1.0
	palette.cull_mode=BaseMaterial3D.CULL_DISABLED
	_finish_surface(self)
	_destructible_column(Vector3(-6,0,-2),2.45)
	_destructible_column(Vector3(6,0,2),1.45)
	for pos in [Vector3(-7.3,0,4.3),Vector3(6.9,0,-3.8),Vector3(8.8,0,-4.6)]:
		_adobe_house(pos)
	_temple(Vector3(-4.5,0,-4.7),false)
	_temple(Vector3(6.2,0,5.4),true)
	_new_surface()
	_pyramid(Vector3.ZERO,14.3,9.6)
	_register_structure(Vector3(-15,-.3,-16),Vector3(14.3,9.6,14.3),1200.,"대피라미드")
	_wall()
	_scenery()
	for spec in [[-11,-10.7,3.9],[-4,-11,3.45],[11,-11,2.4],[-16,7.6,1.3]]:
		_destructible_column(Vector3(spec[0],0,spec[1]),spec[2])
	_collide(Vector3(0,-.53,0),Vector3(42,1,30))
	_collide(Vector3(0,2,-12.5),Vector3(36,5,1))
	_collide(Vector3(0,2,12.5),Vector3(36,5,1))
	_collide(Vector3(-17.5,2,0),Vector3(1,5,26))
	_collide(Vector3(17.5,2,0),Vector3(1,5,26))

func _finish_surface(parent:Node3D) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh=brush.commit()
	mesh.material_override=palette
	parent.add_child(mesh)
	return mesh

func _new_surface() -> void:
	brush=SurfaceTool.new()
	brush.begin(Mesh.PRIMITIVE_TRIANGLES)

func _register_structure(pos:Vector3, size_box:Vector3, weight:float, title:String) -> Structure:
	var prop:=Structure.new()
	add_child(prop)
	var mesh:=MeshInstance3D.new()
	mesh.mesh=brush.commit()
	mesh.material_override=palette
	prop.setup(pos,size_box,weight,mesh)
	prop.display_name=title
	prop.set_meta("material","wood" if title=="야자나무" else "mineral")
	prop.collapsed.connect(_structure_collapsed)
	prop.struck.connect(func(point,dir,force): structure_feedback.emit(point,dir,force))
	structures.append(prop)
	return prop

func _structure_collapsed(prop:Structure, point:Vector3, recipient:Node) -> void:
	structure_broken.emit(point,prop.mass,recipient,prop.get_meta("material","mineral"))

func _destructible_column(pos:Vector3,h:float) -> void:
	_new_surface()
	_pillar(Vector3.ZERO,h,false)
	pillars.append(_register_structure(pos,Vector3(1.4,h,1.4),46.0 if h>2.0 else 29.0,"사암 기둥"))

func _adobe_house(spawn: Vector3) -> void:
	_new_surface()
	var pos:=Vector3.ZERO
	_slab(pos,Vector2(1.16,.96),Vector2(1.05,.89),.73,brick)
	_slab(pos+Vector3.UP*.73,Vector2(1.32,1.05),Vector2(1.25,1),.13,stone)
	_slab(pos+Vector3(-.12,0,.475),Vector2(.27,.06),Vector2(.23,.06),.50,Color("574e3d"))
	_slab(pos+Vector3(.29,.44,.45),Vector2(.18,.055),Vector2(.17,.055),.16,Color("685944"))
	for x in [-.36,0,.36]:
		_slab(pos+Vector3(x,.68,.47),Vector2(.09,.18),Vector2(.09,.18),.08,Color("745c40"))
	huts.append(_register_structure(spawn,Vector3(1.16,.86,.96),18.0,"흙벽돌 오두막"))

func _temple(pos:Vector3, tall:bool) -> void:
	_new_surface()
	var width:=1.96 if tall else 1.70
	var depth:=1.65 if tall else 1.48
	var wall:=2.18 if tall else 1.85
	var base_size:=Vector2(width,depth)
	var ashlar:=Color("c09b71") if tall else Color("ae895f")
	_slab(Vector3.ZERO,base_size,base_size*.96,.18,stone)
	_slab(Vector3.UP*.18,base_size*.94,base_size*.88,wall,ashlar)
	# A recessed door, painted lintel and block courses give the building a
	# readable scale even when seen from above and tilted against the ground.
	for side in [-1,1]:
		var z:float=side*depth*.462
		_slab(Vector3(0,.18,z),Vector2(.58,.075),Vector2(.54,.075),1.16,Color("584635"))
		for x in [-.36,.36]:
			_slab(Vector3(x,.17,z),Vector2(.13,.15),Vector2(.13,.15),1.29,stone)
		_slab(Vector3(0,1.42,z),Vector2(.93,.17),Vector2(.91,.17),.15,teal)
	for level in 4:
		var y:=.40+.36*level
		for side in [-1,1]:
			var x:float=side*width*(.47-.03*(y-.18)/wall)
			_slab(Vector3(x,y,0),Vector2(.022,depth*.89),Vector2(.022,depth*.89),.026,ashlar.darkened(.25))
	var y:=wall+.18
	_slab(Vector3.UP*y,base_size*.94,base_size,.15,teal)
	_slab(Vector3.UP*(y+.15),base_size*1.04,base_size*1.07,.16,stone)
	_slab(Vector3.UP*(y+.31),base_size*.89,base_size*.75,.18,ashlar.lightened(.05))
	houses.append(_register_structure(pos,Vector3(width,y+.49,depth),115.0 if tall else 95.0,"석조 신전"))

func contact_structure(body:Node,point:Vector3,dir:Vector2,speed:float,source_mass:float,beneficiary:Node,kind:String) -> bool:
	if not body is Structure or body.broken: return false
	body.strike(point,dir,speed,source_mass,beneficiary,kind)
	return true

func step_structures(dt:float) -> void:
	for prop in structures: prop.advance(dt,structures)

func reset_structures() -> void:
	clear_hover()
	for prop in structures: prop.reset()

func _collide(pos: Vector3,size_box: Vector3) -> StaticBody3D:
	var body:=StaticBody3D.new()
	body.collision_layer=1
	body.collision_mask=0
	var col:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=size_box
	col.shape=shape
	body.add_child(col)
	add_child(body)
	body.position=pos
	return body

func _tri(a:Vector3,b:Vector3,c:Vector3,col:Color,normal_hint:Vector3) -> void:
	var n:Vector3=(c-a).cross(b-a).normalized()
	if n.dot(normal_hint)<0:
		var temp:=b
		b=c
		c=temp
		n=-n
	for p in [a,b,c]:
		brush.set_color(col)
		brush.set_normal(n)
		brush.add_vertex(p)

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color,out:Vector3) -> void:
	_tri(a,b,c,col,out)
	_tri(a,c,d,col,out)

func _tint(col:Color,v:float) -> Color:
	return col.lightened(v) if v>=0 else col.darkened(-v)

func _ground() -> void:
	# Low contrast facets retain a clear silhouette for the two fighters.
	var cell:=2.2
	var points:Array=[]
	for j in 39:
		var row:=PackedVector3Array()
		for i in 53:
			var x:float=(i-26)*cell+rng.randf_range(-.57,.57)
			var z:float=(j-19)*cell+rng.randf_range(-.57,.57)
			row.append(Vector3(x,-.043,z))
		points.append(row)
	for j in 38:
		for i in 52:
			var a:Vector3=points[j][i]
			var b:Vector3=points[j][i+1]
			var c:Vector3=points[j+1][i+1]
			var d:Vector3=points[j+1][i]
			var base:=_tint(sand,.052*sin(.27*a.x+.19*a.z))
			_tri(a,b,c,_tint(base,rng.randf_range(-.045,.06)),Vector3.UP)
			_tri(c,d,a,_tint(base,rng.randf_range(-.045,.06)),Vector3.UP)
	for i in 240:
		var p:=Vector3(rng.randf_range(-25,25),-.014,rng.randf_range(-17,17))
		var s:=rng.randf_range(.035,.11)
		_tri(p,p+Vector3(s*2,0,-s*.5),p+Vector3(s*.7,0,s),_tint(sand,-.14),Vector3.UP)

func _slab(pos:Vector3,bottom:Vector2,top:Vector2,h:float,col:Color) -> void:
	var lower:=PackedVector3Array()
	var upper:=PackedVector3Array()
	var corner:=[Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]
	for v:Vector2 in corner:
		lower.append(pos+Vector3(v.x*bottom.x/2,0,v.y*bottom.y/2))
		upper.append(pos+Vector3(v.x*top.x/2,h,v.y*top.y/2))
	for i in 4:
		var j:=(i+1)%4
		_quad(lower[i],lower[j],upper[j],upper[i],_tint(col,-.024*(i%2)),(lower[i]+lower[j])/2-pos)
	_quad(upper[0],upper[1],upper[2],upper[3],col,Vector3.UP)

func _processional_road() -> void:
	# Sand-worn avenue and scattered stone markers make scale and heading visible.
	for j in range(-9,10):
		for i in range(-2,3):
			if rng.randf()<.15: continue
			var x:float=i*1.12+(j%2)*.52
			var z:float=j*.98
			var p:=Vector3(x,-.034,z)
			var width:=rng.randf_range(.88,1.04)
			_slab(p,Vector2(width,.88),Vector2(width-.05,.84),.038,_tint(Color("ad9e81"),rng.randf_range(-.045,.08)))
	# Low boundary inlays are visible well before the collision boundary.
	for i in range(-8,9):
		for z in [-11.85,11.85]:
			_slab(Vector3(i*1.98,-.02,z),Vector2(1.87,.20),Vector2(1.85,.17),.07,Color("9d8769"))
	for j in range(-5,6):
		for x in [-16.85,16.85]:
			_slab(Vector3(x,-.02,j*2.0),Vector2(.21,1.82),Vector2(.17,1.75),.07,Color("9d8769"))

func _pyramid(pos:Vector3,width:float,height:float) -> void:
	var steps:=9
	for i in steps:
		var level:=float(i)/steps
		var w:=width*(1-level)
		var h:=height/steps
		var cap:=width*(1-(float(i)+.63)/steps)
		var base:=pos+Vector3.UP*h*i
		var tint:=_tint(Color("c49e64"),rng.randf_range(-.055,.09))
		if i==steps-1:
			_slab(base,Vector2(w,w),Vector2(.12,.12),h*1.3,Color("d7b66b"))
		else:
			_slab(base,Vector2(w,w),Vector2(cap,cap),h*.87,tint)
			_slab(base+Vector3.UP*h*.87,Vector2(cap,cap),Vector2(cap-.05,cap-.05),h*.13,tint.darkened(.08))
		# Block seams follow the battered face, keeping the steps readable from afar.
		for j in range(1,maxi(1,roundi(w/1.45))):
			var x:float=-w*.46+float(j)*1.35
			if x>cap*.48: continue
			var a:=Vector3(x,.04,w*.5+.008)
			var b:=Vector3(x,h*.78,lerpf(w,cap,.90)*.5+.008)
			_quad(base+a,base+a+Vector3.RIGHT*.024,base+b+Vector3.RIGHT*.024,base+b,tint.darkened(.21),Vector3.BACK)
	if width>10:
		var entry:=pos+Vector3(0,.30,width*.49)
		_slab(entry,Vector2(2.8,1.8),Vector2(2.48,1.5),1.75,stone)
		_slab(entry+Vector3(0,0,1.03),Vector2(1.2,.1),Vector2(1.13,.1),1.32,Color("594b3a"))
		for k in 4:
			_slab(entry+Vector3(0,-.32,1.02+k*.31),Vector2(2.4,.36),Vector2(2.4,.36),.54-k*.12,stone)

func _column(pos:Vector3,rad_a:float,rad_b:float,h:float,facets:int,col:Color) -> void:
	for i in facets:
		var a:=TAU*i/facets
		var b:=TAU*(i+1)/facets
		var pa:=Vector3(cos(a),0,sin(a))
		var pb:=Vector3(cos(b),0,sin(b))
		var ta:=pos+pa*rad_b+Vector3.UP*h
		var tb:=pos+pb*rad_b+Vector3.UP*h
		_quad(pos+pa*rad_a,pos+pb*rad_a,tb,ta,_tint(col,-.022*(i%3)),pa+pb)
		_tri(pos+Vector3.UP*h,ta,tb,col,Vector3.UP)

func _pillar(p:Vector3,h:float,solid:bool) -> void:
	_slab(p,Vector2(1.54,1.54),Vector2(1.40,1.40),.22,stone.darkened(.1))
	_column(p+Vector3.UP*.22,.76,.68,.19,8,Color("b69b73"))
	_column(p+Vector3.UP*.41,.65,.54,h-.64,10,stone)
	for i in range(1,4):
		var y:float=.41+(h-.64)*float(i)/4
		var rad:float=lerpf(.65,.54,float(i)/4)+.008
		_column(p+Vector3.UP*y,rad,rad,.035,10,Color("947d62"))
	_column(p+Vector3.UP*(h-.45),.58,.62,.11,10,teal)
	_column(p+Vector3.UP*(h-.34),.63,.72,.18,10,stone)
	_slab(p+Vector3.UP*(h-.16),Vector2(1.43,1.43),Vector2(1.39,1.39),.16,stone.lightened(.1))
	if solid: _collide(p+Vector3.UP*h*.5,Vector3(1.33,h,1.33))

func _wall() -> void:
	for i in range(-9,9):
		var p:=Vector3(i*1.72,0,-12.55)
		if p.x>4.0 and p.x<8.0: continue
		_new_surface()
		var count:=1 if absf(p.x)<3.0 or rng.randf()<.18 else 2
		for level in count:
			var dx:float=.13 if level==1 else 0
			_slab(Vector3(dx,level*.51,0),Vector2(1.69,.82),Vector2(1.62,.72),.50,_tint(stone,rng.randf_range(-.07,.09)))

		_register_structure(p,Vector3(1.69,count*.51,.82),33.*count,"사암 성벽")

func _palm(pos:Vector3,h:float) -> void:
	var tip:=pos
	var lean:=Vector3(rng.randf_range(-.4,.4),0,rng.randf_range(-.4,.4))
	for i in 7:
		tip=pos+Vector3.UP*h*i/7.0+lean*pow(float(i)/7,1.7)
		var r:=h*(.050-.014*i/7.0)
		_column(tip,r,r*.90,h/6.7,6,_tint(brick,-.05*(i%3)))
	tip+=Vector3.UP*h/7
	var leaf_colors:=[Color("50816a"),Color("678f68"),Color("3d6b5d")]
	for i in 10:
		var angle:=i*TAU/10+rng.randf_range(-.14,.14)
		var dir:=Vector3(cos(angle),0,sin(angle))
		var side:=Vector3(-dir.z,0,dir.x)
		var rad:=h*rng.randf_range(.54,.72)
		var mid:=tip+dir*rad*.53+Vector3.UP*rad*.19
		var end:=tip+dir*rad-Vector3.UP*rad*.22
		var col:Color=leaf_colors[i%3]
		_tri(tip,mid+side*.18*h/4,mid+Vector3.UP*.06,col,Vector3.UP)
		_tri(tip,mid+Vector3.UP*.06,mid-side*.18*h/4,col.lightened(.09),Vector3.UP)
		_tri(mid+side*.18*h/4,end,mid+Vector3.UP*.06,col,Vector3.UP)
		_tri(mid-side*.18*h/4,mid+Vector3.UP*.06,end,col.lightened(.09),Vector3.UP)
		for j in range(1,6):
			var t:=j/6.0
			var core:=tip.lerp(end,t)+Vector3.UP*sin(t*PI)*rad*.30
			for d in [-1,1]:
				_tri(core,core+dir*rad*.18+side*d*(1.0-t*.75)*h*.11-Vector3.UP*rad*.07,core+dir*rad*.17,col,Vector3.UP)

func _scenery() -> void:
	for spec in [[-16,-10,3.9],[-18,-7,3.2],[-17,7,3.1],[13,-15,4.1],[15,-14,3.1],[18,5,2.8],[-9,-15,3.3],[-22,0,3.9]]:
		_new_surface()
		_palm(Vector3.ZERO,spec[2])
		_register_structure(Vector3(spec[0],0,spec[1]),Vector3(.75,spec[2],.75),32.,"야자나무")
	for i in 68:
		var p:=Vector3(rng.randf_range(-26,26),-.04,rng.randf_range(-19,19))
		if absf(p.x)<15 and absf(p.z)<10: continue
		var w:=rng.randf_range(.2,.93)
		var h:=rng.randf_range(.14,.42)*w
		_new_surface()
		_column(Vector3.ZERO,w,w*.64,h,5,_tint(Color("a49477"),rng.randf_range(-.05,.12)))
		_register_structure(p,Vector3(2*w,h,2*w),maxf(.5,w*w*9.),"돌")
