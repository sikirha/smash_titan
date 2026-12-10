extends "res://scripts/destructible_field.gd"
# 현대 도시. 건물 수만~수십만 채를 칸(chunk)별 MultiMesh 하나로 그린다.
# 건물 하나하나는 배열 한 줄(위치·크기·높이·상태)일 뿐이고, 거인 몸 가까이에
# 있는 건물만 CityBlock 충돌체로 깨어나 기존 관절 접촉 판정(contact_structure)을 받는다.
# 무너지는 건물은 같은 MultiMesh 칸에서 기울며 가라앉고, 고층 건물만 Jolt 강체
# 파편 몇 조각을 남긴다(개수 상한·수명 있음). 작은 집 잔해는 모아서 흡수 조각으로 떨군다.

const Block:=preload("res://scripts/city_block.gd")
signal structure_broken(point:Vector3, mass:float, beneficiary:Node, material:String)
signal structure_feedback(point:Vector3, dir:Vector2, force:float)
signal building_fell(point:Vector3, height:float, kind:int)

# 1 world unit ≈ 92 m: the 100 kg giant (3.25 units) stands about 300 m tall,
# so a 150 m tower reaches its waist.
const METERS_PER_UNIT:=92.
const PITCH:=1.45
const ROAD:=.11
const AVENUE:=.21
const AVENUE_EVERY:=6
const CHUNK:=12.
const CELL:=2.
const DENSITY:=55.
# Share of a fallen building's mass left as absorbable rubble.
const ABSORB:=.3
# Per-world scale knobs: the medieval village sets its own, the city keeps these.
var chunk_size:=CHUNK
var cell_size:=CELL
var density:=DENSITY
var absorb:=ABSORB
# Largest half-footprint, so a cell search still finds wide buildings.
var reach_pad:=.6
const INTACT:=0
const BROKEN:=1
const LIFTED:=2
const FLOATS:=16

var city_half:=70.
var seed_value:=4417
var building_count:=0
var broken_count:=0
var damage_won:=0.
# Building records, one entry per building.
var px:=PackedFloat32Array()
var pz:=PackedFloat32Array()
var sx:=PackedFloat32Array()
var sz:=PackedFloat32Array()
var hh:=PackedFloat32Array()
var kinds:=PackedByteArray()
var states:=PackedByteArray()
var hp_left:=PackedFloat32Array()
var chunk_of:=PackedInt32Array()
var slot_of:=PackedInt32Array()
var crown_of:=PackedInt32Array()
var colors:=PackedColorArray()
var cells:Array[PackedInt32Array]=[]
var cells_wide:=0
var chunks:Array[MultiMesh]=[]
var chunk_nodes:Array[MultiMeshInstance3D]=[]
var chunk_original:Array[PackedFloat32Array]=[]
var chunks_wide:=0
var building_shader:=Shader.new()
var ground_shader:=Shader.new()
var building_material:=ShaderMaterial.new()
var box_mesh:=BoxMesh.new()
# Live collision proxies near the giant.
var live:Dictionary={}
var pool:Array=[]
var focus:=Vector3.ZERO
var focus_radius:=4.
# Minimum collider height, kept above the giant's capsule radius.
var collider_floor:=.8
# Mass of the body breaking things (the giant), set by the city each step.
var heft_reference:=0.
var live_clock:=0.
var view_clock:=0.
var pending_release:Array=[]
# Collapse animation and debris.
var collapsing:Array[Dictionary]=[]
var debris:Array[Dictionary]=[]
var debris_pool:Array[RigidBody3D]=[]
var rigid_debris:=true
# Set while a nuclear blast front sweeps the city: thousands of buildings fall
# at once, so they drop fast with no per-building dust or rigid debris.
var blast_sweep:=false
var debris_limit:=150
var debris_material:=StandardMaterial3D.new()
var rubble_buckets:Dictionary={}
var rubble_clock:=0.
var fx:Node
var rng:=RandomNumberGenerator.new()
var generation_msec:=0

func _init() -> void:
	half_extent=Vector2(city_half,city_half)

func configure(half:float,seed_:=4417) -> void:
	city_half=half
	seed_value=seed_
	half_extent=Vector2(half,half)

func _ready() -> void:
	_shaders()
	debris_material.albedo_color=Color("8b8a84")
	debris_material.roughness=.95
	box_mesh.size=Vector3.ONE
	var started:=Time.get_ticks_msec()
	generate()
	generation_msec=Time.get_ticks_msec()-started
	_ground()
	_walls()

# --- Generation --------------------------------------------------------------

static func river_z(x:float) -> float:
	return 21.+7.*sin(x*.045)

static func river_half(x:float) -> float:
	return 2.2+.6*sin(x*.11+1.3)

static func is_park(bx:int,bz:int) -> bool:
	return posmod(bx*7+bz*13,23)==0

static func line_width(i:int) -> float:
	return AVENUE if posmod(i,AVENUE_EVERY)==0 else ROAD

func generate() -> void:
	rng.seed=seed_value
	px.clear(); pz.clear(); sx.clear(); sz.clear(); hh.clear(); kinds.clear(); states.clear()
	hp_left.clear(); chunk_of.clear(); slot_of.clear(); crown_of.clear(); colors.clear()
	chunks_wide=ceili(city_half*2./chunk_size)
	var buffers:Array[PackedFloat32Array]=[]
	buffers.resize(chunks_wide*chunks_wide)
	cells_wide=ceili(city_half*2./cell_size)
	cells.clear()
	cells.resize(cells_wide*cells_wide)
	_layout(buffers)
	building_count=px.size()
	broken_count=0
	damage_won=0.
	for node in chunk_nodes: node.queue_free()
	chunk_nodes.clear()
	chunks.clear()
	chunk_original.clear()
	for c in buffers.size():
		var data:PackedFloat32Array=buffers[c]
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=box_mesh
		mm.instance_count=data.size()/FLOATS
		if mm.instance_count>0: mm.buffer=data
		chunks.append(mm)
		chunk_original.append(data)
		var node:=MultiMeshInstance3D.new()
		node.multimesh=mm
		node.material_override=building_material
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		chunk_nodes.append(node)

# Places every building through _add_building. Other worlds (the village) replace it.
func _layout(buffers:Array[PackedFloat32Array]) -> void:
	var blocks:=floori(city_half/PITCH)
	for bi in range(-blocks,blocks):
		for bj in range(-blocks,blocks):
			_fill_block(bi,bj,buffers)

func _district(x:float,z:float) -> float:
	# 1 in the downtown core, falling off; two smaller sub-centres.
	var core:=exp(-(x*x+z*z)/(2.*11.*11.))
	var east:=.62*exp(-(pow(x-38.,2)+pow(z+30.,2))/(2.*6.*6.))
	var west:=.55*exp(-(pow(x+42.,2)+pow(z-8.,2))/(2.*5.5*5.5))
	return clampf(maxf(core,maxf(east,west)),0.,1.)

func _fill_block(bi:int,bj:int,buffers:Array[PackedFloat32Array]) -> void:
	var x0:=bi*PITCH+line_width(bi)
	var x1:=(bi+1)*PITCH-line_width(bi+1)
	var z0:=bj*PITCH+line_width(bj)
	var z1:=(bj+1)*PITCH-line_width(bj+1)
	var cx:=(x0+x1)*.5
	var cz:=(z0+z1)*.5
	if absf(cz-river_z(cx))<river_half(cx)+PITCH*.6: return
	if is_park(bi,bj): return
	var d:=_district(cx,cz)
	var kind:=0
	var roll:=rng.randf()
	if d>.45 and roll<.55+d*.4: kind=2
	elif d>.12 and roll<.7: kind=1
	elif d>.04 and roll<.35: kind=1
	elif roll<.07: kind=1
	var lots:=Vector2i(4,4)
	match kind:
		2: lots=Vector2i(rng.randi_range(1,2),rng.randi_range(1,2))
		1: lots=Vector2i(rng.randi_range(2,3),rng.randi_range(2,3))
		_: lots=Vector2i(rng.randi_range(3,5),rng.randi_range(3,4))
	var lot:=Vector2((x1-x0)/lots.x,(z1-z0)/lots.y)
	for i in lots.x:
		for j in lots.y:
			if rng.randf()<(.08 if kind==0 else .05): continue
			var foot:=lot*Vector2(rng.randf_range(.62,.88),rng.randf_range(.62,.88))
			var at:=Vector2(x0+lot.x*(i+.5),z0+lot.y*(j+.5))+(lot-foot)*.5*Vector2(rng.randf_range(-1,1),rng.randf_range(-1,1))
			var h:float
			var k:=kind
			match kind:
				2:
					h=.45+1.15*d*pow(rng.randf(),.65)
					if h<.55: k=1
				1: h=rng.randf_range(.10,.24)+.22*d*rng.randf()
				_: h=rng.randf_range(.045,.095)
			_add_building(at,foot,h,k,buffers)

func _palette(k:int) -> Color:
	match k:
		2: return [Color("6f8796"),Color("8fa3ad"),Color("5e7480"),Color("a6b3b8"),Color("7d8c86")][rng.randi()%5]
		1: return [Color("b9ab95"),Color("a39b8e"),Color("c2b8a3"),Color("8e8a83"),Color("b0927a"),Color("9fa4a2")][rng.randi()%6]
		_: return [Color("c98e6c"),Color("d3c3a6"),Color("b07a60"),Color("e0d6c4"),Color("a88f73"),Color("8f9a96")][rng.randi()%6]

func _add_building(at:Vector2,foot:Vector2,h:float,k:int,buffers:Array[PackedFloat32Array]) -> void:
	var i:=px.size()
	px.append(at.x); pz.append(at.y); sx.append(foot.x); sz.append(foot.y); hh.append(h)
	kinds.append(k); states.append(INTACT); hp_left.append(1.)
	var c:=_chunk_index(at.x,at.y)
	var color:=_palette(k)
	color.a=[0.,.5,1.][k]
	colors.append(color)
	chunk_of.append(c)
	# Detach the chunk buffer while appending so it grows in place, not by copy.
	var data:PackedFloat32Array=buffers[c]
	buffers[c]=PackedFloat32Array()
	slot_of.append(data.size()/FLOATS)
	data.append_array(_pose(at,foot,h,color))
	if k==2 and h>.8 and rng.randf()<.7:
		# A setback crown on most tall towers breaks the box silhouette.
		crown_of.append(data.size()/FLOATS)
		var top:=foot*rng.randf_range(.45,.7)
		var crown_h:=h*rng.randf_range(.08,.16)
		var pose:=_pose(at,top,crown_h,color.darkened(.12))
		pose[7]+=h
		data.append_array(pose)
	else: crown_of.append(-1)
	buffers[c]=data
	var cell:=_cell_index(at.x,at.y)
	if cell>=0:
		var members:PackedInt32Array=cells[cell]
		cells[cell]=PackedInt32Array()
		members.append(i)
		cells[cell]=members

static func _pose(at:Vector2,foot:Vector2,h:float,color:Color) -> PackedFloat32Array:
	return PackedFloat32Array([foot.x,0,0,at.x, 0,h,0,h*.5, 0,0,foot.y,at.y, color.r,color.g,color.b,color.a])

func _chunk_index(x:float,z:float) -> int:
	var cx:=clampi(floori((x+city_half)/chunk_size),0,chunks_wide-1)
	var cz:=clampi(floori((z+city_half)/chunk_size),0,chunks_wide-1)
	return cx+cz*chunks_wide

func _cell_index(x:float,z:float) -> int:
	var cx:=floori((x+city_half)/cell_size)
	var cz:=floori((z+city_half)/cell_size)
	if cx<0 or cz<0 or cx>=cells_wide or cz>=cells_wide: return -1
	return cx+cz*cells_wide

# Indices of buildings whose footprint may lie within radius of a point.
func buildings_near(center:Vector3,radius:float) -> PackedInt32Array:
	var found:=PackedInt32Array()
	var reach:=radius+reach_pad
	var c0:=Vector2i(floori((center.x-reach+city_half)/cell_size),floori((center.z-reach+city_half)/cell_size))
	var c1:=Vector2i(floori((center.x+reach+city_half)/cell_size),floori((center.z+reach+city_half)/cell_size))
	for cz in range(maxi(0,c0.y),mini(cells_wide-1,c1.y)+1):
		for cx in range(maxi(0,c0.x),mini(cells_wide-1,c1.x)+1):
			for i in cells[cx+cz*cells_wide]:
				if states[i]!=INTACT: continue
				var gap:=Vector2(maxf(0.,absf(px[i]-center.x)-sx[i]*.5),maxf(0.,absf(pz[i]-center.z)-sz[i]*.5))
				if gap.length_squared()<=radius*radius: found.append(i)
	return found

func building_color(i:int) -> Color:
	var c:=colors[i]
	c.a=1.
	return c

func building_mass(i:int) -> float:
	return sx[i]*sz[i]*hh[i]*density

# A standing 100 kg punch (power 10) wears the tallest towers down over a few
# blows; houses fall to any contact.
func building_resistance(i:int) -> float:
	return clampf(3.2*sqrt(building_mass(i)),2.,15.5)

# Top of the intact building under a point, or 0 over open ground.
func height_at(x:float,z:float) -> float:
	var cell:=_cell_index(x,z)
	if cell<0: return 0.
	for i in cells[cell]:
		if states[i]==INTACT and absf(px[i]-x)<=sx[i]*.5 and absf(pz[i]-z)<=sz[i]*.5: return hh[i]
	return 0.

# --- Rendering helpers -------------------------------------------------------

func _shaders() -> void:
	building_shader.code="""
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
varying vec3 world_pos;
varying vec3 world_normal;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 base = COLOR.rgb;
	float kind = COLOR.a;
	vec3 n = normalize(world_normal);
	if (n.y > 0.5) {
		ALBEDO = base * 0.74;
	} else {
		float along = abs(n.x) > 0.5 ? world_pos.z : world_pos.x;
		// One window band stands for a few storeys so it stays legible at game zoom.
		float floor_h = mix(0.06, 0.085, kind);
		vec2 cell = vec2(along / (floor_h * 1.15), world_pos.y / floor_h);
		vec2 f = fract(cell);
		vec2 w = fwidth(cell);
		float wx = smoothstep(0.22 - w.x, 0.22 + w.x, f.x) * (1.0 - smoothstep(0.78 - w.x, 0.78 + w.x, f.x));
		float wy = smoothstep(0.30 - w.y, 0.30 + w.y, f.y) * (1.0 - smoothstep(0.82 - w.y, 0.82 + w.y, f.y));
		float detail = 1.0 - smoothstep(0.35, 0.8, max(w.x, w.y));
		float window = mix(0.32, wx * wy, detail);
		float lobby = 1.0 - step(floor_h, world_pos.y);
		vec3 glass = mix(vec3(0.17, 0.22, 0.27), vec3(0.36, 0.50, 0.60), kind);
		ALBEDO = mix(base, glass, window * (1.0 - lobby) * mix(0.55, 0.85, kind));
	}
	ROUGHNESS = 0.92;
}
"""
	building_material.shader=building_shader
	ground_shader.code="""
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform float pitch = %s;
uniform float road = %s;
uniform float avenue = %s;
uniform int every = %d;
uniform float half_size = %s;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float river_z(float x) { return 21.0 + 7.0 * sin(x * 0.045); }
float river_half(float x) { return 2.2 + 0.6 * sin(x * 0.11 + 1.3); }
void fragment() {
	vec2 p = wp.xz;
	vec2 cell = p / pitch;
	vec2 nearest = round(cell);
	vec2 dist = abs(cell - nearest) * pitch;
	ivec2 line = ivec2(nearest);
	float wx = (line.x - (line.x / every) * every == 0) ? avenue : road;
	float wz = (line.y - (line.y / every) * every == 0) ? avenue : road;
	float on_x = 1.0 - step(wx, dist.x);
	float on_z = 1.0 - step(wz, dist.y);
	float on_road = max(on_x, on_z);
	ivec2 block = ivec2(floor(cell));
	int park_code = block.x * 7 + block.y * 13;
	int park_mod = park_code - (park_code / 23) * 23;
	bool park = park_mod == 0;
	vec3 lot = park ? vec3(0.36, 0.52, 0.30) : vec3(0.60, 0.60, 0.56);
	vec3 asphalt = vec3(0.24, 0.25, 0.27);
	float dash = step(0.5, fract((on_x > 0.5 ? p.y : p.x) * 3.0));
	float centre = (1.0 - step(0.012, min(on_x > 0.5 ? dist.x : 9.0, on_z > 0.5 ? dist.y : 9.0))) * dash;
	vec3 col = mix(lot, asphalt, on_road);
	col = mix(col, vec3(0.86, 0.74, 0.32), centre * on_road);
	float r = abs(p.y - river_z(p.x)) - river_half(p.x);
	if (r < 0.0) {
		col = on_road > 0.5 && (wx > road || wz > road) ? vec3(0.45, 0.45, 0.44) : vec3(0.23, 0.38, 0.47);
	} else if (r < 0.35) {
		col = mix(vec3(0.42, 0.55, 0.36), col, step(0.18, r));
	}
	float outside = step(half_size, max(abs(p.x), abs(p.y)));
	col = mix(col, vec3(0.44, 0.53, 0.37), outside);
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
""" % [str(PITCH),str(ROAD),str(AVENUE),AVENUE_EVERY,str(city_half)]

func _ground() -> void:
	var plane:=PlaneMesh.new()
	plane.size=Vector2.ONE*(city_half*2.+160.)
	var floor_:=MeshInstance3D.new()
	floor_.mesh=plane
	var mat:=ShaderMaterial.new()
	mat.shader=ground_shader
	floor_.material_override=mat
	floor_.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_)
	# Debris rests on its own floor layer; the giant does not use floor physics.
	var ground_body:=StaticBody3D.new()
	ground_body.collision_layer=16
	ground_body.collision_mask=0
	var shape:=CollisionShape3D.new()
	shape.shape=WorldBoundaryShape3D.new()
	ground_body.add_child(shape)
	add_child(ground_body)

func _walls() -> void:
	var e:=city_half-1.
	for spec in [[Vector3(-e-.5,3,0),Vector3(1,7,e*2.+2.)],[Vector3(e+.5,3,0),Vector3(1,7,e*2.+2.)],[Vector3(0,3,-e-.5),Vector3(e*2.+2.,7,1)],[Vector3(0,3,e+.5),Vector3(e*2.+2.,7,1)]]:
		var wall:=StaticBody3D.new()
		wall.collision_mask=0
		var box:=BoxShape3D.new()
		box.size=spec[1]
		var collider:=CollisionShape3D.new()
		collider.shape=box
		wall.add_child(collider)
		add_child(wall)
		wall.position=spec[0]

func _set_instance(i:int,pose:Transform3D,crown_visible:=false) -> void:
	chunks[chunk_of[i]].set_instance_transform(slot_of[i],pose)
	var crown:=crown_of[i]
	if crown>=0: chunks[chunk_of[i]].set_instance_transform(crown,_original_pose(chunk_of[i],crown) if crown_visible else Transform3D(Basis.from_scale(Vector3.ZERO),Vector3(px[i],-5.,pz[i])))

func _original_pose(c:int,slot:int) -> Transform3D:
	var d:=chunk_original[c]
	var o:=slot*FLOATS
	return Transform3D(Basis(Vector3(d[o],d[o+4],d[o+8]),Vector3(d[o+1],d[o+5],d[o+9]),Vector3(d[o+2],d[o+6],d[o+10])),Vector3(d[o+3],d[o+7],d[o+11]))

func _upright(i:int,height_scale:=1.,tilt:=Vector2.ZERO,sink:=0.) -> Transform3D:
	var h:=hh[i]*height_scale
	var basis:=Basis.from_scale(Vector3(sx[i],h,sz[i]))
	if not tilt.is_zero_approx():
		basis=Basis(Vector3(tilt.y,0,-tilt.x).normalized(),tilt.length())*basis
	var origin:=Vector3(px[i],h*.5-sink,pz[i])
	if not tilt.is_zero_approx(): origin+=Vector3(tilt.x,0,tilt.y).normalized()*sin(tilt.length())*h*.5
	return Transform3D(basis,origin)

func shake_instance(i:int,amount:float) -> void:
	if states[i]!=INTACT: return
	_set_instance(i,_upright(i,1.,Vector2(amount,amount*.4)),true)

func hide_instance(i:int) -> void:
	_set_instance(i,Transform3D(Basis.from_scale(Vector3.ZERO),Vector3(px[i],-5.,pz[i])))

# --- Live proxies --------------------------------------------------------------

func _take_block() -> Node:
	var block:Node=pool.pop_back() if not pool.is_empty() else null
	if block==null:
		block=Block.new()
		add_child(block)
		block.chipped.connect(func(point,direction,power): structure_feedback.emit(point,direction,power*heft(block.reward)))
		block.worn.connect(_block_worn)
	structures.append(block)
	return block

func _activate(i:int) -> Node:
	if live.has(i): return live[i]
	var block:=_take_block()
	block.assign(self,i,Vector3(px[i],0,pz[i]),Vector2(sx[i],sz[i]),hh[i],kinds[i],building_mass(i),building_resistance(i),hp_left[i],collider_floor)
	live[i]=block
	return block

func _release_block(block:Node) -> void:
	structures.erase(block)
	if is_instance_valid(hover_target) and hover_target==block: clear_hover()
	if block.index>=0 and live.get(block.index)==block: live.erase(block.index)
	if block.lifted and block.index>=0 and states[block.index]==LIFTED and not block.broken:
		# A carried building that is put away without breaking returns to its lot.
		states[block.index]=INTACT
		_set_instance(block.index,_upright(block.index),true)
	block.release()
	pool.append(block)

# How hard breaking a building of this mass feels to the giant. A house is a
# speck under a 100 kg giant, so it gets no hit-stop or jolt to speak of;
# only towers near the giant's own scale stop the frame.
func heft(building_mass_value:float) -> float:
	if heft_reference<=0.: return 1.
	return clampf(sqrt(building_mass_value/heft_reference)*4.,.15,1.4)

func activate_around(center:Vector3,radius:float) -> void:
	for i in buildings_near(center,radius): _activate(i)

func update_live(center:Vector3,radius:float) -> void:
	focus=center
	focus_radius=radius
	for block in pending_release: _release_block(block)
	pending_release.clear()
	var wanted:={}
	for i in buildings_near(center,radius):
		wanted[i]=true
		_activate(i)
	for i in live.keys():
		var block:Node=live[i]
		if wanted.has(i) or block.lifted or block.damage_flash>0.: continue
		_release_block(block)

func block_lifted(block:Node) -> void:
	var i:int=block.index
	states[i]=LIFTED
	hide_instance(i)
	live.erase(i)

func _block_worn(block:Node,point:Vector3,dir:Vector2,fraction:float) -> void:
	if block.index<0: return
	hp_left[block.index]=fraction
	if fx!=null: fx.dust(point,dir,.25+.4*(1.-fraction),Color("a7a196"))

func block_shattered(block:Node,point:Vector3,source:Node,dir:Vector2) -> void:
	var i:int=block.index
	var lifted:bool=block.lifted
	if not lifted: _collapse(i,point,source,dir)
	else:
		# A carried or thrown building breaks where it is, not at its old lot.
		broken_count+=1
		_emit_rubble(block.global_position+Vector3.UP*block.height*.3,building_mass(i)*absorb if i>=0 else block.reward*absorb,source)
		if fx!=null: fx.dust(block.global_position,dir,1.,Color("9d978b"))
	pending_release.append(block)

# Break a building at data level (missiles, quakes outside the live radius, falls).
func break_building(i:int,point:Vector3,source:Node,dir:Vector2) -> void:
	if states[i]!=INTACT: return
	if live.has(i):
		live[i].shatter(point,source,dir)
		return
	_collapse(i,point,source,dir)

func _collapse(i:int,point:Vector3,source:Node,dir:Vector2) -> void:
	if i<0 or states[i]!=INTACT: return
	states[i]=BROKEN
	broken_count+=1
	var m:=building_mass(i)
	damage_won+=m*[3.,9.,40.][kinds[i]]*1.e9
	if kick_launch!=Vector3.ZERO and kinds[i]<2:
		_launch(i,kick_launch,source)
		return
	var tilt:=dir.normalized() if not dir.is_zero_approx() else Vector2.RIGHT.rotated(rng.randf()*TAU)
	tilt=tilt.rotated(rng.randf_range(-.5,.5))
	collapsing.append({"i":i,"t":0.,"dur":clampf(.35+hh[i]*1.1,.35,1.9)*(.35 if blast_sweep else 1.),"tilt":tilt,"lean":rng.randf_range(.25,.7) if kinds[i]==2 else rng.randf_range(.1,.3)})
	building_fell.emit(Vector3(px[i],0,pz[i]),hh[i],kinds[i])
	if fx!=null and not blast_sweep:
		fx.dust(Vector3(px[i],hh[i]*.4,pz[i]),tilt,clampf(.4+hh[i]*1.4,.4,2.4),Color("a39d91"))
	if rigid_debris and not blast_sweep and kinds[i]>=1 and hh[i]>.18: _spawn_debris(i,tilt)
	if is_instance_valid(source) and source.has_method("gain_mass"):
		_emit_rubble(Vector3(px[i],0,pz[i]),m*absorb,source)

func _emit_rubble(point:Vector3,amount:float,source:Node) -> void:
	if amount>=1.2:
		structure_broken.emit(point,amount,source,"mineral")
		return
	# Small houses are pooled per neighbourhood so rubble stays a handful of pieces.
	var key:=Vector2i(floori(point.x/3.),floori(point.z/3.))
	var bucket:Dictionary=rubble_buckets.get(key,{"amount":0.,"sum":Vector3.ZERO,"n":0,"source":source,"age":0.})
	bucket.amount+=amount
	bucket.sum+=point
	bucket.n+=1
	bucket.source=source
	rubble_buckets[key]=bucket

func _flush_rubble(dt:float) -> void:
	for key in rubble_buckets.keys():
		var bucket:Dictionary=rubble_buckets[key]
		bucket.age+=dt
		if bucket.amount<1.2 and bucket.age<1.4: continue
		rubble_buckets.erase(key)
		structure_broken.emit(bucket.sum/float(bucket.n),bucket.amount,bucket.source,"mineral")

# --- Kicks: the foot sweeps low, and what it breaks flies --------------------------

# Velocity given to the next building a kick breaks (zero outside a kick).
var kick_launch:=Vector3.ZERO
var thrown:Array[Dictionary]=[]
var thrown_pool:Array[MeshInstance3D]=[]
const THROWN_GRAVITY:=6.
const THROWN_LIMIT:=40

# A kick in the city sweeps the whole foot arc: from the ground in front of
# the planted foot up to the top of the swing, so houses under the shin are
# struck, and every building the foot passes through is hit (not just one).
func strike_props(f) -> void:
	if f.state!="kick":
		super(f)
		return
	if f.grace>0 or f.stun_left>0 or f.link_owner!=null: return
	if f.action_time<.12 or f.action_time>.56: return
	if f.action_time<.2 or not f.has_meta("city_kick_hits"): f.set_meta("city_kick_hits",{})
	var hits:Dictionary=f.get_meta("city_kick_hits")
	var model:Node=f.get_meta("joint_rig",null)
	var contact_points:Array=f.read_joint_pose(model) if is_instance_valid(model) else Rig.estimated_points(f)
	var sf:float=f.size_factor
	var swing:=Vector3(f.facing.x,0,f.facing.y)
	for sphere in contact_points:
		if sphere.id not in ["right_foot","right_shin","right_knee"]: continue
		for prop in structures:
			if prop.broken or prop.collision_layer==0 or hits.has(prop.get_instance_id()): continue
			var local:Vector3=prop.to_local(sphere.center)
			var extent:Vector3=prop.size_box*.5
			var clamped:=local.clamp(Vector3(-extent.x,0,-extent.z),Vector3(extent.x,prop.height,extent.z))
			var gap:=local-clamped
			# The arc passes low through everything under the swinging leg.
			if gap.y>0.: gap.y=maxf(0.,gap.y-1.1*sf)
			var reach:float=sphere.radius+.3*sf
			if gap.length_squared()>reach*reach: continue
			hits[prop.get_instance_id()]=true
			var heavy:=sqrt(maxf(.01,float(prop.reward))/maxf(1.,f.mass)*100.)
			var speed:=clampf(9./maxf(.6,heavy),1.5,10.)*sqrt(sf)
			kick_launch=(swing*speed+Vector3.UP*speed*.45)+Vector3(rng.randf_range(-.15,.15),0,rng.randf_range(-.15,.15))*speed
			contact_structure(prop,prop.to_global(clamped),f.facing,4.6+f.move_speed,f.mass,f,"kick")
			kick_launch=Vector3.ZERO
			f.hand_spent=true

func _launch(i:int,velocity:Vector3,source:Node) -> void:
	hide_instance(i)
	if thrown.size()>=THROWN_LIMIT: _land(thrown.pop_front(),false)
	var node:MeshInstance3D=thrown_pool.pop_back() if not thrown_pool.is_empty() else null
	if node==null:
		node=MeshInstance3D.new()
		node.mesh=box_mesh
		node.material_override=StandardMaterial3D.new()
		node.material_override.roughness=.9
		add_child(node)
	node.show()
	node.material_override.albedo_color=building_color(i)
	var size:=Vector3(sx[i],hh[i],sz[i])
	node.scale=size
	node.transform=Transform3D(Basis.from_scale(size),Vector3(px[i],hh[i]*.5+.02,pz[i]))
	var axis:=Vector3(velocity.z,0,-velocity.x).normalized() if Vector2(velocity.x,velocity.z).length()>.01 else Vector3.RIGHT
	thrown.append({"i":i,"node":node,"pos":node.position,"vel":velocity,"axis":axis,"spin":rng.randf_range(4.,9.),"turn":Basis.IDENTITY,
		"size":size,"mass":building_mass(i),"source":source,"age":0.})
	if fx!=null: fx.dust(Vector3(px[i],hh[i]*.3,pz[i]),Vector2(velocity.x,velocity.z).normalized(),clampf(.3+hh[i]*1.2,.3,1.2),Color("a39d91"))

func step_thrown(dt:float) -> void:
	for n in range(thrown.size()-1,-1,-1):
		var t:Dictionary=thrown[n]
		t.age+=dt
		t.vel.y-=THROWN_GRAVITY*dt
		t.pos+=Vector3(t.vel)*dt
		t.turn=Basis(Vector3(t.axis),float(t.spin)*dt)*Basis(t.turn)
		var size:Vector3=t.size
		t.node.transform=Transform3D(Basis(t.turn)*Basis.from_scale(size),t.pos)
		var half:=maxf(size.x,maxf(size.y,size.z))*.5
		# Ploughing into standing buildings: each one it reaches breaks and
		# takes momentum out of the flight in proportion to its mass.
		var hit_any:=false
		for j in buildings_near(t.pos,half+.6):
			if states[j]!=INTACT: continue
			var gap:=Vector2(maxf(0.,absf(px[j]-t.pos.x)-sx[j]*.5),maxf(0.,absf(pz[j]-t.pos.z)-sz[j]*.5)).length()
			if gap>half*.8 or t.pos.y-half*.6>hh[j]: continue
			var mine:float=t.mass
			var theirs:=building_mass(j)
			var flat:=Vector2(t.vel.x,t.vel.z)
			if mine*flat.length()>theirs*1.2 or kinds[j]==0:
				break_building(j,Vector3(px[j],minf(t.pos.y,hh[j]),pz[j]),t.source,flat.normalized())
				t.vel=Vector3(t.vel)*(mine/(mine+theirs*.6))
			else:
				t.vel=Vector3(-t.vel.x*.2,t.vel.y,-t.vel.z*.2)
				hit_any=true
			if fx!=null: fx.dust(Vector3(px[j],minf(t.pos.y,hh[j]),pz[j]),flat.normalized(),clampf(.3+hh[j],.3,1.4),Color("a39d91"))
		var floor_y:=height_at(t.pos.x,t.pos.z)
		if t.pos.y-half*.5<=floor_y or hit_any or t.age>6.:
			thrown.remove_at(n)
			_land(t,true)

func _land(t:Dictionary,rubble:bool) -> void:
	var at:Vector3=t.pos
	t.node.hide()
	thrown_pool.append(t.node)
	if fx!=null: fx.dust(at,Vector2(t.vel.x,t.vel.z).normalized(),clampf(.4+Vector3(t.size).y*1.4,.4,1.8),Color("9d978b"))
	building_fell.emit(at,Vector3(t.size).y,kinds[int(t.i)])
	if rubble and is_instance_valid(t.source) and t.source.has_method("gain_mass"):
		_emit_rubble(Vector3(at.x,0,at.z),float(t.mass)*absorb,t.source)

# --- Debris (rigid bodies) --------------------------------------------------------

func _spawn_debris(i:int,tilt:Vector2) -> void:
	var pieces:=clampi(roundi(hh[i]*7.),2,9)
	var piece_h:=hh[i]/pieces
	for n in pieces:
		if debris.size()>=debris_limit: _retire(debris.pop_front())
		var body:RigidBody3D=debris_pool.pop_back() if not debris_pool.is_empty() else null
		if body==null:
			body=RigidBody3D.new()
			body.collision_layer=16
			body.collision_mask=16
			body.can_sleep=true
			var shape:=CollisionShape3D.new()
			shape.shape=BoxShape3D.new()
			body.add_child(shape)
			var look:=MeshInstance3D.new()
			look.mesh=box_mesh
			look.material_override=debris_material
			body.add_child(look)
			add_child(body)
		var size:=Vector3(sx[i]*rng.randf_range(.45,.75),piece_h*rng.randf_range(.7,1.),sz[i]*rng.randf_range(.45,.75))
		(body.get_child(0).shape as BoxShape3D).size=size
		body.get_child(1).scale=size
		body.mass=maxf(.05,size.x*size.y*size.z*density)
		body.freeze=false
		body.sleeping=false
		body.show()
		body.global_transform=Transform3D(Basis.from_euler(Vector3(rng.randf_range(-.3,.3),rng.randf()*TAU,rng.randf_range(-.3,.3))),Vector3(px[i]+rng.randf_range(-.1,.1)*sx[i],piece_h*(n+.5),pz[i]+rng.randf_range(-.1,.1)*sz[i]))
		var push:=Vector3(tilt.x,0,tilt.y)*rng.randf_range(.3,1.4)*(1.+n*.25)
		body.linear_velocity=push+Vector3(rng.randf_range(-.4,.4),rng.randf_range(0.,.8),rng.randf_range(-.4,.4))
		body.angular_velocity=Vector3(rng.randf_range(-3,3),rng.randf_range(-2,2),rng.randf_range(-3,3))
		debris.append({"body":body,"age":0.,"life":rng.randf_range(3.5,5.5)})

func _retire(entry:Dictionary) -> void:
	var body:RigidBody3D=entry.body
	body.freeze=true
	body.hide()
	body.global_position=Vector3(0,-20,0)
	debris_pool.append(body)

func active_debris() -> int:
	var awake:=0
	for entry in debris:
		if not entry.body.sleeping: awake+=1
	return awake

# --- Destructible field API ---------------------------------------------------

func contact_structure(body:Node,point:Vector3,dir:Vector2,speed:float,source_mass:float,beneficiary:Node,kind:String) -> bool:
	if not body is Block or body.broken or speed<=.01 or not is_instance_valid(beneficiary): return false
	var power:float=beneficiary.combat_power()
	if kind in ["rock","swing_body","shatter"]:
		power=10.0*pow(maxf(.01,source_mass)/100.,.48)*(1.+4.*clampf(speed/6.8,0.,1.))
	return body.touch(power,point,dir,beneficiary,kind)

# A blast at a point (missile, crash, quake). Buildings in reach whose
# resistance the blast exceeds come down; tougher ones are worn.
func blast(center:Vector3,radius:float,power:float,source:Node=null) -> int:
	var count:=0
	for i in buildings_near(center,radius):
		var gap:=Vector2(maxf(0.,absf(px[i]-center.x)-sx[i]*.5),maxf(0.,absf(pz[i]-center.z)-sz[i]*.5)).length()
		if center.y>hh[i]+radius: continue
		var falloff:=1.-gap/maxf(radius,.001)
		var dir:=Vector2(px[i]-center.x,pz[i]-center.z)
		dir=dir.normalized() if dir.length_squared()>.0001 else Vector2.RIGHT
		var applied:=power*falloff
		var resist:=building_resistance(i)
		if applied>=resist*.6:
			break_building(i,Vector3(px[i],minf(center.y,hh[i]),pz[i]),source,dir)
			count+=1
		elif applied>=resist*.25:
			hp_left[i]=maxf(.05,hp_left[i]-applied/resist*.5)
			if live.has(i): live[i].hp=live[i].max_hp*hp_left[i]
	return count

func reset_structures() -> void:
	clear_hover()
	for block in structures.duplicate(): _release_block(block)
	for block in pending_release:
		if block not in pool: _release_block(block)
	pending_release.clear()
	live.clear()
	for entry in debris: _retire(entry)
	debris.clear()
	collapsing.clear()
	rubble_buckets.clear()
	for t in thrown:
		t.node.hide()
		thrown_pool.append(t.node)
	thrown.clear()
	for i in states.size():
		states[i]=INTACT
		hp_left[i]=1.
	for c in chunks.size():
		if chunks[c].instance_count>0: chunks[c].buffer=chunk_original[c]
	broken_count=0
	damage_won=0.

func step_structures(dt:float) -> void:
	for block in structures: block.tick(dt)
	step_thrown(dt)
	for n in range(collapsing.size()-1,-1,-1):
		var c:Dictionary=collapsing[n]
		c.t+=dt
		var u:=clampf(c.t/c.dur,0.,1.)
		var i:int=c.i
		if u>=1.:
			hide_instance(i)
			collapsing.remove_at(n)
			continue
		var fall:=u*u
		_set_instance(i,_upright(i,lerpf(1.,.12,fall),c.tilt*c.lean*fall,hh[i]*.15*fall))
	for n in range(debris.size()-1,-1,-1):
		var entry:Dictionary=debris[n]
		entry.age+=dt
		if entry.age>=entry.life:
			_retire(entry)
			debris.remove_at(n)
		elif entry.age>entry.life-.6:
			entry.body.get_child(1).scale*=1.-dt*2.5
	rubble_clock+=dt
	if rubble_clock>=.3:
		_flush_rubble(rubble_clock)
		rubble_clock=0.

# Shadows and the outline depth pass only for chunks near the view focus.
func update_view(center:Vector3,radius:float) -> void:
	for c in chunk_nodes.size():
		var cx:=(c%chunks_wide+.5)*chunk_size-city_half
		var cz:=(c/chunks_wide+.5)*chunk_size-city_half
		var near:=Vector2(cx-center.x,cz-center.z).length()<radius+chunk_size*.75
		var node:=chunk_nodes[c]
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.layers=1 if near else Outline.COLOR_ONLY_LAYER
