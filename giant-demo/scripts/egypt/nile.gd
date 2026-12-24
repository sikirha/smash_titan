extends "res://scripts/medieval/town.gd"
# Egypt at true size, in metres. In the middle the building site where the giant is a
# slave, north of it a pyramid of loose blocks, to the east the city and the temple, to
# the west the Nile, and far to the north the sphinx. Houses break by the rules of the
# Medieval town; the pyramid has one of its own: take a stone out and what lay on it
# comes down (_undermine).

const Nile := preload("res://scripts/egypt/nile_shapes.gd")
const SITE := Vector2.ZERO
const PYRAMID := Vector2(0,-66)
const COURSES := 7
const BASE := 16                # blocks along the lowest course
const BLOCK := Vector2(4.,3.)   # width, height
const CITY := Vector2(118,22)
const PLAZA := Vector2(118,22)
const TEMPLE := Vector2(95,-152)
const PALACE := Vector2(118,-22)
const SPHINX := Vector2(0,-236)
const SCORPION := Vector2(-22,118)
const COBRA := Vector2(-66,-158)
const RIVER := -140.
const VILLAGES := [Vector2(-66,70),Vector2(56,138),Vector2(-190,40),Vector2(-205,-110),Vector2(205,120),Vector2(190,-120),Vector2(40,250),Vector2(-60,-300),Vector2(150,-270)]

const LIGHT := [
	{"sun":Color("#ffd9a0"),"power":0.86,"top":Color("#5a93c4"),"low":Color("#f2d9a8"),"fog":Color("#d8bd92"),"thick":.0013,"tilt":Vector3(-.62,-.70,0)},
	{"sun":Color("#ffeac8"),"power":0.92,"top":Color("#3f8fca"),"low":Color("#ecdcb8"),"fog":Color("#d6c4a0"),"thick":.0010,"tilt":Vector3(-.80,-.55,0)},
	{"sun":Color("#fff3da"),"power":0.96,"top":Color("#3b87c6"),"low":Color("#e8dcc0"),"fog":Color("#d8c8a6"),"thick":.0009,"tilt":Vector3(-1.0,-.35,0)},
	{"sun":Color("#f2d9b0"),"power":.62,"top":Color("#8f7f68"),"low":Color("#bda27c"),"fog":Color("#ad946f"),"thick":.0060,"tilt":Vector3(-.95,.05,0)},
	{"sun":Color("#ffe0a8"),"power":0.88,"top":Color("#5e90b4"),"low":Color("#efd09a"),"fog":Color("#d3b283"),"thick":.0012,"tilt":Vector3(-.80,.30,0)},
	{"sun":Color("#ffb972"),"power":0.88,"top":Color("#5a6c98"),"low":Color("#f09e5c"),"fog":Color("#c98f64"),"thick":.0012,"tilt":Vector3(-.55,.55,0)},
	{"sun":Color("#9fb6ff"),"power":.70,"top":Color("#141c40"),"low":Color("#3d4a78"),"fog":Color("#39436a"),"thick":.0014,"tilt":Vector3(-.85,-.45,0)},
	{"sun":Color("#ff9a78"),"power":0.84,"top":Color("#2a1430"),"low":Color("#b8432e"),"fog":Color("#7c3a34"),"thick":.0011,"tilt":Vector3(-.60,.35,0)},
]

const SAND_CODE := """
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform float body = 1.8;
varying vec3 w;
float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 91.7); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float box(vec2 p, vec2 at, vec2 half_) { vec2 d = abs(p - at) - half_; return max(d.x, d.y); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = w.xz;
	float far = -VERTEX.z;
	float big = noise(p * 0.02) * 0.6 + noise(p * 0.09) * 0.4;
	float mid = noise(p * 0.8);
	float g = 2.2 / body;
	float step_ = exp2(floor(log2(g)));
	float fine = mix(noise(p * step_), noise(p * step_ * 2.0), fract(log2(g)));
	fine = mix(fine, 0.5, clamp(far / (body * 60.0), 0.0, 1.0));
	// Wind ripples in the sand, drawn at a scale that suits the giant.
	float wave = sin((p.x * 0.55 + p.y * 1.0 + 2.5 * noise(p * 0.22)) * 5.0 * step_);
	wave = mix(wave, 0.0, clamp(fwidth(p.x) * 9.0 * step_, 0.0, 1.0)) * smoothstep(0.35, 0.7, noise(p * 0.045 + 7.0));
	vec3 c = mix(vec3(0.47, 0.32, 0.17), vec3(0.62, 0.45, 0.25), big);
	c *= 1.0 + 0.09 * wave;
	// The river, and the black land it waters.
	float bank = abs(p.x - RIVER_X - 11.0 * sin(p.y * 0.013) - 4.0 * sin(p.y * 0.041));
	float wob = (noise(p * 0.11) - 0.5) * 7.0;
	float green = 1.0 - smoothstep(48.0, 58.0, bank + wob);
	vec2 cell = floor(p / vec2(17.0, 26.0));
	vec2 inside = abs(fract(p / vec2(17.0, 26.0)) - 0.5);
	float kind = hash(cell + 3.0);
	vec3 crop = kind < 0.35 ? vec3(0.62, 0.50, 0.16) : (kind < 0.75 ? vec3(0.22, 0.36, 0.09) : vec3(0.24, 0.16, 0.09));
	float stripe = mix(0.5 + 0.5 * sin(p.x * 4.2), 0.5, clamp(fwidth(p.x) * 2.0, 0.0, 1.0));
	crop *= 0.78 + 0.42 * stripe;
	crop = mix(crop, vec3(0.20, 0.27, 0.10), smoothstep(0.44, 0.47, max(inside.x, inside.y)));
	c = mix(c, crop, green);
	c = mix(c, vec3(0.20, 0.14, 0.08), (1.0 - smoothstep(29.0, 34.0, bank)) * 0.8);
	float water = 1.0 - smoothstep(26.5, 28.0, bank + wob * 0.12);
	float ripple = noise(p * vec2(0.9, 0.35) + vec2(TIME * 0.25, TIME * 0.8)) * 0.6 + noise(p * vec2(2.3, 1.1) - vec2(TIME * 0.4, -TIME * 1.1)) * 0.4;
	vec3 river = mix(vec3(0.03, 0.16, 0.19), vec3(0.09, 0.33, 0.33), ripple);
	river += vec3(0.55, 0.60, 0.50) * smoothstep(0.78, 0.86, ripple) * (1.0 - clamp(far / 400.0, 0.0, 1.0));
	// Trodden earth of the city, the building site and the roads between them.
	vec3 earth = mix(vec3(0.44, 0.32, 0.20), vec3(0.54, 0.41, 0.26), mid);
	float city = 1.0 - smoothstep(-6.0, 6.0, box(p, vec2(118.0, 26.0), vec2(80.0, 74.0)) + wob);
	float site = 1.0 - smoothstep(26.0, 36.0, length(p) + wob);
	float road = min(max(abs(p.y - 5.0 - wob * 0.25), box(p, vec2(5.0, 5.0), vec2(105.0, 40.0))), max(abs(p.x - 95.0), box(p, vec2(95.0, -40.0), vec2(20.0, 62.0))));
	c = mix(c, earth, max(max(city, site), 1.0 - smoothstep(3.5, 5.5, road)) * (0.55 + 0.45 * mid));
	// Flagstones: the avenue, the temple court, the causeway to the sphinx, the plaza.
	float paved = min(min(box(p, vec2(95.0, -58.0), vec2(6.0, 46.0)), box(p, vec2(95.0, -150.0), vec2(31.0, 45.0))), min(box(p, vec2(0.0, -168.0), vec2(5.0, 66.0)), box(p, vec2(0.0, -240.0), vec2(30.0, 34.0))));
	paved = min(paved, length(p - vec2(118.0, 22.0)) - 17.0);
	vec2 q = p / vec2(2.4, 1.6);
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 f = min(fract(q), 1.0 - fract(q)) * vec2(2.4, 1.6);
	float px = fwidth(p.x);
	float slab = mix(1.0, (0.86 + 0.22 * hash(floor(q))) * (0.62 + 0.38 * smoothstep(0.02, 0.07 + px, min(f.x, f.y))), 1.0 - smoothstep(0.2, 0.8, px));
	c = mix(c, vec3(0.58, 0.46, 0.30) * slab * (0.8 + 0.3 * mid), 1.0 - smoothstep(-0.3, 0.3, paved + (mid - 0.5)));
	c *= 0.78 + 0.44 * fine;
	ALBEDO = mix(c, river, water);
	ROUGHNESS = mix(1.0, 0.25, water);
	SPECULAR = mix(0.0, 0.5, water);
}
"""

var grid := {}                  # Vector3i(course, x, z) -> block
var dropping := []              # blocks that lost their footing: {t, left, dir}
var sleds := []
var gates := []                 # what has to fall before the gods wake
var storm := 0.
var grit:CPUParticles3D
var torches := []
var pillars := []               # columns of sand the sphinx calls up
var pillar_mesh:Mesh

func build() -> void:
	rim=TOWN_EDGE
	keep_at=TEMPLE
	gate_at=Vector2(95,-106)
	refuge=Vector2(95,-134)
	days=LIGHT
	super.build()
	_make_grit()

func ground_code() -> String:
	return SAND_CODE.replace("RIVER_X","(%.1f)" % RIVER)

func _library() -> void:
	for i in 3: _shape("stall%d" % i,Shapes.stall.bind([Color(.76,.24,.14),Color(.14,.42,.58),Color(.86,.64,.20)][i]))
	_shape("well",Shapes.well)
	_shape("hay",Shapes.hay)
	_shape("rubble",_rubble)
	_shape("hut",Nile.home.bind(4.6,4.6,1,Nile.MUD,Nile.RED),{"half":Vector2(2.3,2.3),"high":4.9})
	_shape("house",Nile.home.bind(6.4,7.,1,Nile.PALE_MUD,Nile.BLUE),{"half":Vector2(3.2,3.5),"high":4.9})
	_shape("house_b",Nile.home.bind(6.,6.4,2,Nile.MUD.lightened(.12),Nile.GREEN),{"half":Vector2(3.,3.2),"high":6.8})
	_shape("villa",Nile.home.bind(8.4,9.4,2,Color(.95,.89,.76),Nile.RED),{"half":Vector2(4.2,4.7),"high":6.8})
	_shape("tenement",Nile.home.bind(8.,8.4,3,Nile.PALE_MUD.darkened(.05),Nile.BLUE),{"half":Vector2(4.,4.2),"high":9.9})
	_shape("silo",Nile.silo)
	_shape("palace",Nile.palace)
	_shape("pylon",Nile.pylon)
	_shape("lintel",Nile.gate)
	_shape("column",Nile.column)
	_shape("shrine",Nile.shrine)
	_shape("mud_wall",Nile.rampart_mud.bind(12.))
	_shape("obelisk",Nile.obelisk)
	_shape("ram",Nile.ram)
	_shape("king",Nile.colossus)
	_shape("block",Nile.block)
	_shape("ramp",Nile.ramp)
	_shape("sled",Nile.sled)
	_shape("crane",Nile.crane)
	_shape("basket",Nile.basket,{"end":170.})
	_shape("jar",Nile.jar,{"end":170.})
	_shape("palm",Nile.palm,{"mat":leaf_mat})
	_shape("boat",Nile.boat)
	_shape("mastaba",Nile.mastaba)
	_shape("coffin",Nile.coffin)
	_shape("hoard",Nile.hoard)
	_shape("crag",Nile.rock)
	_shape("stump",Nile.stump)
	_make("reed",func(g):
		for i in 8:
			var a:=TAU*i/8.
			var lean:=Vector3(cos(a),0,sin(a))
			g.leaf(lean*.10,lean*(.22+.08*(i%3))+Vector3.UP*(.8+.25*((i*5)%7)/6.),.030,.03,Color("7f9a48") if i%2 else Color("5d8240")))
	_make("wheat",func(g):
		for i in 9:
			var a:=TAU*i/9.
			var foot:=Vector3(cos(a),0,sin(a))*(.12+.10*(i%3))
			g.leaf(foot,foot*1.5+Vector3.UP*(.85+.05*(i%4)),.03,.02,Color("d9b451") if i%2 else Color("c49a3c")))
	for n in ["reed","wheat"]: stores[n].merge({"mat":leaf_mat,"far":null,"end":150.,"shadow":false,"slots":[]},true)

func _rubble(g) -> void:
	for i in 28:
		var a:=i*2.4
		var out:=.08+.42*fposmod(i*.618,1.)
		var y:=.17*(1.-out*1.6)
		var c:Color=[Nile.MUD,Nile.PALE_MUD,Nile.MUD.darkened(.2),Color(.90,.78,.56)][i%4]
		var mid:=Vector3(cos(a)*out,maxf(.012,y),sin(a)*out)
		if i%7==3: g.tube(mid,mid+Vector3(cos(a*1.7)*.24,.12,sin(a*1.7)*.24),.012,.012,Shapes.WOOD,5)
		else: Shapes.box(g,mid,Vector3(.10+.05*(i%3),.06+.03*(i%2),.09+.04*((i*7)%3)),c)
	g.bulb(Vector3(0,.02,0),Vector3(.47,.11,.45),Color(.62,.48,.32),10,4)

# --- the building site and the pyramid ----------------------------------------------------------

const STONE_BITS := {"material":"mineral","tint":Color("#dcc08c")}

func _castle() -> void:
	_pyramid()
	_site()
	_temple()

func _pyramid() -> void:
	for k in COURSES:
		var n:=BASE-2*k
		for x in n:
			for z in n:
				var ring:=mini(mini(x,n-1-x),mini(z,n-1-z))
				# Only the skin of each course is there; the last one is a full floor.
				if ring>0 and k<COURSES-1: continue
				var g:=Vector3i(k,x+k,z+k)
				var at:=PYRAMID+Vector2(g.y-(BASE-1)*.5,g.z-(BASE-1)*.5)*BLOCK.x
				var t:=place("block",at,(rng.randi()%4)*PI*.5,STONE_BITS.merged({"half":Vector2(1.97,1.97),"h":BLOCK.y*(k+1),"base":BLOCK.y*k,"tough":3.5,"hp":1.7,"style":"drop","feed":.065,"counts":true,"stone":true,"grid":g}))
				t.xf.origin.y=BLOCK.y*k
				stores.block.xf[t.i]=t.xf
				buildings+=1
				grid[g]=t
	# The king's chamber waits in the hollow middle.
	place("coffin",PYRAMID,0.,{"half":Vector2(1.2,2.3),"h":2.,"tough":1.9,"hp":2.,"feed":.20,"special":4.,"material":"mineral","tint":Color("#e8b53c"),"gold":true})
	for i in 7: place("hoard",PYRAMID+Vector2.from_angle(i*.9)*(4.+1.3*(i%3)),i,{"r":1.,"h":1.,"tough":1.2,"hp":1.,"feed":.10,"special":1.,"material":"mineral","tint":Color("#e8b53c"),"gold":true})
	place("ramp",PYRAMID+Vector2(0,BASE*.5*BLOCK.x+11.5),0.,{"half":Vector2(3.,9.),"h":6.,"tough":5.6,"hp":2.4,"style":"cave","feed":.09,"material":"mineral","tint":Color("#b08a5c")})

func _site() -> void:
	# What the slave can reach on the chain, within nine metres.
	for b in [Vector2(-4.4,-3.6),Vector2(4.8,-2.6),Vector2(2.8,5.4),Vector2(-5.4,3.2)]: _basket(b)
	place("sled",Vector2(-1.6,-7.4),2.6,STONE_BITS.merged({"half":Vector2(1.,1.9),"h":2.,"tough":2.2,"hp":2.,"feed":.09}))
	place("block",Vector2(9.6,1.4),.2,STONE_BITS.merged({"half":Vector2(1.97,1.97),"h":3.,"tough":3.5,"hp":1.7,"feed":.10,"stone":true}))
	for at in [Vector2(-13.,-9.),Vector2(-17.,3.),Vector2(14.,-13.),Vector2(18.,12.),Vector2(-24.,-20.),Vector2(27.,-22.),Vector2(-36.,-36.),Vector2(40.,-44.),Vector2(-40.,-60.),Vector2(41.,-84.)]:
		place("block",at,rng.randf()*TAU,STONE_BITS.merged({"half":Vector2(1.97,1.97),"h":3.,"tough":3.5,"hp":1.7,"feed":.10,"stone":true}))
	for at in [Vector2(-14.,-25.),Vector2(16.,-25.)]: place("crane",at,PI,{"half":Vector2(2.1,2.1),"h":7.4,"tough":3.,"hp":1.7,"feed":.13,"tint":Color("#8d6a42")})
	for i in 2:
		var t:=place("sled",Vector2(-60.+i*24.,14.+i*9.),PI*.5,STONE_BITS.merged({"half":Vector2(1.,1.9),"h":2.,"tough":2.2,"hp":2.,"feed":.11}))
		sleds.append({"thing":t,"from":Vector2(-84.,14.+i*9.),"to":Vector2(-12.,22.+i*7.),"way":0.,"start":float(i)*.35+.1,"free":false})
	# The slaves' own quarter.
	for i in 9: _home("hut",Vector2(26.+7.*(i%3),18.+8.*(i/3)),PI*.5*(i%2))
	_home("house",Vector2(-26,24),1.2)
	for i in 26:
		var at:=ring_point(10.5,34.)
		if free_spot(at,1.): _bit_of_life(at)

func _basket(at:Vector2) -> void:
	var t:=place("basket",at,0.,{"r":.45,"h":.5,"tough":.9,"hp":.8,"feed":.05,"tint":Color("#b88a48"),"stall":true})
	for k in 3:
		var a:=k*TAU/3.+at.x
		goods.append({"thing":t,"kind":["bread","date","fig"][k%3],"at":Vector3(at.x+cos(a)*.62,.12,at.y+sin(a)*.62),"r":rng.randf_range(.10,.13),"wait":0.,"p":null})

func _bit_of_life(at:Vector2) -> void:
	var k:=rng.randf()
	if k<.45: place("jar",at,0.,{"r":.4,"h":1.05,"tough":.85,"hp":.9,"feed":.06,"material":"mineral","tint":Color("#b5653c")})
	elif k<.70: _basket(at)
	elif k<.88: _hay(at)
	else: place("silo",at,rng.randf()*TAU,{"r":1.75,"h":4.1,"tough":2.7,"hp":1.5,"feed":.17,"home":true,"style":"cave","tint":Color("#d9b451")}) if free_spot(at,2.4) else null

const HOUSES := {"hut":[2.9,1.4],"house":[3.5,1.7],"house_b":[4.4,1.9],"villa":[5.4,2.3],"tenement":[6.4,2.6]}

func _home(kind:String,at:Vector2,yaw:float) -> Dictionary:
	var s:Dictionary=stores[kind]
	return place(kind,at,yaw,{"half":s.half,"h":s.high,"tough":HOUSES[kind][0],"hp":HOUSES[kind][1],"home":true,"style":"cave","feed":.16,"material":"mineral" if rng.randf()<.35 else "wood","tint":Color("#cda673")})

# --- temple -------------------------------------------------------------------------------------------

func _temple() -> void:
	var stone:={"material":"mineral","tint":Color("#d9bb85")}
	for s in [-1.,1.]:
		gates.append(place("pylon",gate_at+Vector2(s*10.,0),0.,stone.merged({"half":Vector2(6.3,2.7),"h":17.5,"tough":7.8,"hp":3.2,"home":true,"style":"cave","feed":.17,"special":1.,"goal":true})))
		for k in 7: place("mud_wall",TEMPLE+Vector2(s*30.,40.-12.*k),PI*.5,stone.merged({"half":Vector2(6.,1.3),"h":7.,"tough":4.6,"hp":2.,"home":true,"style":"cave","feed":.12}))
		for k in 2: place("mud_wall",TEMPLE+Vector2(s*(22.5-(k*12.)),-42.),0.,stone.merged({"half":Vector2(6.,1.3),"h":7.,"tough":4.6,"hp":2.,"home":true,"style":"cave","feed":.12}))
		place("mud_wall",gate_at+Vector2(s*23.5,0),0.,stone.merged({"half":Vector2(6.,1.3),"h":7.,"tough":4.6,"hp":2.,"home":true,"style":"cave","feed":.12}))
		for k in 2: gates.append(place("obelisk",gate_at+Vector2(s*(7.5+k*2.),14.+k*20.),0.,stone.merged({"r":.9,"h":12.4,"tough":4.2,"hp":2.6,"style":"tower","tree":true,"obelisk":true,"feed":.16,"special":1.,"goal":true})))
		for k in 6: place("ram",Vector2(95.+s*7.4,-24.-8.*k),-s*PI*.5,stone.merged({"half":Vector2(.85,1.9),"h":2.9,"tough":2.4,"hp":1.7,"feed":.10,"home":true,"style":"cave"}))
		place("king",TEMPLE+Vector2(s*9.,30.),0.,stone.merged({"half":Vector2(1.8,2.5),"h":10.6,"tough":5.2,"hp":2.4,"home":true,"style":"tower","feed":.16,"special":1.}))
	place("lintel",gate_at,0.,stone.merged({"half":Vector2(3.4,2.),"h":11.6,"tough":6.6,"hp":2.6,"home":true,"style":"cave","feed":.14,"gate":true}))
	for x in 4:
		for z in 4: place("column",TEMPLE+Vector2((x-1.5)*7.4,14.-7.*z),0.,stone.merged({"r":.95,"h":10.,"tough":4.2,"hp":1.8,"style":"tower","pillar":true,"feed":.12}))
	place("shrine",TEMPLE+Vector2(0,-27.),0.,stone.merged({"half":Vector2(12.,8.5),"h":13.,"tough":9.,"hp":3.8,"home":true,"style":"cave","feed":.17,"special":2.,"keep":true}))

# --- the city -------------------------------------------------------------------------------------------

func _town() -> void:
	place("well",PLAZA,0.,{"r":1.3,"h":3.3,"tough":2.2,"hp":1.8,"material":"mineral","style":"cave","tint":Color("#c9b48a")})
	for i in 10:
		var a:=TAU*(i+.5)/10.
		_stall(PLAZA+Vector2.from_angle(a)*11.5,atan2(-cos(a),-sin(a)),i%3)
	place("palace",PALACE,0.,{"half":Vector2(11.5,8.5),"h":14.5,"tough":7.4,"hp":3.2,"home":true,"style":"cave","material":"mineral","feed":.18,"special":2.,"tint":Color("#e2cfa6")})
	# Blocks of houses with alleys between them, denser toward the plaza.
	for ix in range(-5,6):
		for iy in range(-5,7):
			var at:=CITY+Vector2(ix*13.6,iy*12.4)
			at+=Vector2(rng.randf_range(-.9,.9),rng.randf_range(-.9,.9))
			if absf(at.x-95.)<7. and at.y<8. or absf(at.y-5.)<6.5 or at.distance_to(PLAZA)<19. or at.distance_to(PALACE)<20. or rng.randf()<.07: continue
			var d:float=maxf(absf(ix)/5.,absf(iy)/6.)
			var kind:String=(["villa","tenement","house_b","tenement"] if d<.45 else (["house","house_b","villa","house"] if d<.8 else ["hut","house","hut","house"]))[rng.randi()%4]
			_home(kind,at,(rng.randi()%4)*PI*.5+rng.randf_range(-.05,.05))
	for i in 170:
		var at:=CITY+Vector2(rng.randf_range(-74.,74.),rng.randf_range(-66.,78.))
		if free_spot(at,1.) and absf(at.y-5.)>2.: _bit_of_life(at)
	for i in 34:
		var at:=CITY+Vector2(rng.randf_range(-80.,80.),rng.randf_range(-70.,84.))
		if free_spot(at,1.6): _palm(at,rng.randf_range(.75,1.15))

func _palm(at:Vector2,size:float) -> void:
	place("palm",at,rng.randf()*TAU,{"h":8.*size,"r":.28*size,"tough":2.9*size,"tree":true,"style":"tree","hp":1.5,"feed":.09,"tint":Color("#7a5c38")},size)

func river_at(y:float) -> float:
	return RIVER+11.*sin(y*.013)+4.*sin(y*.041)

func _country() -> void:
	for c in VILLAGES:
		for k in 7:
			var at:Vector2=c+Vector2.from_angle(k*TAU/7.+.3)*rng.randf_range(11.,17.)
			if free_spot(at,4.5): _home(["hut","house","hut","house_b"][rng.randi()%4],at,(rng.randi()%4)*PI*.5)
		for k in 7:
			var at:Vector2=c+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(3.,24.)
			if free_spot(at,1.6): _bit_of_life(at)
		for k in 4:
			var at:Vector2=c+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(18.,28.)
			if free_spot(at,1.6): _palm(at,rng.randf_range(.8,1.2))
	# Boats on the river, palms and reeds along it.
	for i in 16:
		var y:=-300.+40.*i+rng.randf_range(-12.,12.)
		place("boat",Vector2(river_at(y)+rng.randf_range(-18.,18.),y),rng.randf_range(-.5,.5)+PI*float(i%2),{"half":Vector2(1.,4.4),"h":6.,"tough":2.9,"hp":1.5,"feed":.13,"tint":Color("#c2a85c"),"boat":true})
	for i in 120:
		var y:=rng.randf_range(-400.,400.)
		var side:=1. if i%2 else -1.
		var at:=Vector2(river_at(y)+side*rng.randf_range(31.,58.),y)
		if at.length()<TOWN_EDGE+40. and free_spot(at,2.4): _palm(at,rng.randf_range(.75,1.3))
	for i in 1500:
		var y:=rng.randf_range(-330.,330.)
		var side:=1. if i%2 else -1.
		decorate("reed",Vector2(river_at(y)+side*rng.randf_range(26.5,31.),y),rng.randf_range(.9,2.1),1.1)
	for i in 1500:
		var y:=rng.randf_range(-260.,260.)
		var at:=Vector2(river_at(y)+rng.randf_range(35.,52.),y)
		if hash(Vector2i((at/Vector2(17.,26.)).floor()))%3==0: decorate("wheat",at,rng.randf_range(.7,1.1),1.5)
	# The field of tombs west of the pyramid.
	for x in 3:
		for y in 5:
			var at:=Vector2(-52.-15.*x,-38.-19.*y)
			if at.distance_to(COBRA)>22.: place("mastaba",at,0.,{"half":Vector2(3.8,5.8),"h":3.6,"tough":4.4,"hp":1.9,"home":true,"style":"cave","material":"mineral","feed":.16,"special":1. if (x+y)%3==0 else 0.,"tint":Color("#d9bb85")})
	for i in 12:
		var at:=COBRA+Vector2.from_angle(i*TAU/12.)*(13.+3.5*(i%3))
		if free_spot(at,1.6): place("stump",at,i,{"r":1.,"h":4.1,"tough":3.4,"hp":1.6,"style":"tower","material":"mineral","feed":.10,"tint":Color("#d9bb85")})
	for i in 70:
		var at:Vector2=SCORPION+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(12.,46.) if i<20 else ring_point(150.,TOWN_EDGE)
		var s:=rng.randf_range(1.2,4.6)
		if absf(at.x-river_at(at.y))<62. or at.distance_to(SPHINX)<48. or at.distance_to(TEMPLE)<62. or absf(at.x-CITY.x)<88. and absf(at.y-CITY.y)<84. or not free_spot(at,s+1.5): continue
		place("crag",at,rng.randf()*TAU,{"r":.75*s,"h":s*.95,"tough":s*1.05,"hp":1.8,"style":"cave","material":"mineral","feed":.12,"tint":Color("#a8764e")},s)
	# Torches along the avenue and in the court, lit when night comes.
	for s in [-1.,1.]:
		for k in 5: torches.append(Vector3(95.+s*4.6,2.6,-20.-18.*k))
		for k in 4: torches.append(Vector3(s*4.6,2.6,-118.-26.*k))

func _horizon() -> void:
	var g:=Geo.new()
	for i in 46:
		var a:=TAU*i/46.
		var far:=rng.randf_range(640.,900.)
		g.bulb(Vector3(cos(a)*far,-22,sin(a)*far),Vector3(rng.randf_range(110,220),rng.randf_range(30,66),rng.randf_range(110,220)),Color("a07a4c").lerp(Color("b8945f"),rng.randf()),10,4,rng.randf())
	var node:=MeshInstance3D.new()
	node.mesh=g.finish()
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	var p:=Geo.new()
	Nile.far_pyramid(p)
	var mesh:=p.finish()
	for spot in [[Vector2(-150,-560),150.],[Vector2(130,-640),165.],[Vector2(330,-560),90.],[Vector2(-420,-470),70.]]:
		var one:=MeshInstance3D.new()
		one.mesh=mesh
		one.scale=Vector3.ONE*spot[1]
		one.position=Vector3(spot[0].x,-1.,spot[0].y)
		one.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(one)
	_light_torches()

# --- torches, wind ------------------------------------------------------------------------------------------

var flames:MultiMeshInstance3D

func _light_torches() -> void:
	var g:=Geo.new()
	g.tube(Vector3(0,-2.6,0),Vector3(0,-.2,0),.09,.07,Shapes.WOOD,5)
	g.tube(Vector3(0,-.3,0),Vector3(0,.0,0),.12,.26,Nile.GOLD,8)
	var pole:=g.finish()
	var f:=Geo.new()
	f.tube(Vector3(0,0,0),Vector3(0,.35,0),.18,.24,Color(1.,.62,.18),7)
	f.tube(Vector3(0,.35,0),Vector3(.05,1.1,0),.24,.01,Color(1.,.80,.35),7)
	var fire:=f.finish()
	var glow:=StandardMaterial3D.new()
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo=true
	glow.vertex_color_is_srgb=true
	for part in [[pole,null],[fire,glow]]:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=part[0]
		mm.instance_count=torches.size()
		for i in torches.size(): mm.set_instance_transform(i,Transform3D(Basis(),torches[i]))
		var node:=MultiMeshInstance3D.new()
		node.multimesh=mm
		if part[1]!=null:
			node.material_override=part[1]
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flames=node
		add_child(node)
	flames.hide()

func _make_grit() -> void:
	grit=CPUParticles3D.new()
	grit.amount=260
	grit.lifetime=1.6
	grit.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	grit.direction=Vector3(1,-.05,.2)
	grit.spread=6.
	grit.gravity=Vector3.ZERO
	var q:=QuadMesh.new()
	q.size=Vector2(.09,.012)
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color=Color(.96,.80,.52,.55)
	m.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale=true
	q.material=m
	grit.mesh=q
	grit.emitting=false
	grit.visibility_aabb=AABB(Vector3(-200,-50,-200),Vector3(400,200,400))
	add_child(grit)

# The wind of the third chapter, and whatever the gods stir up.
func _wind(dt:float) -> void:
	var goal:=1. if stage.chapter==3 else (.35 if stage.chapter==7 else 0.)
	storm=move_toward(storm,goal,dt*.25)
	var hero=stage.hero
	grit.emitting=storm>.05
	if not grit.emitting: return
	var h:float=hero.h
	grit.position=hero.position+Vector3(-1.5*h,1.2*h,.8*h)
	grit.emission_box_extents=Vector3(4.,1.6,3.6)*h
	grit.initial_velocity_min=3.2*h
	grit.initial_velocity_max=5.5*h
	grit.scale_amount_min=.6*h
	grit.scale_amount_max=1.7*h
	grit.speed_scale=1.
	grit.color=Color(1,1,1,storm)

# --- stones that rest on stones --------------------------------------------------------------------------------

func fell(t:Dictionary,dir:Vector2,who) -> void:
	if t.down or t.fall>=0.: return
	if t.has("grid"): dir=((t.at-PYRAMID).normalized()+dir*.3).normalized()
	super.fell(t,dir,who)
	if t.has("grid"): _undermine(t,who)

func uproot(t:Dictionary) -> void:
	super.uproot(t)
	if t.has("grid") and stage.scene=="" and stage.playing: _undermine(t,stage.hero)

# Each stone leans on the one below it on the outer side.
func _undermine(t:Dictionary,who) -> void:
	var g:Vector3i=t.grid
	for x in [-1,0,1]:
		for z in [-1,0,1]:
			for up in [0,1]:
				var above=grid.get(g+Vector3i(up,x,z))
				if above==null or above.fall>=0. or _footing(above.grid)!=g: continue
				if dropping.any(func(d): return is_same(d.t,above)): continue
				dropping.append({"t":above,"left":rng.randf_range(.10,.24),"who":who})

func _footing(g:Vector3i) -> Vector3i:
	if g.x==0: return Vector3i(-1,0,0)
	var last:=BASE-1
	var low:=g.x                    # first and last index of this course
	var high:=last-g.x
	var x:=-1 if g.y==low else (1 if g.y==high else 0)
	var z:=-1 if g.z==low else (1 if g.z==high else 0)
	if x!=0 or z!=0: return Vector3i(g.x-1,g.y+x,g.z+z)
	# The floor of the last course hangs on its rim.
	var off:=Vector2(g.y,g.z)-Vector2(last,last)*.5
	return Vector3i(g.x,g.y+(int(signf(off.x)) if absf(off.x)>=absf(off.y) else 0),g.z+(int(signf(off.y)) if absf(off.y)>absf(off.x) else 0))

func _step_dropping(dt:float) -> void:
	if dropping.is_empty(): return
	for d in dropping:
		d.left-=dt
		if d.left>0.: continue
		d.done=true
		d.t.slid=true
		fell(d.t,Vector2.ZERO,d.who)
	dropping=dropping.filter(func(d): return not d.has("done"))

# A stone tumbles down the slope and bursts where it lands.
func _drop_down(t:Dictionary,_dt:float) -> void:
	var high:float=t.get("base",0.)
	var time:=.18+sqrt(2.*maxf(.01,high)/13.)
	var k:=clampf(t.fall/time,0.,1.)
	var out:=Vector3(t.dir.x,0,t.dir.y)
	var axis:=Vector3(t.dir.y,0,-t.dir.x)
	var spin:=Basis(axis,k*(.5+high*.22))
	var mid:=Vector3.UP*1.5
	var at:Vector3=t.xf.origin+mid+out*(1.+.62*high)*k+Vector3.DOWN*high*k*k
	_show(t,Transform3D(spin*t.xf.basis,at-spin*mid))
	if k<1.: return
	t.down=true
	var spot:=Vector3(at.x,.4,at.z)
	dust(spot,1.7,Color("#dcc79c"))
	chips(spot,.42,t.tint,7,t.dir)
	arena.note("crumble",house_mark({"h":3.,"at":Vector2(at.x,at.z)}),.6,spot)
	if people!=null and t.has("slid"): people.struck(spot,2.3,4.,t.dir,stage.hero)
	if t.has("slid"): _land_on(Vector2(at.x,at.z),t.dir)

func _land_on(at:Vector2,dir:Vector2) -> void:
	for f in arena.fighters:
		if f==stage.hero or not f.alive() or f.state in ["held","ko"] or f.at().distance_to(at)>2.2+f.radius(): continue
		f.unbalance(dir*2.6*clampf(4./f.h,.2,1.5))
		f.hurt_by(stage.hero,9.*clampf(4./f.h,.2,1.5),dir)

func restore() -> void:
	super.restore()
	dropping.clear()
	for t in things: t.erase("slid")
	for s in sleds:
		s.way=s.start
		s.free=false
		_move_sled(s)
	for p in pillars: p.node.queue_free()
	pillars.clear()
	for s in spits: s.node.queue_free()
	spits.clear()

# --- the sledges -------------------------------------------------------------------------------------------------

func _move_sled(s:Dictionary) -> void:
	var at:Vector2=s.from.lerp(s.to,s.way)
	var t:Dictionary=s.thing
	var dir:Vector2=(s.to-s.from).normalized()
	_relist(t,at)
	t.yaw=atan2(dir.x,dir.y)
	t.xf=Transform3D(Basis(Vector3.UP,t.yaw),Vector3(at.x,0,at.y))
	if t.fall<0.: _show(t,t.xf)

func _relist(t:Dictionary,at:Vector2) -> void:
	var reach:float=t.half.length()
	var a:=Vector2i(((t.at-Vector2(reach,reach))/GRID).floor())
	var b:=Vector2i(((t.at+Vector2(reach,reach))/GRID).floor())
	for x in range(a.x,b.x+1):
		for y in range(a.y,b.y+1):
			var list:Array=cells.get(Vector2i(x,y),[])
			for i in range(list.size()-1,-1,-1): if is_same(list[i],t): list.remove_at(i)
	t.at=at
	a=Vector2i(((at-Vector2(reach,reach))/GRID).floor())
	b=Vector2i(((at+Vector2(reach,reach))/GRID).floor())
	for x in range(a.x,b.x+1):
		for y in range(a.y,b.y+1):
			var c:=Vector2i(x,y)
			if not cells.has(c): cells[c]=[]
			cells[c].append(t)

func _step_sleds(dt:float) -> void:
	for s in sleds:
		if s.free or s.thing.fall>=0.: continue
		if s.way>=1.:
			s.free=true
			continue
		s.way=minf(1.,s.way+dt*.62/s.from.distance_to(s.to))
		_move_sled(s)
		if rng.randf()<dt*1.2: dust(s.thing.xf.origin,.35,Color("#dcc79c"))

func step(dt:float) -> void:
	_step_dropping(dt)
	super.step(dt)
	_step_spits(dt)
	_step_sleds(dt)
	_step_pillars(dt)
	_wind(dt)
	var night:bool=stage.chapter>=6
	if flames.visible!=night: flames.visible=night

# --- pillars of sand: marked on the ground, then up they go -----------------------------------------------------------

func call_pillar(at:Vector2,r:float,time:float,harm:float) -> void:
	arena.stomp_marks.append({"at":Vector3(at.x,0,at.y),"r":r,"left":time,"total":time})
	if pillar_mesh==null:
		var g:=Geo.new()
		for i in 5: g.tube(Vector3(.10*sin(i*2.),.2*i,.10*cos(i*2.)),Vector3(.10*sin(i*2.+2.),.2*i+.2,.10*cos(i*2.+2.)),1.-.10*i,.92-.10*i,Color(.86,.68,.42).darkened(.07*(i%2)),11)
		pillar_mesh=g.finish()
	var node:=MeshInstance3D.new()
	node.mesh=pillar_mesh
	node.hide()
	add_child(node)
	node.position=Vector3(at.x,0,at.y)
	pillars.append({"node":node,"at":at,"r":r,"t":-time,"harm":harm,"hit":false})

func _step_pillars(dt:float) -> void:
	for p in pillars:
		p.t+=dt
		if p.t<0.: continue
		var k:=smoothstep(0.,.16,p.t)*(1.-smoothstep(.55,.95,p.t))
		p.node.visible=k>.01
		p.node.scale=Vector3(p.r*.85,maxf(.01,3.4*p.r*k),p.r*.85)
		p.node.rotation.y+=dt*9.
		if not p.hit:
			p.hit=true
			dust(Vector3(p.at.x,.3*p.r,p.at.y),p.r*1.3,Color("#e2c48c"))
			chips(Vector3(p.at.x,.5*p.r,p.at.y),.16*p.r,Color("#dcc08c"),10,Vector2.ZERO)
			arena.note("boom",house_mark({"h":p.r*3.,"at":p.at}),.7,Vector3(p.at.x,p.r,p.at.y))
			var f=stage.hero
			var off:Vector2=f.at()-p.at
			if f.alive() and off.length()<p.r+f.radius()*.4 and f.lift<.5*f.h and not f.state in ["held","ko","climb"]:
				var dir:Vector2=off.normalized() if off.length()>.05 else -f.facing
				if f.bracing():
					arena.note("block",f)
					f.say("막았다!","good")
					f.hurt_by(null,p.harm*.25,dir)
				else:
					f.take_blow("belly",dir,1.,f.chest_point())
					f.unbalance(dir*3.4)
					f.hurt_by(null,p.harm,dir)
			if people!=null: people.struck(Vector3(p.at.x,.4,p.at.y),p.r,4.,Vector2.ZERO,null)
			for t in near(p.at,p.r):
				if not t.down and t.fall<0. and t.tough<p.r*3. and offset(t,p.at).length()<p.r+t.r: hurt(t,1.6,off.normalized(),null)
	for p in pillars: if p.t>1.: p.node.queue_free()
	pillars=pillars.filter(func(p): return p.t<=1.)

# Where the light from the gem falls: glowing sand, walls that burst.
var scorch_in := 0.

func scorch(at:Vector3,r:float,dt:float) -> void:
	scorch_in-=dt
	if scorch_in>0.: return
	scorch_in=.07
	dust(at+Vector3.UP*.2*r,r*1.1,Color("#ffd27a"))
	chips(at+Vector3.UP*.1*r,.10*r,Color("#7deaff"),3,Vector2.ZERO)
	if people!=null: people.struck(Vector3(at.x,.4,at.z),r,2.,Vector2.ZERO,null)
	for t in near(Vector2(at.x,at.z),r):
		if not t.down and t.fall<0. and offset(t,Vector2(at.x,at.z)).length()<r+t.r: hurt(t,.35,Vector2.RIGHT,null)

# --- food ------------------------------------------------------------------------------------------------------------------

func _tint(kind:String,material:String) -> Color:
	match kind:
		"date": return Color("#7d3a1e")
		"fig": return Color("#6d3f6e")
		"idol": return Color("#dcc08c")
	return super._tint(kind,material)

func _food_mesh(kind:String,material:String) -> Mesh:
	if not kind in ["date","fig","idol"]: return super._food_mesh(kind,material)
	if meshes.has(kind): return meshes[kind]
	var g:=Geo.new()
	var c:=_tint(kind,material)
	match kind:
		"date": for i in 7: g.bulb(Vector3(cos(i*1.05)*.55*float(i<6),(-.3 if i%2 else .1)+.4*float(i==6),sin(i*1.05)*.55*float(i<6)),Vector3(.32,.52,.32),c.lightened(.07*(i%3)),7,4)
		"fig":
			g.bulb(Vector3(0,-.15,0),Vector3(.95,.85,.95),c,9,5)
			g.tube(Vector3(0,.55,0),Vector3(.05,1.1,0),.35,.10,c.lightened(.15),7)
		"idol":
			Shapes.box(g,Vector3.ZERO,Vector3(1.5,1.2,1.3),c)
			Shapes.box(g,Vector3(0,.0,.62),Vector3(1.52,.3,.1),Nile.GOLD)
	meshes[kind]=g.finish()
	return meshes[kind]

func _morsel_for(at:Vector2,s:float,m:float) -> void:
	var d:=minf(3.2,s*rng.randf_range(.18,.58))
	var kind:="date" if d<.26 else ("bread" if d<.5 else ("fig" if d<.8 else ("keg" if d<1.3 else "bale")))
	_lay(kind,at,d*.5,m*rng.randf_range(.045,.085),"",0.)
