extends "res://scripts/city_world.gd"
# 흔한 서양 중세 판타지 마을. 도시 파괴 모드의 건물 장치(MultiMesh 칸, 가까운 건물만
# 깨어나는 충돌체, 무너짐·파편·잔해 흡수)를 그대로 쓰고, 배치와 겉모습만 바꾼다.
# 모든 크기는 실제 크기다: 1 단위 ≈ 0.554 m, 사람 키(1.8 m)가 거인 시작 키와 같다.

const UNIT_M:=1.8/3.248
const VILLAGE_HALF:=300.
const CORE:=215.
const LANE_PITCH:=34.
const LANE_HALF:=3.6
const SQUARE:=Vector2(0.,25.)
const SQUARE_R:=42.
const CASTLE:=Vector2(0.,-205.)
const CASTLE_HALF:=62.
const KIND_NAMES:=["집","큰 건물","성벽·탑"]

func _init() -> void:
	city_half=VILLAGE_HALF
	half_extent=Vector2(city_half,city_half)
	seed_value=1347
	chunk_size=60.
	cell_size=16.
	reach_pad=22.
	# Timber, wattle and stone are light for their size next to a modern block.
	density=25.
	# Rubble left for the giant is tuned in the growth step; keep it small here.
	absorb=.0015

func m(metres:float) -> float:
	return metres/UNIT_M

# Lanes follow a gently warped grid so streets curve like an old town.
static func lane_u(x:float,z:float) -> float:
	return x+5.*sin(z*.021+1.3)

static func lane_v(x:float,z:float) -> float:
	return z+5.*sin(x*.018)

static func on_lane(x:float,z:float) -> bool:
	var u:=lane_u(x,z)
	var v:=lane_v(x,z)
	return absf(u-roundf(u/LANE_PITCH)*LANE_PITCH)<LANE_HALF or absf(v-roundf(v/LANE_PITCH)*LANE_PITCH)<LANE_HALF

static func in_square(x:float,z:float) -> bool:
	return Vector2(x,z).distance_to(SQUARE)<SQUARE_R

static func in_castle(x:float,z:float,margin:=0.) -> bool:
	return absf(x-CASTLE.x)<CASTLE_HALF+margin and absf(z-CASTLE.y)<CASTLE_HALF+margin

# Open ground where people can stand and walk.
func walkable(x:float,z:float) -> bool:
	if absf(x)>city_half-3. or absf(z)>city_half-3.: return false
	return height_at(x,z)<=0.

# --- Layout ------------------------------------------------------------------

func _layout(buffers:Array[PackedFloat32Array]) -> void:
	_castle(buffers)
	_square(buffers)
	var blocks:=ceili(CORE/LANE_PITCH)+1
	for bi in range(-blocks,blocks):
		for bj in range(-blocks,blocks):
			_town_block(bi,bj,buffers)
	_farms(buffers)

func _piece(at:Vector2,foot:Vector2,h:float,k:int,wall:Color,roof:Color,buffers:Array[PackedFloat32Array]) -> void:
	var i:=px.size()
	px.append(at.x); pz.append(at.y); sx.append(foot.x); sz.append(foot.y); hh.append(h)
	kinds.append(k); states.append(INTACT); hp_left.append(1.)
	var c:=_chunk_index(at.x,at.y)
	wall.a=[0.,.5,1.][k]
	colors.append(wall)
	chunk_of.append(c)
	var data:PackedFloat32Array=buffers[c]
	buffers[c]=PackedFloat32Array()
	slot_of.append(data.size()/FLOATS)
	data.append_array(_pose(at,foot,h,wall))
	if roof.a>0.:
		# A narrower ridge block on top reads as a pitched roof from the game camera.
		crown_of.append(data.size()/FLOATS)
		var ridge:=foot*(Vector2(1.06,.58) if foot.x>=foot.y else Vector2(.58,1.06))
		roof.a=.25
		var pose:=_pose(at,ridge,h*.42,roof)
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

func _wall_color() -> Color:
	return [Color("e8dcc0"),Color("d9c08f"),Color("d4cbb8"),Color("c9b28c"),Color("ddd2bd")][rng.randi()%5]

func _roof_color() -> Color:
	return [Color("a9553a"),Color("9b4a33"),Color("a38b55"),Color("8f7a4a"),Color("5d6670"),Color("6e4e36")][rng.randi()%6]

func _stone() -> Color:
	return [Color("9c978c"),Color("8a8579"),Color("a6a195")][rng.randi()%3]

func _castle(buffers:Array[PackedFloat32Array]) -> void:
	var none:=Color(0,0,0,0)
	# Keep: about 22 m square, 25 m high, with a slate cap.
	_piece(CASTLE,Vector2.ONE*m(22.),m(25.),2,_stone(),Color("4f5560"),buffers)
	# Curtain wall in segments (10 m high, 2.2 m thick) with a gate gap facing the town.
	var seg:=m(13.)
	var e:=CASTLE_HALF
	var t:=m(2.2)
	var n:=int(ceil(2.*e/seg))
	for s in n:
		var a:=-e+seg*(s+.5)
		_piece(CASTLE+Vector2(a,-e),Vector2(seg,t),m(10.),2,_stone(),none,buffers)
		if absf(a)>seg*.9: _piece(CASTLE+Vector2(a,e),Vector2(seg,t),m(10.),2,_stone(),none,buffers)
		_piece(CASTLE+Vector2(-e,a),Vector2(t,seg),m(10.),2,_stone(),none,buffers)
		_piece(CASTLE+Vector2(e,a),Vector2(t,seg),m(10.),2,_stone(),none,buffers)
	for cx in [-1.,1.]:
		for cz in [-1.,1.]:
			_piece(CASTLE+Vector2(cx*e,cz*e),Vector2.ONE*m(7.),m(16.),2,_stone(),Color("4f5560"),buffers)
	# Gatehouse towers.
	for cx in [-1.,1.]:
		_piece(CASTLE+Vector2(cx*seg*.75,e),Vector2.ONE*m(5.),m(13.),2,_stone(),Color("4f5560"),buffers)
	# Stables and a hall inside the bailey.
	_piece(CASTLE+Vector2(-38.,28.),Vector2(m(16.),m(7.)),m(5.),1,_wall_color(),_roof_color(),buffers)
	_piece(CASTLE+Vector2(36.,-30.),Vector2(m(9.),m(18.)),m(7.),1,_stone(),Color("5d6670"),buffers)

func _square(buffers:Array[PackedFloat32Array]) -> void:
	var none:=Color(0,0,0,0)
	# Well in the middle of the market.
	_piece(SQUARE,Vector2.ONE*m(2.4),m(1.),0,_stone(),none,buffers)
	# Market stalls in a loose ring.
	for s in 10:
		var a:=TAU*s/10.+rng.randf_range(-.12,.12)
		var at:=SQUARE+Vector2.RIGHT.rotated(a)*rng.randf_range(20.,28.)
		var foot:=Vector2(m(3.),m(2.)) if s%2 else Vector2(m(2.),m(3.))
		_piece(at,foot,m(2.2),0,Color("8a6a48"),[Color("b8443a"),Color("d8c9a0"),Color("3f6b8a"),Color("6b8a3f")][s%4],buffers)
	# Church on the square's east edge: nave and bell tower.
	_piece(SQUARE+Vector2(62.,-4.),Vector2(m(24.),m(12.)),m(13.),1,Color("cfc6b0"),Color("5d6670"),buffers)
	_piece(SQUARE+Vector2(36.,-4.),Vector2.ONE*m(6.),m(28.),2,Color("bfb5a0"),Color("5d6670"),buffers)

func _town_block(bi:int,bj:int,buffers:Array[PackedFloat32Array]) -> void:
	var u0:=bi*LANE_PITCH+LANE_HALF
	var v0:=bj*LANE_PITCH+LANE_HALF
	var inner:=LANE_PITCH-2.*LANE_HALF
	var center:=Vector2(u0+inner*.5,v0+inner*.5)
	if center.length()>CORE: return
	var big:=rng.randf()<.08
	var lots:=1 if big else 2
	var lot:=inner/lots
	for i in lots:
		for j in lots:
			if not big and rng.randf()<.15: continue
			var u:=u0+lot*(i+.5)
			var v:=v0+lot*(j+.5)
			# Undo the lane warp (one step is enough at this curvature).
			var x:=u-5.*sin(v*.021+1.3)
			var z:=v-5.*sin(x*.018)
			x=u-5.*sin(z*.021+1.3)
			if in_square(x,z) or in_castle(x,z,lot): continue
			var foot:Vector2
			var h:float
			var k:=0
			if big:
				foot=Vector2(rng.randf_range(m(10.),m(13.)),rng.randf_range(m(8.),m(11.)))
				h=rng.randf_range(m(7.),m(9.))
				k=1
			else:
				foot=Vector2(rng.randf_range(m(4.5),m(6.5)),rng.randf_range(m(4.5),m(6.5)))
				h=rng.randf_range(m(3.6),m(6.5))
			var slack:=Vector2(lot,lot)-foot-Vector2.ONE*1.6
			var at:=Vector2(x,z)+slack.max(Vector2.ZERO)*.5*Vector2(rng.randf_range(-1,1),rng.randf_range(-1,1))
			_piece(at,foot,h,k,_wall_color(),_roof_color(),buffers)

func _farms(buffers:Array[PackedFloat32Array]) -> void:
	var step:=56.
	var n:=int(city_half/step)
	for i in range(-n,n+1):
		for j in range(-n,n+1):
			var at:=Vector2(i*step,j*step)+Vector2(rng.randf_range(-14,14),rng.randf_range(-14,14))
			var r:=at.length()
			if r<CORE+18. or absf(at.x)>city_half-20. or absf(at.y)>city_half-20.: continue
			if in_castle(at.x,at.y,30.) or rng.randf()>.32: continue
			_piece(at,Vector2(m(8.),m(6.)),m(4.5),0,_wall_color(),_roof_color(),buffers)
			var barn:=at+Vector2(rng.randf_range(16,22)*(1 if rng.randf()<.5 else -1),rng.randf_range(-6,6))
			_piece(barn,Vector2(m(12.),m(8.)),m(6.),1,Color("7a5a3c"),Color("a38b55"),buffers)

# --- Walk grid -----------------------------------------------------------------
# One byte per 2-unit square: 1 under a standing building. The crowd asks it every
# frame, so it must be a single array read, not a building search.

const GRID:=2.
var grid:=PackedByteArray()
var grid_wide:=0

func generate() -> void:
	super()
	grid_wide=ceili(city_half*2./GRID)
	grid=PackedByteArray()
	grid.resize(grid_wide*grid_wide)
	for i in px.size(): _mark(i,1)

func _mark(i:int,value:int) -> void:
	var x0:=floori((px[i]-sx[i]*.5+city_half)/GRID)
	var x1:=floori((px[i]+sx[i]*.5+city_half)/GRID)
	var z0:=floori((pz[i]-sz[i]*.5+city_half)/GRID)
	var z1:=floori((pz[i]+sz[i]*.5+city_half)/GRID)
	for z in range(maxi(0,z0),mini(grid_wide-1,z1)+1):
		for x in range(maxi(0,x0),mini(grid_wide-1,x1)+1):
			grid[x+z*grid_wide]=value

func blocked(x:float,z:float) -> bool:
	var gx:=floori((x+city_half)/GRID)
	var gz:=floori((z+city_half)/GRID)
	if gx<1 or gz<1 or gx>=grid_wide-1 or gz>=grid_wide-1: return true
	return grid[gx+gz*grid_wide]!=0

func _collapse(i:int,point:Vector3,source:Node,dir:Vector2) -> void:
	var standing:=i>=0 and states[i]==INTACT
	super(i,point,source,dir)
	if standing and states[i]!=INTACT: _mark(i,0)

func block_lifted(block:Node) -> void:
	super(block)
	if block.index>=0: _mark(block.index,0)

func reset_structures() -> void:
	super()
	for i in px.size(): _mark(i,1)

# --- Queries -------------------------------------------------------------------

# Buildings span several cells here, so look in every cell their footprint may touch.
func height_at(x:float,z:float) -> float:
	for i in buildings_near(Vector3(x,0,z),0.):
		if absf(px[i]-x)<=sx[i]*.5 and absf(pz[i]-z)<=sz[i]*.5: return hh[i]
	return 0.

func _activate(i:int) -> Node:
	var block:=super(i)
	block.display_name=KIND_NAMES[kinds[i]]
	return block

# --- Look ------------------------------------------------------------------------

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
	float along = abs(n.x) > 0.5 ? world_pos.z : world_pos.x;
	if (kind > 0.2 && kind < 0.3) {
		// Roof: courses of tile or thatch.
		float course = step(0.5, fract(world_pos.y * 1.4 + along * 0.02));
		ALBEDO = base * (n.y > 0.5 ? 0.92 : 0.78) * (0.9 + 0.1 * course);
	} else if (n.y > 0.5) {
		ALBEDO = base * 0.8;
	} else if (kind > 0.8) {
		// Coursed stone.
		vec2 c = vec2(along / 2.4, world_pos.y / 1.15);
		c.x += 0.5 * step(0.5, fract(c.y * 0.5));
		vec2 f = fract(c);
		float mortar = max(1.0 - step(0.05, f.x), 1.0 - step(0.08, f.y));
		ALBEDO = mix(base, base * 0.72, mortar);
	} else {
		// Timber frame over plaster, with dark windows and doors.
		float fx = fract(along / 3.6);
		float fy = fract(world_pos.y / 4.8);
		float post = 1.0 - step(0.08, fx);
		float rail = 1.0 - step(0.07, fy);
		float hole = step(0.38, fx) * (1.0 - step(0.62, fx)) * step(0.36, fy) * (1.0 - step(0.7, fy));
		vec3 timber = vec3(0.30, 0.21, 0.14);
		vec3 col = mix(base, timber, max(post, rail) * (1.0 - kind));
		ALBEDO = mix(col, vec3(0.16, 0.13, 0.11), hole);
	}
	ROUGHNESS = 0.95;
}
"""
	building_material.shader=building_shader
	ground_shader.code="""
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform float pitch = %s;
uniform float lane_half = %s;
uniform float core = %s;
uniform vec2 square_c = vec2(%s, %s);
uniform float square_r = %s;
uniform vec2 castle_c = vec2(%s, %s);
uniform float castle_half = %s;
uniform float half_size = %s;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float lane_d(float u) { return abs(u - round(u / pitch) * pitch); }
void fragment() {
	vec2 p = wp.xz;
	float u = p.x + 5.0 * sin(p.y * 0.021 + 1.3);
	float v = p.y + 5.0 * sin(p.x * 0.018);
	float grain = 0.5 + 0.5 * sin(p.x * 0.37 + 1.7 * sin(p.y * 0.21)) * sin(p.y * 0.29);
	vec3 grass = mix(vec3(0.40, 0.53, 0.29), vec3(0.47, 0.58, 0.33), grain);
	vec3 col = grass;
	float r = length(p);
	if (r > core + 10.0) {
		// Strip fields outside the town.
		vec2 patch_id = floor(p / 46.0);
		float pick = fract(sin(dot(patch_id, vec2(12.9898, 78.233))) * 43758.5453);
		vec3 crop = pick < 0.33 ? vec3(0.72, 0.64, 0.38) : (pick < 0.66 ? vec3(0.50, 0.60, 0.30) : vec3(0.55, 0.45, 0.32));
		float furrow = 0.92 + 0.08 * step(0.5, fract((pick < 0.5 ? p.x : p.y) * 0.5));
		col = mix(grass, crop * furrow, 0.85);
	}
	float lane = min(lane_d(u), lane_d(v));
	float in_town = 1.0 - smoothstep(core - 6.0, core + 6.0, r);
	vec3 dirt = mix(vec3(0.55, 0.47, 0.35), vec3(0.50, 0.43, 0.32), grain);
	col = mix(col, dirt, (1.0 - smoothstep(lane_half - 0.6, lane_half + 0.4, lane)) * in_town);
	// Main road out to the fields.
	col = mix(col, dirt, 1.0 - smoothstep(4.0, 5.0, abs(p.x - 6.0 * sin(p.y * 0.012))));
	vec2 cell = floor(p / 1.6);
	float cob = 0.9 + 0.1 * fract(sin(dot(cell, vec2(7.1, 3.7))) * 917.3);
	vec3 stone = vec3(0.60, 0.58, 0.53) * cob;
	col = mix(col, stone, 1.0 - step(square_r, length(p - square_c)));
	vec2 q = abs(p - castle_c);
	col = mix(col, stone * 0.95, 1.0 - step(castle_half + 1.5, max(q.x, q.y)));
	col = mix(col, vec3(0.36, 0.47, 0.28), step(half_size, max(abs(p.x), abs(p.y))));
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
""" % [str(LANE_PITCH),str(LANE_HALF),str(CORE),str(SQUARE.x),str(SQUARE.y),str(SQUARE_R),str(CASTLE.x),str(CASTLE.y),str(CASTLE_HALF),str(VILLAGE_HALF)]
