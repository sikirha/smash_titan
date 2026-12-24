extends "res://scripts/jurassic/forest.gd"
# The Ice Age steppe at true size. Same rules as the Jurassic forest (planting,
# breaking, food, crumbs), other plants, snow on the ground, footprints, a wall of
# ice on the horizon, a blizzard, people's camps with fires and pits, and everything
# that flies through the air: spears, fire arrows and stones.

const PRINTS := 260
const SMALLEST := .50           # body heights the rings of food are made for
const LARGEST := 3.5
const CAMPS := [Vector2(17.,-15.),Vector2(-30.,-34.)]

var prints:MultiMesh
var print_next := 0
var flakes:CPUParticles3D
var sky_storm := 0.
var air:Environment
var storm := 1.                 # 1 whiteout, 0 clear
var storm_goal := .25
var shots := []                 # {node, vel, g, who, fire, r, stuck}
var stones := []                # {node, vel, r, by}
var pits := []                  # {at, r, lid, hole, used}
var fires := []
var burn_left := 0.
var burn_tick := 0.
var flames:CPUParticles3D

func build() -> void:
	super.build()
	_footprints()
	_snowfall()
	for c in CAMPS: _camp_fire(c)

# --- look ----------------------------------------------------------------------------------

func _sky() -> void:
	super._sky()
	sun.light_color=Color("#fff0d8")
	sun.light_energy=.80
	sun.rotation=Vector3(-.60,-.72,0)
	for n in get_children():
		if n is WorldEnvironment:
			air=n.environment
			var sky:ProceduralSkyMaterial=air.sky.sky_material
			sky.sky_top_color=Color("#4f7fae")
			sky.sky_horizon_color=Color("#b9c9d8")
			sky.ground_horizon_color=Color("#b3c4d4")
			sky.ground_bottom_color=Color("#b9c6d2")
			air.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
			air.ambient_light_color=Color("#9db8dc")
			air.ambient_light_energy=.46
			air.fog_light_color=Color("#a9bccd")

func _ground() -> void:
	super._ground()
	near_ground.shader.code="""
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform float body = 0.7;
varying vec3 w;
float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 91.7); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float dunes(vec2 p) {
	// Drifts lie across the wind.
	vec2 q = vec2(p.x * 0.35 + p.y * 0.12, p.y * 0.9 - p.x * 0.3);
	return noise(q * 0.55) * 0.55 + noise(q * 1.7 + 3.0) * 0.3 + noise(q * 4.1) * 0.15;
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = w.xz;
	float far = -VERTEX.z;
	float d = dunes(p);
	// Light and shade of the drifts, from their slope toward the sun.
	float e = 0.18;
	float slope = (d - dunes(p + vec2(e, -e))) / e;
	float near = 1.0 - clamp(far / (body * 45.0 + 25.0), 0.0, 1.0);
	float shade = clamp(slope * 0.55 * near, -0.35, 0.3);
	// Wind ripples and grain at the size of the walker.
	float g = 1.6 / body;
	float fine = noise(p * vec2(g * 0.6, g * 2.2) + d * 3.0) - 0.5;
	float grain = noise(p * g * 7.0) - 0.5;
	float close = 1.0 - clamp(far / (body * 22.0), 0.0, 1.0);
	vec3 snow = mix(vec3(0.58, 0.67, 0.80), vec3(0.87, 0.89, 0.92), clamp(0.58 + shade + (d - 0.5) * 0.35 + (fine * 0.30 + grain * 0.22) * close, 0.0, 1.0));
	// Wind-swept patches where last year's grass shows.
	float bare = smoothstep(0.60, 0.74, noise(p * 0.13 + 11.0) * 0.72 + noise(p * 0.9) * 0.28);
	float straw = noise(p * vec2(9.0, 5.0));
	vec3 grass = mix(vec3(0.42, 0.34, 0.20), vec3(0.66, 0.56, 0.35), straw);
	vec3 c = mix(snow, mix(grass, snow, 0.35 + 0.3 * straw), bare * 0.8);
	// A frozen river.
	float river = abs(p.y * 0.8 + p.x * 0.35 + 13.0 * sin(p.x * 0.045) - 24.0);
	float ice = 1.0 - smoothstep(3.0, 3.7, river + noise(p * 1.3) * 0.8);
	float crack = smoothstep(0.035, 0.0, abs(noise(p * 0.8) - 0.5)) + 0.5 * smoothstep(0.03, 0.0, abs(noise(p * 2.3 + 5.0) - 0.5));
	vec3 blue = mix(vec3(0.38, 0.60, 0.72), vec3(0.60, 0.78, 0.86), noise(p * 0.5)) + vec3(0.25) * crack;
	c = mix(c, blue, ice * 0.85);
	float sparkle = step(0.994, hash(floor(p * 60.0 / body))) * near;
	ALBEDO = pow(c, vec3(1.5)) * 0.68 + sparkle * 0.3;
	ROUGHNESS = mix(1.0, 0.35, ice);
}
"""

# --- meshes ---------------------------------------------------------------------------------

const SNOW := Color("#d9e1ea")
const SNOW_SHADE := Color("#b9c9db")

func _library() -> void:
	_make("spruce",func(g):
		g.tube(Vector3.ZERO,Vector3(0,.30,0),.030,.024,Color("5a4331"),7)
		for i in 7:
			var y:=.13+i*.125
			var r:=.235*(1.-i*.125)
			g.tube(Vector3(0,y,0),Vector3(0,y+.19,0),r,r*.16,Color("2f5548").lightened(.03*(i%2)),9)
			# A load of snow on each tier, not quite covering it.
			g.tube(Vector3(0,y+.055,0),Vector3(0,y+.200,0),r*.84,r*.17,SNOW if i%2 else SNOW_SHADE,9)
		g.tube(Vector3(0,.93,0),Vector3(0,1.0,0),.05,.0,SNOW,6))
	_make("deadtree",func(g):
		g.tube(Vector3.ZERO,Vector3(.02,.55,.01),.050,.030,Color("6a5a4c"),8)
		g.tube(Vector3(.02,.55,.01),Vector3(-.02,1.,.02),.030,.008,Color("6a5a4c"),7)
		for i in 7:
			var a:=i*2.3
			var y:=.36+.085*i
			var tip:=Vector3(cos(a)*(.30-.025*i),y+.15,sin(a)*(.30-.025*i))
			g.tube(Vector3(0,y,0),tip,.018,.004,Color("5b4c40"),5)
			g.tube(Vector3(0,y+.012,0),tip+Vector3.UP*.010,.012,.004,SNOW,4))
	_make("shrub",func(g):
		for i in 11:
			var a:=TAU*i/11.+.3*(i%2)
			var tip:=Vector3(cos(a)*(.38+.10*(i%3)),.55+.42*float((i*5)%7)/6.,sin(a)*(.38+.10*(i%3)))
			g.tube(Vector3.ZERO,tip,.022,.008,Color("6b4a35"),4)
			g.bulb(tip,Vector3(.07,.05,.07),Color("a4542f") if i%3 else SNOW,5,3))
	_make("tuft",func(g):
		for i in 9:
			var a:=TAU*i/9.
			var out:=Vector3(cos(a),0,sin(a))
			g.leaf(out*.05,out*(.26+.10*(i%3))+Vector3.UP*(.62+.38*((i*5)%7)/6.),.035,.05,Color("b79a5e") if i%2 else Color("8f7a4c")))
	_make("rock",func(g):
		g.bulb(Vector3(0,.44,0),Vector3(.62,.50,.54),Color("7e8690"),9,5,.3)
		g.bulb(Vector3(.36,.2,.2),Vector3(.32,.26,.30),Color("6d747e"),7,4,.9)
		g.bulb(Vector3(-.02,.78,-.02),Vector3(.52,.24,.46),SNOW,9,4,.3))
	_make("iceblock",func(g):
		for i in 6:
			var a:=i*1.05
			var at:=Vector3(cos(a),0,sin(a))*(.0 if i==0 else .27)
			var tall:float=1. if i==0 else .42+.09*((i*3)%5)
			g.tube(at,at*1.35+Vector3.UP*tall,.21 if i==0 else .16,.03,Color("8fc7de") if i%2 else Color("b5e0ee"),6))
	_make("log",func(g):
		g.tube(Vector3(-1.9,.5,0),Vector3(1.9,.46,.1),.50,.42,Color("5f4c3a"),10)
		g.tube(Vector3(.6,.7,0),Vector3(1.0,1.,.5),.12,.07,Color("57442f"),6)
		g.tube(Vector3(-1.92,.5,0),Vector3(-1.86,.5,0),.40,.40,Color("c4a274"),10)
		g.tube(Vector3(-1.8,.80,0),Vector3(1.8,.74,.08),.30,.24,SNOW,8))
	_make("carcass",func(g):
		# Something frozen in a block of ice: ribs and meat.
		for i in 5:
			var a:=i*1.26+.3
			g.tube(Vector3(cos(a)*.42,0,sin(a)*.34),Vector3(cos(a)*.50,.40+.10*(i%3),sin(a)*.40),.36,.20,Color("a5cfe0").lightened(.10*(i%2)),5)
		g.bulb(Vector3(.05,.50,0),Vector3(.62,.42,.42),Color("a8483c"),9,4)
		for i in 5: g.tube(Vector3(-.35+.18*i,.55,-.34),Vector3(-.32+.18*i,1.,-.05),.035,.02,Color("efe6d0"),5)
		g.bulb(Vector3(-.45,.72,.1),Vector3(.30,.14,.30),SNOW,7,3))
	_make("hut",func(g):
		# A round hut of mammoth bones and hides.
		for i in 3: g.bulb(Vector3(0,.10+.18*i,0),Vector3(.98-.20*i,.50,.98-.20*i),Color("8a6a4a").darkened(.08*(i%2)),14,5,.2*i)
		for i in 11:
			var a:=TAU*i/11.+.3
			var o:=Vector3(cos(a),0,sin(a))
			g.tube(o*1.02,o*.72+Vector3.UP*.62,.055,.045,Color("e9dfc8"),6)
			g.tube(o*.72+Vector3.UP*.62,o*.12+Vector3.UP*.98,.045,.015,Color("ddd0b2"),6)
		g.bulb(Vector3(0,.80,0),Vector3(.42,.16,.42),SNOW,9,4)
		g.bulb(Vector3(0,.26,.93),Vector3(.24,.32,.12),Color("2a201a"),8,4)
		for e in [-1.,1.]: g.tube(Vector3(e*.27,0,1.02),Vector3(e*.05,.72,1.0),.055,.02,Color("efe4c8"),7))
	_make("snowdrift",func(g):
		g.bulb(Vector3(0,.0,0),Vector3(2.3,1.,1.2),SNOW,12,6,.2)
		g.bulb(Vector3(1.1,.0,.4),Vector3(1.3,.62,.9),SNOW_SHADE,10,5,.5))
	for name in ["rock","iceblock","log","carcass","hut","snowdrift"]: stores[name].solid=true

# --- planting -----------------------------------------------------------------------------------

func _in_camp(at:Vector2,gap:=7.) -> bool:
	return CAMPS.any(func(c): return at.distance_to(c)<gap)

func _grow_trees() -> void:
	var tries:=0
	var count:=0
	while count<260 and tries<5000:
		tries+=1
		var at:=ring_point(7.,EDGE+70.)
		if at.length()<30. and absf(Vector2(0,1).angle_to(at))<.5: continue
		if _in_camp(at,8.) or not free_spot(at,3.6): continue
		# Groves with open steppe between them.
		if sin(at.x*.075+1.3)+cos(at.y*.068)+.5*sin((at.x+at.y)*.15)<.10: continue
		count+=1
		if rng.randf()<.80:
			var h:=rng.randf_range(4.5,13.)
			plant("spruce",at,h,{"r":.040*h+.05,"tough":maxf(1.2,h*.34),"worth":.07*mass_at(h*.26),"tint":Color("#dfe8ee"),"hp":2.2,"max":2.2,"tree":true})
		else:
			var h:=rng.randf_range(3.,6.5)
			plant("deadtree",at,h,{"r":.045*h,"tough":h*.36,"worth":.07*mass_at(h*.3),"tint":Color("#8a7663"),"tree":true})
	# Boulders the ice left behind: solid even for a rhinoceros.
	tries=0
	count=0
	while count<46 and tries<3000:
		tries+=1
		var at:=ring_point(12.,80.)
		if _in_camp(at,7.) or not free_spot(at,5.): continue
		count+=1
		var h:=rng.randf_range(1.7,3.2)
		var icy:=rng.randf()<.45
		plant("iceblock" if icy else "rock",at,h,{"r":(.30 if icy else .46)*h,"worth":.05*mass_at(1.9),"material":"mineral","tint":Color("#a9d6e6") if icy else Color("#9aa3ad"),"tough":h*1.05,"hp":2.4,"max":2.4,"special":1. if icy and rng.randf()<.5 else 0.})

func _grow_rings() -> void:
	var s:=SMALLEST
	while s<LARGEST:
		var inner:=SPREAD*s*.80
		var outer:=SPREAD*s*1.18
		var m:=mass_at(s)
		for i in 5: _morsel_for(ring_point(inner,outer),s,m)
		for i in 7:
			var at:=ring_point(inner,outer)
			var k:=rng.randf()
			var h:=s*rng.randf_range(.75,1.35)
			if _in_camp(at,6.) or not free_spot(at,.6*h): continue
			if k<.24: plant("rock",at,h*.6,{"r":.30*h,"worth":.030*m,"material":"mineral","tint":Color("#9aa3ad"),"tough":h*.85})
			elif k<.44: plant("iceblock",at,h*.85,{"r":.25*h,"worth":.032*m,"material":"mineral","tint":Color("#a9d6e6"),"tough":h*.75,"special":1. if rng.randf()<.16 else 0.})
			elif k<.62: plant("log",at,h*.30,{"r":.28*h,"worth":.035*m,"tint":Color("#8a6c4c"),"tough":h*.7,"long":1.9*.30*h})
			elif k<.80: plant("carcass",at,h*.55,{"r":.40*h,"worth":.055*m,"material":"protein","tint":Color("#c86a58"),"tough":h*.65})
			else: plant("shrub",at,h*.8,{"soft":true,"worth":.022*m,"tough":h*.4,"tint":Color("#a4542f")})
		s*=1.085

func _morsel_for(at:Vector2,s:float,m:float) -> void:
	var k:=rng.randf()
	var d:=s*rng.randf_range(.16,.52)
	var kind:="berry" if d<.13 else ("root" if k<.35 else ("cone" if k<.7 else "mushroom"))
	_lay(kind,at,d*.5,m*lerpf(.018,.045,clampf(d/(s*.52),0.,1.)),"",0.)

func _amber(at:Vector2,s:float,m:float) -> void:
	_lay("amber",at,s*.17,m*.03,"mineral",1.)

func _undergrowth() -> void:
	for i in 700: decorate("tuft",ring_point(1.2,26.),rng.randf_range(.10,.34),1.3)
	for i in 900: decorate("tuft",ring_point(18.,85.),rng.randf_range(.22,.60),1.5)
	for i in 240:
		var at:=ring_point(5.,95.)
		var h:=rng.randf_range(.4,1.2)
		if not _in_camp(at,5.): plant("shrub",at,h,{"soft":true,"worth":.006*mass_at(h),"tough":h*.6,"tint":Color("#a4542f")})
	for i in 90:
		var at:=ring_point(6.,110.)
		if not _in_camp(at,6.): decorate("snowdrift",at,rng.randf_range(.10,.42))
	for i in 9: _amber(ring_point(9.,60.),1.5,mass_at(1.2))

# The hollow the giant slept in.
func _crater() -> void:
	for i in 9:
		var a:=TAU*i/9.+rng.randf()*.3
		var at:=Vector2.from_angle(a)*rng.randf_range(1.3,1.9)
		stores.iceblock.xf.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(.12,.34)),Vector3(at.x,-.02,at.y)))
		stores.iceblock.colors.append(Color(.95,.98,1.))
	for c in CAMPS: _camp(c)

func _camp(c:Vector2) -> void:
	var second:bool=c==CAMPS[1]
	for i in (3 if second else 2):
		var at:Vector2=c+Vector2.from_angle(i*2.1+.5)*4.2
		plant("hut",at,2.1,{"r":1.95,"worth":.10*mass_at(2.),"material":"protein","tint":Color("#d8c8a4"),"tough":1.9,"hp":2.,"max":2.})
	# Pits on the paths toward the fire.
	for i in (5 if second else 4):
		var at:Vector2=c+Vector2.from_angle(.25+i*TAU/(5. if second else 4.))*rng.randf_range(7.2,9.)
		if free_spot(at,1.2): _pit(at,.95 if not second else 1.35)

func _horizon() -> void:
	var g:=Geo.new()
	plants.geometry=g
	# The edge of the ice sheet to the north, mountains elsewhere.
	# One unbroken cliff: neighbours share their corners.
	var foot:=[]
	var rim:=[]
	for i in 61:
		var a:=-PI*.5+(i-30)*.036
		var out:=Vector3(-cos(a),0,-sin(a))
		var far:=430.+4.*sin(i*1.31)+2.*sin(i*2.7)
		var tall:=54.+9.*sin(i*.37)+3.5*sin(i*1.9)+2.*sin(i*3.1)
		foot.append(-out*far)
		rim.append(-out*(far+7.)+Vector3.UP*tall)
	for i in 60:
		var out:Vector3=-((foot[i]+foot[i+1]) as Vector3).normalized()
		var tone:=Color("5b8fac").lerp(Color("7fb0ca"),float((i*7)%5)/5.)
		var cap:=Vector3.UP*12.
		g.quad(foot[i],foot[i+1],rim[i+1]-cap,rim[i]-cap,tone,out)
		g.quad(rim[i]-cap,rim[i+1]-cap,rim[i+1],rim[i],Color("b9cad8"),out)
		g.quad(rim[i],rim[i+1],rim[i+1]-out*130.+Vector3.UP*18.,rim[i]-out*130.+Vector3.UP*18.,Color("a9bccb"),Vector3.UP)
		# Fallen blocks along the foot.
		g.bulb(foot[i]+out*10.,Vector3(9.+3.*(i%3),7.+4.*((i*5)%4),9.),tone.lightened(.12),6,3,i)
	for i in 26:
		var a:=.35+i*.17
		if a>PI*1.12 and a<PI*1.88: continue
		var far:=rng.randf_range(360.,460.)
		var at:=Vector3(cos(a)*far,-8,sin(a)*far)
		var tall:=rng.randf_range(45.,110.)
		g.tube(at,at+Vector3.UP*tall,tall*.95,.0,Color("8fa3b8").lerp(Color("a9bccd"),rng.randf()),7)
		g.tube(at+Vector3.UP*tall*.50,at+Vector3.UP*(tall*1.01),tall*.49,.0,Color("f2f6fa"),7)
	var node:=MeshInstance3D.new()
	node.mesh=g.finish()
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

# --- food ------------------------------------------------------------------------------------------

func _tint(kind:String,material:String) -> Color:
	match kind:
		"berry": return Color("#b3243c")
		"root": return Color("#d08a4a")
		"mushroom": return Color("#c98a5a")
		"cone": return Color("#8d6242")
		"haunch": return Color("#c9543f")
	return super._tint(kind,material)

func _food_mesh(kind:String,material:String) -> Mesh:
	if not kind in ["root","mushroom","haunch","pebble"]: return super._food_mesh(kind,material)
	if meshes.has(kind): return meshes[kind]
	var g:=Geo.new()
	var c:=_tint(kind,material)
	match kind:
		"root":
			g.tube(Vector3(0,-1.,0),Vector3(0,.55,0),.12,.62,c,9)
			g.bulb(Vector3(0,.55,0),Vector3(.62,.35,.62),c.lightened(.08),9,4)
			for i in 5: g.leaf(Vector3(0,.75,0),Vector3(cos(i*1.25)*.6,1.35,sin(i*1.25)*.6),.16,.1,Color("7f9a5a"))
		"mushroom":
			g.tube(Vector3(0,-1.,0),Vector3(0,.2,0),.30,.24,Color("eadfc8"),8)
			g.bulb(Vector3(0,.25,0),Vector3(1.,.60,1.),c,10,5)
			g.bulb(Vector3(0,.62,0),Vector3(.6,.26,.6),SNOW,8,3)
		"pebble": g.bulb(Vector3.ZERO,Vector3(1.,.82,.9),Color("7e8690"),8,5,.4)
		"haunch":
			g.bulb(Vector3.ZERO,Vector3(.95,.72,.72),c,9,5)
			g.tube(Vector3(.6,0,0),Vector3(1.5,.1,0),.15,.13,Color("efe3c8"),6)
	var m:Mesh=g.finish()
	meshes[kind]=m
	return m

# --- weather and footprints -----------------------------------------------------------------------------

func _footprints() -> void:
	var g:=Geo.new()
	# A shallow oval, darker in the middle, a bright rim pushed up around it.
	for i in 12:
		var a:=TAU*i/12.
		var b:=TAU*(i+1)/12.
		var p:=Vector3(cos(a)*.42,0,sin(a))
		var q:=Vector3(cos(b)*.42,0,sin(b))
		g.tri(Vector3.ZERO,p,q,Color("8fa9c9"),Vector3.UP)
		g.quad(p,q,q*1.22+Vector3.UP*.01,p*1.22+Vector3.UP*.01,Color("dfe8f2"),Vector3.UP)
	var mesh:=g.finish()
	prints=MultiMesh.new()
	prints.transform_format=MultiMesh.TRANSFORM_3D
	prints.mesh=mesh
	prints.instance_count=PRINTS
	for i in PRINTS: prints.set_instance_transform(i,Transform3D(Basis().scaled(Vector3.ZERO),Vector3.ZERO))
	var node:=MultiMeshInstance3D.new()
	node.multimesh=prints
	node.custom_aabb=AABB(Vector3(-160,-1,-160),Vector3(320,3,320))
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func footprint(at:Vector3,facing:Vector2,size:float) -> void:
	if prints==null: return
	prints.set_instance_transform(print_next,Transform3D(Basis(Vector3.UP,atan2(facing.x,facing.y)).scaled(Vector3(size,1.,size)),Vector3(at.x,.006+.004*(print_next%7),at.z)))
	print_next=(print_next+1)%PRINTS

func _snowfall() -> void:
	flakes=CPUParticles3D.new()
	flakes.amount=2400
	flakes.lifetime=2.6
	flakes.preprocess=2.6
	flakes.local_coords=false
	flakes.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	var ball:=SphereMesh.new()
	ball.radius=.5
	ball.height=1.
	ball.radial_segments=5
	ball.rings=2
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color(1,1,1)
	ball.material=mat
	flakes.mesh=ball
	flakes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flakes)

func _weather(dt:float) -> void:
	storm=move_toward(storm,storm_goal,dt*.05)
	air.fog_density=lerpf(.0022,.24,storm*storm)/clampf(stage.hero.h,.6,3.)*.9
	# The blue goes out of the sky in a blizzard. In steps: every change redraws the sky.
	if absf(storm-sky_storm)>.03:
		sky_storm=storm
		var sky:ProceduralSkyMaterial=air.sky.sky_material
		sky.sky_top_color=Color("#4f7fae").lerp(Color("#93a5b6"),minf(1.,storm*1.3))
		sky.sky_horizon_color=Color("#b9c9d8").lerp(Color("#a9bccd"),storm)
	var h:float=stage.hero.h
	flakes.position=stage.hero.position+Vector3(-1.4*h,2.8*h,0.)
	flakes.emission_box_extents=Vector3(5.*h,1.8*h,4.*h)
	var wind:=lerpf(.5,4.2,storm)*h
	flakes.direction=Vector3(1.,-.45-.5*(1.-storm),.25)
	flakes.spread=8.
	flakes.gravity=Vector3(0,-.4*h,0)
	flakes.initial_velocity_min=wind*.8
	flakes.initial_velocity_max=wind*1.4+.4*h
	# Flakes thin out as the storm calms.
	flakes.scale_amount_min=lerpf(.0,.012,storm)*h
	flakes.scale_amount_max=lerpf(.016,.032,storm)*h

# --- people's things ----------------------------------------------------------------------------------------

func _camp_fire(c:Vector2) -> void:
	var node:=Node3D.new()
	add_child(node)
	node.position=Vector3(c.x,0,c.y)
	var g:=Geo.new()
	for i in 7: g.bulb(Vector3(cos(i*.9)*.55,.08,sin(i*.9)*.55),Vector3(.15,.13,.15),Color("6d747e"),6,3)
	for i in 5: g.tube(Vector3(cos(i*1.26)*.42,.05,sin(i*1.26)*.42),Vector3(-cos(i*1.26)*.05,.42,-sin(i*1.26)*.05),.06,.05,Color("4a3626"),6)
	var m:=MeshInstance3D.new()
	m.mesh=g.finish()
	node.add_child(m)
	var f:=_flame(.9)
	node.add_child(f)
	f.emitting=true
	var lamp:=OmniLight3D.new()
	lamp.light_color=Color("#ff9a45")
	lamp.light_energy=2.2
	lamp.omni_range=8.
	lamp.position=Vector3(0,1.,0)
	node.add_child(lamp)
	fires.append({"at":c,"lamp":lamp})

func _flame(size:float) -> CPUParticles3D:
	var p:=CPUParticles3D.new()
	p.amount=26
	p.lifetime=.7
	p.emitting=false
	p.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius=.28*size
	p.direction=Vector3.UP
	p.spread=14.
	p.gravity=Vector3(0,1.6*size,0)
	p.initial_velocity_min=.7*size
	p.initial_velocity_max=1.5*size
	var ball:=SphereMesh.new()
	ball.radius=.16*size
	ball.height=.36*size
	ball.radial_segments=7
	ball.rings=4
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo=true
	ball.material=mat
	p.mesh=ball
	var ramp:=Gradient.new()
	ramp.set_color(0,Color("#ffe07a"))
	ramp.set_color(1,Color("#c93a1e"))
	p.color_ramp=ramp
	var curve:=Curve.new()
	curve.add_point(Vector2(0,1))
	curve.add_point(Vector2(1,.05))
	p.scale_amount_curve=curve
	return p

# A pit under branches and snow. It holds whoever is heavy enough to break through.
func _pit(at:Vector2,r:float) -> void:
	var g:=Geo.new()
	g.bulb(Vector3(0,-.02,0),Vector3(r,.07,r),Color("d3dde8"),14,3)
	for i in 7:
		var a:=i*.45
		var d:=Vector3(cos(a),0,sin(a))*r*1.02
		g.tube(-d+Vector3.UP*.05,d+Vector3.UP*.07,.035,.028,Color("6b5138"),5)
	var lid:=MeshInstance3D.new()
	lid.mesh=g.finish()
	lid.position=Vector3(at.x,0,at.y)
	add_child(lid)
	var d:=Geo.new()
	for i in 16:
		var a:=TAU*i/16.
		var b:=TAU*(i+1)/16.
		var p:=Vector3(cos(a),0,sin(a))*r
		var q:=Vector3(cos(b),0,sin(b))*r
		d.tri(Vector3.ZERO,p*.8,q*.8,Color("14161c"),Vector3.UP)
		d.quad(p*.8,q*.8,q,p,Color("3c3a3e"),Vector3.UP)
		d.quad(p,q,q*1.14+Vector3.UP*.05,p*1.14+Vector3.UP*.05,Color("e6edf5"),Vector3.UP)
	for i in 6: d.tube(Vector3(cos(i*1.05)*r*.5,0,sin(i*1.05)*r*.5),Vector3(cos(i*1.05)*r*.42,.22*r,sin(i*1.05)*r*.42),.05*r,.0,Color("c8a878"),6)
	var hole:=MeshInstance3D.new()
	hole.mesh=d.finish()
	hole.position=Vector3(at.x,.012,at.y)
	hole.hide()
	add_child(hole)
	pits.append({"at":at,"r":r,"lid":lid,"hole":hole,"used":false})

func _step_pits() -> void:
	for p in pits:
		if p.used: continue
		for f in arena.fighters:
			if f.has_method("person") and f.person() or not f.on_feet() or f.lift>.1*f.h or f.mass<110. or f.grace>0.: continue
			if f.at().distance_to(p.at)>p.r*.8+.05*f.h: continue
			p.used=true
			p.lid.hide()
			p.hole.show()
			chips(Vector3(p.at.x,.2,p.at.y),.12*p.r,Color("#8a6c4c"),12,Vector2.ZERO)
			dust(Vector3(p.at.x,.2,p.at.y),.9*p.r,Color("#eef3f8"))
			arena.note("crumble",f,.8,Vector3(p.at.x,0,p.at.y))
			var way:Vector2=f.vel.normalized() if f.vel.length()>.05 else f.facing
			f.position.x=p.at.x
			f.position.z=p.at.y
			f.vel*=.1
			# Whoever is much bigger than the pit only wrenches a foot in it.
			if f.h>2.6*p.r+.6:
				f.leg_wear=minf(1.,f.leg_wear+.45)
				f.hurt_by(null,6.,way)
				f.unbalance(way*3.2)
				f.say("발이 빠졌다!","hit")
			else:
				f.hurt_by(null,9.,way)
				f.start_fall(way)
				f.say("함정이다!","bad" if f==stage.hero else "hit")

# --- spears, arrows, stones -------------------------------------------------------------------------------------

func shoot(who,aim:Vector3,fire:bool) -> void:
	var from:Vector3=who.chest_point()+Vector3.UP*.12*who.h
	var goal:=aim
	# Leads a runner a little, less than it should.
	if stage.hero!=null: goal+=Vector3(stage.hero.vel.x,0,stage.hero.vel.y)*.35*from.distance_to(aim)/13.
	var speed:=13. if not fire else 16.
	var flat:=Vector2(goal.x-from.x,goal.z-from.z)
	var time:=clampf(flat.length()/speed,.12,1.6)
	var g:=9.8
	var node:=Node3D.new()
	var geo:=Geo.new()
	if fire:
		geo.tube(Vector3(0,0,-.45),Vector3(0,0,.35),.014,.014,Color("8a6a44"),5)
		geo.bulb(Vector3(0,0,.38),Vector3(.07,.07,.10),Color("ffb03a"),6,4)
	else:
		geo.tube(Vector3(0,0,-1.),Vector3(0,0,.75),.022,.020,Color("8a6a44"),6)
		geo.tube(Vector3(0,0,.72),Vector3(0,0,1.),.045,.0,Color("4b5157"),5)
	var m:=MeshInstance3D.new()
	m.mesh=geo.finish()
	node.add_child(m)
	if fire:
		var f:=_flame(.30)
		f.position=Vector3(0,0,.38)
		f.local_coords=false
		node.add_child(f)
	node.position=from
	add_child(node)
	if fire: node.get_child(1).emitting=true
	shots.append({"node":node,"vel":Vector3(flat.x/time,(goal.y-from.y)/time+.5*g*time,flat.y/time),"g":g,"who":who,"fire":fire,"stuck":0.})

func _step_shots(dt:float) -> void:
	for s in shots:
		if s.stuck>0.:
			s.stuck-=dt
			if s.has("on") and is_instance_valid(s.on) and s.on.rig!=null: s.node.global_transform=s.on.rig.global_transform*s.seat
			if s.stuck<=0.: s.done=true
			continue
		s.vel.y-=s.g*dt
		s.node.position+=s.vel*dt
		if s.vel.length()>.1: s.node.look_at(s.node.position-s.vel,Vector3.UP if absf(s.vel.normalized().y)<.98 else Vector3.RIGHT)
		var at:Vector3=s.node.position
		for f in arena.fighters:
			if f==s.who or not f.alive() or f.state=="held" or f.has_method("person") and f.person(): continue
			var tip:Vector3=at+s.vel.normalized()*.5
			var p:=Geometry3D.get_closest_point_to_segment(tip,f.position+Vector3.UP*.1*f.h,f.head_point())
			if p.distance_to(tip)>f.radius()+.08: continue
			var dir:=Vector2(s.vel.x,s.vel.z).normalized()
			if f.bracing() and f.facing.dot(-dir)>-.2:
				f.say("막았다!","good")
				arena.note("block",f,.6,tip)
				s.done=true
				break
			# The same spear is a splinter to a bigger body.
			var share:=clampf(1.7/f.h,.45,1.6)
			f.take_blow("chest",dir,.35*share,tip)
			f.hurt_by(s.who if is_instance_valid(s.who) else null,(4. if s.fire else 6.)*share,dir)
			f.unbalance(dir*.8*share)
			arena.note("hit",f,.5,tip)
			if s.fire and f==stage.hero: ignite(f)
			s.stuck=5. if not s.fire else .01
			if f.rig!=null and not s.fire:
				s.on=f
				s.seat=f.rig.global_transform.affine_inverse()*s.node.global_transform
			break
		if s.stuck<=0. and not s.has("done") and at.y<=.05:
			s.stuck=3.
			arena.note("knock",house_mark({"h":.5,"at":Vector2(at.x,at.z)}),.3,at)
	for s in shots:
		if s.has("done"): s.node.queue_free()
	shots=shots.filter(func(s): return not s.has("done"))

func ignite(f) -> void:
	if burn_left<=0.: f.say("불이 붙었다! E로 눈에 굴러 끄기","bad")
	burn_left=4.5
	if flames==null:
		flames=_flame(1.)
		add_child(flames)
	flames.emitting=true

func _step_burning(dt:float) -> void:
	if burn_left<=0.: return
	var hero=stage.hero
	burn_left-=dt
	flames.position=hero.chest_point()-Vector3.UP*.15*hero.h
	flames.scale=Vector3.ONE*hero.h*.55
	# Rolling in the snow puts it out: a dive, a slide or a fall.
	if hero.state in ["dive","slide","down"] and hero.t>.1:
		burn_left=0.
		hero.say("눈에 굴러 껐다!","good")
		dust(hero.position+Vector3.UP*.2*hero.h,.4*hero.h,Color("#f4f8fc"))
	burn_tick-=dt
	if burn_tick<=0. and burn_left>0. and hero.alive():
		burn_tick=.5
		hero.hurt_by(null,1.6*clampf(1.7/hero.h,.6,1.4),Vector2.ZERO)
	if burn_left<=0. or not hero.alive():
		burn_left=0.
		flames.emitting=false

# A stone let go by a bird. It lies there afterwards and can be thrown back.
func drop_stone(at:Vector3,vel:Vector3,r:float) -> void:
	var node:=MeshInstance3D.new()
	node.mesh=_food_mesh("pebble","mineral")
	node.scale=Vector3.ONE*r
	add_child(node)
	node.position=at
	stones.append({"node":node,"vel":vel,"r":r})

func _step_stones(dt:float) -> void:
	for s in stones:
		s.vel.y-=12.*dt
		s.node.position+=s.vel*dt
		s.node.rotate(Vector3(.8,.3,.5).normalized(),4.*dt)
		var at:Vector3=s.node.position
		if at.y>s.r:
			var hit:=false
			for f in arena.fighters:
				if not f.alive() or f.state in ["held","ko"]: continue
				if Vector2(at.x,at.z).distance_to(f.at())<f.radius()+s.r and at.y<f.position.y+f.h: hit=true
			if not hit: continue
		s.done=true
		for f in arena.fighters:
			if not f.alive() or f.state in ["held","ko"]: continue
			var off:Vector2=f.at()-Vector2(at.x,at.z)
			if off.length()>s.r*1.6+f.radius(): continue
			var dir:Vector2=off.normalized() if off.length()>.02 else f.facing
			var share:=clampf(4.5*s.r/f.h,.3,1.5)
			if f.bracing():
				f.say("막았다!","good")
				arena.note("block",f)
				f.hurt_by(null,2.*share,dir)
				continue
			f.take_blow("head",dir,.8*share,f.head_point())
			f.unbalance(dir*3.4*share)
			f.hurt_by(null,9.*share,dir)
			arena.note("heavy",f,.9*share,at)
		dust(Vector3(at.x,.1,at.z),2.4*s.r,Color("#eef3f8"))
		arena.note("knock",house_mark({"h":s.r*2.,"at":Vector2(at.x,at.z)}),1.,at)
		var p=spawn_morsel("pebble",Vector3(at.x,s.r,at.z),s.r,.012*stage.hero.prime,"mineral")
		p.set_meta("late",true)
		p.set_meta("stone",true)
		p.kick(Vector2(s.vel.x,s.vel.z)*.2,1.2)
	for s in stones:
		if s.has("done"): s.node.queue_free()
	stones=stones.filter(func(s): return not s.has("done"))

# --- one tick --------------------------------------------------------------------------------------------------------

func step(dt:float) -> void:
	super.step(dt)
	_weather(dt)
	_step_pits()
	_step_shots(dt)
	_step_stones(dt)
	_step_burning(dt)
	for f in fires: f.lamp.light_energy=2.+.5*sin(stage.stats.time*11.+f.at.x)+.3*sin(stage.stats.time*17.)

func restore() -> void:
	super.restore()
	for p in pits:
		p.used=false
		p.lid.show()
		p.hole.hide()
	for s in shots+stones: s.node.queue_free()
	shots.clear()
	stones.clear()
	burn_left=0.
	if flames!=null: flames.emitting=false
	if prints!=null:
		for i in PRINTS: prints.set_instance_transform(i,Transform3D(Basis().scaled(Vector3.ZERO),Vector3.ZERO))

func dust(at:Vector3,size:float,color:=Color("#e9eff5")) -> void:
	super.dust(at,size,color.lerp(Color("#dde6ef"),.55))
