extends Node3D
# 도시 데모의 연기·먼지·불꽃. 충돌하지 않는 입자를 MultiMesh 두 묶음으로 그린다.
# 무너지는 건물 먼지, 미사일 꼬리 연기, 폭발 불꽃, 기관총 예광탄이 모두 여기서 나온다.

const LIMIT:=900
var lit:=MultiMesh.new()
var glow:=MultiMesh.new()
var puffs:Array[Dictionary]=[]
var rng:=RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed=9133
	var ball:=SphereMesh.new()
	ball.radial_segments=6
	ball.rings=3
	ball.radius=.5
	ball.height=1.
	var soft:=StandardMaterial3D.new()
	soft.vertex_color_use_as_albedo=true
	soft.roughness=1.
	var hot:=StandardMaterial3D.new()
	hot.vertex_color_use_as_albedo=true
	hot.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for pair in [[lit,soft],[glow,hot]]:
		var mm:MultiMesh=pair[0]
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=ball
		mm.instance_count=LIMIT
		mm.visible_instance_count=0
		var node:=MultiMeshInstance3D.new()
		node.multimesh=mm
		node.material_override=pair[1]
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)

func clear() -> void:
	puffs.clear()
	lit.visible_instance_count=0
	glow.visible_instance_count=0

func _add(at:Vector3,velocity:Vector3,size:float,grow:float,life:float,color:Color,hot:=false,lift:=0.,drag:=1.6) -> void:
	if puffs.size()>=LIMIT: puffs.pop_front()
	puffs.append({"p":at,"v":velocity,"s":size,"g":grow,"t":0.,"life":life,"c":color,"hot":hot,"lift":lift,"drag":drag})

func dust(at:Vector3,dir:Vector2,strength:float,color:=Color("a39d91")) -> void:
	var n:=clampi(roundi(4+strength*9.),4,26)
	for i in n:
		var spread:=Vector2.RIGHT.rotated(rng.randf()*TAU)*rng.randf_range(.2,1.)
		var v:=Vector3(spread.x+dir.x*.6,rng.randf_range(.1,.9),spread.y+dir.y*.6)*strength*1.4
		var tint:=color.lerp(Color("7d776d"),rng.randf()*.5)
		_add(at+Vector3(spread.x,rng.randf()*.4,spread.y)*.25*strength,v,.12*strength+.05,.55*strength+.1,rng.randf_range(1.,2.2),tint,false,.05,2.2)

func smoke(at:Vector3,size:float,color:=Color("5b5856")) -> void:
	_add(at,Vector3(rng.randf_range(-.1,.1),.15,rng.randf_range(-.1,.1)),size,size*1.4,rng.randf_range(.9,1.5),color,false,.25,1.)

func explosion(at:Vector3,size:float) -> void:
	for i in clampi(roundi(size*14.),6,22):
		var d:=Vector3(rng.randf_range(-1,1),rng.randf_range(-.2,1),rng.randf_range(-1,1)).normalized()
		_add(at+d*size*.15,d*size*rng.randf_range(1.,3.),size*.35,size*.9,rng.randf_range(.22,.42),Color("ffb347").lerp(Color("ff5a1f"),rng.randf()),true,0.,4.)
	for i in clampi(roundi(size*10.),4,16):
		var d:=Vector3(rng.randf_range(-1,1),rng.randf_range(0,1),rng.randf_range(-1,1)).normalized()
		_add(at+d*size*.2,d*size*rng.randf_range(.5,1.4),size*.4,size*1.3,rng.randf_range(1.,2.),Color("4a4644").lerp(Color("7a746c"),rng.randf()),false,.3,2.)

func spark(at:Vector3,velocity:Vector3,size:=.03,color:=Color("ffe9a0"),life:=.12) -> void:
	_add(at,velocity,size,0.,life,color,true,0.,0.)

func tracer(from:Vector3,to:Vector3) -> void:
	var path:=to-from
	for i in 4:
		spark(from.lerp(to,rng.randf()),path.normalized()*.5,.022,Color("fff1b0"),.08)

func step(dt:float) -> void:
	var lit_n:=0
	var glow_n:=0
	for n in range(puffs.size()-1,-1,-1):
		var p:Dictionary=puffs[n]
		p.t+=dt
		if p.t>=p.life:
			puffs.remove_at(n)
			continue
		var v:Vector3=p.v
		v*=maxf(0.,1.-p.drag*dt)
		v.y+=p.lift*dt
		p.v=v
		p.p+=v*dt
		if p.p.y<0.: p.p.y=0.
	for p in puffs:
		var u:float=p.t/p.life
		var size:float=(p.s+p.g*u)*(1.-u*u if p.hot else 1.-u*u*u)
		var pose:=Transform3D(Basis.from_scale(Vector3.ONE*maxf(.001,size)),p.p)
		var c:Color=p.c
		if p.hot:
			if glow_n>=LIMIT: continue
			glow.set_instance_transform(glow_n,pose)
			glow.set_instance_color(glow_n,c)
			glow_n+=1
		else:
			if lit_n>=LIMIT: continue
			lit.set_instance_transform(lit_n,pose)
			lit.set_instance_color(lit_n,c)
			lit_n+=1
	lit.visible_instance_count=lit_n
	glow.visible_instance_count=glow_n
