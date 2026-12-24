extends "res://scripts/brawl/dojo_world.gd"
# The Jurassic forest at true size, in metres. The crash site is the origin and the
# things around it grow with distance: someone h metres tall finds food, rivals and
# breakable things of the right size about 14 h from the crater. Trees stand
# everywhere, so the same trunk is a cliff at 7 cm and a stick at 4 m.

const Plants := preload("res://scripts/prehistoric_world.gd")
const Geo := preload("res://scripts/paleo_mesh.gd")
const Morsel := preload("res://scripts/jurassic/morsel.gd")
const EDGE := 128.
const SPREAD := 14.             # distance from the crater per metre of body
const CELL := 5.
const SECTORS := 8

const LEAF_CODE := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform vec3 hero = vec3(0.0);
uniform float body = 0.1;
uniform float sway = 1.0;
varying vec3 w;
float bayer(vec2 frag) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	ivec2 q = ivec2(mod(floor(frag), 4.0));
	return (float(m[q.y * 4 + q.x]) + 0.5) / 16.0;
}
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float high = max(VERTEX.y, 0.0);
	VERTEX.xz += vec2(sin(TIME * 1.1 + at.x * 1.7), cos(TIME * 0.9 + at.z * 1.3)) * high * high * 0.012 * sway;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// Whatever hangs between the eye and the giant opens up like a tunnel.
	vec3 c = CAMERA_POSITION_WORLD;
	vec3 line = hero - c;
	float t = dot(w - c, line) / dot(line, line);
	if (!IN_SHADOW_PASS && t > 0.0 && t < 0.97) {
		float off = distance(w, c + line * t);
		float hole = body * mix(2.6, 0.75, t);
		if (bayer(FRAGCOORD.xy) > smoothstep(hole * 0.65, hole * 1.1, off)) discard;
	}
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = tint;
	BACKLIGHT = tint * 0.35;
	ROUGHNESS = 1.0;
}
"""

var stage                       # Jurassic
var plants                      # prehistoric_world.gd, used as a mesh library
var leaf_mat:ShaderMaterial
var stone_mat:ShaderMaterial
var things := []                # breakable or solid: {kind,at,h,r,hp,max,store,i,xf,fall,dir,down,worth,material,special,tint,soft,tough}
var cells := {}
var stores := {}                # name -> {mesh, xf[], colors[], mms[]}
var falling := []
var spits := []
var meshes := {}
var glow_mesh:Mesh
var larder := []                # food of a fresh run
var building := true
var near_ground:ShaderMaterial

func build() -> void:
	rng.seed=150_000
	plants=Plants.new()
	plants.rng.seed=77
	leaf_mat=ShaderMaterial.new()
	leaf_mat.shader=Shader.new()
	leaf_mat.shader.code=LEAF_CODE
	stone_mat=leaf_mat.duplicate()
	stone_mat.set_shader_parameter("sway",0.)
	_sky()
	_ground()
	_library()
	_grow_trees()
	_grow_rings()
	_undergrowth()
	_crater()
	_horizon()
	_commit()
	_debris()
	for i in 16: _make_dust()
	# Puffs from the size of a berry to the size of a hill.
	for p in dust_pool: p.mesh.material.billboard_keep_scale=true
	plants.free()
	building=false

func _exit_tree() -> void:
	if is_instance_valid(plants): plants.free()

func _sky() -> void:
	super._sky()
	sun.light_color=Color("#ffe2b0")
	sun.light_energy=1.05
	sun.rotation=Vector3(-.82,-.62,0)
	for n in get_children():
		if n is WorldEnvironment:
			var sky:ProceduralSkyMaterial=n.environment.sky.sky_material
			sky.sky_top_color=Color("#4f9ec4")
			sky.sky_horizon_color=Color("#f1dfb4")
			sky.ground_horizon_color=Color("#cbbf92")
			n.environment.ambient_light_energy=.85
			n.environment.fog_light_color=Color("#a9bfa8")
			n.environment.fog_density=.0022

func _ground() -> void:
	var mesh:=PlaneMesh.new()
	mesh.size=Vector2(1600,1600)
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	near_ground=ShaderMaterial.new()
	near_ground.shader=Shader.new()
	near_ground.shader.code="""
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform float body = 0.1;
varying vec3 w;
float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 91.7); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = w.xz;
	float far = -VERTEX.z;
	float big = noise(p * 0.06) * 0.6 + noise(p * 0.31) * 0.4;
	float mid = noise(p * 1.7);
	// Grain at the size of the walker, so the ground reads at 7 cm and at 4 m.
	float g = 2.2 / body;
	float step_ = exp2(floor(log2(g)));
	float mixk = fract(log2(g));
	float fine = mix(noise(p * step_), noise(p * step_ * 2.0), mixk);
	fine = mix(fine, 0.5, clamp(far / (body * 60.0), 0.0, 1.0));
	vec3 moss = mix(vec3(0.17, 0.28, 0.10), vec3(0.35, 0.42, 0.15), big);
	vec3 soil = mix(vec3(0.36, 0.25, 0.15), vec3(0.52, 0.40, 0.25), mid);
	float r = length(p);
	float bare = smoothstep(0.50, 0.68, noise(p * 0.45 + 7.0) * 0.6 + mid * 0.4);
	bare = max(bare, 1.0 - smoothstep(0.35, 0.95, r + (mid - 0.5) * 0.3));
	vec3 c = mix(moss, soil, bare) * (0.72 + 0.56 * fine);
	c *= mix(0.45, 1.0, smoothstep(0.05, 0.55, r));
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
"""
	node.material_override=near_ground
	add_child(node)

# --- meshes, one body height tall ------------------------------------------------------------

func _make(name:String,f:Callable) -> void:
	var g:=Geo.new()
	plants.geometry=g
	f.call(g)
	var m:Mesh=g.finish()
	# Normalise: feet on the ground, 1 tall.
	var box:=m.get_aabb()
	var arr:=m.surface_get_arrays(0)
	var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var k:=1./box.end.y
	for i in v.size(): v[i]*=k
	arr[Mesh.ARRAY_VERTEX]=v
	var out:=ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	stores[name]={"mesh":out,"xf":[],"colors":[],"mms":[],"solid":false}

func _library() -> void:
	_make("conifer",func(_g): plants.conifer(Vector3.ZERO,1.))
	_make("ginkgo",func(_g): plants.ginkgo(Vector3.ZERO,1.))
	_make("treefern",func(_g): plants.tree_fern(Vector3.ZERO,1.))
	_make("horsetail",func(_g): plants.horsetail(Vector3.ZERO,1.))
	_make("cycad",func(g): plants.cycad(Vector3.ZERO,1.,g))
	_make("fern",func(g):
		for i in 9: plants.frond(Vector3.ZERO,TAU*i/9.+.2*(i%2),.5+.12*(i%3),.75+.1*(i%2),Color("4c8a48") if i%2 else Color("6b9c4c"),g))
	_make("grass",func(g):
		for i in 7:
			var a:=TAU*i/7.
			var lean:=Vector3(cos(a),0,sin(a))
			g.leaf(lean*.08,lean*(.30+.08*(i%3))+Vector3.UP*(.7+.3*((i*5)%7)/6.),.045,.05,Color("7da04a") if i%2 else Color("5c8a3e")))
	_make("clover",func(g):
		for i in 4:
			var a:=TAU*i/4.+.4
			var tip:=Vector3(cos(a)*.35,.8+.05*i,sin(a)*.35)
			g.tube(Vector3.ZERO,tip,.025,.018,Color("7d9a4c"),4)
			for k in 3: g.leaf(tip,tip+Vector3(cos(a+k*2.1),.15,sin(a+k*2.1))*.32,.14,.03,Color("5f9a50").lightened(.06*k)))
	_make("boulder",func(g):
		g.bulb(Vector3(0,.46,0),Vector3(.62,.52,.55),Color("8d8a7c"),9,5,.3)
		g.bulb(Vector3(.36,.2,.2),Vector3(.32,.26,.30),Color("7c7a70"),7,4,.9))
	_make("log",func(g):
		# A fallen trunk lying along x.
		g.tube(Vector3(-1.9,.5,0),Vector3(1.9,.46,.1),.50,.42,Color("6d5638"),10)
		g.tube(Vector3(.6,.7,0),Vector3(1.0,1.,.5),.12,.07,Color("5d4a30"),6)
		g.tube(Vector3(-1.92,.5,0),Vector3(-1.86,.5,0),.40,.40,Color("c4a274"),10))
	_make("mound",func(g):
		# Termite mound: stacked mud chimneys.
		g.tube(Vector3.ZERO,Vector3(0,.95,0),.34,.10,Color("a8774a"),9)
		g.tube(Vector3(.22,0,.08),Vector3(.16,.62,.05),.20,.07,Color("97683f"),7)
		g.tube(Vector3(-.2,0,-.1),Vector3(-.15,.48,-.05),.20,.08,Color("b48455"),7)
		g.bulb(Vector3(0,.95,0),Vector3(.10,.06,.10),Color("a8774a"),7,3))
	_make("mushroom",func(g):
		g.tube(Vector3.ZERO,Vector3(.02,.7,0),.13,.10,Color("e8dcc0"),8)
		g.bulb(Vector3(.02,.74,0),Vector3(.44,.27,.44),Color("c8553d"),10,5)
		for i in 5: g.bulb(Vector3(cos(i*1.3)*.28,.90-.02*(i%2),sin(i*1.3)*.28),Vector3(.06,.04,.06),Color("f4e6cf"),5,3))
	_make("nest",func(g):
		for i in 14:
			var a:=TAU*i/14.
			var p:=Vector3(cos(a)*1.4,.3,sin(a)*1.4)
			var d:=Vector3(-sin(a),.1*(i%3-1),cos(a))
			g.tube(p-d*.5,p+d*.5,.17,.13,Color("7a6242").lightened(.05*(i%3)),6)
		for i in 5: g.bulb(Vector3(cos(i*1.25)*.62,.5,sin(i*1.25)*.62),Vector3(.32,.5,.32),Color("efe3c4") if i%2 else Color("d9cfb2"),8,6))
	for name in ["boulder","log","mound","nest"]: stores[name].solid=true

# --- planting ---------------------------------------------------------------------------------

func mass_at(height:float) -> float:
	return pow(height/.1,2.5)

func free_spot(at:Vector2,gap:float) -> bool:
	for t in near(at,gap+3.):
		if not t.soft and t.at.distance_to(at)<gap+t.r: return false
	return true

func near(at:Vector2,reach:float) -> Array:
	var out:=[]
	var a:=Vector2i(((at-Vector2(reach,reach))/CELL).floor())
	var b:=Vector2i(((at+Vector2(reach,reach))/CELL).floor())
	for x in range(a.x,b.x+1):
		for y in range(a.y,b.y+1):
			var c=cells.get(Vector2i(x,y))
			if c!=null: out.append_array(c)
	return out

func plant(kind:String,at:Vector2,height:float,info:={}) -> Dictionary:
	var store:Dictionary=stores[kind]
	var yaw:=rng.randf()*TAU
	var xf:=Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(1.,1.,1.)*height),Vector3(at.x,0,at.y))
	var thing:={"kind":kind,"at":at,"h":height,"r":0.,"hp":1.5,"max":1.5,"store":store,"i":store.xf.size(),"xf":xf,"fall":-1.,"dir":Vector2.RIGHT,"down":false,"worth":0.,"material":"wood","special":0.,"tint":Color("#7a9a4c"),"soft":false,"tough":height}
	thing.merge(info,true)
	store.xf.append(xf)
	store.colors.append(Color(1,1,1).darkened(rng.randf()*.22))
	things.append(thing)
	var c:=Vector2i((at/CELL).floor())
	if not cells.has(c): cells[c]=[]
	cells[c].append(thing)
	return thing

# Leaves only: no collision, no rules, just green.
func decorate(kind:String,at:Vector2,height:float,wide:=1.) -> void:
	var store:Dictionary=stores[kind]
	store.xf.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(wide,1.,wide)*height),Vector3(at.x,0,at.y)))
	store.colors.append(Color(1,1,1).darkened(rng.randf()*.25))

func ring_point(low:float,high:float) -> Vector2:
	return Vector2.from_angle(rng.randf()*TAU)*sqrt(lerpf(low*low,high*high,rng.randf()))

func _grow_trees() -> void:
	var tries:=0
	var count:=0
	while count<330 and tries<4000:
		tries+=1
		var at:=ring_point(2.4,EDGE+70.) if count>26 else ring_point(2.4,22.)
		# A clear lane for the falling star and for the first look around.
		if absf(Vector2(-.16,-1).angle_to(at))<.24 and at.length()<44. or at.distance_to(Vector2(.6,3.))<2.2: continue
		if not free_spot(at,2.2 if at.length()<30. else 4.2): continue
		var k:=rng.randf()
		count+=1
		var bark:=Color("#6b5a40")
		if k<.52:
			var h:=rng.randf_range(9.,18.)
			plant("conifer",at,h,{"r":.05*h,"tough":h*.34,"worth":.10*mass_at(h*.26),"tint":bark,"hp":2.2,"max":2.2,"tree":true})
		elif k<.74:
			var h:=rng.randf_range(7.,11.)
			plant("ginkgo",at,h,{"r":.052*h,"tough":h*.34,"worth":.10*mass_at(h*.26),"tint":Color("#a9b04a"),"tree":true})
		else:
			var h:=rng.randf_range(2.6,5.)
			plant("treefern",at,h,{"r":.06*h,"tough":h*.5,"worth":.09*mass_at(h*.42),"tint":Color("#4d8a4a"),"tree":true})

# Rings of breakable things and food, each sized for the giant who gets that far.
func _grow_rings() -> void:
	var s:=.055
	while s<4.6:
		var inner:=maxf(.75,SPREAD*s*.86)
		var outer:=maxf(1.1,SPREAD*s*1.10)
		var m:=mass_at(s)
		for i in 9: _morsel_for(ring_point(inner,outer),s,m)
		for i in 9:
			var at:=ring_point(inner,outer)
			var k:=rng.randf()
			var h:=s*rng.randf_range(.75,1.45)
			if not free_spot(at,.5*h): continue
			if s<.22:
				if k<.45: plant("mushroom",at,h*.75,{"r":.12*h,"worth":.075*m,"tint":Color("#e2a08a"),"tough":h*.55})
				elif k<.75: plant("boulder",at,h*.55,{"r":.32*h,"worth":.05*m,"material":"mineral","tint":Color("#9b978a"),"tough":h*.85})
				else: plant("fern",at,h*1.3,{"soft":true,"worth":.05*m,"tough":h*.6})
			elif s<.9:
				if k<.30: plant("mound",at,h*.95,{"r":.30*h,"worth":.085*m,"material":"protein","tint":Color("#b07f52"),"tough":h*.7})
				elif k<.55: plant("boulder",at,h*.6,{"r":.34*h,"worth":.06*m,"material":"mineral","tint":Color("#9b978a"),"tough":h*.85})
				elif k<.78: plant("log",at,h*.32,{"r":.30*h,"worth":.07*m,"tint":Color("#8a6c46"),"tough":h*.7,"long":1.9*.32*h})
				else: plant("cycad",at,h*1.15,{"r":.14*h,"worth":.08*m,"tint":Color("#6f9148"),"tough":h*.7})
			else:
				if k<.40: plant("cycad",at,minf(3.4,h*1.1),{"r":.13*minf(3.4,h),"worth":.085*m,"tint":Color("#6f9148"),"tough":h*.7})
				elif k<.62: plant("boulder",at,h*.6,{"r":.34*h,"worth":.07*m,"material":"mineral","tint":Color("#9b978a"),"tough":h*.85})
				elif k<.80: plant("log",at,h*.28,{"r":.26*h,"worth":.08*m,"tint":Color("#8a6c46"),"tough":h*.7,"long":1.9*.28*h})
				else: plant("nest",at,.34*h,{"r":.42*h,"worth":.11*m,"material":"protein","tint":Color("#efe3c4"),"tough":h*.55})
		# Something for the hands: stones to throw.
		for i in 3: _lay("stone",ring_point(inner,outer),s*rng.randf_range(.20,.27),.03*m,"mineral",0.)
		if s>.12 and rng.randf()<.55:
			var at:=ring_point(inner,outer)
			_amber(at,s,m)
		s*=1.17

func _morsel_for(at:Vector2,s:float,m:float) -> void:
	var d:=s*rng.randf_range(.20,.62)
	var kind:="berry" if d<.055 else ("fruit" if d<.16 else ("cone" if rng.randf()<.5 else "gourd"))
	_lay(kind,at,d*.5,m*lerpf(.045,.10,clampf(d/(s*.62),0.,1.)),"",0.)

func _amber(at:Vector2,s:float,m:float) -> void:
	_lay("amber",at,s*.17,m*.05,"mineral",1.)

# While the forest is being built food is only written down; each run lays it out again.
func _lay(kind:String,at:Vector2,r:float,worth:float,material:String,special:float) -> void:
	if building:
		larder.append([kind,at,r,worth,material,special])
		return
	var p=spawn_morsel(kind,Vector3(at.x,0,at.y),r,worth,material)
	p.special=special
	p.set_meta("late",true)

func lay_food() -> void:
	for f in larder:
		var p=spawn_morsel(f[0],Vector3(f[1].x,0,f[1].y),f[2],f[3],f[4])
		p.special=f[5]

func _undergrowth() -> void:
	# Blades and clover for the smallest walk, ferns and horsetails further out.
	for i in 1900: decorate("grass",ring_point(.55,5.5),rng.randf_range(.025,.085),1.2)
	for i in 420: decorate("clover",ring_point(.6,5.5),rng.randf_range(.03,.07))
	for i in 1500: decorate("grass",ring_point(5.,20.),rng.randf_range(.08,.24),1.3)
	for i in 1300: decorate("grass",ring_point(18.,75.),rng.randf_range(.25,.6),1.5)
	for i in 70:
		var at:=ring_point(1.5,9.)
		plant("fern",at,rng.randf_range(.18,.5),{"soft":true,"worth":.0,"tough":.3})
	for i in 260:
		var at:=ring_point(8.,95.)
		var h:=rng.randf_range(.5,1.3)
		plant("fern",at,h,{"soft":true,"worth":.012*mass_at(h),"tough":h*.7})
	for i in 150:
		var at:=ring_point(3.,70.)
		var h:=rng.randf_range(.35,1.4)
		plant("horsetail",at,h,{"soft":true,"worth":.012*mass_at(h),"tough":h*.7})

func _crater() -> void:
	for i in 22:
		var a:=TAU*i/22.+rng.randf()*.15
		var at:=Vector2.from_angle(a)*rng.randf_range(.50,.64)
		stores.boulder.xf.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(.03,.085)),Vector3(at.x,-.008,at.y)))
		stores.boulder.colors.append(Color(.95,.80,.70))

func _horizon() -> void:
	var g:=Geo.new()
	plants.geometry=g
	plants.volcano(Vector3(-190,-12,-520),13.)
	plants.volcano(Vector3(360,-14,-560),8.)
	for i in 34:
		var a:=TAU*i/34.
		g.bulb(Vector3(cos(a)*rng.randf_range(300.,420.),-10,sin(a)*rng.randf_range(300.,420.)),Vector3(rng.randf_range(50,90),rng.randf_range(18,52),rng.randf_range(50,90)),Color("6f8a6a").lerp(Color("8a9a80"),rng.randf()),9,4,rng.randf())
	var node:=MeshInstance3D.new()
	node.mesh=g.finish()
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

# MultiMeshes split by direction and distance, so what lies behind the eye is skipped.
func _commit() -> void:
	for name in stores:
		var store:Dictionary=stores[name]
		var groups:={}
		store.slot=[]
		store.slot.resize(store.xf.size())
		for i in store.xf.size():
			var p:Vector3=store.xf[i].origin
			var d:=Vector2(p.x,p.z).length()
			var key:=-1 if d<6. else int(floorf((atan2(p.z,p.x)+PI)/TAU*SECTORS))%SECTORS+(0 if d<40. else SECTORS)
			if not groups.has(key): groups[key]=[]
			groups[key].append(i)
		for key in groups:
			var mm:=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.use_colors=true
			mm.mesh=store.mesh
			mm.instance_count=groups[key].size()
			for k in groups[key].size():
				var i:int=groups[key][k]
				mm.set_instance_transform(k,store.xf[i])
				mm.set_instance_color(k,store.colors[i])
				store.slot[i]=[mm,k]
			var node:=MultiMeshInstance3D.new()
			node.multimesh=mm
			node.material_override=stone_mat if store.solid else leaf_mat
			if name in ["grass","clover"]: node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)

func _show(thing:Dictionary,xf:Transform3D) -> void:
	var slot:Array=thing.store.slot[thing.i]
	slot[0].set_instance_transform(slot[1],xf)

# --- the four questions a fight asks ------------------------------------------------------------

func limit(f) -> void:
	var flat:=Vector2(f.position.x,f.position.z)
	if flat.length()>EDGE:
		flat=flat.normalized()*EDGE
		f.position.x=flat.x
		f.position.z=flat.y

# From the middle of a thing to a point; logs are a line, not a post.
func offset(t:Dictionary,at:Vector2) -> Vector2:
	var off:Vector2=at-t.at
	if t.has("long"):
		var axis:=Vector2(t.xf.basis.x.x,t.xf.basis.x.z).normalized()
		off-=axis*clampf(off.dot(axis),-t.long,t.long)
	return off

func collide(f,_force:float) -> Vector2:
	limit(f)
	var push:=Vector2.ZERO
	var r:float=f.radius()
	var mine:bool=stage!=null and f==stage.hero
	for t in near(f.at(),r+2.6):
		if t.down or t.fall>=0.: continue
		var off:=offset(t,f.at())
		var gap:float=off.length()-t.r-r
		if t.soft:
			if (mine or stage!=null) and f.h>t.h*1.6 and gap<0.: fell(t,f.facing,f)
			continue
		if gap>=0.: continue
		# Walking bodies push over what is half their height, charging and falling ones more.
		var hard:bool=f.state in ["thrown","charge"] or f.flung>0.
		if f.h>t.tough*(2.1 if mine and not hard else (1.9 if not hard else 1.05)) or f.h>7.:
			if not (f.h>7. and t.has("tree") and t.h>8.): fell(t,f.vel.normalized() if f.vel.length()>.01 else f.facing,f)
			continue
		if f.lift>t.h*.9 or mine and f.position.y>.85*t.h and _flat_top(t,f): continue
		var run:float=f.rush if f.charged and f.vel.normalized().dot(-off.normalized())>.6 else 0.
		if f.state in ["thrown","charge"] or f.state=="hurt" and f.vel.length()>1.2*f.h or run>0.:
			if run>0.: f.spend_rush(.5)
			var broke:=hurt(t,(1.1 if run==0. else .8+.8*run)*pow(f.h/t.tough,2.),f.vel.normalized(),f)
			if f.has_method("crashed"): f.crashed(t,broke)
			if broke: continue
			if run>0.: f.spend_rush()
		var n:=off.normalized() if off.length()>.0001 else Vector2.RIGHT
		f.position.x-=n.x*gap
		f.position.z-=n.y*gap
		push=n
	return push

# A rock, mound or log that a giant can stand on: wide enough and not too high.
func _flat_top(t:Dictionary,f) -> bool:
	return not t.soft and not t.has("tree") and t.r>.18*f.h and t.h>.12*f.h and t.h<1.7*f.h

var ledges := true

# The rock the cursor is on, when a gathered leap can reach its top.
func ledge_at(f,cursor:Vector2) -> Dictionary:
	if f.dive_charge<.2: return {}
	for t in near(cursor,2.6):
		if t.down or t.fall>=0. or not _flat_top(t,f) or t.h>.85*f.h or t.at.distance_to(f.at())>2.4*f.h: continue
		if offset(t,cursor).length()<t.r+.18*f.h: return t
	return {}

func perch(f) -> float:
	var top:=0.
	if f.position.y<=.1*f.h: return top
	for t in near(f.at(),2.6):
		if t.down or t.fall>=0. or not _flat_top(t,f) or f.position.y<.85*t.h: continue
		if offset(t,f.at()).length()<t.r+.03*f.h: top=maxf(top,.94*t.h)
	return top

func smash(at:Vector3,r:float,power:float,dir:Vector2,who) -> bool:
	var flat:=Vector2(at.x,at.z)
	var hit:=false
	var raw:=power/pow(who.h/who.ref_height,2.) if who!=null else power
	var size:float=who.h if who!=null else 1.
	var weakest:={}
	for t in near(flat,r+2.6):
		if t.down or t.fall>=0.: continue
		if offset(t,flat).length()>r+maxf(t.r,.12*minf(t.h,2.*size)) or at.y-r>t.h or at.y+r<t.get("base",0.): continue
		hit=true
		if r>=size*.3: hurt(t,raw*pow(size/t.tough,2.),dir,who)
		elif weakest.is_empty() or t.tough<weakest.tough: weakest=t
	# A fist breaks one thing at a time, the one that can break.
	if not weakest.is_empty(): hurt(weakest,raw*pow(size/weakest.tough,2.),dir,who)
	return hit

func hurt(t:Dictionary,power:float,dir:Vector2,who) -> bool:
	t.hp-=power
	var at:=Vector3(t.at.x,minf(t.h*.35,.6*(who.h if who!=null else 1.)),t.at.y)
	if t.hp<=0.:
		fell(t,dir,who)
		return true
	if power>.04:
		var size:float=who.h if who!=null else t.h
		chips(at,.06*size,t.tint,4,-dir)
		dust(at,.12*size,Color("#d8caa2"))
		arena.note("crack",house_mark({"h":t.h,"at":t.at}),clampf(power,.3,1.),at)
	return false

func fell(t:Dictionary,dir:Vector2,who) -> void:
	if t.down or t.fall>=0.: return
	t.fall=0.
	t.dir=dir.normalized() if dir.length()>.1 else Vector2.RIGHT
	falling.append(t)
	var mine:bool=stage!=null and who==stage.hero
	var at:=Vector3(t.at.x,t.h*.2,t.at.y)
	if t.soft:
		if mine and t.worth>0.: spill(at,t.h*.2,t.worth,t.material,0.,t.tint,2)
		return
	chips(at,.10*t.tough,t.tint,10,t.dir)
	dust(at,.35*t.tough,Color("#d2c096"))
	arena.note("crumble" if t.tough>.8*stage.hero.h else "crack",house_mark({"h":t.tough,"at":t.at}),.8,at)
	if mine: stage.cracked()
	# What the big ones break near the giant is there for the giant.
	if mine or who!=null and t.at.distance_to(stage.hero.at())<14.*stage.hero.h: spill(at,minf(t.r+.1*t.h,.35*who.h),t.worth,t.material,t.special,t.tint)

func step(dt:float) -> void:
	_step_chunks(dt)
	_step_spits(dt)
	for t in falling:
		t.fall+=dt
		var tall:bool=t.has("tree")
		var time:=.35+.45*sqrt(t.tough) if tall else .16
		var k:float=clampf(t.fall/time,0.,1.)
		if tall:
			var axis:=Vector3(t.dir.y,0,-t.dir.x)
			var sink:=smoothstep(time*1.6,time*2.6,t.fall)
			_show(t,Transform3D(Basis(axis,k*k*1.5)*t.xf.basis,t.xf.origin+Vector3.DOWN*sink*t.h*.12))
			if k>=1. and not t.has("landed"):
				t.landed=true
				dust(t.xf.origin+Vector3(t.dir.x,0,t.dir.y)*t.h*.6,t.h*.18)
				arena.note("land",house_mark({"h":t.h*.5,"at":t.at}),.5,t.xf.origin+Vector3(t.dir.x,0,t.dir.y)*t.h*.5)
			if t.fall>time*2.6: t.down=true
		else:
			_show(t,Transform3D(t.xf.basis*Basis.from_scale(Vector3(1.+.3*k,maxf(.01,1.-k),1.+.3*k)),t.xf.origin))
			if k>=1.: t.down=true
		if t.down: _show(t,Transform3D(Basis().scaled(Vector3.ZERO),t.xf.origin))
	falling=falling.filter(func(t): return not t.down)

func restore() -> void:
	falling.clear()
	for t in things:
		if t.fall<0. and t.hp==t.max: continue
		t.fall=-1.
		t.down=false
		t.hp=t.max
		t.erase("landed")
		_show(t,t.xf)
	chunks.clear()
	for i in DEBRIS_MAX: debris.set_instance_transform(i,Transform3D(Basis().scaled(Vector3.ZERO),Vector3.ZERO))
	for s in spits: s.node.queue_free()
	spits.clear()

func house_mark(thing:Dictionary) -> Mark:
	mark.h=thing.h
	mark.position=Vector3(thing.at.x,0,thing.at.y)
	return mark

# Follow the giant: shadows, grass openings and ground grain all fit its size.
func watch(hero) -> void:
	var at:Vector3=hero.position+Vector3.UP*.5*hero.h
	for m in [leaf_mat,stone_mat]:
		m.set_shader_parameter("hero",at)
		m.set_shader_parameter("body",hero.h)
	near_ground.set_shader_parameter("body",hero.h)
	sun.directional_shadow_max_distance=clampf(26.*hero.h,3.,190.)

func dust(at:Vector3,size:float,color:=Color("#c9b48e")) -> void:
	if dust_pool.is_empty(): return
	var p:CPUParticles3D=dust_pool[dust_next]
	super.dust(at,size,Color(color,.62))
	p.gravity=Vector3.DOWN*size*1.2
	p.damping_min=size*1.5
	p.damping_max=size*3.

# --- crumbs, chips, spit --------------------------------------------------------------------------

func chips(at:Vector3,size:float,color:Color,count:int,dir:Vector2) -> void:
	for i in count:
		for c in chunks:
			if c.slot==debris_next:
				chunks.erase(c)
				break
		var speed:=size*14.
		debris.set_instance_color(debris_next,color.lightened(rng.randf_range(-.15,.2)))
		chunks.append({"pos":at+Vector3(rng.randf_range(-1,1),rng.randf_range(-.4,1),rng.randf_range(-1,1))*size,"vel":Vector3(dir.x*rng.randf_range(0,1.2)+rng.randf_range(-.7,.7),rng.randf_range(.5,1.6),dir.y*rng.randf_range(0,1.2)+rng.randf_range(-.7,.7))*speed,"basis":Basis.from_euler(Vector3(rng.randf()*TAU,rng.randf()*TAU,0)),"spin":Vector3(rng.randf_range(-9,9),rng.randf_range(-9,9),rng.randf_range(-9,9)),"size":Vector3(rng.randf_range(.3,1.),rng.randf_range(.2,.5),rng.randf_range(.3,.8))*size,"slot":debris_next,"g":size*60.,"age":0.})
		debris_next=(debris_next+1)%DEBRIS_MAX

func _step_chunks(dt:float) -> void:
	for c in chunks:
		c.age+=dt
		c.vel.y-=c.g*dt
		c.pos+=c.vel*dt
		if c.spin.length()>.01: c.basis=Basis(c.spin.normalized(),c.spin.length()*dt)*c.basis
		if c.pos.y<c.size.y*.5:
			c.pos.y=c.size.y*.5
			c.vel=Vector3(c.vel.x*.5,absf(c.vel.y)*.3,c.vel.z*.5)
			c.spin*=.4
		var k:=1.-smoothstep(2.2,2.8,c.age)
		debris.set_instance_transform(c.slot,Transform3D(c.basis.scaled_local(c.size*maxf(k,.001)),c.pos))
	chunks=chunks.filter(func(c): return c.age<2.8)

# Breaks something into glowing crumbs that add up to `worth`.
func spill(at:Vector3,r:float,worth:float,material:String,special:float,tint:Color,count:=0) -> void:
	if count<=0: count=clampi(roundi(3.+3.*rng.randf()),3,6)
	var h:float=stage.hero.h
	worth=minf(worth,.17*stage.hero.mass)
	for i in count:
		var p=spawn_morsel("bit",at+Vector3(rng.randf_range(-1,1),.3,rng.randf_range(-1,1))*r,h*rng.randf_range(.045,.075),worth/count,material)
		p.special=special if i==0 else 0.
		p.kick(Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.3,1.1)*h,rng.randf_range(1.,2.)*h)

# What a blow knocks off. The giant can gather its own pieces again and grow on
# those of others; animals leave them lying.
func spawn_flesh(at:Vector3,weight:float,dir:Vector2,who) -> void:
	var hero=stage.hero
	var mine:bool=who==hero
	var worth:float=weight if mine else minf(weight,.015*hero.prime)
	var n:=2 if who.h>.5*hero.h else 1
	for i in n:
		var p=spawn_morsel("bit",at,hero.h*rng.randf_range(.045,.065),worth/n,"mineral" if mine else "protein")
		p.own=mine
		p.wait=1. if mine else .5
		p.kick(dir.rotated(rng.randf_range(-1.,1.))*rng.randf_range(.7,1.5)*hero.h,rng.randf_range(1.,1.7)*hero.h)

func spawn_morsel(kind:String,at:Vector3,r:float,worth:float,material:=""):
	var p:=Morsel.new()
	p.r=r
	p.stage=stage
	p.worth=worth
	p.food=1.
	p.bit=kind=="bit"
	p.unit=maxf(.0125,stage.hero.h/8.) if p.bit and stage.hero!=null else maxf(.01,r*4./8.)
	p.mass=.16*mass_at(r*4.)
	p.heft=mass_at(r*4.)
	p.hull=1.
	p.rock=kind in ["stone","pebble"]
	p.material=material if material!="" else ("protein" if kind=="egg" else "wood")
	p.tint=_tint(kind,p.material)
	p.position=Vector3(at.x,maxf(at.y,r),at.z)
	var mi:=MeshInstance3D.new()
	mi.mesh=_food_mesh(kind,p.material)
	mi.scale=Vector3.ONE*r
	mi.visibility_range_end=maxf(3.,r*260.)
	if p.bit: mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	p.rotation.y=rng.randf()*TAU
	add_child(p)
	arena.add_prop(p)
	return p

func _tint(kind:String,material:String) -> Color:
	match kind:
		"berry": return Color("#c23b56")
		"fruit": return Color("#e79a3c")
		"gourd": return Color("#d9b04a")
		"cone": return Color("#9a6b3f")
		"shard": return Color("#7fd6c2")
		"amber": return Color("#ffb02e")
		"stone": return Color("#8f8c82")
		"meat": return Color("#d4604e")
	return {"wood":Color("#f2c14e"),"mineral":Color("#b9d2dc"),"protein":Color("#ff8f6b")}.get(material,Color("#f2c14e"))

func _food_mesh(kind:String,material:String) -> Mesh:
	var key:=kind+(material if kind=="bit" else "")
	if meshes.has(key): return meshes[key]
	var g:=Geo.new()
	var c:=_tint(kind,material)
	match kind:
		"berry":
			for i in 7: g.bulb(Vector3(cos(i*1.05)*.42*float(i<6),(-.2 if i%2 else .15)+.35*float(i==6),sin(i*1.05)*.42*float(i<6)),Vector3.ONE*.46,c.lightened(.05*(i%3)),7,4)
			g.leaf(Vector3(0,.6,0),Vector3(.7,1.,.2),.25,.1,Color("6f9a45"))
		"fruit":
			g.bulb(Vector3.ZERO,Vector3(1.,.92,1.),c,10,6)
			g.tube(Vector3(0,.8,0),Vector3(.1,1.35,0),.08,.05,Color("5c4a2c"),5)
			g.leaf(Vector3(.05,1.1,0),Vector3(.95,1.3,.3),.28,.12,Color("6f9a45"))
		"gourd":
			g.bulb(Vector3(0,-.15,0),Vector3(1.,.85,1.),c,9,6)
			g.bulb(Vector3(0,.62,0),Vector3(.52,.52,.52),c.lightened(.08),8,5)
			g.tube(Vector3(0,1.05,0),Vector3(.15,1.4,0),.09,.06,Color("66702f"),5)
		"cone":
			for i in 6: g.tube(Vector3(0,-.95+i*.32,0),Vector3(0,-.55+i*.32,0),.95-.13*absf(i-1.5),.55-.1*absf(i-1.5),c.lightened(.06*(i%2)),9)
		"amber":
			g.bulb(Vector3.ZERO,Vector3(.8,1.,.7),c,6,4)
			g.bulb(Vector3(.4,-.3,.2),Vector3(.45,.6,.4),c.lightened(.2),6,4)
		"stone": g.bulb(Vector3.ZERO,Vector3(1.,.84,.92),c,8,5,.35)
		"meat":
			g.bulb(Vector3.ZERO,Vector3(1.,.75,.8),c,8,5)
			g.tube(Vector3(.7,0,0),Vector3(1.6,.1,0),.16,.16,Color("efe3c8"),6)
			g.bulb(Vector3(1.65,.1,0),Vector3(.24,.28,.24),Color("efe3c8"),6,4)
		_: g.bulb(Vector3.ZERO,Vector3.ONE,c,6,4)
	var m:Mesh=g.finish()
	if kind in ["bit","amber"]:
		var mat:StandardMaterial3D=m.surface_get_material(0)
		mat.emission_enabled=true
		mat.emission=c
		mat.emission_energy_multiplier=.75
	meshes[key]=m
	return m

func spit(who,aim:Vector3) -> void:
	var from:Vector3=who.rig.point("jaw") if who.rig!=null else who.head_point()
	var flat:=Vector2(aim.x-from.x,aim.z-from.z)
	var speed:float=4.2*who.h*who.tempo
	var time:=clampf(flat.length()/speed,.15,1.4)
	var g:float=5.*who.h*who.tempo*who.tempo
	var node:=MeshInstance3D.new()
	var ball:=SphereMesh.new()
	ball.radius=.075*who.h
	ball.height=.15*who.h
	ball.radial_segments=10
	ball.rings=6
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("#8fc23a")
	mat.emission_enabled=true
	mat.emission=Color("#3f6a10")
	ball.material=mat
	node.mesh=ball
	add_child(node)
	node.position=from
	spits.append({"node":node,"who":who,"vel":Vector3(flat.x/time,(aim.y-from.y)/time+.5*g*time,flat.y/time),"g":g,"r":.12*who.h})

func _step_spits(dt:float) -> void:
	for s in spits:
		s.vel.y-=s.g*dt
		s.node.position+=s.vel*dt
		var at:Vector3=s.node.position
		for f in arena.foes(s.who):
			if f.state in ["held","ko"]: continue
			var p:=Geometry3D.get_closest_point_to_segment(at,f.position,f.head_point())
			if p.distance_to(at)>s.r+f.radius(): continue
			s.done=true
			if f.bracing():
				f.say("막았다!","good")
				arena.note("block",f)
			else:
				f.dizzy=2.6
				f.hurt_by(s.who,7.,Vector2(s.vel.x,s.vel.z).normalized())
				f.say("독침! 눈앞이 흐리다","bad")
		if at.y<=0.: s.done=true
		if s.has("done"):
			chips(at,s.r*.6,Color("#8fc23a"),8,Vector2.ZERO)
			dust(at,s.r*2.,Color("#a6cf5a"))
			s.node.queue_free()
	spits=spits.filter(func(s): return not s.has("done"))
