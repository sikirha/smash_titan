extends "res://scripts/jurassic/forest.gd"
# The Medieval town at true size, in metres: a market square, streets of houses, a
# church, farms and hamlets, and a castle to the north with its own giant behind it.
# Buildings are `things` like the trees of the forest, only with a box for a plan.
# Each breaks by the ratio of the giant's height to its `tough`ness, so a house is a
# cliff at 2 m, a few punches at 4 m and a footstep at 12 m.

const Shapes := preload("res://scripts/medieval/town_shapes.gd")
const TOWN_EDGE := 430.
const GRID := 10.
const CHUNK := 56.
const NEAR := 78.               # houses with real walls and windows up to here
const SQUARE := 19.
const CORE := 86.               # radius of the town
const CASTLE := Vector2(0,-160)
const WARD := 42.               # half the side of the castle
const GATE := Vector2(0,-117)
const CHURCH := Vector2(39,-40)
const ARROWS := 180
const SIEGE := [Vector2(-36,-103),Vector2(38,-101),Vector2(-82,-84)]

const TOWN_CODE := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform vec3 hero = vec3(0.0);
uniform float body = 1.8;
varying vec3 w;
varying vec3 o;
varying vec3 on;
float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 91.7); }
float bayer(vec2 frag) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	ivec2 q = ivec2(mod(floor(frag), 4.0));
	return (float(m[q.y * 4 + q.x]) + 0.5) / 16.0;
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; o = VERTEX; on = NORMAL; }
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
	if (a < 0.9) {
		float along = abs(on.x) > abs(on.z) ? o.z : o.x;
		// Blocks, boards or tiles; the pattern fades before it can shimmer.
		vec2 size = a < 0.6 ? vec2(1.1, 0.55) : (a < 0.75 ? vec2(0.34, 40.0) : vec2(0.45, 0.42));
		vec2 q = vec2(along, o.y) / size;
		float row = floor(q.y);
		q.x += 0.5 * mod(row, 2.0);
		vec2 f = fract(q);
		vec2 d = min(f, 1.0 - f) * size;
		float px = max(fwidth(along), fwidth(o.y));
		float show = 1.0 - smoothstep(0.10, 0.45, px);
		float gap = 1.0 - smoothstep(0.015, 0.05 + px, min(d.x, d.y));
		float tone = 0.82 + 0.34 * hash(vec2(floor(q.x), row));
		tint *= mix(1.0, tone * (1.0 - 0.45 * gap), show);
	}
	ALBEDO = tint;
	ROUGHNESS = 1.0;
}
"""

const GROUND_CODE := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform float body = 1.8;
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
	float r = length(p);
	float far = -VERTEX.z;
	float big = noise(p * 0.03) * 0.6 + noise(p * 0.13) * 0.4;
	float mid = noise(p * 0.9);
	float g = 2.2 / body;
	float step_ = exp2(floor(log2(g)));
	float fine = mix(noise(p * step_), noise(p * step_ * 2.0), fract(log2(g)));
	fine = mix(fine, 0.5, clamp(far / (body * 60.0), 0.0, 1.0));
	vec3 grass = mix(vec3(0.17, 0.27, 0.09), vec3(0.33, 0.40, 0.15), big);
	// Fields around the town, striped by the plough.
	vec2 cell = floor(p / vec2(46.0, 34.0));
	float kind = hash(cell + 3.0);
	vec2 inside = abs(fract(p / vec2(46.0, 34.0)) - 0.5);
	float field = step(kind, 0.55) * smoothstep(108.0, 116.0, r) * (1.0 - smoothstep(290.0, 300.0, r)) * (1.0 - smoothstep(0.455, 0.475, max(inside.x, inside.y)));
	field *= smoothstep(52.0, 58.0, max(abs(p.x), abs(p.y + 160.0)));
	float stripe = 0.5 + 0.5 * sin((kind < 0.28 ? p.x : p.y) * 3.0);
	stripe = mix(stripe, 0.5, clamp(fwidth(p.x) * 1.5, 0.0, 1.0));
	vec3 crop = kind < 0.2 ? vec3(0.62, 0.49, 0.18) : (kind < 0.4 ? vec3(0.30, 0.38, 0.12) : vec3(0.34, 0.23, 0.14));
	vec3 c = mix(grass, crop * (0.78 + 0.4 * stripe), field);
	// Trodden earth of the town, four roads out of it, cobbles on the square.
	vec3 earth = mix(vec3(0.38, 0.29, 0.19), vec3(0.50, 0.40, 0.27), mid);
	float wob = (noise(p * 0.12) - 0.5) * 3.0;
	float road = min(abs(p.x + wob * step(20.0, r)), abs(p.y + wob * step(20.0, r)));
	float lane = 1.0 - smoothstep(3.0, 4.4, road);
	lane *= 1.0 - smoothstep(330.0, 360.0, r);
	lane *= p.y < -203.0 ? 0.0 : 1.0;
	float town = 1.0 - smoothstep(80.0, 96.0, r + wob * 3.0);
	float yard = 1.0 - smoothstep(38.0, 42.0, max(abs(p.x), abs(p.y + 160.0)));
	c = mix(c, earth, max(max(lane, town * (0.55 + 0.45 * smoothstep(0.35, 0.6, noise(p * 0.21)))), yard));
	vec2 q = p / vec2(0.36, 0.27);
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 f = abs(fract(q) - 0.5);
	float px = fwidth(p.x);
	float stone = 1.0 - smoothstep(0.36, 0.49, length(pow(f * 2.0, vec2(3.0))) * 0.5 + 0.02);
	vec3 cobble = vec3(0.255, 0.225, 0.185) * (0.7 + 0.6 * hash(floor(q)));
	cobble = mix(vec3(0.235, 0.205, 0.165), mix(vec3(0.125, 0.100, 0.075), cobble, stone), 1.0 - smoothstep(0.08, 0.3, px));
	c = mix(c, cobble, 1.0 - smoothstep(18.4, 19.4, r + (mid - 0.5)));
	ALBEDO = c * (0.76 + 0.48 * fine);
	ROUGHNESS = 1.0;
}
"""

# Light by chapter: morning at the market, smoke and a red sky at the end.
const DAY := [
	{"sun":Color("#ffe9c4"),"power":1.15,"top":Color("#4a8fc7"),"low":Color("#d3dcda"),"fog":Color("#9fb4bf"),"thick":.0011,"tilt":Vector3(-.78,-.62,0)},
	{"sun":Color("#ffe9c4"),"power":1.15,"top":Color("#4a8fc7"),"low":Color("#d3dcda"),"fog":Color("#9fb4bf"),"thick":.0011,"tilt":Vector3(-.80,-.55,0)},
	{"sun":Color("#fff0d0"),"power":1.2,"top":Color("#4a8bc0"),"low":Color("#d3d9d2"),"fog":Color("#9fb1b8"),"thick":.0010,"tilt":Vector3(-.92,-.35,0)},
	{"sun":Color("#ffe2ae"),"power":1.15,"top":Color("#5684a8"),"low":Color("#e8cfa4"),"fog":Color("#b8a98f"),"thick":.0011,"tilt":Vector3(-.80,.10,0)},
	{"sun":Color("#ffc682"),"power":1.1,"top":Color("#5a6f90"),"low":Color("#eab37c"),"fog":Color("#b08d70"),"thick":.0010,"tilt":Vector3(-.62,.45,0)},
	{"sun":Color("#ffb48a"),"power":1.1,"top":Color("#4b4566"),"low":Color("#e07f52"),"fog":Color("#96604c"),"thick":.0009,"tilt":Vector3(-.50,.70,0)},
]

# What a later town answers its own way (scripts/egypt/nile.gd).
var rim := TOWN_EDGE            # how far the land goes
var keep_at := CASTLE           # the stronghold and the gate into it
var gate_at := GATE
var refuge := Vector2(0,-150)   # where the people hide
var days := DAY
var cell := GRID                # side of a square in the list of what stands where
var chunk := CHUNK              # side of what is drawn in one go
var near_far := NEAR            # where the plain model takes over
var shade := Vector3(24.,46.,430.)  # reach of shadows: in body heights, least, most
var haste := 1.                 # how much faster than here buildings come down

var town_mat:ShaderMaterial
var goods := []                 # fruit of a stall or a tree: {thing, kind, at, r, wait}
var stamp := 0
var heaps := []                 # rubble slots
var engines := []               # trebuchets and ballistae that shoot
var mills := []
var boulders := []
var arrows := []
var arrow_mm:MultiMesh
var smokes := []
var smoke_next := 0
var smoking := []
var air:Environment
var day := 0.
var collapsed := 0
var buildings := 0
var people = null
var towers := []                # what holds the castle: chapter 4
var bell_left := 0.

# Roofs are not for standing on; houses are walked through or broken.
func _init() -> void:
	ledges=false

func build() -> void:
	rng.seed=1348
	plants=Plants.new()
	plants.rng.seed=77
	kit=JSON.parse_string(FileAccess.get_file_as_string(KIT+"kit.json"))
	leaf_mat=ShaderMaterial.new()
	leaf_mat.shader=Shader.new()
	leaf_mat.shader.code=LEAF_CODE.replace("mix(2.6, 0.75, t)","mix(1.25, 0.8, t)")
	leaf_mat.set_shader_parameter("sway",.12)
	stone_mat=leaf_mat.duplicate()
	stone_mat.set_shader_parameter("sway",0.)
	town_mat=ShaderMaterial.new()
	town_mat.shader=Shader.new()
	town_mat.shader.code=TOWN_CODE
	_sky()
	_ground()
	_library()
	_castle()
	_town()
	_country()
	_horizon()
	_commit()
	_debris()
	for i in 22: _make_dust()
	for p in dust_pool: p.mesh.material.billboard_keep_scale=true
	for i in 9: _make_smoke()
	_make_arrows()
	plants.free()
	building=false

func _sky() -> void:
	super._sky()
	for n in get_children():
		if n is WorldEnvironment: air=n.environment
	air.ambient_light_energy=.8
	sun.shadow_bias=.08
	light_the_day(0.,true)

# Colours of the hour, sliding from one chapter to the next.
func light_the_day(to:float,at_once:=false) -> void:
	if not at_once and absf(to-day)<.002: return
	day=to if at_once else lerpf(day,to,.012)
	var a:Dictionary=days[clampi(int(day),0,days.size()-1)]
	var b:Dictionary=days[clampi(int(day)+1,0,days.size()-1)]
	var k:=clampf(day-floorf(day),0.,1.)
	sun.light_color=a.sun.lerp(b.sun,k)
	sun.light_energy=lerpf(a.power,b.power,k)
	sun.rotation=a.tilt.lerp(b.tilt,k)
	var sky:ProceduralSkyMaterial=air.sky.sky_material
	sky.sky_top_color=a.top.lerp(b.top,k)
	sky.sky_horizon_color=a.low.lerp(b.low,k)
	sky.ground_horizon_color=a.low.lerp(b.low,k)
	air.fog_light_color=a.fog.lerp(b.fog,k)
	air.fog_density=lerpf(a.thick,b.thick,k)

func ground_code() -> String:
	return GROUND_CODE

func _ground() -> void:
	var mesh:=PlaneMesh.new()
	mesh.size=Vector2(3600,3600)
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	near_ground=ShaderMaterial.new()
	near_ground.shader=Shader.new()
	near_ground.shader.code=ground_code()
	node.material_override=near_ground
	add_child(node)

# --- meshes ------------------------------------------------------------------------------------

func _store(name:String,mesh:Mesh,info:={}) -> void:
	stores[name]={"mesh":mesh,"xf":[],"colors":[],"slots":[],"mat":town_mat,"far":null,"end":0.,"shadow":true,"solid":true}
	stores[name].merge(info,true)

func _shape(name:String,f:Callable,info:={}) -> void:
	var g:=Geo.new()
	f.call(g)
	_store(name,g.finish(),info)

func _library() -> void:
	for i in 3: _shape("stall%d" % i,Shapes.stall.bind([Color(.76,.20,.16),Color(.20,.38,.62),Color(.80,.58,.16)][i]))
	_shape("well",Shapes.well)
	_shape("hay",Shapes.hay)
	_shape("barrel",Shapes.barrel,{"end":170.})
	_shape("apple_tree",Shapes.fruit_tree,{"mat":leaf_mat})
	_shape("oak",Shapes.oak,{"mat":leaf_mat})
	_shape("pine",Shapes.pine,{"mat":leaf_mat})
	_shape("barn",Shapes.barn)
	_shape("windmill",Shapes.windmill)
	_shape("nave",Shapes.nave)
	_shape("belfry",Shapes.belfry)
	_shape("rampart",Shapes.rampart.bind(10.7))
	_shape("tower",Shapes.round_tower.bind(Vector3.ZERO,4.6,19.,Shapes.WALL,Color(.55,.18,.15,Shapes.TILE),7.))
	_shape("gatehouse",Shapes.gatehouse)
	_shape("keep",Shapes.keep)
	_shape("trebuchet",Shapes.trebuchet)
	_shape("ballista",Shapes.ballista)
	_shape("rubble",Shapes.rubble)
	_make("grass",func(g):
		for i in 7:
			var a:=TAU*i/7.
			var lean:=Vector3(cos(a),0,sin(a))
			g.leaf(lean*.08,lean*(.30+.08*(i%3))+Vector3.UP*(.7+.3*((i*5)%7)/6.),.045,.05,Color("7da04a") if i%2 else Color("5c8a3e")))
	_make("wheat",func(g):
		for i in 9:
			var a:=TAU*i/9.
			var foot:=Vector3(cos(a),0,sin(a))*(.12+.10*(i%3))
			g.leaf(foot,foot*1.5+Vector3.UP*(.85+.05*(i%4)),.03,.02,Color("d9b451") if i%2 else Color("c49a3c")))
	for n in ["grass","wheat"]: stores[n].merge({"mat":leaf_mat,"far":null,"end":70. if n=="grass" else 150.,"shadow":false,"slots":[]},true)
	_kit_house("cottage",4.,6.,1,"Roof_RoundTiles_4x6","Roof_Front_Brick4",3.72,Color("#f3e3c2"),Color("#8a6a45"))
	_kit_house("home_a",6.,6.,1,"Roof_RoundTiles_6x6","Roof_Front_Brick6",4.89,Color("#f4ddb4"),Color("#b8593d"))
	_kit_house("home_b",6.,8.,1,"Roof_RoundTiles_6x8","Roof_Front_Brick6",4.89,Color("#ebe2cd"),Color("#96503a"))
	_kit_house("tall_a",6.,6.,2,"Roof_RoundTiles_6x6","Roof_Front_Brick6",4.89,Color("#eed7b0"),Color("#a34a36"))
	_kit_house("tall_b",6.,8.,2,"Roof_RoundTiles_6x8","Roof_Front_Brick6",4.89,Color("#f1e6cf"),Color("#6d7884"))
	_kit_house("inn",8.,10.,2,"Roof_RoundTiles_8x10","Roof_Front_Brick8",6.,Color("#efd2a0"),Color("#8c4331"))
	for pair in [["crate","Prop_Crate"],["fence","Prop_WoodenFence_Single"],["wagon","Prop_Wagon"]]:
		_store(pair[0],kit_mesh(pair[1]),{"mat":null,"end":130.})

# A house of the kit for the eye close by, a plain one of the same size for afar.
func _kit_house(name:String,w:float,l:float,floors:int,roof:String,front:String,rise:float,plaster:Color,tiles:Color) -> void:
	var tools:={}
	var put:=func(piece:String,xf:Transform3D,tint:=Color.WHITE):
		var mesh:Mesh=load(KIT+piece+".res")
		for s in mesh.get_surface_count():
			var m=mesh.surface_get_name(s)
			var c:Color=tint if m in ["MI_Plaster","MI_RoundTiles"] else Color.WHITE
			var key:="%s|%s" % [m,c.to_html()]
			if not tools.has(key):
				var mat:ShaderMaterial=_material(m).duplicate()
				var base:Color=mat.get_shader_parameter("tint")
				mat.set_shader_parameter("tint",base*c)
				mat.set_shader_parameter("tinted",.35)
				veils.append(mat)
				var st:=SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.set_material(mat)
				tools[key]=st
			tools[key].append_from(mesh,s,xf)
	var nx:=int(w/2.)
	var nz:=int(l/2.)
	for side in 4:
		var normal:Vector3=[Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD][side]
		var count:=nz if side<2 else nx
		var depth:=(w if side<2 else l)*.5
		var face:=Basis(Vector3.UP,atan2(normal.x,normal.z))
		for f in floors:
			for k in count:
				var o:=normal*(depth-.1)+face.x*((k+.5)*2.-count)+Vector3.UP*f*STOREY
				var xf:=Transform3D(face,o)
				if side==2 and f==0 and k==count/2:
					put.call("Wall_Plaster_Door_Flat",xf,plaster)
					put.call("Door_1_Flat",xf)
				elif (k+f+side)%2==0:
					put.call("Wall_Plaster_Window_Wide_Flat" if f==0 else "Wall_Plaster_Window_Thin_Round",xf,plaster)
					put.call("Window_Wide_Flat1" if f==0 else "Window_Thin_Round1",xf)
					if f==0: put.call("WindowShutters_Wide_Flat_Open",xf)
				else: put.call("Wall_Plaster_Straight_Base" if f==0 else "Wall_Plaster_WoodGrid",xf,plaster)
			put.call("Corner_Exterior_Wood",Transform3D(Basis(),normal*depth+face.x*(l if side<2 else w)*.5+Vector3.UP*f*STOREY))
	var top:=floors*STOREY
	var box:Dictionary=kit.pieces[roof]
	var centre:=Vector3(float(box.pos[0])+float(box.size[0])*.5,0,float(box.pos[2])+float(box.size[2])*.5)
	put.call(roof,Transform3D(Basis(),Vector3.UP*top-centre),tiles)
	for e in [-1.,1.]: put.call(front,Transform3D(Basis(Vector3.UP,0. if e>0. else PI),Vector3(0,top,e*(l*.5-.1))),plaster)
	put.call("Prop_Chimney2",Transform3D(Basis(),Vector3(1.2,top+.3,-l*.2)))
	var mesh:=ArrayMesh.new()
	for key in tools: tools[key].commit(mesh)
	var g:=Geo.new()
	Shapes.house_far(g,w,l,top,rise,plaster,tiles,floors)
	_store(name,mesh,{"far":g.finish(),"mat":null,"half":Vector2(w,l)*.5,"high":top+rise})

# --- placing -----------------------------------------------------------------------------------------

# yaw: where the front looks. Every thing is listed in all squares it touches.
func place(kind:String,at:Vector2,yaw:float,info:={},size:=1.) -> Dictionary:
	var store:Dictionary=stores[kind]
	# Later towns stretch one model to many sizes (`stretch`) and paint it (`paint`).
	var xf:=Transform3D(Basis(Vector3.UP,yaw)*Basis.from_scale(info.get("stretch",Vector3.ONE*size)),Vector3(at.x,0,at.y))
	var thing:={"kind":kind,"at":at,"yaw":yaw,"h":2.*size,"r":0.,"hp":1.5,"max":1.5,"store":store,"i":store.xf.size(),"xf":xf,"fall":-1.,"dir":Vector2.RIGHT,"down":false,"worth":0.,"feed":.15,"material":"wood","special":0.,"tint":Color("#a5865c"),"soft":false,"tough":1.,"style":"squash","stamp":0}
	thing.merge(info,true)
	thing.max=thing.hp
	store.xf.append(xf)
	store.colors.append(Color(info.get("paint",Color.WHITE)).darkened(rng.randf()*.14))
	things.append(thing)
	var reach:float=thing.half.length() if thing.has("half") else thing.r
	var a:=Vector2i(((at-Vector2(reach,reach))/cell).floor())
	var b:=Vector2i(((at+Vector2(reach,reach))/cell).floor())
	for x in range(a.x,b.x+1):
		for y in range(a.y,b.y+1):
			var c:=Vector2i(x,y)
			if not cells.has(c): cells[c]=[]
			cells[c].append(thing)
	if thing.get("home",false) or thing.has("pillar") or thing.style=="tower":
		thing.heap=stores.rubble.xf.size()
		var wide:Vector2=(thing.half*2.35 if thing.has("half") else Vector2.ONE*thing.r*3.)
		stores.rubble.xf.append(Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3(wide.x,_mound(thing),wide.y)),xf.origin))
		stores.rubble.colors.append(Color.WHITE)
		buildings+=1
	return thing

# Height of the rubble a building leaves.
func _mound(thing:Dictionary) -> float:
	return minf(9.,thing.h*.75)

func near(at:Vector2,reach:float) -> Array:
	stamp+=1
	var out:=[]
	var a:=Vector2i(((at-Vector2(reach,reach))/cell).floor())
	var b:=Vector2i(((at+Vector2(reach,reach))/cell).floor())
	for x in range(a.x,b.x+1):
		for y in range(a.y,b.y+1):
			for t in cells.get(Vector2i(x,y),[]):
				if t.stamp==stamp: continue
				t.stamp=stamp
				out.append(t)
	return out

func free_spot(at:Vector2,gap:float) -> bool:
	for t in near(at,gap):
		if not t.soft and not t.down and offset(t,at).length()<gap+t.r: return false
	return true

# From the nearest point of the plan to `at`. Inside a building it points to the
# nearest wall, almost without length.
func offset(t:Dictionary,at:Vector2) -> Vector2:
	if not t.has("half"): return at-t.at
	var x:=Vector2(cos(t.yaw),-sin(t.yaw))
	var z:=Vector2(sin(t.yaw),cos(t.yaw))
	var off:Vector2=at-t.at
	var p:=Vector2(off.dot(x),off.dot(z))
	var q:=p.clamp(-t.half,t.half)
	if p!=q: return x*(p.x-q.x)+z*(p.y-q.y)
	var depth:Vector2=t.half-p.abs()
	return (x*(1. if p.x>=0. else -1.) if depth.x<depth.y else z*(1. if p.y>=0. else -1.))*.001

const HOMES := {"cottage":[3.8,1.5],"home_a":[4.6,1.7],"home_b":[4.8,1.9],"tall_a":[6.2,2.4],"tall_b":[6.6,2.6],"inn":[7.6,3.2]}

func _home(kind:String,at:Vector2,yaw:float) -> Dictionary:
	var s:Dictionary=stores[kind]
	return place(kind,at,yaw,{"half":s.half,"h":s.high,"tough":HOMES[kind][0],"hp":HOMES[kind][1],"home":true,"style":"cave","feed":.17,"tint":Color("#d8c39a")})

func _tree(kind:String,at:Vector2,size:float) -> Dictionary:
	var tall:float={"oak":8.4,"pine":12.,"apple_tree":3.9}[kind]*size
	return place(kind,at,rng.randf()*TAU,{"h":tall,"r":({"oak":.42,"pine":.32,"apple_tree":.2}[kind])*size,"tough":tall*(.36 if kind!="apple_tree" else .52),"tree":true,"style":"tree","hp":1.7,"feed":.09,"tint":Color("#6b5a40")},size)

func _castle() -> void:
	var stone:={"material":"mineral","tint":Color("#a49a86")}
	var wall:=stone.merged({"half":Vector2(5.35,1.4),"h":10.,"tough":9.,"hp":2.6,"home":true,"style":"cave","feed":.14})
	for side in 4:
		var out:=Vector2(0,1).rotated(side*PI*.5)
		var along:=out.orthogonal()
		for k in range(-3,4):
			if side==0 and absi(k)==0: continue
			var shift:=10.7*k+(1.2*signf(k) if side==0 else 0.)
			place("rampart",CASTLE+out*WARD+along*shift,atan2(out.x,out.y),wall)
		var c:=CASTLE+(out+along)*WARD
		var t:=place("tower",c,0.,stone.merged({"r":5.,"h":27.,"tough":12.5,"hp":3.6,"style":"tower","pillar":true,"feed":.16,"special":1.}))
		towers.append(t)
	var gate:=place("gatehouse",CASTLE+Vector2(0,WARD),0.,stone.merged({"half":Vector2(8.8,3.6),"h":21.,"tough":11.5,"hp":3.4,"home":true,"style":"cave","feed":.16,"special":1.,"gate":true}))
	towers.append(gate)
	place("keep",CASTLE+Vector2(0,-9),0.,stone.merged({"half":Vector2(13,13),"h":37.,"tough":18.5,"hp":7.,"home":true,"style":"cave","feed":.17,"special":3.,"keep":true}))
	for s in [-1.,1.]:
		_home("tall_b",CASTLE+Vector2(s*29,-14),-s*PI*.5)
		_home("home_b",CASTLE+Vector2(s*28,12),-s*PI*.5)
		_engine("trebuchet",CASTLE+Vector2(s*16,22),0.)
		_engine("ballista",CASTLE+Vector2(s*20,34),0.)
	for at in SIEGE: _engine("trebuchet",at,atan2(-at.x,-at.y)).siege=true
	for at in [Vector2(-10,-94),Vector2(10,-94),Vector2(-90,8),Vector2(92,-6)]: _engine("ballista",at,atan2(-at.x,-at.y))

func _engine(kind:String,at:Vector2,yaw:float) -> Dictionary:
	var big:=kind=="trebuchet"
	var t:=place(kind,at,yaw,{"half":Vector2(1.8,3.4) if big else Vector2(.9,1.2),"h":7.4 if big else 1.9,"tough":4.6 if big else 1.5,"hp":3.4 if big else 1.4,"feed":.13,"engine":true,"wait":rng.randf_range(1.,5.),"cock":0.})
	if big:
		t.arm=MeshInstance3D.new()
		var g:=Geo.new()
		Shapes.treb_arm(g)
		t.arm.mesh=g.finish()
		t.arm.material_override=town_mat
		add_child(t.arm)
	engines.append(t)
	return t

func _town() -> void:
	var gap_n:=func(at:Vector2) -> bool: return absf(at.x)<7.5 or absf(at.y)<7.5
	place("well",Vector2(0,-4.5),0.,{"r":1.3,"h":3.3,"tough":2.2,"hp":1.8,"material":"mineral","style":"cave","tint":Color("#9b978a")})
	for i in 11:
		var a:=TAU*(i+.5)/11.
		var at:=Vector2.from_angle(a)*12.2
		if absf(at.x)<2.6 and at.y>0.: continue
		_stall(at,atan2(-at.x,-at.y),i%3)
	for r in [31.,48.,64.,80.]:
		var a:=rng.randf()
		var stop:=a+TAU
		while a<stop:
			var kinds:=["home_a","home_b","tall_a","tall_b","inn","tall_a"] if r<50. else ["cottage","home_a","home_b","tall_a","cottage"]
			var kind:String=kinds[rng.randi()%kinds.size()]
			var half:Vector2=stores[kind].half
			var out:=Vector2.from_angle(a+(half.x+1.)/r)
			var at:Vector2=out*(r+rng.randf_range(-.8,.8))
			a+=(half.x*2.+rng.randf_range(2.2,5.))/r
			if gap_n.call(at) or at.distance_to(CHURCH)<23. or rng.randf()<.07:
				if not gap_n.call(at) and at.distance_to(CHURCH)>23.: _yard(at)
				continue
			_home(kind,at,atan2(-out.x,-out.y)+(PI if rng.randf()<.35 else 0.)+rng.randf_range(-.06,.06))
	place("nave",CHURCH,0.,{"half":Vector2(6.6,12.),"h":15.,"tough":9.5,"hp":4.2,"home":true,"style":"cave","material":"mineral","feed":.17,"special":1.,"tint":Color("#b3a78f")})
	place("belfry",CHURCH+Vector2(-9.8,8.6),0.,{"half":Vector2(3.3,3.3),"h":33.,"tough":9.,"hp":3.6,"style":"tower","material":"mineral","feed":.16,"tint":Color("#b3a78f"),"bell":true})
	# Loose things along the streets: to lift, throw and trample.
	for i in 90:
		var at:=ring_point(SQUARE+3.,CORE+4.)
		if not free_spot(at,1.1): continue
		var k:=rng.randf()
		if k<.40: place("crate",at,rng.randf()*TAU,{"r":.6,"h":1.05,"tough":.9,"hp":1.,"feed":.05,"tint":Color("#a98352")})
		elif k<.72: place("barrel",at,0.,{"r":.38,"h":.95,"tough":.8,"hp":1.,"feed":.05,"tint":Color("#94683d")})
		elif k<.88: place("wagon",at,rng.randf()*TAU,{"half":Vector2(.9,1.7),"h":1.5,"tough":1.5,"hp":1.3,"feed":.08,"tint":Color("#8d6a42")})
		else: _hay(at)
	# The cart the giant wakes up beside.
	place("wagon",Vector2(3.0,7.6),.5,{"half":Vector2(.9,1.7),"h":1.5,"tough":1.5,"hp":1.3,"feed":.08,"tint":Color("#8d6a42")})
	_hay(Vector2(-3.4,8.4))

func _hay(at:Vector2) -> void:
	place("hay",at,rng.randf()*TAU,{"r":1.1,"h":2.,"tough":1.2,"hp":1.,"feed":.08,"tint":Color("#d9b451")})

func _yard(at:Vector2) -> void:
	_tree("apple_tree",at,rng.randf_range(.9,1.15))
	_pick(things[-1])
	if rng.randf()<.6: _hay(at+Vector2(2.8,.6))

func _stall(at:Vector2,yaw:float,look:int) -> void:
	var t:=place("stall%d" % look,at,yaw,{"half":Vector2(1.45,.95),"h":2.7,"tough":1.55,"hp":1.1,"feed":.09,"tint":Color("#c99a5c"),"stall":true})
	for k in 7:
		var p:Vector3=t.xf*Vector3(-1.1+.37*k,1.04,.62-.22*(k%2))
		goods.append({"thing":t,"kind":["apple","pear","bread","cheese"][(look+k/3)%4],"at":p,"r":rng.randf_range(.09,.13),"wait":0.,"p":null})

# Ripe fruit under a tree.
func _pick(t:Dictionary) -> void:
	for k in 3:
		var p:Vector2=t.at+Vector2.from_angle(k*2.1+t.yaw)*1.25
		goods.append({"thing":t,"kind":"apple","at":Vector3(p.x,.11,p.y),"r":.11,"wait":0.,"p":null})

func _country() -> void:
	# The orchard to the west, farms and hamlets around, windmills on the fields.
	for x in 6:
		for y in 6:
			_tree("apple_tree",Vector2(-150+x*8.+rng.randf(),30+y*8.+rng.randf()),rng.randf_range(.9,1.2))
			if (x+y)%2==0: _pick(things[-1])
	for at in [Vector2(128,70),Vector2(-118,-70),Vector2(150,-60),Vector2(-70,140),Vector2(80,160),Vector2(-190,-30),Vector2(210,60)]:
		place("barn",at,rng.randf()*TAU,{"half":Vector2(4.6,6.6),"h":8.,"tough":5.2,"hp":2.1,"home":true,"style":"cave","feed":.17,"tint":Color("#8f4a33")})
		for k in 5: 
			var q:Vector2=at+Vector2.from_angle(k*1.3)*rng.randf_range(10.,17.)
			if free_spot(q,1.4): _hay(q)
		_home("home_b",at+Vector2(15,4),rng.randf()*TAU)
	for at in [Vector2(118,-108),Vector2(-128,100),Vector2(176,110),Vector2(-205,60)]:
		var t:=place("windmill",at,atan2(-at.x,-at.y),{"r":3.8,"h":15.4,"tough":7.,"hp":2.8,"style":"tower","pillar":true,"feed":.17,"tint":Color("#d8ccb0")})
		var g:=Geo.new()
		Shapes.sails(g)
		var node:=MeshInstance3D.new()
		node.mesh=g.finish()
		node.material_override=town_mat
		node.position=t.xf*Vector3(0,12.4,3.4)
		add_child(node)
		mills.append({"node":node,"thing":t,"turn":rng.randf()*TAU})
	for c in [Vector2(0,262),Vector2(258,-40),Vector2(-262,120),Vector2(235,220),Vector2(-215,-190),Vector2(190,-215)]:
		for k in 6:
			var at:Vector2=c+Vector2.from_angle(k*TAU/6.+.3)*rng.randf_range(13.,17.)
			_home(["cottage","home_a","cottage","home_b"][rng.randi()%4],at,atan2(c.x-at.x,c.y-at.y))
		_hay(c)
	var count:=0
	for i in 2600:
		if count>=330: break
		var at:=ring_point(100.,TOWN_EDGE+90.)
		var r:=at.length()
		# Mostly woods at the rim, a few trees along the fields.
		if r<300. and rng.randf()<.86: continue
		if absf(at.x)<9. or absf(at.y)<9. or (at-CASTLE).length()<78. or absf(at.x)<48. and at.y<-190. and at.y>-330.: continue
		if not free_spot(at,3.6): continue
		_tree("oak" if rng.randf()<.55 else "pine",at,rng.randf_range(.8,1.35))
		count+=1
	for i in 200:
		var at:=ring_point(92.,250.)
		var cell:=(at/Vector2(46,34)).floor()
		for k in 9:
			var q:=(cell+Vector2(rng.randf_range(.08,.92),rng.randf_range(.08,.92)))*Vector2(46,34)
			if absf(q.x)>7. and absf(q.y)>7. and (q-CASTLE).length()>70.: decorate("wheat" if i%2 else "grass",q,rng.randf_range(.6,1.),1.6)
	for i in 700:
		var at:=ring_point(20.,130.)
		if absf(at.x)>5. and absf(at.y)>5. and free_spot(at,.6): decorate("grass",at,rng.randf_range(.18,.42),1.5)

func _horizon() -> void:
	var g:=Geo.new()
	for i in 44:
		var a:=TAU*i/44.
		var far:=rng.randf_range(690.,900.)
		g.bulb(Vector3(cos(a)*far,-26,sin(a)*far),Vector3(rng.randf_range(90,170),rng.randf_range(44,110),rng.randf_range(90,170)),Color("2f4a38").lerp(Color("4d626e"),rng.randf()),10,4,rng.randf())
	var node:=MeshInstance3D.new()
	node.mesh=g.finish()
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

# --- drawing -------------------------------------------------------------------------------------------

func _commit() -> void:
	for name in stores:
		var store:Dictionary=stores[name]
		var groups:={}
		store.slots=[]
		store.slots.resize(store.xf.size())
		for i in store.xf.size():
			var p:Vector3=store.xf[i].origin
			var key:=Vector2i(roundi(p.x/chunk),roundi(p.z/chunk))
			if not groups.has(key): groups[key]=[]
			groups[key].append(i)
			store.slots[i]=[]
		for key in groups:
			var levels:=[[store.mesh,0.,near_far if store.far!=null else store.end]]
			if store.far!=null: levels.append([store.far,near_far,0.])
			for l in levels.size():
				var mm:=MultiMesh.new()
				mm.transform_format=MultiMesh.TRANSFORM_3D
				mm.use_colors=true
				mm.mesh=levels[l][0]
				mm.instance_count=groups[key].size()
				for k in groups[key].size():
					var i:int=groups[key][k]
					mm.set_instance_transform(k,store.xf[i] if name!="rubble" else Transform3D(Basis().scaled(Vector3.ZERO),store.xf[i].origin))
					mm.set_instance_color(k,store.colors[i])
					store.slots[i].append([mm,k])
				var node:=MultiMeshInstance3D.new()
				node.multimesh=mm
				node.visibility_range_begin=levels[l][1]
				node.visibility_range_end=levels[l][2]
				if l==1 or store.mat!=null: node.material_override=store.mat if l==0 else town_mat
				if not store.shadow: node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if name=="rubble": node.custom_aabb=AABB(Vector3(key.x*chunk-chunk,-1,key.y*chunk-chunk),Vector3(chunk*2.,14.+chunk*.1,chunk*2.))
				add_child(node)

func _show(thing:Dictionary,xf:Transform3D) -> void:
	for s in thing.store.slots[thing.i]: s[0].set_instance_transform(s[1],xf)

func _heap(thing:Dictionary,on:bool) -> void:
	if not thing.has("heap"): return
	var xf:Transform3D=stores.rubble.xf[thing.heap]
	for s in stores.rubble.slots[thing.heap]: s[0].set_instance_transform(s[1],xf if on else Transform3D(Basis().scaled(Vector3.ZERO),xf.origin))

func watch(hero) -> void:
	super.watch(hero)
	var at:Vector3=hero.position+Vector3.UP*.5*hero.h
	town_mat.set_shader_parameter("hero",at)
	town_mat.set_shader_parameter("body",hero.h)
	for m in veils:
		m.set_shader_parameter("hero",at)
		m.set_shader_parameter("body",hero.h)
	sun.directional_shadow_max_distance=clampf(shade.x*hero.h,shade.y,shade.z)

# --- breaking things ----------------------------------------------------------------------------------------

func limit(f) -> void:
	var flat:=Vector2(f.position.x,f.position.z)
	if flat.length()>rim:
		flat=flat.normalized()*rim
		f.position.x=flat.x
		f.position.z=flat.y

# A body among houses: far bigger ones walk right through, the rest are stopped and
# break what they run or are thrown into.
func collide(f,_force:float) -> Vector2:
	limit(f)
	var push:=Vector2.ZERO
	var r:float=f.radius()
	var mine:bool=stage!=null and f==stage.hero
	for t in near(f.at(),r+.3):
		if t.down or t.fall>=0. or t.get("base",0.)>f.lift+.85*f.h: continue
		var off:=offset(t,f.at())
		var gap:float=off.length()-t.r-r
		if gap>=0.: continue
		if f.h>t.tough*(2.1 if mine else 1.9):
			if not mine and f.has_method("person"): continue
			fell(t,f.vel.normalized() if f.vel.length()>.01 else f.facing,f)
			continue
		if f.lift>t.h*.9: continue
		var run:float=f.rush if f.charged and f.vel.normalized().dot(-off.normalized())>.6 else 0.
		if f.state in ["thrown","charge"] or f.state=="hurt" and f.vel.length()>1.2*f.h or run>0.:
			if run>0.: f.spend_rush(.5)
			var broke:=hurt(t,(1.1 if run==0. else .8+.8*run)*pow(f.h/t.tough,2.),f.vel.normalized(),f)
			if f.has_method("crashed"): f.crashed(t,broke)
			if broke: continue
			if run>0.: f.spend_rush()
		var n:=off.normalized()
		f.position.x-=n.x*gap
		f.position.z-=n.y*gap
		push=n
	return push

# Every blow, stamp, landing and thrown thing comes through here, so it is also
# where the crowd is hit.
func smash(at:Vector3,r:float,power:float,dir:Vector2,who) -> bool:
	var hit:bool=people!=null and people.struck(at,r,power,dir,who)
	return super.smash(at,r,power,dir,who) or hit

func hurt(t:Dictionary,power:float,dir:Vector2,who) -> bool:
	t.hp-=power
	if t.hp<=0.:
		fell(t,dir,who)
		return true
	if power>.03:
		var size:float=who.h if who!=null else t.tough
		var from:Vector2=who.at() if who!=null else t.at+dir
		var skin:Vector2=from-offset(t,from)
		var at:=Vector3(skin.x,minf(t.h*.5,.65*size),skin.y)
		chips(at,.07*size,t.tint,6,-dir)
		dust(at,.16*size,Color("#d8caa2"))
		arena.note("crack",house_mark({"h":t.h,"at":skin}),clampf(power,.35,1.2),at)
		if t.style!="squash": falling.append({"shake":t,"t":0.,"push":dir})
	return false

# How it stands with some of its strength gone.
func _worn(t:Dictionary) -> Transform3D:
	var k:float=clampf(1.-t.hp/t.max,0.,1.)
	if t.fall>=0. or k<.02: return t.xf
	var side:=1. if (t.i%2)==0 else -1.
	return Transform3D(t.xf.basis*Basis(Vector3.BACK,.05*k*side)*Basis(Vector3.RIGHT,.03*k),t.xf.origin+Vector3.DOWN*.05*k*t.h)

func fell(t:Dictionary,dir:Vector2,who) -> void:
	if t.down or t.fall>=0.: return
	var hero=stage.hero
	var mine:bool=who==hero
	t.fall=0.
	t.dir=dir.normalized() if dir.length()>.1 else Vector2.RIGHT
	falling.append(t)
	if t.has("arm"): t.arm.hide()
	var size:float=minf(t.tough,1.5*hero.h)
	var from:Vector2=hero.at() if mine else t.at
	var skin:Vector2=t.at+(from-t.at).limit_length(maxf(t.r,t.half.length()*.7 if t.has("half") else 0.))
	var at:=Vector3(skin.x,minf(t.h*.25,.6*hero.h),skin.y)
	chips(at,.10*size,t.tint,12,t.dir)
	dust(Vector3(t.at.x,t.h*.2,t.at.y),.42*t.tough,Color("#cdbb95"))
	arena.note("crumble" if t.tough>.5*hero.h else "crack",house_mark({"h":t.tough,"at":t.at}),clampf(t.tough/hero.h,.3,1.4),at)
	if t.has("heap") or t.has("counts"): collapsed+=1
	if mine:
		stage.cracked()
		# A meal is worth what the building is to this body, whoever wrote its size.
		t.worth=t.feed*pow(clampf(t.tough/hero.h/.7,0.,1.),1.3)*hero.prime
		if t.worth>.0015*hero.prime: spill(at,.35*hero.h,t.worth,t.material,t.special,t.tint)
		stage.razed(t)
	if t.has("stall"):
		for g in goods:
			if is_same(g.thing,t) and g.p!=null and is_instance_valid(g.p) and not g.p.gone: g.p.kick(Vector2.from_angle(rng.randf()*TAU)*1.6,2.4)

func step(dt:float) -> void:
	_step_chunks(dt)
	for f in falling:
		if f.has("shake"):
			var t:Dictionary=f.shake
			f.t+=dt
			var k:float=maxf(0.,1.-f.t/.35)
			var xf:=_worn(t)
			if t.fall<0.: _show(t,Transform3D(xf.basis,xf.origin+Vector3(f.push.x,0,f.push.y)*sin(f.t*46.)*.06*k*minf(3.,t.tough)))
			if k<=0.: f.over=true
			continue
		f.fall+=dt
		match f.style:
			"tree": _topple(f,.35+.42*sqrt(f.tough),false)
			"tower": _topple(f,(.7+.42*sqrt(f.h))/haste,true)
			"cave": _cave_in(f)
			"drop": _drop_down(f,dt)
			_:
				var k:float=clampf(f.fall/.16,0.,1.)
				_show(f,Transform3D(f.xf.basis*Basis.from_scale(Vector3(1.+.3*k,maxf(.01,1.-k),1.+.3*k)),f.xf.origin))
				if k>=1.: f.down=true
		if f.down: _show(f,Transform3D(Basis().scaled(Vector3.ZERO),f.xf.origin))
	falling=falling.filter(func(f): return not f.get("over",false) and not f.get("down",false))
	_step_mills(dt)
	_step_goods(dt)
	_step_engines(dt)
	_step_boulders(dt)
	_step_arrows(dt)
	_step_smoke(dt)

# Masonry that lay on something (scripts/egypt/nile.gd).
func _drop_down(t:Dictionary,_dt:float) -> void:
	t.down=true

# Walls give way one after another: a drop, a lean, a cloud.
func _cave_in(t:Dictionary) -> void:
	var time:=(.55+.17*sqrt(t.h))/haste
	var k:=clampf(t.fall/time,0.,1.)
	var axis:=Vector3(t.dir.y,0,-t.dir.x)
	var shake:float=sin(t.fall*60.)*.012*(1.-k)*t.tough
	_show(t,Transform3D(Basis(axis,.42*k*k)*t.xf.basis*Basis.from_scale(Vector3(1.+.10*k,maxf(.02,1.-k*k*.96),1.+.10*k)),t.xf.origin+Vector3(shake,-.04*t.h*k*k,0)))
	if k>.35 and not t.has("cloud"):
		t.cloud=true
		_heap(t,true)
		var wide:float=t.half.length() if t.has("half") else t.r*1.4
		for i in 3: dust(t.xf.origin+Vector3(cos(i*2.1)*wide*.6,t.h*.12,sin(i*2.1)*wide*.6),.55*t.tough,Color("#c4b18a"))
		for i in 2: chips(t.xf.origin+Vector3.UP*t.h*.35,minf(.55,.07*t.tough),t.tint,8,t.dir)
	if k>=1.:
		t.down=true
		if t.has("home") and t.tough>4.: smoke(t.at,t.tough)

# Falls over its foot in the direction of the blow and breaks what it lands on.
func _topple(t:Dictionary,time:float,tower:bool) -> void:
	var k:=clampf(t.fall/time,0.,1.)
	var axis:=Vector3(t.dir.y,0,-t.dir.x)
	var sink:=smoothstep(time*(1.05 if tower else 1.6),time*(1.7 if tower else 2.6),t.fall)
	_show(t,Transform3D(Basis(axis,k*k*1.52)*t.xf.basis,t.xf.origin+Vector3.DOWN*sink*t.h*(.22 if tower else .12)))
	if k>=1. and not t.has("landed"):
		t.landed=true
		_heap(t,true)
		var way:=Vector3(t.dir.x,0,t.dir.y)
		for i in (4 if tower else 1): dust(t.xf.origin+way*t.h*(.3+.22*i),t.h*(.16 if tower else .18),Color("#c4b18a"))
		arena.note("land" if not tower else "boom",house_mark({"h":t.h*.5,"at":t.at}),.5 if not tower else 1.2,t.xf.origin+way*t.h*.5)
		if tower: _crush_line(t)
	if t.fall>time*(1.7 if tower else 2.6): t.down=true

func _crush_line(t:Dictionary) -> void:
	var wide:float=t.half.x if t.has("half") else t.r
	for i in 6:
		var at:Vector2=t.at+t.dir*t.h*(.2+.16*i)
		for o in near(at,wide):
			if o.down or o.fall>=0. or is_same(o,t) or offset(o,at).length()>wide+o.r: continue
			hurt(o,1.6*pow(t.tough/o.tough,2.),t.dir,stage.hero)
		if people!=null: people.struck(Vector3(at.x,.5,at.y),wide+.6,9.,t.dir,stage.hero)
		for f in arena.fighters:
			if f==stage.hero or not f.alive() or f.at().distance_to(at)>wide+f.radius(): continue
			f.unbalance(t.dir*2.4*clampf(t.h/f.h,.2,1.5))
			f.hurt_by(stage.hero,9.*clampf(t.h/f.h,.2,1.5),t.dir)

func restore() -> void:
	falling.clear()
	collapsed=0
	for t in things:
		if t.has("arm"): t.arm.show()
		if t.has("engine"): t.wait=rng.randf_range(1.,5.)
		if t.fall<0. and t.hp==t.max: continue
		t.fall=-1.
		t.down=false
		t.hp=t.max
		t.erase("landed")
		t.erase("cloud")
		_show(t,t.xf)
		_heap(t,false)
	chunks.clear()
	for i in DEBRIS_MAX: debris.set_instance_transform(i,Transform3D(Basis().scaled(Vector3.ZERO),Vector3.ZERO))
	for b in boulders: b.node.queue_free()
	boulders.clear()
	arrows.clear()
	smoking.clear()
	for s in smokes: s.emitting=false
	bell_left=0.
	for g in goods:
		g.p=null
		g.wait=0.

# Lifted out of the ground: gone from its place without falling.
func uproot(t:Dictionary) -> void:
	t.fall=0.
	t.down=true
	if t.has("heap") or t.has("counts"): collapsed+=1
	_show(t,Transform3D(Basis().scaled(Vector3.ZERO),t.xf.origin))
	if t.tough>1.5: _heap(t,true)

func ruin() -> float:
	return float(collapsed)/maxi(1,buildings)

# --- food ------------------------------------------------------------------------------------------------------

func lay_food() -> void:
	for g in goods: _lay_good(g)

func _lay_good(g:Dictionary) -> void:
	g.p=spawn_morsel(g.kind,g.at,g.r,.022*stage.hero.prime)
	g.p.set_meta("good",g.thing)

# Stalls and trees fill up again while the giant is elsewhere.
func _step_goods(dt:float) -> void:
	for g in goods:
		if g.p!=null and is_instance_valid(g.p) and not g.p.gone: continue
		if g.thing.fall>=0. or stage.hero.h>5.: continue
		g.wait+=dt
		if g.wait<24.: continue
		g.wait=18.
		if Vector2(g.at.x,g.at.z).distance_to(stage.hero.at())>26.:
			g.wait=0.
			_lay_good(g)

func _morsel_for(at:Vector2,s:float,m:float) -> void:
	var d:=minf(3.4,s*rng.randf_range(.18,.60))
	var kind:="apple" if d<.26 else ("bread" if d<.5 else ("cheese" if d<.8 else ("keg" if d<1.3 else "bale")))
	_lay(kind,at,d*.5,m*rng.randf_range(.045,.085),"",0.)

func spawn_morsel(kind:String,at:Vector3,r:float,worth:float,material:=""):
	var p=super.spawn_morsel(kind,at,r,worth,material)
	if kind!="bit": p.get_child(0).visibility_range_end=maxf(60.,r*300.)
	return p

func _tint(kind:String,material:String) -> Color:
	match kind:
		"apple": return Color("#cf3527")
		"pear": return Color("#c9c04a")
		"bread": return Color("#cf9446")
		"cheese": return Color("#efc65a")
		"keg": return Color("#8d5f38")
		"bale": return Color("#d9b451")
		"pebble": return Color("#8d887c")
	return super._tint(kind,material)

func _food_mesh(kind:String,material:String) -> Mesh:
	if not kind in ["apple","pear","bread","cheese","keg","bale","pebble"]: return super._food_mesh(kind,material)
	if meshes.has(kind): return meshes[kind]
	var g:=Geo.new()
	var c:=_tint(kind,material)
	match kind:
		"apple":
			g.bulb(Vector3.ZERO,Vector3(1.,.92,1.),c,10,6)
			g.tube(Vector3(0,.8,0),Vector3(.1,1.3,0),.07,.05,Color("5c4a2c"),5)
			g.leaf(Vector3(.05,1.05,0),Vector3(.8,1.25,.3),.24,.12,Color("6f9a45"))
		"pear":
			g.bulb(Vector3(0,-.2,0),Vector3(.9,.8,.9),c,10,5)
			g.bulb(Vector3(0,.5,0),Vector3(.5,.6,.5),c.lightened(.08),8,4)
			g.tube(Vector3(0,1.,0),Vector3(.1,1.4,0),.07,.05,Color("5c4a2c"),5)
		"bread":
			g.bulb(Vector3(0,-.1,0),Vector3(1.25,.72,.8),c,10,5)
			for i in 3: g.bulb(Vector3(-.6+i*.6,.52,0),Vector3(.10,.10,.42),Color("f0d49a"),6,3)
		"cheese":
			g.tube(Vector3(0,-.5,0),Vector3(0,.45,0),1.,1.,c,14)
			g.tube(Vector3(0,.45,0),Vector3(0,.46,0),1.,.02,c.lightened(.25),14)
		"keg":
			g.tube(Vector3(0,-1.,0),Vector3(0,0,0),.70,.92,c,11)
			g.tube(Vector3(0,0,0),Vector3(0,1.,0),.92,.70,c.lightened(.05),11)
			for y in [-.6,.45]: g.tube(Vector3(0,y,0),Vector3(0,y+.15,0),.94,.94,Color("3b3a3a"),11)
		"bale":
			g.tube(Vector3(-.85,0,0),Vector3(.85,0,0),.98,.98,c,13)
			g.tube(Vector3(-.86,0,0),Vector3(-.87,0,0),.96,.02,c.darkened(.12),13)
			g.tube(Vector3(.86,0,0),Vector3(.87,0,0),.96,.02,c.darkened(.12),13)
			for x in [-.4,.4]: g.tube(Vector3(x-.05,0,0),Vector3(x+.05,0,0),1.,1.,Color("7a5c30"),13)
		"pebble": g.bulb(Vector3.ZERO,Vector3(1.,.92,.96),c,9,6,.3)
	meshes[kind]=g.finish()
	return meshes[kind]

# --- what shoots back ----------------------------------------------------------------------------------------------

func _make_arrows() -> void:
	var g:=Geo.new()
	g.tube(Vector3(0,0,-.5),Vector3(0,0,.4),.016,.016,Color("8a6a44"),4)
	g.tube(Vector3(0,0,.4),Vector3(0,0,.52),.045,.0,Color("4b5157"),4)
	for i in 3:
		var u:=Vector3.UP.rotated(Vector3.BACK,i*2.1)
		g.tri(Vector3(0,0,-.5),Vector3(0,0,-.3),u*.09+Vector3(0,0,-.52),Color("e8e2d2"),Vector3.RIGHT)
	arrow_mm=MultiMesh.new()
	arrow_mm.transform_format=MultiMesh.TRANSFORM_3D
	arrow_mm.mesh=g.finish()
	arrow_mm.instance_count=ARROWS
	arrow_mm.visible_instance_count=0
	var node:=MultiMeshInstance3D.new()
	node.multimesh=arrow_mm
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb=AABB(Vector3(-600,-5,-600),Vector3(1200,200,1200))
	add_child(node)

# size: length in metres; harm: health it takes from a body of about its archer's size.
func loose_arrow(from:Vector3,aim:Vector3,speed:float,harm:float,size:=1.) -> void:
	if arrows.size()>=ARROWS: return
	var hero=stage.hero
	var flat:=Vector2(aim.x-from.x,aim.z-from.z)
	var time:=clampf(flat.length()/speed,.08,3.5)
	flat+=hero.vel*time*.45
	var g:=9.8
	arrows.append({"p":from,"v":Vector3(flat.x/time,(aim.y-from.y)/time+.5*g*time,flat.y/time),"g":g,"harm":harm,"size":size,"left":0.,"on":null})

func shoot(who,aim:Vector3,_fire:bool) -> void:
	loose_arrow(who.chest_point()+Vector3.UP*.2*who.h,aim,17.,5.,2.)

func _step_arrows(dt:float) -> void:
	var hero=stage.hero
	var n:=0
	for a in arrows:
		if a.left>0.:
			a.left-=dt
			if a.left<=0.: a.done=true
		else:
			a.v.y-=a.g*dt
			a.p+=a.v*dt
			if hero.alive() and a.p.distance_squared_to(hero.position)<4.*hero.h*hero.h:
				var spot:=Geometry3D.get_closest_point_to_segment(a.p,hero.position+Vector3.UP*.08*hero.h,hero.head_point())
				if spot.distance_to(a.p)<hero.radius()+.12: _pierced(hero,a)
			if a.p.y<=.02:
				a.p.y=.02
				a.left=2.5
		if a.has("done"): continue
		var z:Vector3=a.v.normalized()
		var x:=Vector3.UP.cross(z).normalized() if absf(z.y)<.99 else Vector3.RIGHT
		var at:Vector3=a.p
		if a.on!=null:
			at=hero.rig.global_transform*a.on[0]
			z=(hero.rig.global_transform.basis*a.on[1]).normalized()
			x=Vector3.UP.cross(z).normalized() if absf(z.y)<.99 else Vector3.RIGHT
		if n<ARROWS: arrow_mm.set_instance_transform(n,Transform3D(Basis(x,z.cross(x),z).scaled(Vector3.ONE*a.size*clampf(hero.h/4.,1.,2.6)),at))
		n+=1
	arrow_mm.visible_instance_count=mini(n,ARROWS)
	arrows=arrows.filter(func(a): return not a.has("done"))

func _pierced(hero,a:Dictionary) -> void:
	var dir:=Vector2(a.v.x,a.v.z).normalized()
	if hero.bracing() and hero.facing.dot(-dir)>-.2:
		a.done=true
		arena.note("block",hero,.35,a.p)
		return
	var share:=clampf(1.8*a.size/hero.h,.03,1.5)
	hero.hurt_by(null,a.harm*share,dir)
	if share>.5:
		hero.take_blow("chest",dir,.3*share,a.p)
		hero.unbalance(dir*.6*share)
	arena.note("knock",house_mark({"h":1.,"at":Vector2(a.p.x,a.p.z)}),.3*share,a.p)
	var inv:Transform3D=hero.rig.global_transform.affine_inverse()
	a.on=[inv*a.p,inv.basis*a.v]
	a.left=4.

func _step_engines(dt:float) -> void:
	var hero=stage.hero
	for t in engines:
		if t.fall>=0.: continue
		var big:bool=t.kind=="trebuchet"
		t.cock=move_toward(t.cock,0.,dt*(.35 if big else .8))
		if big:
			# 1 right after a shot, then the arm is hauled back down.
			var swing:float=smoothstep(0.,1.,t.cock)
			t.arm.transform=Transform3D(t.xf.basis*Basis(Vector3.RIGHT,lerpf(-.72,1.25,swing)),t.xf*Vector3(0,5.6,0))
		var to:Vector2=hero.at()-t.at
		if not stage.may_shoot(t) or not hero.alive() or hero.state=="held": continue
		var d:=to.length()
		if d>(230. if big else 130.) or big and d<9.: continue
		t.wait-=dt
		if t.wait>0.: continue
		t.cock=1.
		if big:
			t.wait=rng.randf_range(6.5,9.)*stage.patience()
			_lob(t,Vector3(t.at.x,9.,t.at.y))
		else:
			t.wait=rng.randf_range(4.,6.)*stage.patience()
			loose_arrow(Vector3(t.at.x,2.,t.at.y),hero.chest_point(),52.,8.,3.)
			arena.note("whoosh",house_mark({"h":2.,"at":t.at}),.6,t.xf.origin)

# A stone the size of a barrel, or bigger for a bigger giant; the red ring on the
# ground says where it comes down.
func _lob(t:Dictionary,from:Vector3) -> void:
	var hero=stage.hero
	var time:=clampf(1.5+from.distance_to(hero.position)/70.,1.7,3.4)
	var goal:Vector2=hero.at()+hero.vel*time*rng.randf_range(.25,.75)+Vector2.from_angle(rng.randf()*TAU)*.3*hero.h
	var r:=clampf(.13*hero.h,.55,2.4)
	var node:=MeshInstance3D.new()
	node.mesh=_food_mesh("pebble","mineral")
	node.scale=Vector3.ONE*r
	add_child(node)
	node.position=from
	var reach:=maxf(2.4*r,.42*hero.h)
	boulders.append({"node":node,"from":from,"to":Vector3(goal.x,r*.4,goal.y),"t":0.,"time":time,"r":r,"reach":reach,"high":9.*time})
	arena.stomp_marks.append({"at":Vector3(goal.x,0,goal.y),"r":reach,"left":time,"total":time})
	arena.note("whoosh",house_mark({"h":7.,"at":t.at}),1.2,from)

func _step_boulders(dt:float) -> void:
	for b in boulders:
		b.t+=dt
		var k:float=clampf(b.t/b.time,0.,1.)
		b.node.position=b.from.lerp(b.to,k)+Vector3.UP*b.high*4.*k*(1.-k)
		b.node.rotate(Vector3(.8,.3,.5).normalized(),4.*dt)
		if k<1.: continue
		b.done=true
		var at:=Vector2(b.to.x,b.to.z)
		dust(Vector3(at.x,.2,at.y),1.9*b.r)
		chips(Vector3(at.x,.3,at.y),.3*b.r,Color("#8d887c"),12,Vector2.ZERO)
		arena.note("boom",house_mark({"h":b.r*4.,"at":at}),.8,b.to)
		for t in near(at,b.r):
			if not t.down and t.fall<0. and offset(t,at).length()<b.r+t.r: hurt(t,1.3*pow(5.*b.r/t.tough,2.),(at-Vector2(b.from.x,b.from.z)).normalized(),null)
		if people!=null: people.struck(Vector3(at.x,.4,at.y),b.r*1.6,4.,Vector2.ZERO,null)
		for f in arena.fighters:
			if not f.alive() or f.state in ["held","ko"]: continue
			var off:Vector2=f.at()-at
			if off.length()>b.reach+f.radius()*.5: continue
			var dir:Vector2=off.normalized() if off.length()>.02 else f.facing
			var share:=clampf(8.*b.r/f.h,.4,1.6)
			if f.bracing():
				f.say("막았다!","good")
				arena.note("block",f)
				f.hurt_by(null,2.*share,dir)
				continue
			f.take_blow("head",dir,.8*share,f.head_point())
			f.unbalance(dir*3.2*share)
			f.hurt_by(null,8.*share,dir)
			arena.note("heavy",f,.9*share,b.to)
		var p=spawn_morsel("pebble",Vector3(at.x,b.r,at.y),b.r,.012*stage.hero.prime,"mineral")
		p.set_meta("late",true)
	for b in boulders:
		if b.has("done"): b.node.queue_free()
	boulders=boulders.filter(func(b): return not b.has("done"))

# --- air -----------------------------------------------------------------------------------------------------------------

func _step_mills(dt:float) -> void:
	for m in mills:
		m.node.visible=m.thing.fall<0.
		m.turn+=dt*.7
		m.node.basis=m.thing.xf.basis*Basis(Vector3.BACK,m.turn)

func _make_smoke() -> void:
	var p:=CPUParticles3D.new()
	p.emitting=false
	p.amount=26
	p.lifetime=6.
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE
	quad.material=dust_pool[0].mesh.material
	p.mesh=quad
	p.direction=Vector3(.25,1,.1)
	p.spread=9.
	p.gravity=Vector3.ZERO
	var ramp:=Gradient.new()
	ramp.set_color(0,Color(1.,.46,.14,.0))
	ramp.set_color(1,Color(.20,.19,.19,0))
	ramp.add_point(.05,Color(1.,.52,.18,.75))
	ramp.add_point(.16,Color(.22,.19,.17,.62))
	ramp.add_point(.55,Color(.30,.28,.27,.40))
	p.color_ramp=ramp
	var curve:=Curve.new()
	curve.add_point(Vector2(0,.22))
	curve.add_point(Vector2(1,1.))
	p.scale_amount_curve=curve
	p.visibility_aabb=AABB(Vector3(-60,-5,-60),Vector3(120,120,120))
	add_child(p)
	smokes.append(p)

# Hearth fires: a fallen house burns for a while.
func smoke(at:Vector2,size:float) -> void:
	if smoking.size()>=smokes.size() and rng.randf()<.6: return
	var p:CPUParticles3D=smokes[smoke_next]
	smoke_next=(smoke_next+1)%smokes.size()
	p.position=Vector3(at.x,.6,at.y)
	p.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius=size*.28
	p.scale_amount_min=size*.9
	p.scale_amount_max=size*1.7
	p.initial_velocity_min=size*.55
	p.initial_velocity_max=size*.95
	p.restart()
	smoking=smoking.filter(func(s): return s.p!=p)
	smoking.append({"p":p,"left":55.})

func _step_smoke(dt:float) -> void:
	for s in smoking:
		s.left-=dt
		if s.left<=0.: s.p.emitting=false
	smoking=smoking.filter(func(s): return s.left>0.)
