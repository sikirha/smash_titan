extends Node3D
# The practice ground: a village square ringed by breakable houses. BrawlMatch only
# needs ground(), limit(), collide() and smash() from it; other eras can supply
# their own node with the same four.

const Prop := preload("res://scripts/brawl/brawl_prop.gd")
const KIT := "res://assets/village/"
const STOREY := 3.12
const LIMIT := 88.
const DEBRIS_MAX := 420

const VEIL_CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tinted = 0.0;
uniform float bumpy = 0.0;
uniform float rough = 0.9;
uniform vec3 hero = vec3(0.0);
uniform float body = 8.0;
varying vec3 w;
float bayer(vec2 frag) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	ivec2 q = ivec2(mod(floor(frag), 4.0));
	return (float(m[q.y * 4 + q.x]) + 0.5) / 16.0;
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = CAMERA_POSITION_WORLD;
	vec3 line = hero - c;
	float t = dot(w - c, line) / dot(line, line);
	if (!IN_SHADOW_PASS && t > 0.0 && t < 0.97) {
		float hole = body * mix(1.25, 0.85, t);
		// A quarter of the dots stays, so the wall is still there to see.
		if (bayer(FRAGCOORD.xy) > max(0.22, smoothstep(hole * 0.65, hole * 1.1, distance(w, c + line * t)))) discard;
	}
	ALBEDO = texture(skin, UV).rgb * tint.rgb * mix(vec3(1.0), COLOR.rgb, tinted);
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), texture(bumps, UV).rgb, bumpy);
	ROUGHNESS = rough;
}
"""

var arena
var veils := []                 # materials that open up around the giant
var veil_shader:Shader
var houses := []                # {at, yaw, half, h, hp, max, floors, parts, fall, dir, down}
var pieces := {}                # piece -> {mm, xf[]}
var debris:MultiMesh
var chunks := []                # {pos, vel, basis, spin, size, slot, rest}
var debris_next := 0
var kit := {}
var materials := {}
var rng := RandomNumberGenerator.new()
var dust_pool := []
var dust_next := 0
var rock_mesh:Mesh
var sun:DirectionalLight3D

func build() -> void:
	rng.seed=2412
	kit=JSON.parse_string(FileAccess.get_file_as_string(KIT+"kit.json"))
	_sky()
	_ground()
	var spots:=[[-30.,-26.,.2,2],[-12.,-36.,0.,1],[9.,-38.,.05,2],[30.,-30.,-.35,1],[42.,-10.,1.5,2],[44.,12.,1.62,1],[-44.,-6.,1.6,1],[-43.,16.,1.45,2],[-28.,36.,-.3,1],[28.,38.,.35,1],[-58.,-32.,.8,2],[60.,-34.,-.7,2],[-20.,-60.,.1,2],[22.,-62.,-.1,2],[64.,30.,1.2,1],[-66.,36.,1.9,1],[2.,-78.,0.,2]]
	for s in spots: _house(Vector2(s[0],s[1]),s[2],s[3])
	# Rooftops beyond the fighting ground, for scale.
	for i in 46:
		var a:=TAU*i/46.+rng.randf()*.08
		var far:=rng.randf_range(104.,205.)
		if sin(a)>.45 and far<130.: far+=40.
		_house(Vector2(cos(a),sin(a))*far,rng.randf()*PI,rng.randi_range(1,2))
	_trees()
	_hills()
	for p in pieces:
		var mm:MultiMesh=pieces[p].mm
		mm.instance_count=pieces[p].xf.size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,pieces[p].xf[i])
			mm.set_instance_color(i,pieces[p].colors[i])
	_debris()
	for i in 14: _make_dust()

func _sky() -> void:
	var env:=Environment.new()
	var sky:=Sky.new()
	var mat:=ProceduralSkyMaterial.new()
	mat.sky_top_color=Color("#3f78b5")
	mat.sky_horizon_color=Color("#d6cbb4")
	mat.ground_horizon_color=Color("#d9ccb2")
	mat.ground_bottom_color=Color("#8a8069")
	mat.sky_curve=.12
	mat.sun_angle_max=18.
	sky.sky_material=mat
	env.background_mode=Environment.BG_SKY
	env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy=.36
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.fog_enabled=true
	env.fog_light_color=Color("#7f97a6")
	env.fog_density=.0012
	env.fog_sky_affect=0.
	var holder:=WorldEnvironment.new()
	holder.environment=env
	add_child(holder)
	sun=DirectionalLight3D.new()
	sun.rotation=Vector3(-.72,-.75,0)
	sun.light_color=Color("#ffe6bd")
	sun.light_energy=.88
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=190.
	sun.directional_shadow_split_1=.12
	sun.shadow_bias=.06
	sun.shadow_normal_bias=2.
	add_child(sun)

func _ground() -> void:
	var mesh:=PlaneMesh.new()
	mesh.size=Vector2(1600,1600)
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	var mat:=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code="""
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
varying vec3 w;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = w.xz;
	float big = noise(p * 0.05) * 0.6 + noise(p * 0.17) * 0.4;
	float fine = noise(p * 1.3) * 0.5 + noise(p * 4.1) * 0.5;
	fine = mix(fine, 0.5, clamp(-VERTEX.z / 160.0, 0.0, 1.0));
	vec3 grass = mix(vec3(0.20, 0.27, 0.10), vec3(0.38, 0.40, 0.17), big) * (0.75 + 0.5 * fine);
	vec3 dirt = mix(vec3(0.46, 0.37, 0.25), vec3(0.60, 0.50, 0.36), fine) * (0.85 + 0.3 * big);
	float r = length(p);
	float road = min(abs(p.x + sin(p.y * 0.04) * 6.0), abs(p.y - 4.0 + sin(p.x * 0.03) * 8.0));
	float bare = 1.0 - smoothstep(25.0, 34.0, r + (big - 0.5) * 16.0);
	bare = max(bare, 1.0 - smoothstep(3.0, 6.5, road + (big - 0.5) * 4.0));
	ALBEDO = mix(grass, dirt, bare);
	ROUGHNESS = 1.0;
}
"""
	node.material_override=mat
	add_child(node)

func _material(name:String) -> Material:
	if materials.has(name): return materials[name]
	var info:Dictionary=kit.materials.get(name,{})
	var c:Array=info.get("color",[1,1,1,1])
	var look:={"tint":Color(c[0],c[1],c[2]),"tinted":1. if name in ["MI_Plaster","MI_RoundTiles"] else 0.}
	if info.get("albedo",false): look.skin=load(KIT+"mat_"+name+"_albedo.res")
	if info.get("normal",false):
		look.bumps=load(KIT+"mat_"+name+"_normal.res")
		look.bumpy=1.
	if name=="MI_WindowGlass":
		look.tint=Color(.1,.13,.16)
		look.rough=.1
	var mat:=_veil(look)
	materials[name]=mat
	return mat

func kit_mesh(piece:String) -> Mesh:
	var mesh:Mesh=load(KIT+piece+".res").duplicate()
	for s in mesh.get_surface_count(): mesh.surface_set_material(s,_material(mesh.surface_get_name(s)))
	return mesh

func _add(house:Dictionary,piece:String,xf:Transform3D,color:=Color.WHITE) -> void:
	if not pieces.has(piece):
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=kit_mesh(piece)
		var node:=MultiMeshInstance3D.new()
		node.multimesh=mm
		if not (piece.begins_with("Wall") or piece.begins_with("Roof")): node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		pieces[piece]={"mm":mm,"xf":[],"colors":[]}
	house.parts.append([piece,pieces[piece].xf.size()])
	pieces[piece].xf.append(Transform3D(Basis(Vector3.UP,house.yaw),Vector3(house.at.x,0,house.at.y))*xf)
	pieces[piece].colors.append(color)

func _house(at:Vector2,yaw:float,floors:int) -> void:
	var nx:=3
	var nz:=4 if rng.randf()<.6 else 3
	var w:=nx*2.
	var l:=nz*2.
	var top:=floors*STOREY
	var hp:=1.7 if floors==1 else 2.8
	var house:={"at":at,"yaw":yaw,"half":Vector2(w,l)*.5,"h":top+3.4,"hp":hp,"max":hp,"parts":[],"fall":-1.,"dir":Vector2.RIGHT,"down":false,"floors":floors}
	var plaster:Color=[Color("#fff4dc"),Color("#f0dcbc"),Color("#e8e2d4"),Color("#f3d9b8")][rng.randi()%4]
	var tiles:Color=[Color("#c4684a"),Color("#a85a44"),Color("#8e6a58"),Color("#7d8794")][rng.randi()%4]
	var door:=rng.randi()%4
	for side in 4:
		var normal:Vector3=[Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD][side]
		var count:=nz if side<2 else nx
		var depth:=(w if side<2 else l)*.5
		var face:=Basis(Vector3.UP,atan2(normal.x,normal.z))
		for f in floors:
			for k in count:
				var o:=normal*(depth-.1)+face.x*((k+.5)*2.-count)+Vector3.UP*f*STOREY
				var xf:=Transform3D(face,o)
				if side==door and f==0 and k==count/2:
					_add(house,"Wall_Plaster_Door_Flat",xf,plaster)
					_add(house,"Door_1_Flat",xf)
				elif (k+f+side)%2==0:
					_add(house,"Wall_Plaster_Window_Wide_Flat" if f==0 else "Wall_Plaster_Window_Thin_Round",xf,plaster)
					_add(house,"Window_Wide_Flat1" if f==0 else "Window_Thin_Round1",xf)
					if f==0: _add(house,"WindowShutters_Wide_Flat_Open",xf)
				else: _add(house,"Wall_Plaster_Straight_Base" if f==0 else "Wall_Plaster_WoodGrid",xf,plaster)
			_add(house,"Corner_Exterior_Wood",Transform3D(Basis(),normal*depth+face.x*(l if side<2 else w)*.5+Vector3.UP*f*STOREY))
	var roof:="Roof_RoundTiles_6x%d" % (8 if nz==4 else 6)
	var box:Dictionary=kit.pieces[roof]
	var centre:=Vector3(float(box.pos[0])+float(box.size[0])*.5,0,float(box.pos[2])+float(box.size[2])*.5)
	_add(house,roof,Transform3D(Basis(),Vector3.UP*top-centre),tiles)
	for e in [-1.,1.]: _add(house,"Roof_Front_Brick6",Transform3D(Basis(Vector3.UP,0. if e>0. else PI),Vector3(0,top,e*(l*.5-.1))),plaster)
	if rng.randf()<.7: _add(house,"Prop_Chimney2",Transform3D(Basis(),Vector3(1.4,top+.3,rng.randf_range(-2.,2.))))
	houses.append(house)

func _trees() -> void:
	var trunk:=CylinderMesh.new()
	trunk.top_radius=.16
	trunk.bottom_radius=.30
	trunk.height=3.
	trunk.radial_segments=7
	trunk.material=_veil({"tint":Color("#5c4632"),"rough":1.})
	var crown:=SphereMesh.new()
	crown.radius=1.
	crown.height=2.
	crown.radial_segments=10
	crown.rings=6
	crown.material=_veil({"tinted":1.,"rough":1.})
	var stems:=[]
	var tops:=[]
	for i in 210:
		var a:=rng.randf()*TAU
		var d:=rng.randf_range(72.,300.)
		var at:=Vector3(cos(a)*d,0,sin(a)*d)
		var clear:=true
		for h in houses:
			if h.at.distance_to(Vector2(at.x,at.z))<8.: clear=false
		if not clear: continue
		var s:=rng.randf_range(.9,1.9)
		stems.append(Transform3D(Basis().scaled(Vector3.ONE*s),at+Vector3.UP*1.5*s))
		for k in 3:
			var r:=rng.randf_range(1.3,1.9)*s
			var off:=Vector3(rng.randf_range(-.8,.8),2.9+k*.8,rng.randf_range(-.8,.8))*s
			tops.append([Transform3D(Basis().scaled(Vector3(r,r*.85,r)),at+off),Color("#4a6a2c").lerp(Color("#7d8a35"),rng.randf())])
	for set_ in [[trunk,stems,false],[crown,tops,true]]:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=set_[2]
		mm.mesh=set_[0]
		mm.instance_count=set_[1].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,set_[1][i][0] if set_[2] else set_[1][i])
			if set_[2]: mm.set_instance_color(i,set_[1][i][1])
		var node:=MultiMeshInstance3D.new()
		node.multimesh=mm
		add_child(node)

func _hills() -> void:
	var mesh:=SphereMesh.new()
	mesh.radius=1.
	mesh.height=2.
	mesh.radial_segments=24
	mesh.rings=8
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("#41563f")
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.metallic_specular=0.
	mat.roughness=1.
	mesh.material=mat
	for i in 16:
		var a:=TAU*i/16.+rng.randf()*.2
		var d:=rng.randf_range(520.,680.)
		var hill:=MeshInstance3D.new()
		hill.mesh=mesh
		hill.scale=Vector3(rng.randf_range(130.,210.),rng.randf_range(35.,95.),rng.randf_range(110.,180.))
		hill.position=Vector3(cos(a)*d,-8.,sin(a)*d)
		hill.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hill)

func _debris() -> void:
	var box:=BoxMesh.new()
	box.size=Vector3.ONE
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=1.
	box.material=mat
	debris=MultiMesh.new()
	debris.transform_format=MultiMesh.TRANSFORM_3D
	debris.use_colors=true
	debris.mesh=box
	debris.instance_count=DEBRIS_MAX
	for i in DEBRIS_MAX: debris.set_instance_transform(i,Transform3D(Basis().scaled(Vector3.ZERO),Vector3.ZERO))
	var node:=MultiMeshInstance3D.new()
	node.multimesh=debris
	node.custom_aabb=AABB(Vector3(-150,-5,-150),Vector3(300,120,300))
	add_child(node)

func _make_dust() -> void:
	var p:=CPUParticles3D.new()
	p.emitting=false
	p.one_shot=true
	p.explosiveness=.92
	p.amount=26
	p.lifetime=1.3
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo=true
	var soft:=GradientTexture2D.new()
	soft.fill=GradientTexture2D.FILL_RADIAL
	soft.fill_from=Vector2(.5,.5)
	soft.fill_to=Vector2(.5,.02)
	var g:=Gradient.new()
	g.set_color(0,Color(1,1,1,.75))
	g.set_color(1,Color(1,1,1,0))
	soft.gradient=g
	mat.albedo_texture=soft
	quad.material=mat
	p.mesh=quad
	p.direction=Vector3.UP
	p.spread=80.
	p.gravity=Vector3(0,-1.5,0)
	p.damping_min=2.
	p.damping_max=5.
	var ramp:=Gradient.new()
	ramp.set_color(0,Color(1,1,1,.75))
	ramp.set_color(1,Color(1,1,1,0))
	p.color_ramp=ramp
	var curve:=Curve.new()
	curve.add_point(Vector2(0,.35))
	curve.add_point(Vector2(1,1.))
	p.scale_amount_curve=curve
	add_child(p)
	dust_pool.append(p)

func dust(at:Vector3,size:float,color:=Color("#c9b48e")) -> void:
	if dust_pool.is_empty(): return
	var p:CPUParticles3D=dust_pool[dust_next]
	dust_next=(dust_next+1)%dust_pool.size()
	p.position=at
	p.color=color
	p.scale_amount_min=size*.5
	p.scale_amount_max=size*1.1
	p.initial_velocity_min=size*.8
	p.initial_velocity_max=size*2.4
	p.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius=size*.35
	p.restart()

# --- the four questions a fight asks ---------------------------------------------------------------

func ground(_at:Vector3) -> float:
	return 0.

# Houses and trees between the eye and the giant open up around it.
func watch(hero) -> void:
	for m in veils:
		m.set_shader_parameter("hero",hero.position+Vector3.UP*.5*hero.h)
		m.set_shader_parameter("body",hero.h)

func _veil(info:Dictionary) -> ShaderMaterial:
	if veil_shader==null:
		veil_shader=Shader.new()
		veil_shader.code=VEIL_CODE
	var m:=ShaderMaterial.new()
	m.shader=veil_shader
	for k in info: m.set_shader_parameter(k,info[k])
	veils.append(m)
	return m

func limit(f) -> void:
	var flat:=Vector2(f.position.x,f.position.z)
	if flat.length()>LIMIT:
		flat=flat.normalized()*LIMIT
		f.position.x=flat.x
		f.position.z=flat.y

func collide(f,_force:float) -> Vector2:
	limit(f)
	var push:=Vector2.ZERO
	for house in houses:
		if house.down or house.fall>=0.: continue
		var off:Vector2=(f.at()-house.at)
		if off.length()>14.+f.radius(): continue
		var local:Vector2=off.rotated(house.yaw)
		var near:=local.clamp(-house.half,house.half)
		var gap:Vector2=local-near
		var r:float=f.radius()
		if gap.length()>=r: continue
		# A leg this big does not notice a cottage.
		if f.h>house.h*2.2:
			_collapse(house,f.vel.normalized() if f.vel.length()>.1 else f.facing,f)
			continue
		if f.lift>house.h*.7: continue
		if f.state=="thrown" or (f.state=="hurt" and f.vel.length()>1.2*f.h):
			if damage(house,1.*pow(f.h/f.ref_height,2.),f.vel.normalized(),f): continue
		var n:=gap.normalized()
		if f.charged and f.vel.normalized().dot(-n.rotated(-house.yaw))>.6:
			# Shoulder first into the wall: the run goes into the house.
			var run:float=f.rush
			f.spend_rush()
			if damage(house,(.7+.8*run)*pow(f.h/f.ref_height,2.),f.vel.normalized(),f): continue
		var depth:=r-gap.length()
		if gap.length()<.001:
			var rim:Vector2=house.half-local.abs()
			if rim.x<rim.y:
				n=Vector2(signf(local.x),0)
				depth=rim.x+r
			else:
				n=Vector2(0,signf(local.y))
				depth=rim.y+r
		n=n.rotated(-house.yaw)
		f.position.x+=n.x*depth
		f.position.z+=n.y*depth
		push=n
	return push

func smash(at:Vector3,r:float,power:float,dir:Vector2,who) -> bool:
	for house in houses:
		if house.down or house.fall>=0. or house.at.length()>LIMIT+12.: continue
		var local:Vector2=(Vector2(at.x,at.z)-house.at).rotated(house.yaw)
		if (local-local.clamp(-house.half,house.half)).length()>r or at.y>house.h+r: continue
		damage(house,power,dir,who)
		return true
	return false

func damage(house:Dictionary,power:float,dir:Vector2,who) -> bool:
	house.hp-=power
	var at:=Vector3(house.at.x,house.h*.4,house.at.y)
	if house.hp<=0.:
		_collapse(house,dir,who)
		return true
	if power>.1:
		dust(at-Vector3(dir.x,0,dir.y)*house.half.x,2.2)
		_throw_chunks(house,3,dir,.5)
		arena.note("crack",house_mark(house),.6,at)
	return false

var mark:=Mark.new()
class Mark extends RefCounted:
	var h:=8.
	var position:=Vector3.ZERO

func house_mark(house:Dictionary) -> Mark:
	mark.position=Vector3(house.at.x,0,house.at.y)
	return mark

func _collapse(house:Dictionary,dir:Vector2,who) -> void:
	if house.fall>=0. or house.down: return
	house.fall=0.
	house.dir=dir if dir.length()>.1 else Vector2.RIGHT
	var at:=Vector3(house.at.x,1.,house.at.y)
	arena.note("crumble",house_mark(house),float(house.floors),at)
	for i in 3: dust(at+Vector3(rng.randf_range(-3,3),rng.randf_range(0,3),rng.randf_range(-3,3)),7.)
	_throw_chunks(house,26,house.dir,1.)
	# Pantry and masonry spill out.
	for i in rng.randi_range(2,3): spawn_food(at+Vector3(rng.randf_range(-2.5,2.5),2.,rng.randf_range(-2.5,2.5)),true)
	spawn_rock(at+Vector3(rng.randf_range(-2.,2.),2.5,rng.randf_range(-2.,2.)),rng.randf_range(.8,1.25),true)
	if who!=null and "title" in who: arena.tally["houses_"+who.title]=arena.tally.get("houses_"+who.title,0)+1

func _throw_chunks(house:Dictionary,count:int,dir:Vector2,force:float) -> void:
	for i in count:
		var local:=Vector3(rng.randf_range(-1,1)*house.half.x,rng.randf_range(.5,house.h*.8),rng.randf_range(-1,1)*house.half.y)
		var pos:=Basis(Vector3.UP,house.yaw)*local+Vector3(house.at.x,0,house.at.y)
		var kind:=rng.randf()
		var color:Color=Color("#e6d8bb") if kind<.4 else (Color("#6d4f35") if kind<.7 else Color("#b0583c"))
		var size:=Vector3(rng.randf_range(.4,1.5),rng.randf_range(.2,.5),rng.randf_range(.3,1.)) if kind<.4 or kind>.7 else Vector3(rng.randf_range(1.2,2.8),.26,.26)
		var chunk:={"pos":pos,"vel":Vector3(dir.x*rng.randf_range(1,8),rng.randf_range(2,9),dir.y*rng.randf_range(1,8))*force+Vector3(rng.randf_range(-3,3),0,rng.randf_range(-3,3)),"basis":Basis.from_euler(Vector3(rng.randf()*TAU,rng.randf()*TAU,0)),"spin":Vector3(rng.randf_range(-6,6),rng.randf_range(-6,6),rng.randf_range(-6,6)),"size":size,"slot":debris_next}
		for c in chunks:
			if c.slot==debris_next:
				chunks.erase(c)
				break
		debris.set_instance_color(debris_next,color)
		debris_next=(debris_next+1)%DEBRIS_MAX
		chunks.append(chunk)

func step(dt:float) -> void:
	for c in chunks:
		c.vel.y-=22.*dt
		c.pos+=c.vel*dt
		var len_:float=c.spin.length()
		if len_>.1: c.basis=Basis(c.spin/len_,len_*dt)*c.basis
		if c.pos.y<c.size.y*.5:
			c.pos.y=c.size.y*.5
			c.vel=Vector3(c.vel.x*.45,absf(c.vel.y)*.2,c.vel.z*.45)
			c.spin*=.35
			if c.vel.length()<.7: c.done=true
		debris.set_instance_transform(c.slot,Transform3D(c.basis.scaled_local(c.size),c.pos))
	chunks=chunks.filter(func(c): return not c.has("done"))
	for house in houses:
		if house.fall<0. or house.down: continue
		house.fall+=dt
		var k:float=clampf(house.fall/.75,0.,1.)
		var base:=Vector3(house.at.x,0,house.at.y)
		var axis:=Vector3(house.dir.y,0,-house.dir.x)
		var wreck:=Transform3D(Basis(axis,k*k*.55)*Basis.from_scale(Vector3(1.+.12*k,maxf(.02,1.-k*k),1.+.12*k)),base+Vector3.DOWN*k*.4)*Transform3D(Basis(),-base)
		for part in house.parts:
			var store:Dictionary=pieces[part[0]]
			store.mm.set_instance_transform(part[1],wreck*store.xf[part[1]] if k<1. else Transform3D(Basis().scaled(Vector3.ZERO),Vector3.ZERO))
		if k>=1.: house.down=true

func restore() -> void:
	for house in houses:
		if house.fall<0. and house.hp==house.max: continue
		house.fall=-1.
		house.down=false
		house.hp=house.max
		for part in house.parts:
			var store:Dictionary=pieces[part[0]]
			store.mm.set_instance_transform(part[1],store.xf[part[1]])
	chunks.clear()
	for i in DEBRIS_MAX: debris.set_instance_transform(i,Transform3D(Basis().scaled(Vector3.ZERO),Vector3.ZERO))

# --- things to pick up --------------------------------------------------------------------------------

func spawn_rock(at:Vector3,r:float,loose:=false) -> void:
	if rock_mesh==null: rock_mesh=_rock()
	var p:=Prop.new()
	p.r=r
	p.mass=14.*pow(r,3.)
	p.position=Vector3(at.x,maxf(at.y,r),at.z)
	var mi:=MeshInstance3D.new()
	mi.mesh=rock_mesh
	mi.scale=Vector3.ONE*r
	p.add_child(mi)
	add_child(p)
	arena.add_prop(p)
	if loose: p.kick(Vector2(rng.randf_range(-4,4),rng.randf_range(-4,4)),5.)

func spawn_food(at:Vector3,loose:=false) -> void:
	var p:=Prop.new()
	p.r=.55
	p.mass=2.
	p.food=12.
	p.position=Vector3(at.x,maxf(at.y,p.r),at.z)
	var ball:=SphereMesh.new()
	ball.radius=.62
	ball.height=.95
	ball.radial_segments=16
	ball.rings=8
	var skin:=StandardMaterial3D.new()
	skin.albedo_color=Color("#e08a2c")
	skin.roughness=.6
	skin.emission_enabled=true
	skin.emission=Color("#5a2c06")
	ball.material=skin
	var stem:=CylinderMesh.new()
	stem.top_radius=.07
	stem.bottom_radius=.12
	stem.height=.35
	var green:=StandardMaterial3D.new()
	green.albedo_color=Color("#4e7a30")
	stem.material=green
	for part in [[ball,Vector3.ZERO],[stem,Vector3.UP*.55]]:
		var mi:=MeshInstance3D.new()
		mi.mesh=part[0]
		mi.position=part[1]
		p.add_child(mi)
	add_child(p)
	arena.add_prop(p)
	if loose: p.kick(Vector2(rng.randf_range(-5,5),rng.randf_range(-5,5)),7.)

# A piece of a giant in its own colour. `weight` in the fighters' units.
func spawn_flesh(at:Vector3,weight:float,dir:Vector2,who) -> void:
	var p:=Prop.new()
	p.flesh=weight
	p.mass=weight
	p.r=.28*pow(weight,1./3.)
	p.position=at
	var ball:=SphereMesh.new()
	ball.radius=p.r
	ball.height=p.r*1.5
	ball.radial_segments=9
	ball.rings=5
	var tint:Color=who.get_meta("tint",Color("#d98a72"))
	var skin:=StandardMaterial3D.new()
	skin.albedo_color=tint
	skin.roughness=.55
	skin.emission_enabled=true
	skin.emission=tint*.35
	ball.material=skin
	var mi:=MeshInstance3D.new()
	mi.mesh=ball
	p.add_child(mi)
	add_child(p)
	arena.add_prop(p)
	p.kick(dir.rotated(rng.randf_range(-.9,.9))*rng.randf_range(.25,.7)*who.h,rng.randf_range(.5,.9)*who.h)
	# Never more than a floor full of them.
	var pieces:Array=arena.props.filter(func(o): return o.flesh>0. and not o.gone)
	if pieces.size()>36: pieces[0].gone=true

func _rock() -> Mesh:
	var ball:=SphereMesh.new()
	ball.radius=1.
	ball.height=2.
	ball.radial_segments=9
	ball.rings=6
	var arr:=ball.get_mesh_arrays()
	var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		var v:=verts[i]
		var n:=sin(v.x*5.1+1.)*cos(v.y*4.3)*sin(v.z*4.7+2.)
		verts[i]=v*(1.+.16*n)*Vector3(1.05,.86,1.)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in arr[Mesh.ARRAY_INDEX]: st.add_vertex(verts[i])
	st.generate_normals()
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("#77716a")
	mat.roughness=1.
	st.set_material(mat)
	return st.commit()
