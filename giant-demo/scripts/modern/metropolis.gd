extends "res://scripts/medieval/town.gd"
# A modern city at true size, in metres: a harbour in the south, downtown behind it,
# flats and suburbs around, a river with bridges, an elevated railway, a stadium, a
# power plant, an air base and, far in the north, a yard with something 680 m tall in
# scaffolding. About three and a half thousand things, from family houses to a needle of 555 m.
# They break by the rules of the Medieval town; what has become tiny next to the giant
# is trodden flat without ceremony (`fell`), so that a kilometre of giant stays cheap.

const City := preload("res://scripts/modern/city_shapes.gd")
const CITY_EDGE := 3500.
const PITCH := 110.             # from street to street; blocks sit at whole multiples
const DOWN := Vector2(-160,-430)    # the middle of downtown
const BERTH := Vector2(0,985)   # where the iceberg lies moored
const YARD := Vector2(330,-2650)    # what the army builds in the north
const NEEDLE := Vector2(-110,-550)
const HILL := Vector2(-1080,-820)
const ARENA := Vector2(-880,240)
const PLANT := Vector2(-2050,330)
const BASE := Vector2(1700,-1500)
const WHEEL := Vector2(-1240,760)
const RAIL_X := -275.           # the railway runs over this street
const RAIL := Vector2(560,-2300)
const DEEP := 13.
const BANK := 62.               # half the width of the river

const CITY_CODE := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform vec3 hero = vec3(0.0);
uniform float body = 50.0;
uniform float night = 0.0;
varying vec3 w;
varying vec3 o;
varying vec3 on;
varying flat float own;
float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 91.7); }
float bayer(vec2 frag) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	ivec2 q = ivec2(mod(floor(frag), 4.0));
	return (float(m[q.y * 4 + q.x]) + 0.5) / 16.0;
}
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Unit boxes are stretched: windows are measured after that.
	o = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	on = NORMAL;
	own = hash(floor(MODEL_MATRIX[3].xz) + 7.0);
}
void fragment() {
	vec3 c = CAMERA_POSITION_WORLD;
	vec3 line = hero - c;
	float t = dot(w - c, line) / dot(line, line);
	if (!IN_SHADOW_PASS && t > 0.0 && t < 0.97) {
		float hole = body * mix(1.25, 0.85, t);
		if (bayer(FRAGCOORD.xy) > max(0.2, smoothstep(hole * 0.65, hole * 1.1, distance(w, c + line * t)))) discard;
	}
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	float a = COLOR.a;
	vec3 glow = vec3(0.0);
	if (a < 0.78 && abs(on.y) < 0.6) {
		bool pane = a < 0.6;
		float along = abs(on.x) > abs(on.z) ? o.z : o.x;
		vec2 size = pane ? vec2(3.0, 4.0) : vec2(4.2, 3.1);
		float px = max(fwidth(along) * 0.7, fwidth(o.y));
		// Windows seen from far away run together into bigger ones and never shimmer.
		float lump = max(0.0, ceil(log2(max(px, 0.0001) / 0.55)));
		size *= exp2(lump);
		vec2 q = vec2(along, o.y) / size + vec2(own * 17.0, 0.0);
		vec2 cell = floor(q);
		vec2 f = fract(q);
		float r = hash(cell + own * 91.0);
		vec2 edge = pane ? vec2(0.05, 0.12) : vec2(0.20, 0.24);
		vec2 soft = vec2(px) / size + 0.01;
		vec2 in_ = smoothstep(edge - soft, edge + soft, f) * (1.0 - smoothstep(1.0 - edge - soft, 1.0 - edge + soft, f));
		float hole_ = in_.x * in_.y;
		float flat_ = clamp(lump / 4.0, 0.0, 1.0);
		vec3 sky = mix(vec3(0.33, 0.45, 0.55), vec3(0.62, 0.72, 0.80), clamp(o.y / 260.0 + r * 0.3, 0.0, 1.0)) * (1.0 - 0.86 * night);
		if (pane) {
			vec3 pane_c = mix(tint * (0.55 + 0.5 * r), sky, 0.34);
			tint = mix(tint * 0.42, pane_c, mix(hole_, 0.8, flat_));
		} else {
			vec3 win = mix(vec3(0.05, 0.07, 0.09), sky, 0.25 + 0.3 * r);
			tint = mix(tint, win, mix(hole_, 0.34, flat_));
		}
		float lit = step(1.0 - 0.42, hash(cell * 1.7 + own * 53.0));
		vec3 warm = mix(vec3(1.0, 0.74, 0.40), vec3(0.78, 0.88, 1.0), step(0.72, hash(cell + 3.3)));
		glow = warm * lit * mix(hole_, 0.55, flat_) * night * (0.75 + 0.5 * r);
	} else if (a >= 0.78 && a < 0.92) {
		glow = tint * (0.15 + 1.5 * night);
	}
	// The noon sun is strong: pale concrete must not burn out.
	ALBEDO = tint * mix(0.80, 1.0, night);
	EMISSION = glow;
	ROUGHNESS = 1.0;
}
"""

const CITY_GROUND := """
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform float body = 50.0;
uniform float night = 0.0;
varying vec3 w;
float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 91.7); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float line(float d, float half_, float px) { return 1.0 - smoothstep(half_ - px, half_ + px, d); }
void fragment() {
	vec2 p = w.xz;
	float px = max(fwidth(p.x), fwidth(p.y));
	float far = -VERTEX.z;
	float big = noise(p * 0.0021) * 0.6 + noise(p * 0.009) * 0.4;
	float mid = noise(p * 0.05);
	float g = 2.2 / body;
	float step_ = exp2(floor(log2(g)));
	float fine = mix(noise(p * step_), noise(p * step_ * 2.0), fract(log2(g)));
	fine = mix(fine, 0.5, clamp(far / (body * 60.0), 0.0, 1.0));
	// Country first, then the town on it.
	vec3 grass = mix(vec3(0.13, 0.20, 0.08), vec3(0.27, 0.32, 0.13), big);
	vec2 plot = floor(p / vec2(190.0, 130.0));
	vec2 in_ = abs(fract(p / vec2(190.0, 130.0)) - 0.5);
	float kind = hash(plot + 3.0);
	float field = step(kind, 0.6) * (1.0 - smoothstep(0.475, 0.485, max(in_.x, in_.y))) * step(p.y, 700.0);
	vec3 c = mix(grass, kind < 0.2 ? vec3(0.40, 0.36, 0.15) : (kind < 0.4 ? vec3(0.20, 0.27, 0.10) : vec3(0.29, 0.23, 0.15)), field);
	float r = distance(p, vec2(-160.0, -430.0)) + (noise(p * 0.004) - 0.5) * 300.0;
	float town = 1.0 - smoothstep(2350.0, 2450.0, r);
	float core = 1.0 - smoothstep(700.0, 1000.0, r);
	vec2 block = abs(fract(p / 110.0) - 0.5) * 110.0;       // 0 on the street, 55 mid block
	vec2 id = floor(p / 110.0 + 0.5);
	float street = min(block.x, block.y);
	vec3 lot = mix(vec3(0.27, 0.27, 0.24), vec3(0.37, 0.355, 0.33), hash(id));
	lot = mix(lot, grass * 1.1, step(0.86, hash(id + 11.0)) * (1.0 - core));
	lot = mix(lot, vec3(0.42, 0.41, 0.39), core * 0.7);
	vec3 road = vec3(0.115, 0.118, 0.125) * (0.9 + 0.2 * mid);
	float walk = line(street, 15.0, px);
	float lane = line(street, 11.0, px);
	vec3 city = mix(lot, vec3(0.46, 0.45, 0.43), walk);
	city = mix(city, road, lane);
	float cross_ = step(max(block.x, block.y), 17.0);
	float along = block.x < block.y ? p.y : p.x;
	float dash = step(0.5, fract(along / 12.0)) * (1.0 - cross_);
	city = mix(city, vec3(0.66, 0.64, 0.56), line(abs(street - 5.6), 0.22, px) * dash * clamp(0.9 / px, 0.0, 1.0) * 0.8);
	city = mix(city, vec3(0.72, 0.56, 0.16), line(street, 0.35, px) * (1.0 - cross_) * clamp(1.2 / px, 0.0, 1.0) * 0.8);
	// Zebra crossings.
	float zeb = step(15.0, max(block.x, block.y)) * step(max(block.x, block.y), 20.0) * step(street, 10.0);
	city = mix(city, vec3(0.70), zeb * step(0.5, fract((block.x < block.y ? p.x : p.y) / 2.4)) * clamp(1.0 / px, 0.0, 1.0));
	c = mix(c, city, town);
	// The quay.
	float quay = step(690.0, p.y) * step(abs(p.x), 930.0);
	vec2 slab = abs(fract(p / 24.0) - 0.5);
	c = mix(c, vec3(0.36, 0.355, 0.345) * (0.94 + 0.12 * hash(floor(p / 24.0))) * (1.0 - 0.25 * step(0.485, max(slab.x, slab.y)) * clamp(1.0 / px, 0.0, 1.0)), quay);
	// The air base: two runways.
	vec2 b = p - vec2(1700.0, -1500.0);
	float pad = line(max(abs(b.x) - 60.0, abs(b.y) - 560.0), 0.0, px + 0.5) + line(max(abs(b.x + 260.0) - 170.0, abs(b.y) - 330.0), 0.0, px + 0.5);
	c = mix(c, vec3(0.21, 0.215, 0.22), clamp(pad, 0.0, 1.0));
	c = mix(c, vec3(0.75), line(abs(b.x), 1.4, px) * step(0.45, fract(p.y / 60.0)) * step(abs(b.y), 540.0) * clamp(3.0 / px, 0.0, 1.0));
	// The yard in the north.
	c = mix(c, vec3(0.33, 0.31, 0.29), 1.0 - smoothstep(290.0, 310.0, max(abs(p.x - 330.0), abs(p.y + 2650.0))));
	// Water: the river and the sea.
	float bank = abs(p.x - (640.0 + 170.0 * sin(p.y / 760.0))) - 62.0;
	float shore = 900.0 + 90.0 * sin(p.x / 520.0) * smoothstep(900.0, 1500.0, abs(p.x));
	float wet = min(bank, shore - p.y);
	float edge = 1.0 - smoothstep(0.0, 7.0, wet);
	c = mix(c, vec3(0.52, 0.51, 0.48), edge);
	float sea = 1.0 - smoothstep(-px, px, wet);
	float swell = noise(p * 0.035 + vec2(TIME * 0.35, TIME * 0.2)) * 0.6 + noise(p * 0.09 - vec2(TIME * 0.5, 0.0)) * 0.4;
	vec3 water = mix(vec3(0.020, 0.085, 0.125), vec3(0.065, 0.205, 0.245), swell);
	water = mix(water, vec3(0.13, 0.30, 0.31), smoothstep(-26.0, 0.0, wet) * 0.6);
	water += vec3(0.35) * smoothstep(0.80, 0.90, swell) * clamp(3.0 / px, 0.0, 1.0) * 0.3;
	c = mix(c * (0.80 + 0.40 * fine), water, sea);
	ALBEDO = c;
	ROUGHNESS = mix(1.0, 0.32, sea);
	SPECULAR = mix(0.0, 0.45, sea);
	// Street lamps strung along the kerbs.
	float lamp = line(abs(street - 12.0), 1.2 + px, px) * step(0.72, fract(along / 27.0)) + 0.16 * lane;
	EMISSION = vec3(1.0, 0.70, 0.36) * lamp * town * (1.0 - sea) * night * 0.8 * (1.0 - quay * 0.6);
}
"""

# Light by chapter: a clear morning at the harbour, dusk with the jets, night and
# burning streets, a red dawn at the end.
const HOURS := [
	{"sun":Color("#ffe9cf"),"power":1.15,"top":Color("#4d93cf"),"low":Color("#cfe0ea"),"fog":Color("#a9c0d0"),"thick":.000085,"tilt":Vector3(-.72,-.70,0),"night":0.},
	{"sun":Color("#fff0dc"),"power":1.2,"top":Color("#4488c8"),"low":Color("#d5e1e6"),"fog":Color("#adc0cc"),"thick":.00008,"tilt":Vector3(-.86,-.45,0),"night":0.},
	{"sun":Color("#ffeccb"),"power":1.2,"top":Color("#4c84b8"),"low":Color("#e0ddcf"),"fog":Color("#b3bcc0"),"thick":.00008,"tilt":Vector3(-.88,.05,0),"night":.03},
	{"sun":Color("#ffc07c"),"power":1.15,"top":Color("#4a5f92"),"low":Color("#f0ae78"),"fog":Color("#b98f78"),"thick":.00007,"tilt":Vector3(-.56,.60,0),"night":.30},
	{"sun":Color("#c79bd0"),"power":.80,"top":Color("#2b2d5c"),"low":Color("#b0688a"),"fog":Color("#5f4a6c"),"thick":.00006,"tilt":Vector3(-.60,.85,0),"night":.75},
	{"sun":Color("#9fb6ef"),"power":1.0,"top":Color("#0f1730"),"low":Color("#3c4a72"),"fog":Color("#2c3654"),"thick":.00005,"tilt":Vector3(-.86,.50,0),"night":1.},
	{"sun":Color("#ff9a6a"),"power":.95,"top":Color("#3a2a4e"),"low":Color("#f0774a"),"fog":Color("#7c4a48"),"thick":.000045,"tilt":Vector3(-.50,-.80,0),"night":.65},
]

var grand := []                 # the landmark towers of chapter 4
var trains := []
var rails := {}                 # z of each stretch of rail -> thing
var plants_ := []               # cooling towers that steam
var night := 0.
var hush := 0                   # cheap collapses that still made dust in this tick
var crumbs := 0.                # what the trodden small stuff was worth, not yet eaten
var crumbs_in := 0.
var won := 0.                   # damage in won
var free_mesh:Mesh

func build() -> void:
	rim=CITY_EDGE
	days=HOURS
	cell=60.
	chunk=620.
	shade=Vector3(10.,900.,7000.)
	haste=1.35
	keep_at=DOWN
	gate_at=DOWN
	refuge=DOWN
	super.build()
	for n in get_children():
		if n is MultiMeshInstance3D and n.multimesh==debris: n.custom_aabb=AABB(Vector3(-4000,-50,-4000),Vector3(8000,3000,8000))
	for i in 9: _make_smoke()

func _ready_mat() -> void:
	town_mat.shader.code=CITY_CODE

func ground_code() -> String:
	return CITY_GROUND

func _ground() -> void:
	super._ground()
	for n in get_children():
		if n is MeshInstance3D and n.mesh is PlaneMesh: n.mesh.size=Vector2(44000,44000)

func _sky() -> void:
	super._sky()
	sun.shadow_bias=.12
	sun.shadow_normal_bias=2.4
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS

func light_the_day(to:float,at_once:=false) -> void:
	super.light_the_day(to,at_once)
	var a:Dictionary=days[clampi(int(day),0,days.size()-1)]
	var b:Dictionary=days[clampi(int(day)+1,0,days.size()-1)]
	night=lerpf(a.night,b.night,clampf(day-floorf(day),0.,1.))
	air.ambient_light_energy=lerpf(.80,.74,night)
	if town_mat!=null: town_mat.set_shader_parameter("night",night)
	if near_ground!=null: near_ground.set_shader_parameter("night",night)

# --- water ------------------------------------------------------------------------------------

static func river_x(z:float) -> float:
	return 640.+170.*sin(z/760.)

static func shore(x:float) -> float:
	return 900.+90.*sin(x/520.)*smoothstep(900.,1500.,absf(x))

# Metres to the nearest bank; below zero in the water.
static func dry(at:Vector2) -> float:
	return minf(absf(at.x-river_x(at.y))-BANK,shore(at.x)-at.y)

# The water is painted on the ground; whoever walks in stands deeper than it.
func ground(at:Vector3) -> float:
	var d:=dry(Vector2(at.x,at.z))
	return -DEEP*smoothstep(0.,34.,-d) if d<0. else 0.

# --- meshes -------------------------------------------------------------------------------------------

func _library() -> void:
	_ready_mat()
	for n in ["block","slab","office","tower_step","tower_round","tower_blade","shop","shed","homes","needle","mast","chimney","cooling","reactor","gasball","stadium","wheel","bridge","rail","train","containers","gantry","jib","ship","lab","hangar","scaffold"]:
		_shape(n,Callable(City,n))
	_shape("rubble",City.debris)
	_shape("grove",City.grove,{"mat":leaf_mat,"end":5200.})

func _mound(thing:Dictionary) -> float:
	return clampf(thing.h*.16,2.2,26.)

# One of the many: a model stretched to `size` metres.
func raise(kind:String,at:Vector2,yaw:float,size:Vector3,info:={}) -> Dictionary:
	var all:={"stretch":size,"half":Vector2(size.x,size.z)*.5,"h":size.y,"tough":size.y*.58,"hp":1.9,"home":true,"style":"cave","feed":.17,"material":"mineral","tint":Color("#a9a59c")}
	all.merge(info,true)
	return place(kind,at,yaw,all)

func _wide(kind:String,at:Vector2,yaw:float,half:Vector2,h:float,tough:float,hp:float,info:={}) -> Dictionary:
	var all:={"half":half,"h":h,"tough":tough,"hp":hp,"home":true,"style":"cave","feed":.17,"material":"mineral","tint":Color("#a9a59c")}
	all.merge(info,true)
	return place(kind,at,yaw,all)

# --- the plan of the city ----------------------------------------------------------------------------------

const PAINTS := [Color(1,1,1),Color(.94,.90,.84),Color(.84,.90,.95),Color(.98,.92,.82),Color(.80,.82,.84),Color(.92,.80,.72)]

func _kept_free(at:Vector2,gap:=0.) -> bool:
	for z in [[NEEDLE,75.],[HILL,170.],[ARENA,190.],[PLANT,330.],[WHEEL,95.],[YARD,400.]]:
		if at.distance_to(z[0])<z[1]+gap: return true
	var b:=at-BASE
	if absf(b.x+100.)<430.+gap and absf(b.y)<680.+gap: return true
	return at.y>640.-gap and absf(at.x)<960.

# The harbour, and everything there is only one of.
func _castle() -> void:
	var steel:={"tint":Color("#c86a3c"),"feed":.15}
	for i in 8:
		var x:float=[-760,-600,-440,-290,290,440,600,790][i]
		place("gantry",Vector2(x,868),0.,steel.merged({"half":Vector2(10,26),"h":72.,"tough":26.,"hp":2.,"style":"tower","material":"mineral"}))
	for x in range(-18,19):
		for z in 3:
			var at:=Vector2(x*46.+rng.randf_range(-3,3),728.+z*42.)
			if absf(at.x)<120. and z==2 or rng.randf()<.16: continue
			if rng.randf()<.72: _wide("containers",at,0.,Vector2(10.6,13.),12.,8.5,1.1,{"tint":Color("#c0683c"),"feed":.13})
			else: raise("shed",at,PI*.5*(rng.randi()%2),Vector3(36,14,24),{"tough":9.,"hp":1.2,"tint":Color("#8d9aa2")})
	for x in [-620.,-360.,420.,700.]:
		_wide("ship",Vector2(x,946),PI*.5 if x<0. else -PI*.5,Vector2(15,95),46.,23.,2.6,{"tint":Color("#7c5a4a"),"ship":true})
	for x in [-1500.,1700.]: _wide("ship",Vector2(x,1300),.6,Vector2(15,95),46.,23.,2.6,{"tint":Color("#7c5a4a"),"ship":true})
	_wide("lab",Vector2(-78,850),.4,Vector2(28,17),21.,13.,1.5,{"tint":Color("#dfe6ea"),"special":1.})
	_wide("lab",Vector2(84,846),-.5,Vector2(28,17),21.,13.,1.5,{"tint":Color("#dfe6ea")})
	for i in 5: place("gasball",Vector2(860+(i%2)*34.,716+i*27.),0.,{"r":12.,"h":26.,"tough":14.,"hp":1.3,"feed":.15,"style":"squash","counts":true,"blast":70.,"tint":Color("#d8d4c8"),"material":"mineral"})
	# Landmarks.
	grand.append(_wide("needle",NEEDLE,0.,Vector2(40,40),555.,290.,5.,{"style":"tower","special":3.,"tint":Color("#a8bcc8"),"feed":.2}))
	for g in [["tower_step",Vector2(-450,-330),Vector3(66,318,66)],["tower_round",Vector2(115,-250),Vector3(64,298,64)],["tower_blade",Vector2(-430,-770),Vector3(70,332,60)],["tower_step",Vector2(230,-690),Vector3(62,304,62)]]:
		grand.append(raise(g[0],g[1],0.,g[2],{"tough":g[2].y*.74,"hp":4.2,"style":"tower","special":1.,"tint":Color("#9fb2bd"),"feed":.2,"paint":Color(1.,.96,.9)}))
	place("mast",HILL,0.,{"r":14.,"h":236.,"tough":62.,"hp":2.6,"style":"tower","feed":.18,"tint":Color("#cfcac0"),"material":"mineral"})
	_wide("stadium",ARENA,.3,Vector2(112,90),39.,42.,3.,{"tint":Color("#c9c9c6"),"special":1.})
	_wide("wheel",WHEEL,.25,Vector2(56,9),116.,34.,1.8,{"style":"tower","tint":Color("#d0d4da")})
	for i in 4:
		var at:=PLANT+Vector2(-150+100*(i%2)*2.,-120.+240.*(i/2))
		if i<3: 
			var t:=place("cooling",at,0.,{"r":44.,"h":110.,"tough":58.,"hp":2.4,"home":true,"style":"cave","feed":.17,"tint":Color("#c2beb4"),"material":"mineral"})
			plants_.append(t)
		else: _wide("reactor",at,0.,Vector2(38,30),54.,40.,2.4,{"special":3.,"blast":190.,"tint":Color("#d9d8d2")})
	for i in 3: _chimney(PLANT+Vector2(20+45*i,10),150.)
	for z in [440.,-330.,-1100.]: _wide("bridge",Vector2(river_x(z),z),0.,Vector2(134,13),104.,31.,2.6,{"tint":Color("#c6c4bc")})
	# The air base and the yard.
	for i in 6: _wide("hangar",BASE+Vector2(-330+150*(i%2),-250+230*(i/2)),PI*.5,Vector2(30,34),22.,15.,1.6,{"tint":Color("#7d8a80")})
	raise("block",BASE+Vector2(-120,300),0.,Vector3(26,64,26),{"tint":Color("#a9a59c")})
	_wide("scaffold",YARD+Vector2(0,-10),0.,Vector2(180,70),620.,300.,2.,{"soft":true,"tint":Color("#c8703c"),"home":false,"feed":.02})
	# The railway over the street, and what runs on it.
	var z:=RAIL.x
	while z>RAIL.y:
		rails[roundi(z/50.)]=_wide("rail",Vector2(RAIL_X,z),0.,Vector2(4.6,25),13.,9.,1.1,{"feed":.10,"home":false,"counts":true})
		z-=50.
	for i in 3: _train(420.-900.*i,1. if i%2 else -1.)

func _chimney(at:Vector2,h:float) -> void:
	var t:=place("chimney",at,0.,{"stretch":Vector3.ONE*h,"r":.038*h,"h":h,"tough":h*.17,"hp":1.8,"style":"tower","tree":true,"feed":.13,"tint":Color("#c9b8ae"),"material":"mineral","name":"굴뚝"})
	t.pillar=true

func _train(z:float,way:float) -> void:
	var t:=place("train",Vector2(RAIL_X,z),0.,{"half":Vector2(2.,62.),"h":16.,"tough":12.,"hp":1.2,"feed":.15,"style":"squash","tree":true,"train":true,"long":124.,"hold":Basis(),"tint":Color("#d5d8da"),"material":"mineral","name":"열차","counts":true})
	trains.append({"thing":t,"z":z,"from":z,"way":way,"wait":0.,"speed":24.})
	_move_train(trains[-1])

func _town() -> void:
	for kx in range(-31,32):
		for kz in range(-28,7):
			var at:=Vector2(kx,kz)*PITCH
			var r:=at.distance_to(DOWN)+(rng.randf()-.5)*160.
			if r>2380. or at.length()>CITY_EDGE-80. or _kept_free(at,40.) or dry(at)<62.: continue
			if r<430.: _towers(at)
			elif r<900.: _offices(at)
			elif r<1560.: _flats(at)
			else: _suburb(at)

func _paint() -> Color:
	return PAINTS[rng.randi()%PAINTS.size()]

func _towers(at:Vector2) -> void:
	if rng.randf()<.08: return _park(at)
	var kinds:=["tower_step","tower_round","tower_blade","office","office"]
	var n:=1 if rng.randf()<.35 else 2
	for i in n:
		var kind:String=kinds[rng.randi()%5]
		var h:=rng.randf_range(120.,250.) if kind!="office" else rng.randf_range(85.,150.)
		var side:=rng.randf_range(46.,60.) if n==1 else rng.randf_range(32.,38.)
		var p:=at if n==1 else at+Vector2(-21.+42.*i,rng.randf_range(-16.,16.))
		if NEEDLE.distance_to(p)<90. or grand.any(func(t): return offset(t,p).length()<side*.75+4.): continue
		raise(kind,p,PI*.5*(rng.randi()%4),Vector3(side,h,side),{"tough":h*.50,"hp":2.4,"style":"tower" if h>130. and rng.randf()<.6 else "cave","paint":_paint()})
	if rng.randf()<.10 and n==2: _jib(at+Vector2(0,-38))

func _offices(at:Vector2) -> void:
	var u:=rng.randf()
	if u<.07: return _park(at)
	if u<.12: _jib(at+Vector2(30,-32))
	for i in 4:
		var p:=at+Vector2(-21.+42.*(i%2),-21.+42.*(i/2))
		if rng.randf()<.10: continue
		var tall:=rng.randf()
		if tall<.42: raise("office",p,PI*.5*(rng.randi()%2),Vector3(rng.randf_range(28,36),rng.randf_range(55.,125.),rng.randf_range(28,36)),{"hp":2.1,"paint":_paint()})
		elif tall<.72: raise("block",p,PI*.5*(rng.randi()%2),Vector3(rng.randf_range(26,36),rng.randf_range(34.,72.),rng.randf_range(26,36)),{"paint":_paint()})
		else: raise("shop",p,PI*.5*(rng.randi()%4),Vector3(rng.randf_range(28,37),rng.randf_range(16.,32.),rng.randf_range(28,37)),{"hp":1.4,"paint":_paint(),"tint":Color("#c2ae98")})

func _flats(at:Vector2) -> void:
	var u:=rng.randf()
	if u<.10: return _park(at)
	if u<.62:
		# Three slabs of flats in a row, all of one height.
		var h:=rng.randf_range(44.,78.)
		var c:=_paint()
		for i in 3: raise("slab",at+Vector2(0,-28.+28.*i),0.,Vector3(68,h+rng.randf_range(-3.,3.),13),{"tough":h*.44,"hp":1.8,"paint":c,"tint":Color("#c7c3b8")})
		return
	for i in 4:
		var p:=at+Vector2(-21.+42.*(i%2),-21.+42.*(i/2))
		if rng.randf()<.5: raise("shop",p,PI*.5*(rng.randi()%4),Vector3(rng.randf_range(28,36),rng.randf_range(11.,24.),rng.randf_range(26,36)),{"hp":1.3,"paint":_paint(),"tint":Color("#c2ae98")})
		else: raise("block",p,PI*.5*(rng.randi()%2),Vector3(rng.randf_range(22,34),rng.randf_range(18.,42.),rng.randf_range(24,34)),{"hp":1.6,"paint":_paint()})
	if rng.randf()<.05: _chimney(at,rng.randf_range(80.,110.))

func _suburb(at:Vector2) -> void:
	var u:=rng.randf()
	if u<.18: return _park(at)
	if u<.30:
		for i in 2: raise("shed",at+Vector2(-20.+40.*i,0),0.,Vector3(34,rng.randf_range(12.,18.),66),{"tough":10.,"hp":1.2,"tint":Color("#8d9aa2"),"paint":_paint()})
		if rng.randf()<.4: _chimney(at+Vector2(0,38),rng.randf_range(60.,90.))
		return
	for i in 3:
		_wide("homes",at+Vector2(0,-27.+27.*i),PI*(rng.randi()%2),Vector2(17,12) if i!=1 else Vector2(17,12),9.,6.2,1.1,{"tint":Color("#c8a48c"),"paint":_paint(),"stretch":Vector3(rng.randf_range(1.,1.15),1.,1.)})

func _park(at:Vector2) -> void:
	for i in 4: _grove(at+Vector2(-22.+44.*(i%2),-22.+44.*(i/2))+Vector2(rng.randf_range(-5,5),rng.randf_range(-5,5)),rng.randf_range(.9,1.25))

func _grove(at:Vector2,size:float) -> void:
	place("grove",at,rng.randf()*TAU,{"r":12.*size,"h":10.*size,"tough":5.5*size,"hp":1.,"style":"squash","feed":.08,"material":"wood","tint":Color("#6b7a48"),"grove":true},size)

func _jib(at:Vector2) -> void:
	place("jib",at,rng.randf()*TAU,{"r":3.4,"h":104.,"tough":17.,"hp":1.4,"style":"tower","tree":true,"feed":.13,"tint":Color("#dba53a"),"material":"mineral","name":"타워 크레인"})

func _country() -> void:
	for i in 420:
		var at:=ring_point(2100.,CITY_EDGE+900.)
		if at.distance_to(DOWN)<2500. or dry(at)<30. or _kept_free(at,40.) or not free_spot(at,18.): continue
		for k in 1+rng.randi()%3: _grove(at+Vector2.from_angle(k*2.1)*22.*float(k>0),rng.randf_range(1.,1.6))
	for i in 60:
		var at:=ring_point(2450.,CITY_EDGE)
		if at.distance_to(DOWN)<2550. or dry(at)<40. or _kept_free(at,40.) or not free_spot(at,24.): continue
		_wide("homes",at,rng.randf()*TAU,Vector2(17,12),9.,6.2,1.1,{"tint":Color("#c8a48c"),"paint":_paint()})
	for i in 26:
		var at:=HILL+Vector2.from_angle(i*2.4)*rng.randf_range(46.,160.)
		if free_spot(at,10.): _grove(at,1.1)

func _horizon() -> void:
	var g:=Geo.new()
	for i in 60:
		var a:=PI+PI*1.16*(i/59.-.5)*1.+PI*.5
		var far:=rng.randf_range(6400.,9800.)
		var at:=Vector3(cos(a)*far,-120,sin(a)*far)
		g.bulb(at,Vector3(rng.randf_range(900,1700),rng.randf_range(420,1150),rng.randf_range(900,1700)),Color("1f3428").lerp(Color("3a4c5a"),rng.randf()),11,4,rng.randf())
	for i in 7: g.bulb(Vector3(-5200+1700*i+rng.randf_range(-400,400),-60,4300+rng.randf_range(0,2400)),Vector3(rng.randf_range(260,620),rng.randf_range(130,330),rng.randf_range(240,520)),Color("213a2a"),9,4,rng.randf())
	var node:=MeshInstance3D.new()
	node.mesh=g.finish()
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

# --- the railway --------------------------------------------------------------------------------------------------

func _relist(t:Dictionary,at:Vector2) -> void:
	for on in [false,true]:
		if on: t.at=at
		var reach:float=t.half.length()
		var a:=Vector2i(((t.at-Vector2(reach,reach))/cell).floor())
		var b:=Vector2i(((t.at+Vector2(reach,reach))/cell).floor())
		for x in range(a.x,b.x+1):
			for y in range(a.y,b.y+1):
				var c:=Vector2i(x,y)
				if on:
					if not cells.has(c): cells[c]=[]
					cells[c].append(t)
					continue
				var list:Array=cells.get(c,[])
				for i in range(list.size()-1,-1,-1): if is_same(list[i],t): list.remove_at(i)

func _move_train(s:Dictionary) -> void:
	var t:Dictionary=s.thing
	var at:=Vector2(RAIL_X,s.z)
	if Vector2i((at/cell).floor())!=Vector2i((t.at/cell).floor()) or t.at.distance_to(at)>cell: _relist(t,at)
	t.at=at
	# The model stands on end; on the rails it lies along z.
	t.xf=Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(RAIL_X,14.6,s.z-62.))
	if building: t.store.xf[t.i]=t.xf
	elif t.fall<0.: _show(t,t.xf)

func rail_ok(z:float) -> bool:
	var t=rails.get(roundi(z/50.))
	return t!=null and t.fall<0.

func _step_trains(dt:float) -> void:
	for s in trains:
		var t:Dictionary=s.thing
		if t.fall>=0.: continue
		# It stays a fair handful for longer than its size would allow.
		t.tough=clampf(.30*stage.hero.h,12.,46.)
		if not (rail_ok(s.z) and rail_ok(s.z+40.) and rail_ok(s.z-40.)):
			# The rail went from under it.
			fell(t,Vector2(1.,0.),stage.hero)
			continue
		s.wait-=dt
		if s.wait>0.: continue
		var next:float=s.z+s.way*s.speed*dt
		if not rail_ok(next+s.way*85.):
			s.way=-s.way
			s.wait=2.5
			continue
		s.z=next
		_move_train(s)

# --- breaking ---------------------------------------------------------------------------------------------------------

func dust(at:Vector3,size:float,color:=Color("#a9a59d")) -> void:
	super.dust(at,size,color.lerp(Color("#a5a29b"),.55))

# Buildings come down whole; the smallest ones next to a grown giant only leave a puff.
func fell(t:Dictionary,dir:Vector2,who) -> void:
	if t.down or t.fall>=0.: return
	var hero=stage.hero
	var mine:bool=who==hero
	if mine: won+=_price(t)
	if t.tough>.24*hero.h:
		super.fell(t,dir,who)
		if t.has("blast"): stage.blast_off(t)
		return
	t.fall=0.
	t.built=t.style
	t.style="squash"
	t.dir=dir if dir.length()>.1 else Vector2.RIGHT
	falling.append(t)
	_heap(t,true)
	if t.has("heap") or t.has("counts"): collapsed+=1
	if t.has("blast"): stage.blast_off(t)
	if not mine: return
	crumbs+=maxf(t.feed*pow(t.tough/hero.h/.7,1.3),.00135*clampf(t.tough/(.03*hero.h),.15,1.))*hero.prime
	stage.trodden(t)
	if hush>0: return
	hush=3
	dust(Vector3(t.at.x,t.h*.3,t.at.y),maxf(.9*t.tough,.07*hero.h))
	chips(Vector3(t.at.x,t.h*.5,t.at.y),.022*hero.h,t.tint,4,t.dir)
	arena.note("crumble",house_mark({"h":t.tough*2.,"at":t.at}),.45,Vector3(t.at.x,t.h*.4,t.at.y))
	if t.tough>9. and rng.randf()<.30: smoke(t.at,.8*t.tough)

func _price(t:Dictionary) -> float:
	var plan:float=4.*t.half.x*t.half.y if t.has("half") else 3.*t.r*t.r
	return plan*t.h*5.5e5*(.3 if t.has("tree") or t.has("grove") else 1.)

func step(dt:float) -> void:
	hush=maxi(0,hush-1)
	super.step(dt)
	_step_trains(dt)
	crumbs_in-=dt
	if crumbs>0. and crumbs_in<=0.:
		crumbs_in=.35
		var bite:=minf(crumbs,.06*stage.hero.prime)
		stage.swallow(bite)
		crumbs=0.
	if rng.randf()<dt*3.:
		for t in plants_:
			if t.fall<0. and rng.randf()<.6: stage.army.fx.smoke(Vector3(t.at.x,112.,t.at.y),30.,Color("#e6e8ea"))

func restore() -> void:
	for t in things: if t.has("built"): t.style=t.built
	super.restore()
	won=0.
	crumbs=0.
	for s in trains:
		s.z=s.from
		s.wait=0.
		s.thing.tough=12.
		_move_train(s)

# The front of the last explosion passes: gone, without any falling.
func sweep_away(t:Dictionary) -> void:
	if t.down or t.fall>=0.: return
	if not t.has("built"): t.built=t.style
	t.fall=0.
	t.down=true
	_show(t,Transform3D(Basis().scaled(Vector3.ZERO),t.xf.origin))
	_heap(t,true)
	if t.has("heap") or t.has("counts"): collapsed+=1

# What hits the ground also hits whatever is parked, flying or running there.
func smash(at:Vector3,r:float,power:float,dir:Vector2,who) -> bool:
	var hit:bool=false
	if who!=null and who==stage.hero:
		hit=stage.army.struck(at,r,dir)
		stage.traffic.struck(at,r,dir)
	return super.smash(at,r,power,dir,who) or hit

func _make_smoke() -> void:
	super._make_smoke()
	smokes[-1].visibility_aabb=AABB(Vector3(-900,-50,-900),Vector3(1800,1800,1800))

# Soldiers' rifles: thin tracers that do next to nothing.
func loose_arrow(from:Vector3,aim:Vector3,_speed:float,_harm:float,_size:=1.) -> void:
	if stage.army!=null: stage.army.fx.tracer(from,aim)

# --- food -----------------------------------------------------------------------------------------------------------------

func _tint(kind:String,material:String) -> Color:
	if kind=="scrap": return Color("#b98a4e")
	if kind=="bit" and material=="mineral": return Color("#c9843c")
	return super._tint(kind,material)

func _food_mesh(kind:String,material:String) -> Mesh:
	if kind!="scrap": return super._food_mesh(kind,material)
	if meshes.has(kind): return meshes[kind]
	# A knot of girders and concrete.
	var g:=Geo.new()
	Shapes.box(g,Vector3(0,-.2,0),Vector3(1.2,.7,1.1),Color("#8d8a84"))
	Shapes.box(g,Vector3(.35,.35,.1),Vector3(.7,.6,.6),Color("#a19c92"))
	for i in 7:
		var u:=Vector3(cos(i*2.4),.5+.4*sin(i*1.7),sin(i*2.4))
		g.tube(u*-.3,u*1.05,.09,.07,Color("#c0632f") if i%2 else Color("#6f747a"),5)
	meshes[kind]=g.finish()
	return meshes[kind]

func _morsel_for(at:Vector2,s:float,m:float) -> void:
	if dry(at)<10.: return
	_lay("scrap",at,s*rng.randf_range(.10,.24)*.5,m*rng.randf_range(.045,.085),"mineral",0.)
