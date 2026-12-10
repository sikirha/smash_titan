extends "res://scripts/city_world.gd"
# 흔한 서양 중세 판타지 마을. 도시 파괴 모드의 건물 장치(MultiMesh 칸, 가까운 건물만
# 깨어나는 충돌체, 무너짐·파편·잔해 흡수)를 그대로 쓰고, 배치와 겉모습만 바꾼다.
# 모든 크기는 실제 크기다: 1 단위 ≈ 0.554 m, 사람 키(1.8 m)가 거인 시작 키와 같다.

const UNIT_M:=1.8/3.248
# The town (CORE) sits in open country: farmsteads, hamlets and woods out to the edge,
# so a giant that outgrows the town (up to 50 m) still has a land to walk and eat.
const VILLAGE_HALF:=1100.
# The town and its first ring of farms, where the crowd lives.
const TOWN_HALF:=300.
const CORE:=215.
const LANE_PITCH:=34.
const LANE_HALF:=3.6
const SQUARE:=Vector2(0.,25.)
const SQUARE_R:=42.
const CASTLE:=Vector2(0.,-205.)
const CASTLE_HALF:=62.
# Orchard right beside the market, west of the square: rows of apple and pear trees.
const ORCHARD:=Vector2(-74.,22.)
const ORCHARD_HALF:=28.
var stall_spots:Array[Vector2]=[]
var garden_spots:Array[Vector2]=[]
var stall_ids:={}
const KIND_NAMES:=["집","큰 건물","성벽·탑"]
var roof_colors:=PackedColorArray()

func _init() -> void:
	city_half=VILLAGE_HALF
	half_extent=Vector2(city_half,city_half)
	seed_value=1347
	chunk_size=60.
	cell_size=16.
	# Wide chunks: the countryside is sparse, and each chunk is one draw call.
	chunk_size=110.
	reach_pad=22.
	# Timber, wattle and stone are light for their size next to a modern block.
	density=25.
	# Rubble share of a fallen building, tuned with fruit and people for slow growth:
	# about 10 min to 5 m, 25 min to 12 m, 45 min to 20 m.
	absorb=.006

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

static func in_orchard(x:float,z:float,margin:=0.) -> bool:
	return absf(x-ORCHARD.x)<ORCHARD_HALF+margin and absf(z-ORCHARD.y)<ORCHARD_HALF+margin

static func in_castle(x:float,z:float,margin:=0.) -> bool:
	return absf(x-CASTLE.x)<CASTLE_HALF+margin and absf(z-CASTLE.y)<CASTLE_HALF+margin

# Open ground where people can stand and walk.
func walkable(x:float,z:float) -> bool:
	if absf(x)>city_half-3. or absf(z)>city_half-3.: return false
	return height_at(x,z)<=0.

# --- Layout ------------------------------------------------------------------

func _layout(buffers:Array[PackedFloat32Array]) -> void:
	roof_colors.clear()
	stall_spots.clear()
	garden_spots.clear()
	stall_ids.clear()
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
	roof_colors.append(roof)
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
		stall_spots.append(at)
		stall_ids[px.size()]=true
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
			var garden:=not big and rng.randf()<.15
			var u:=u0+lot*(i+.5)
			var v:=v0+lot*(j+.5)
			# Undo the lane warp (one step is enough at this curvature).
			var x:=u-5.*sin(v*.021+1.3)
			var z:=v-5.*sin(x*.018)
			x=u-5.*sin(z*.021+1.3)
			if in_square(x,z) or in_castle(x,z,lot) or in_orchard(x,z,lot*.5): continue
			if garden:
				# An empty lot is a kitchen garden with a fruit tree.
				garden_spots.append(Vector2(x,z))
				continue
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

# Woods: soft blobs of forest away from the town, from a few overlapping waves.
static func forest_at(x:float,z:float) -> float:
	var r:=Vector2(x,z).length()
	if r<CORE+70.: return 0.
	var w:=sin(x*.0061+1.1)*sin(z*.0053+.4)+.6*sin(x*.013-z*.009+2.)+.35*sin(x*.031+z*.027)
	return smoothstep(.55,.95,w)*smoothstep(CORE+70.,CORE+150.,r)

# Hamlet centres out in the fields.
const HAMLETS:=[Vector2(520.,140.),Vector2(-480.,380.),Vector2(160.,-620.),Vector2(-700.,-260.),Vector2(780.,-520.),Vector2(-180.,820.),Vector2(640.,700.),Vector2(-860.,640.)]

func _farms(buffers:Array[PackedFloat32Array]) -> void:
	for c in HAMLETS:
		var centre:Vector2=c
		# A small green with a chapel and a ring of cottages.
		_piece(centre+Vector2(0,-14.),Vector2(m(14.),m(8.)),m(8.),1,Color("cfc6b0"),Color("5d6670"),buffers)
		var houses:=rng.randi_range(7,11)
		for h in houses:
			var a:=TAU*h/houses+rng.randf_range(-.2,.2)
			var at:=centre+Vector2.RIGHT.rotated(a)*rng.randf_range(24.,40.)
			_piece(at,Vector2(rng.randf_range(m(5.),m(7.)),rng.randf_range(m(5.),m(7.))),rng.randf_range(m(4.),m(6.)),0,_wall_color(),_roof_color(),buffers)
	var step:=56.
	var n:=int(city_half/step)
	for i in range(-n,n+1):
		for j in range(-n,n+1):
			var at:=Vector2(i*step,j*step)+Vector2(rng.randf_range(-14,14),rng.randf_range(-14,14))
			var r:=at.length()
			if r<CORE+18. or absf(at.x)>city_half-20. or absf(at.y)>city_half-20.: continue
			if in_castle(at.x,at.y,30.) or rng.randf()>(.32 if r<TOWN_HALF+60. else .2): continue
			if forest_at(at.x,at.y)>.1 or _near_hamlet(at,60.): continue
			_piece(at,Vector2(m(8.),m(6.)),m(4.5),0,_wall_color(),_roof_color(),buffers)
			var barn:=at+Vector2(rng.randf_range(16,22)*(1 if rng.randf()<.5 else -1),rng.randf_range(-6,6))
			_piece(barn,Vector2(m(12.),m(8.)),m(6.),1,Color("7a5a3c"),Color("a38b55"),buffers)

func _near_hamlet(at:Vector2,r:float) -> bool:
	for c in HAMLETS:
		if at.distance_to(c)<r: return true
	return false

# --- Trees -----------------------------------------------------------------------
# Woods and hedgerow trees, drawn in wide chunks so off-screen woods cost nothing.
# Each tree is a row in packed arrays; a big giant pulls them in by touch (village mode).

const TREE_CHUNK:=220.
const TREE_CELL:=40.
var tree_pos:=PackedVector2Array()
var tree_size:=PackedFloat32Array()
var tree_alive:=PackedByteArray()
var tree_chunk:=PackedInt32Array()
var tree_slot:=PackedInt32Array()
var tree_cells:Dictionary={}
var tree_trunks:Array[MultiMesh]=[]
var tree_crowns:Array[MultiMesh]=[]

func _plant_trees() -> void:
	tree_pos.clear(); tree_size.clear(); tree_alive.clear(); tree_chunk.clear(); tree_slot.clear(); tree_cells.clear()
	var spots:Array[Vector2]=[]
	var step:=m(7.)
	var n:=int(city_half/step)
	for i in range(-n,n+1):
		for j in range(-n,n+1):
			var at:=Vector2(i*step,j*step)+Vector2(rng.randf_range(-.45,.45),rng.randf_range(-.45,.45))*step
			if absf(at.x)>city_half-8. or absf(at.y)>city_half-8.: continue
			var f:=forest_at(at.x,at.y)
			if f<=0. or rng.randf()>f: continue
			if blocked(at.x,at.y) or _near_hamlet(at,50.) or in_castle(at.x,at.y,40.): continue
			spots.append(at)
	var chunks_n:=ceili(city_half*2./TREE_CHUNK)
	var per:Array[PackedFloat32Array]=[]
	var per_crown:Array[PackedFloat32Array]=[]
	per.resize(chunks_n*chunks_n)
	per_crown.resize(chunks_n*chunks_n)
	for at in spots:
		var k:=tree_pos.size()
		var s:=rng.randf_range(.8,1.35)
		tree_pos.append(at)
		tree_size.append(s)
		tree_alive.append(1)
		var c:=clampi(floori((at.x+city_half)/TREE_CHUNK),0,chunks_n-1)+clampi(floori((at.y+city_half)/TREE_CHUNK),0,chunks_n-1)*chunks_n
		tree_chunk.append(c)
		tree_slot.append(per[c].size()/16)
		var trunk:=Transform3D(Basis.from_scale(Vector3(m(.45),m(5.),m(.45))*s),Vector3(at.x,m(2.5)*s,at.y))
		var green:=Color("3f6b34").lerp(Color("5a7f3a"),rng.randf())
		var crown:=Transform3D(Basis(Vector3.UP,rng.randf()*TAU)*Basis.from_scale(Vector3(m(5.5),m(6.5),m(5.5))*s),Vector3(at.x,m(7.2)*s,at.y))
		per[c].append_array(_xf_floats(trunk,Color("4e3a26")))
		per_crown[c].append_array(_xf_floats(crown,green))
		var cell:=Vector2i(floori(at.x/TREE_CELL),floori(at.y/TREE_CELL))
		if not tree_cells.has(cell): tree_cells[cell]=PackedInt32Array()
		var list:PackedInt32Array=tree_cells[cell]
		list.append(k)
		tree_cells[cell]=list
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.95
	var trunk_mesh:=CylinderMesh.new()
	trunk_mesh.top_radius=.35
	trunk_mesh.bottom_radius=.5
	trunk_mesh.height=1.
	trunk_mesh.radial_segments=5
	trunk_mesh.rings=1
	trunk_mesh.material=mat
	var crown_mesh:=SphereMesh.new()
	crown_mesh.radius=.5
	crown_mesh.height=1.
	crown_mesh.radial_segments=8
	crown_mesh.rings=4
	crown_mesh.material=mat
	tree_trunks.clear()
	tree_crowns.clear()
	for c in per.size():
		for pair in [[per[c],trunk_mesh,tree_trunks],[per_crown[c],crown_mesh,tree_crowns]]:
			var data:PackedFloat32Array=pair[0]
			var mm:=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.use_colors=true
			mm.mesh=pair[1]
			mm.instance_count=data.size()/16
			if mm.instance_count>0:
				mm.buffer=data
				var node:=MultiMeshInstance3D.new()
				node.multimesh=mm
				node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(node)
			pair[2].append(mm)

static func _xf_floats(xf:Transform3D,col:Color) -> PackedFloat32Array:
	var b:=xf.basis
	return PackedFloat32Array([b.x.x,b.y.x,b.z.x,xf.origin.x,b.x.y,b.y.y,b.z.y,xf.origin.y,b.x.z,b.y.z,b.z.z,xf.origin.z,col.r,col.g,col.b,col.a])

func trees_near(at:Vector2,r:float) -> PackedInt32Array:
	var out:=PackedInt32Array()
	for cx in range(floori((at.x-r)/TREE_CELL),floori((at.x+r)/TREE_CELL)+1):
		for cz in range(floori((at.y-r)/TREE_CELL),floori((at.y+r)/TREE_CELL)+1):
			var list=tree_cells.get(Vector2i(cx,cz))
			if list==null: continue
			for k in list:
				if tree_alive[k]==1 and tree_pos[k].distance_squared_to(at)<r*r: out.append(k)
	return out

func tree_transforms(k:int) -> Array:
	var c:=tree_chunk[k]
	var s:=tree_slot[k]
	return [[tree_trunks[c],s,tree_trunks[c].get_instance_transform(s)],[tree_crowns[c],s,tree_crowns[c].get_instance_transform(s)]]

# Real mass of a tree (about 1.5 t for a full-grown one), in game mass (100 = 70 kg).
func tree_mass(k:int) -> float:
	return 1500.*pow(tree_size[k],3.)*100./70.

var trees_taken:=0

func take_tree(k:int) -> void:
	tree_alive[k]=0
	trees_taken+=1

func reset_trees() -> void:
	trees_taken=0
	# Transforms were moved by the pull; rebuild them from scratch.
	rng.seed=seed_value+77
	for node in get_children():
		if node is MultiMeshInstance3D and (node.multimesh in tree_trunks or node.multimesh in tree_crowns): node.queue_free()
	_plant_trees()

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
	detail_dirty=true
	rng.seed=seed_value+77
	_plant_trees()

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
	if standing and states[i]!=INTACT:
		_mark(i,0)
		detail_dirty=true

func block_lifted(block:Node) -> void:
	super(block)
	if block.index>=0: _mark(block.index,0)
	detail_dirty=true

func reset_structures() -> void:
	super()
	for i in px.size(): _mark(i,1)
	detail_dirty=true
	if trees_taken>0: reset_trees()

# --- Queries -------------------------------------------------------------------

# Buildings span several cells here, so look in every cell their footprint may touch.
func height_at(x:float,z:float) -> float:
	for i in buildings_near(Vector3(x,0,z),0.):
		if absf(px[i]-x)<=sx[i]*.5 and absf(pz[i]-z)<=sz[i]*.5: return hh[i]
	return 0.

# Stone is about two and a half times heavier than timber and wattle.
func building_mass(i:int) -> float:
	return super(i)*(2.5 if kinds[i]==2 else 1.)

# No cap, unlike the city: strength follows real weight by the same law as the
# giant's own power (mass^0.48), so the giant/building weight ratio decides.
# A 1.8 m giant only scuffs a house (a stall breaks to a few punches); at 5-8 m a
# few blows bring a small house down; from about 12 m walking through flattens
# houses; castle walls give at 20 m.
func building_resistance(i:int) -> float:
	return 3.5*pow(building_mass(i)/100.,.48)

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
uniform vec4 fade_rect[8];
uniform int fade_count = 0;
uniform vec4 lod = vec4(0.0);
uniform vec2 lod_band = vec2(10.0, 24.0);
float lod_fade(float d, float r) {
	if (r <= 0.0) return 0.0;
	return 1.0 - smoothstep(r - lod_band.x - lod_band.y, r - lod_band.x, d);
}
float bayer4(vec2 frag) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	ivec2 q = ivec2(mod(floor(frag), 4.0));
	return (float(m[q.y * 4 + q.x]) + 0.5) / 16.0;
}
// COLOR.a: 0 / 0.5 / 1 wall kinds, 0.25 roof crown; +2 while it hands over to nearer detail.
float kind_of(float a) { return a > 1.5 ? a - 2.0 : a; }
void vertex() {
	float k = kind_of(COLOR.a);
	if (k > 0.2 && k < 0.3) {
		// The ridge block becomes a pitched roof with eaves: the same 0.36 rise per
		// span and overhang as the nearer prism roofs, so nothing jumps at the hand-over.
		float wx = length(MODEL_MATRIX[0].xyz);
		float wy = length(MODEL_MATRIX[1].xyz);
		float wz = length(MODEL_MATRIX[2].xyz);
		float span = min(wx, wz) * 1.9;
		float f = VERTEX.y > 0.0 ? 0.0 : 1.9;
		if (wx < wz) VERTEX.x *= f; else VERTEX.z *= f;
		VERTEX.y = -0.5 + (VERTEX.y + 0.5) * span * 0.36 / wy;
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	// Buildings standing between the camera and the giant turn see-through as a whole.
	for (int k = 0; k < fade_count; k++) {
		vec4 r = fade_rect[k];
		if (world_pos.x > r.x && world_pos.x < r.z && world_pos.z > r.y && world_pos.z < r.w) {
			vec2 q = mod(floor(FRAGCOORD.xy), 4.0);
			if (mod(q.x + q.y * 2.0, 4.0) > 0.5) discard;
		}
	}
	vec3 base = COLOR.rgb;
	float kind = kind_of(COLOR.a);
	bool crown = kind > 0.2 && kind < 0.3;
	if (COLOR.a > 1.5) {
		float d = distance(world_pos.xz, lod.xy);
		if (bayer4(FRAGCOORD.xy) < lod_fade(d, crown ? lod.w : lod.z)) discard;
	}
	vec3 n = normalize(world_normal);
	if (crown) {
		n = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
		if (dot(n, CAMERA_POSITION_WORLD - world_pos) < 0.0) n = -n;
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	}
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
		// Storeys and a stone plinth at the kit houses' spacing (3.12 m a floor).
		float fx = fract(along / 3.6);
		float fy = fract(world_pos.y / 5.63);
		float post = 1.0 - step(0.08, fx);
		float rail = 1.0 - step(0.07, fy);
		float hole = step(0.38, fx) * (1.0 - step(0.62, fx)) * step(0.36, fy) * (1.0 - step(0.7, fy));
		vec3 timber = vec3(0.30, 0.21, 0.14);
		vec3 col = mix(base, timber, max(post, rail) * (1.0 - kind));
		col = mix(col, vec3(0.16, 0.13, 0.11), hole);
		ALBEDO = mix(col, vec3(0.52, 0.50, 0.46), (1.0 - step(1.1, world_pos.y)) * (1.0 - kind));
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
		// Woods: dark leaf litter under the trees (same waves as forest_at).
		float w = sin(p.x * 0.0061 + 1.1) * sin(p.y * 0.0053 + 0.4) + 0.6 * sin(p.x * 0.013 - p.y * 0.009 + 2.0) + 0.35 * sin(p.x * 0.031 + p.y * 0.027);
		float wood = smoothstep(0.5, 0.9, w) * smoothstep(core + 70.0, core + 150.0, r);
		col = mix(col, mix(vec3(0.27, 0.36, 0.20), vec3(0.33, 0.40, 0.22), grain), wood);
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

# --- Detail levels -----------------------------------------------------------------
# Close to a small giant the town is drawn in full: pitched roofs with gable ends,
# window frames with shutters, doors, chimneys, barrels, crates, woodpiles and
# fences, all at true size. As the giant grows the extras drop out in steps, by the
# same measure the crowd uses (giant height), so drawing and physics thin together:
#   2  giant up to 4.5 m : roofs, openings and yard props
#   1  up to 10 m        : roofs only (wall and roof shapes)
#   0  above that        : plain blocks, no props
# Each part kind is one MultiMesh. A building's parts are worked out once and cached,
# so a refresh only joins cached arrays.

const DETAIL_PARTS:=["roof","gable","window","shutter","door","chimney","barrel","crate","woodpile","fence","bush","flower"]
var giant_height_m:=1.8
var detail_level:=-1
var detail_center:=Vector3(INF,0,INF)
var detail_radius:=0.
var detail_dirty:=true
var detail_mm:Dictionary={}
var detail_cache:Dictionary={}
var detail_shown:PackedInt32Array=PackedInt32Array()
var detail_material:=ShaderMaterial.new()

# Whole buildings that stand between the camera and the giant turn see-through.
# Rays run from the camera to the giant's feet, chest and head; any intact
# building whose box (roof included) a ray crosses joins the list, up to 8.
const FADE_MAX:=8
var fade_ids:PackedInt32Array=PackedInt32Array()

func set_occluders(camera:Vector3,targets:Array) -> void:
	var found:PackedInt32Array=PackedInt32Array()
	var rects:=PackedVector4Array()
	for target in targets:
		var t:Vector3=target
		var mid:=(camera+t)*.5
		var half:=Vector2(camera.x-t.x,camera.z-t.z).length()*.5
		for i in buildings_near(mid,half+12.):
			if found.size()>=FADE_MAX: break
			if states[i]!=INTACT or found.has(i): continue
			var pad:=m(1.)
			var lo:=Vector3(px[i]-sx[i]*.5-pad,0.,pz[i]-sz[i]*.5-pad)
			var top:=hh[i]+minf(sx[i],sz[i])*.4+m(1.5)
			var hi:=Vector3(px[i]+sx[i]*.5+pad,top,pz[i]+sz[i]*.5+pad)
			if _segment_hits_box(camera,t,lo,hi):
				found.append(i)
				rects.append(Vector4(lo.x,lo.z,hi.x,hi.z))
	fade_ids=found
	while rects.size()<FADE_MAX: rects.append(Vector4.ZERO)
	var faded:Array=[building_material,detail_material]
	faded.append_array(kit_materials)
	for material in faded:
		material.set_shader_parameter("fade_rect",rects)
		material.set_shader_parameter("fade_count",found.size())

static func _segment_hits_box(a:Vector3,b:Vector3,lo:Vector3,hi:Vector3) -> bool:
	var d:=b-a
	var enter:=0.
	var leave:=.97 # stop short of the giant itself so the building it stands in stays solid
	for k in 3:
		if absf(d[k])<1e-5:
			if a[k]<lo[k] or a[k]>hi[k]: return false
			continue
		var t0:=(lo[k]-a[k])/d[k]
		var t1:=(hi[k]-a[k])/d[k]
		if t0>t1:
			var swap:=t0
			t0=t1
			t1=swap
		enter=maxf(enter,t0)
		leave=minf(leave,t1)
		if enter>leave: return false
	return true


# Detail rings shrink smoothly as the giant (and so the camera) grows, rather than
# popping off at a set height: kit houses fade out between 3.5 and 5.5 m, the painted
# middle level between 9 and 12 m. Inside each ring's outer band both looks are drawn
# and a screen-door dither hands one over to the other over LOD_BAND units.
const LOD_BAND:=24.
const LOD_PAD:=10.

func level_for_height(metres:float) -> int:
	if metres<=5.5: return 2
	if metres<=12.: return 1
	return 0

func kit_radius() -> float:
	return KIT_NEAR*(1.-smoothstep(3.5,5.5,giant_height_m))

func middle_radius(reach:float) -> float:
	return maxf(reach,MID_NEAR)*(1.-smoothstep(9.,12.,giant_height_m))

const MID_NEAR:=180.

# Fraction of the nearer look at a distance from the detail centre (1 inside, 0 outside).
static func lod_fade(d:float,r:float) -> float:
	return 1.-smoothstep(r-LOD_PAD-LOD_BAND,r-LOD_PAD,d)

var lod_now:=Vector4.ZERO

# The shader reads COLOR.a above 1.5 as "hand over to the nearer look in the band".
func _flag_slot(c:int,slot:int) -> void:
	var o:=slot*FLOATS
	var d:=chunk_original[c]
	chunks[c].set_instance_color(slot,Color(d[o+12],d[o+13],d[o+14],d[o+15]+2.))

func _restore_slot(c:int,slot:int) -> void:
	var o:=slot*FLOATS
	var d:=chunk_original[c]
	chunks[c].set_instance_transform(slot,_original_pose(c,slot))
	chunks[c].set_instance_color(slot,Color(d[o+12],d[o+13],d[o+14],d[o+15]))

static func _yielding(data:PackedFloat32Array) -> PackedFloat32Array:
	var out:=data.duplicate()
	for o in range(15,out.size(),16): out[o]=.5
	return out

func _lod_uniforms(center:Vector3,kit_r:float,mid_r:float) -> void:
	var lod:=Vector4(center.x,center.z,kit_r,mid_r)
	lod_now=lod
	var mats:Array=[building_material,detail_material]
	mats.append_array(kit_materials)
	for mat in mats:
		mat.set_shader_parameter("lod",lod)
		mat.set_shader_parameter("lod_band",Vector2(LOD_PAD,LOD_BAND))

func _detail_meshes() -> void:
	if not detail_mm.is_empty(): return
	var mat:=detail_material
	var detail_shader:=Shader.new()
	detail_shader.code="""
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
uniform vec4 fade_rect[8];
uniform int fade_count = 0;
uniform vec4 lod = vec4(0.0);
uniform vec2 lod_band = vec2(10.0, 24.0);
float lod_fade(float d, float r) {
	if (r <= 0.0) return 0.0;
	return 1.0 - smoothstep(r - lod_band.x - lod_band.y, r - lod_band.x, d);
}
float bayer4(vec2 frag) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	ivec2 q = ivec2(mod(floor(frag), 4.0));
	return (float(m[q.y * 4 + q.x]) + 0.5) / 16.0;
}
varying vec3 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	// Fades out towards the painted level's ring; alpha 0.5 also hands over to kit houses.
	float d = distance(world_pos.xz, lod.xy);
	float b = bayer4(FRAGCOORD.xy);
	if (b >= lod_fade(d, lod.w)) discard;
	if (COLOR.a < 0.75 && b < lod_fade(d, lod.z)) discard;
	for (int k = 0; k < fade_count; k++) {
		vec4 r = fade_rect[k];
		if (world_pos.x > r.x && world_pos.x < r.z && world_pos.z > r.y && world_pos.z < r.w) {
			vec2 q = mod(floor(FRAGCOORD.xy), 4.0);
			if (mod(q.x + q.y * 2.0, 4.0) > 0.5) discard;
		}
	}
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.95;
}
"""
	mat.shader=detail_shader
	var meshes:={}
	meshes.roof=_prism_mesh(false)
	meshes.gable=_prism_mesh(true)
	var box:=BoxMesh.new()
	box.size=Vector3.ONE
	for part in ["window","shutter","door","chimney","crate","woodpile","fence"]: meshes[part]=box
	var barrel:=CylinderMesh.new()
	barrel.top_radius=.5
	barrel.bottom_radius=.5
	barrel.height=1.
	barrel.radial_segments=10
	barrel.rings=1
	meshes.barrel=barrel
	var blob:=SphereMesh.new()
	blob.radius=.5
	blob.height=1.
	blob.radial_segments=9
	blob.rings=5
	meshes.bush=blob
	meshes.flower=blob
	for part in DETAIL_PARTS:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=meshes[part]
		var node:=MultiMeshInstance3D.new()
		node.multimesh=mm
		node.material_override=mat
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if part in ["roof","chimney"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		detail_mm[part]=mm

# Unit prism, ridge along z: slopes (roof) or the two triangular ends (gable).
static func _prism_mesh(ends:bool) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var l:=Vector3(-.5,0,-.5)
	var r:=Vector3(.5,0,-.5)
	var t:=Vector3(0,1,-.5)
	var z:=Vector3(0,0,1)
	if ends:
		for tri in [[l,t,r],[r+z,t+z,l+z]]:
			for v in tri: st.add_vertex(v)
	else:
		for quad in [[l,l+z,t+z,t],[t,t+z,r+z,r]]:
			st.add_vertex(quad[0]); st.add_vertex(quad[1]); st.add_vertex(quad[2])
			st.add_vertex(quad[0]); st.add_vertex(quad[2]); st.add_vertex(quad[3])
	st.generate_normals()
	return st.commit()

func _instance(out:Dictionary,part:String,basis:Basis,origin:Vector3,color:Color) -> void:
	var data:PackedFloat32Array=out.get(part,PackedFloat32Array())
	data.append_array([basis.x.x,basis.y.x,basis.z.x,origin.x, basis.x.y,basis.y.y,basis.z.y,origin.y, basis.x.z,basis.y.z,basis.z.z,origin.z, color.r,color.g,color.b,color.a])
	out[part]=data

# Parts of one building at a level, cached per building and level.
func _parts(i:int,level:int) -> Dictionary:
	var key:=i*4+level
	if detail_cache.has(key): return detail_cache[key]
	var out:={}
	var roof:=roof_colors[i]
	var foot:=Vector2(sx[i],sz[i])
	var h:=hh[i]
	var at:=Vector3(px[i],0,pz[i])
	if kinds[i]==2 or roof.a<=0. or minf(foot.x,foot.y)<m(4.):
		detail_cache[key]=out
		return out
	var pick:=RandomNumberGenerator.new()
	pick.seed=i*7919+31
	# Ridge along the long side; roof pitch about 35 degrees, eaves overhanging.
	var along_x:=foot.x>=foot.y
	var span:=minf(foot.x,foot.y)+m(.7)
	var length:=maxf(foot.x,foot.y)+m(.5)
	var rise:=span*.36
	var turn:=Basis(Vector3.UP,PI*.5) if along_x else Basis()
	var wall:=colors[i]
	wall.a=1.
	roof.a=1.
	_instance(out,"roof",turn*Basis.from_scale(Vector3(span,rise,length)),at+Vector3.UP*h-turn*Vector3(0,0,length*.5),roof)
	_instance(out,"gable",turn*Basis.from_scale(Vector3(span-m(.7),rise*.93,length-m(.5))),at+Vector3.UP*h-turn*Vector3(0,0,(length-m(.5))*.5),wall)
	if level>=2:
		var stone:=Color("8f8a80")
		var end:float=(length*.5-m(1.))*(1. if pick.randf()<.5 else -1.)
		_instance(out,"chimney",Basis.from_scale(Vector3(m(.8),rise+m(1.2),m(.8))),at+Vector3.UP*(h+(rise+m(1.2))*.5)+turn*Vector3(span*.18,0,end),stone)
		var shutter_color:Color=[Color("3d5a3a"),Color("7a2e26"),Color("3a4f6b"),Color("5b4632")][pick.randi()%4]
		var frame:=Color("2a211b")
		var floors:=1 if h<m(4.6) else 2
		var door_side:=pick.randi()%4
		for side in 4:
			var normal:Vector3=[Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD][side]
			var half_depth:=(foot.x if side<2 else foot.y)*.5
			var wall_len:=foot.y if side<2 else foot.x
			var tangent:=Vector3(normal.z,0,-normal.x)
			var face:=Basis(tangent,Vector3.UP,normal)
			var count:=int(wall_len/m(2.6))
			for f in floors:
				var y:=m(1.5)+f*m(2.6)
				for n in count:
					var u:=(n+.5)/count-.5
					var spot:Vector3=at+normal*(half_depth+m(.05))+tangent*u*wall_len+Vector3.UP*y
					if side==door_side and f==0 and n==count/2:
						_instance(out,"door",face*Basis.from_scale(Vector3(m(1.1),m(2.1),m(.12))),at+normal*(half_depth+m(.05))+tangent*u*wall_len+Vector3.UP*m(1.05),Color("5a3b24"))
						continue
					_instance(out,"window",face*Basis.from_scale(Vector3(m(.8),m(1.),m(.12))),spot,frame)
					for s in [-1.,1.]:
						_instance(out,"shutter",face*Basis.from_scale(Vector3(m(.42),m(1.),m(.06))),spot+tangent*s*m(.62),shutter_color)
		# Yard clutter on the door side: barrels, crates, a woodpile, a short fence.
		var front:Vector3=[Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD][door_side]
		var depth:=(foot.x if door_side<2 else foot.y)*.5
		var side_axis:=Vector3(front.z,0,-front.x)
		var yard:=at+front*(depth+m(1.2))
		for b in pick.randi_range(0,3):
			var spot:Vector3=yard+side_axis*pick.randf_range(-depth,depth)+front*pick.randf_range(-.3,.6)
			if blocked(spot.x,spot.z): continue
			if pick.randf()<.55:
				_instance(out,"barrel",Basis.from_scale(Vector3(m(.6),m(.9),m(.6))),spot+Vector3.UP*m(.45),Color("7b5634"))
			else:
				_instance(out,"crate",Basis(Vector3.UP,pick.randf()*.6)*Basis.from_scale(Vector3.ONE*m(.6)),spot+Vector3.UP*m(.3),Color("a07a4c"))
		if pick.randf()<.6:
			var wood:=yard-side_axis*depth*.7
			if not blocked(wood.x,wood.z):
				_instance(out,"woodpile",Basis(Vector3.UP,atan2(side_axis.x,side_axis.z))*Basis.from_scale(Vector3(m(.7),m(.9),m(1.6))),wood+Vector3.UP*m(.45),Color("6e4a2e"))
		if pick.randf()<.5:
			# Wattle fence along the far side of the yard.
			var line:=at+front*(depth+m(3.))
			for post in 6:
				var spot:Vector3=line+side_axis*(post-2.5)*m(1.6)
				if blocked(spot.x,spot.z): continue
				_instance(out,"fence",Basis(Vector3.UP,atan2(side_axis.x,side_axis.z))*Basis.from_scale(Vector3(m(.08),m(1.),m(1.6))),spot+Vector3.UP*m(.5),Color("6b5338"))
	detail_cache[key]=out
	return out

func update_view(center:Vector3,radius:float) -> void:
	super(center,radius)
	var level:=level_for_height(giant_height_m)
	var reach:=maxf(radius*1.6,60.)
	var rings:=Vector2(kit_radius(),middle_radius(reach))
	if level==detail_level and not detail_dirty and center.distance_to(detail_center)<reach*.2 and absf(reach-detail_radius)<reach*.15 and rings.distance_to(detail_rings)<4.: return
	detail_rings=rings
	_refresh_detail(center,reach,level)

var detail_rings:=Vector2.ZERO

# Near a small giant, houses are built from the Medieval Village MegaKit pieces
# (timber frames, glazed windows with shutters, doors, tiled roofs, chimneys); a
# wider ring keeps the cheaper prism roofs and painted windows. The kit house hides
# the building's own box while it is shown.
const KIT_NEAR:=130.
var kit_shown:PackedInt32Array=PackedInt32Array()

func _refresh_detail(center:Vector3,reach:float,level:int) -> void:
	_detail_meshes()
	var kit_r:=kit_radius()
	var use_kit:=level>=2 and kit_r>LOD_PAD+4. and _kit_ready()
	if use_kit: reach=maxf(reach,KIT_NEAR*2.)
	var mid_r:=middle_radius(reach) if level>=1 else 0.
	reach=maxf(reach,mid_r)
	if not use_kit: kit_r=0.
	_lod_uniforms(center,kit_r,mid_r)
	detail_level=level
	detail_center=center
	detail_radius=reach
	detail_dirty=false
	# Put back the ridge blocks and boxes of buildings that leave detail.
	for i in detail_shown:
		if states[i]==INTACT and crown_of[i]>=0: _restore_slot(chunk_of[i],crown_of[i])
	for i in kit_shown:
		if states[i]==INTACT: _restore_slot(chunk_of[i],slot_of[i])
	detail_shown.clear()
	kit_shown.clear()
	var joined:={}
	var gone:=Transform3D(Basis.from_scale(Vector3.ZERO),Vector3(0,-5.,0))
	if level>=1:
		for i in buildings_near(center,reach):
			var d:=Vector2(px[i]-center.x,pz[i]-center.z).length()
			var reach_i:=maxf(sx[i],sz[i])*.6
			# Within a ring's inner part only the nearer look is drawn; in its band both.
			var near:=use_kit and d<kit_r
			var kit_only:=near and d+reach_i<kit_r-LOD_PAD-LOD_BAND
			# Wholly past the painted ring: nothing of it would survive the dither.
			if not near and d-reach_i>mid_r-LOD_PAD: continue
			var mid_only:=d+reach_i<mid_r-LOD_PAD-LOD_BAND
			var parts:=_parts(i,level)
			if near:
				var kit:=_kit_parts(i)
				if not kit.is_empty():
					parts=parts.duplicate()
					if kit_only:
						for k in ["roof","gable","window","shutter","door","chimney","crate","fence"]: parts.erase(k)
						chunks[chunk_of[i]].set_instance_transform(slot_of[i],gone)
					else:
						# In the kit ring's band the box and painted parts hand over to the kit house.
						_flag_slot(chunk_of[i],slot_of[i])
						for k in parts.keys(): parts[k]=_yielding(parts[k])
					parts.merge(kit)
					kit_shown.append(i)
			if parts.is_empty(): continue
			detail_shown.append(i)
			if crown_of[i]>=0:
				if mid_only or kit_only: chunks[chunk_of[i]].set_instance_transform(crown_of[i],gone)
				else: _flag_slot(chunk_of[i],crown_of[i])
			for part in parts:
				var data:PackedFloat32Array=joined.get(part,PackedFloat32Array())
				data.append_array(parts[part])
				joined[part]=data
	var keys:Array=DETAIL_PARTS.duplicate()
	for k in kit_mm: keys.append(k)
	for k in joined:
		if not keys.has(k):
			_kit_multimesh(k)
			keys.append(k)
	for part in keys:
		var mm:MultiMesh=detail_mm[part] if detail_mm.has(part) else kit_mm[part]
		var data:PackedFloat32Array=joined.get(part,PackedFloat32Array())
		mm.instance_count=0
		mm.instance_count=data.size()/16
		if mm.instance_count>0: mm.buffer=data

# --- Medieval Village MegaKit houses ------------------------------------------------

const KIT_DIR:="res://assets/village/"
const KIT_STOREY:=3.12
var kit:Dictionary={}
var kit_meshes:Dictionary={}
var kit_mm:Dictionary={}
var kit_materials:Array[ShaderMaterial]=[]
var kit_failed:=false
static var kit_shader:Shader

func _kit_ready() -> bool:
	if not kit.is_empty(): return true
	if kit_failed: return false
	var f:=FileAccess.open(KIT_DIR+"kit.json",FileAccess.READ)
	if f==null:
		kit_failed=true
		return false
	kit=JSON.parse_string(f.get_as_text())
	return true

func _kit_material(name:String) -> ShaderMaterial:
	for mat in kit_materials:
		if mat.resource_name==name: return mat
	if kit_shader==null:
		kit_shader=Shader.new()
		kit_shader.code="""
shader_type spatial;
render_mode diffuse_burley, cull_disabled;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 base_color : source_color = vec4(1.0);
uniform bool use_normal = false;
uniform int tint_mode = 0;
uniform bool glass = false;
uniform vec4 fade_rect[8];
uniform int fade_count = 0;
uniform vec4 lod = vec4(0.0);
uniform vec2 lod_band = vec2(10.0, 24.0);
float lod_fade(float d, float r) {
	if (r <= 0.0) return 0.0;
	return 1.0 - smoothstep(r - lod_band.x - lod_band.y, r - lod_band.x, d);
}
float bayer4(vec2 frag) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	ivec2 q = ivec2(mod(floor(frag), 4.0));
	return (float(m[q.y * 4 + q.x]) + 0.5) / 16.0;
}
varying vec3 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	// Kit houses fade out over the ring's band; loose props (alpha 0.5) never do.
	if (COLOR.a > 0.75 && bayer4(FRAGCOORD.xy) >= lod_fade(distance(world_pos.xz, lod.xy), lod.z)) discard;
	for (int k = 0; k < fade_count; k++) {
		vec4 r = fade_rect[k];
		if (world_pos.x > r.x && world_pos.x < r.z && world_pos.z > r.y && world_pos.z < r.w) {
			vec2 q = mod(floor(FRAGCOORD.xy), 4.0);
			if (mod(q.x + q.y * 2.0, 4.0) > 0.5) discard;
		}
	}
	vec3 c = texture(albedo_tex, UV).rgb * base_color.rgb;
	if (tint_mode == 1) c *= mix(vec3(1.0), COLOR.rgb * 1.25, 0.75);
	if (glass) {
		ALBEDO = vec3(0.10, 0.13, 0.16);
		ROUGHNESS = 0.08;
		SPECULAR = 0.9;
		METALLIC = 0.2;
	} else {
		ALBEDO = c;
		ROUGHNESS = 0.85;
		SPECULAR = 0.25;
		if (use_normal) NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
}
"""
	var mat:=ShaderMaterial.new()
	mat.resource_name=name
	mat.shader=kit_shader
	var info:Dictionary=kit.materials.get(name,{})
	if info.get("albedo",false): mat.set_shader_parameter("albedo_tex",load(KIT_DIR+"mat_"+name+"_albedo.res"))
	if info.get("normal",false):
		mat.set_shader_parameter("normal_tex",load(KIT_DIR+"mat_"+name+"_normal.res"))
		mat.set_shader_parameter("use_normal",true)
	var col:Array=info.get("color",[1,1,1,1])
	mat.set_shader_parameter("base_color",Color(col[0],col[1],col[2],1.))
	mat.set_shader_parameter("tint_mode",1 if name in ["MI_Plaster","MI_RoundTiles"] else 0)
	mat.set_shader_parameter("glass",name=="MI_WindowGlass")
	mat.set_shader_parameter("lod",lod_now)
	mat.set_shader_parameter("lod_band",Vector2(LOD_PAD,LOD_BAND))
	kit_materials.append(mat)
	return mat

func _kit_multimesh(piece:String) -> MultiMesh:
	if kit_mm.has(piece): return kit_mm[piece]
	var mesh:ArrayMesh=load(KIT_DIR+piece+".res")
	for s in mesh.get_surface_count(): mesh.surface_set_material(s,_kit_material(mesh.surface_get_name(s)))
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=mesh
	var node:=MultiMeshInstance3D.new()
	node.multimesh=mm
	var big:=piece.begins_with("Wall") or piece.begins_with("Roof") or piece.begins_with("Prop_Chimney")
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if big else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	kit_mm[piece]=mm
	return mm

# Yard clutter (crates, fences, carts). When the village mode takes it over as loose,
# grabbable props, the house only lists it here instead of drawing it.
var yard_external:=false
var yard_of:Dictionary={}

func set_yard_external(on:bool) -> void:
	if yard_external==on: return
	yard_external=on
	yard_of.clear()
	detail_cache.clear()
	detail_dirty=true

func yard_props(i:int) -> Array:
	if not yard_of.has(i):
		yard_of[i]=[]
		_kit_parts(i)
	return yard_of[i]

func _yard_add(out:Dictionary,i:int,piece:String,basis:Basis,origin_m:Vector3,at:Vector3) -> void:
	if not yard_external:
		_kit_add(out,piece,basis,origin_m,at)
		return
	if not yard_of.has(i): yard_of[i]=[]
	yard_of[i].append([piece,basis,at+origin_m/UNIT_M])

func _kit_add(out:Dictionary,piece:String,basis:Basis,origin_m:Vector3,at:Vector3,color:=Color.WHITE) -> void:
	# Kit pieces are in metres; the world is in units.
	_instance(out,piece,basis*Basis.from_scale(Vector3.ONE/UNIT_M),at+origin_m/UNIT_M,color)

func _kit_parts(i:int) -> Dictionary:
	var key:=i*4+3
	if detail_cache.has(key): return detail_cache[key]
	var out:={}
	var foot:=Vector2(sx[i],sz[i])*UNIT_M
	var h:=hh[i]*UNIT_M
	if stall_ids.has(i):
		out=_stall_parts(i)
		detail_cache[key]=out
		return out
	if kinds[i]==2 or roof_colors[i].a<=0. or minf(foot.x,foot.y)<3.8:
		detail_cache[key]=out
		return out
	var pick:=RandomNumberGenerator.new()
	pick.seed=i*104729+7
	var at:=Vector3(px[i],0,pz[i])
	var hall:=kinds[i]==1
	var plaster:Color=colors[i].lightened(.25)
	plaster.a=1.
	var tiles:Color=roof_colors[i]
	tiles.a=1.
	var nx:=maxi(2,roundi(foot.x/2.))
	var nz:=maxi(2,roundi(foot.y/2.))
	var floors:=clampi(roundi(h/KIT_STOREY),1,3)
	var ys:=h/(floors*KIT_STOREY)
	var top:=floors*KIT_STOREY*ys
	var door_side:=pick.randi()%4
	var door_slot:=-1
	var window_wall:="Wall_UnevenBrick_Window_Wide_Round" if hall else "Wall_Plaster_Window_Wide_Flat"
	var window_piece:="Window_Wide_Round1" if hall else "Window_Wide_Flat1"
	for side in 4:
		# Sides: +x, -x, +z, -z. Kit walls face +z outward.
		var normal:Vector3=[Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD][side]
		var modules:=nz if side<2 else nx
		var length:=foot.y if side<2 else foot.x
		var depth:=(foot.x if side<2 else foot.y)*.5
		var stretch:=length/(modules*2.)
		var face:=Basis(Vector3.UP,atan2(normal.x,normal.z))
		var tangent:=face.x
		if side==door_side: door_slot=modules/2
		for f in floors:
			for k in modules:
				var u:=((k+.5)*2.-modules)*stretch
				var o:=normal*(depth-.1)+tangent*u+Vector3.UP*f*KIT_STOREY*ys
				var shape:=face*Basis.from_scale(Vector3(stretch,ys,1.))
				var is_door:=side==door_side and f==0 and k==door_slot
				var windowed:=not is_door and (k+f+side)%2==0
				var wall:String
				if is_door: wall="Wall_UnevenBrick_Door_Round" if hall else "Wall_Plaster_Door_Flat"
				elif windowed: wall=window_wall if f==0 or hall else "Wall_Plaster_Window_Thin_Round"
				elif hall: wall="Wall_UnevenBrick_Straight"
				else: wall="Wall_Plaster_Straight_Base" if f==0 else ("Wall_Plaster_WoodGrid" if pick.randf()<.6 else "Wall_Plaster_Straight")
				_kit_add(out,wall,shape,o,at,plaster)
				if is_door: _kit_add(out,"Door_1_Round" if hall else "Door_1_Flat",shape,o,at)
				elif windowed:
					var glass:=window_piece if f==0 or hall else "Window_Thin_Round1"
					_kit_add(out,glass,shape,o,at)
					if glass=="Window_Wide_Flat1" and pick.randf()<.7:
						_kit_add(out,"WindowShutters_Wide_Flat_Open" if pick.randf()<.6 else "WindowShutters_Wide_Flat_Closed",shape,o,at)
		# Corner posts.
		var corner:Vector3=normal*depth+tangent*length*.5
		for f in floors:
			_kit_add(out,"Corner_Exterior_Brick" if hall else "Corner_Exterior_Wood",Basis.from_scale(Vector3(1.,ys,1.)),corner+Vector3.UP*f*KIT_STOREY*ys,at)
	# Roof: ridge along the long side, the closest kit size stretched to fit.
	var along_x:=foot.x>foot.y
	var span:=minf(foot.x,foot.y)
	var run:=maxf(foot.x,foot.y)
	var w:=4 if span<5. else (6 if span<7. else 8)
	var lengths:Array={4:[4,6,8],6:[6,8,10,12],8:[8,10,12]}[w]
	var l:int=lengths[0]
	for c in lengths:
		if absf(c-run)<absf(l-run): l=c
	var roof:="Roof_RoundTiles_%dx%d" % [w,l]
	var turn:=Basis(Vector3.UP,PI*.5) if along_x else Basis()
	var box:Dictionary=kit.pieces[roof]
	var centre:=Vector3(float(box.pos[0])+float(box.size[0])*.5,0,float(box.pos[2])+float(box.size[2])*.5)
	var rs:=Vector3(span/w,(ys+1.)*.5,run/l)
	_kit_add(out,roof,turn*Basis.from_scale(rs),Vector3.UP*top-turn*(centre*rs),at,tiles)
	# Gable ends under the roof at both ends of the ridge.
	var gable:="Roof_Front_Brick%d" % w
	for e in [-1.,1.]:
		var outward:=turn*Vector3(0,0,e)
		_kit_add(out,gable,Basis(Vector3.UP,atan2(outward.x,outward.z))*Basis.from_scale(Vector3(span/w,rs.y,1.)),Vector3.UP*top+outward*(run*.5-.1),at,plaster)
	# Chimney through the roof on one side of the ridge.
	if pick.randf()<.8:
		var side_off:=turn*Vector3(span*.22*(1. if pick.randf()<.5 else -1.),0,run*pick.randf_range(-.3,.3))
		_kit_add(out,"Prop_Chimney2",Basis(),Vector3.UP*(top+.3)+side_off,at)
	# Yard: crates by the door, a picket fence, bushes and flowers along the walls.
	var front:Vector3=[Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD][door_side]
	var front_depth:=(foot.x if door_side<2 else foot.y)*.5
	var along:=Vector3(front.z,0,-front.x)
	var front_len:=foot.y if door_side<2 else foot.x
	for c in pick.randi_range(0,3):
		var spot:=at+(front*(front_depth+.9)+along*pick.randf_range(-.45,.45)*front_len)/UNIT_M
		if blocked(spot.x,spot.z): continue
		var size:=pick.randf_range(.55,.8)
		_yard_add(out,i,"Prop_Crate",Basis(Vector3.UP,pick.randf()*.5)*Basis.from_scale(Vector3.ONE*size),Vector3.ZERO,spot)
		if pick.randf()<.35: _yard_add(out,i,"Prop_Crate",Basis(Vector3.UP,pick.randf())*Basis.from_scale(Vector3.ONE*size*.8),Vector3.UP*size*1.05,spot)
	if pick.randf()<.45:
		var line:=at+front*(front_depth+3.2)/UNIT_M
		var posts:=int(front_len/2.)+1
		for p in posts:
			var spot:=line+along*((p-(posts-1)*.5)*2.06)/UNIT_M
			if blocked(spot.x,spot.z) or on_lane(spot.x,spot.z): continue
			_yard_add(out,i,"Prop_WoodenFence_Single",Basis(Vector3.UP,atan2(along.x,along.z)-PI*.5),Vector3.ZERO,spot)
	for side in 4:
		var normal:Vector3=[Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD][side]
		var tangent:=Vector3(normal.z,0,-normal.x)
		var len_:=foot.y if side<2 else foot.x
		var depth:=(foot.x if side<2 else foot.y)*.5
		for b in pick.randi_range(0,2):
			var spot:=at+(normal*(depth+.45)+tangent*pick.randf_range(-.45,.45)*len_)/UNIT_M
			if blocked(spot.x,spot.z) or on_lane(spot.x,spot.z): continue
			var r:=pick.randf_range(.45,.8)
			_instance(out,"bush",Basis.from_scale(Vector3(r*2.,r*1.5,r*2.)/UNIT_M),spot+Vector3.UP*r*.6/UNIT_M,Color("4c6e34").lerp(Color("6a8a3c"),pick.randf()))
			if pick.randf()<.6:
				var bloom:Color=[Color("d84a5a"),Color("e8c84a"),Color("f0eef0"),Color("9a5ad0"),Color("e8823a")][pick.randi()%5]
				for k in 5:
					var a:=k*2.4+pick.randf()
					_instance(out,"flower",Basis.from_scale(Vector3.ONE*.14/UNIT_M),spot+Vector3(cos(a)*r*.8,r*1.05+sin(k*1.7)*r*.25,sin(a)*r*.8)/UNIT_M,bloom)
	# A cart by some doors.
	if pick.randf()<.18:
		var n2:Vector3=[Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD][door_side]
		var spot:=at+n2*((foot.x if door_side<2 else foot.y)*.5+2.2)/UNIT_M
		if not blocked(spot.x,spot.z): _yard_add(out,i,"Prop_Wagon",Basis(Vector3.UP,atan2(n2.z,-n2.x)),Vector3.ZERO,spot)
	detail_cache[key]=out
	return out



# Market stall: four posts, a counter with a cloth, and a sloping striped awning.
func _stall_parts(i:int) -> Dictionary:
	var out:={}
	var at:=Vector3(px[i],0,pz[i])
	var foot:=Vector2(sx[i],sz[i])
	var cloth:Color=roof_colors[i]
	cloth.a=1.
	var wood:=Color("6b4a2e")
	var to_square:=Vector2(SQUARE.x-px[i],SQUARE.y-pz[i]).normalized()
	var front:=Vector3(to_square.x,0,to_square.y)
	var side:=Vector3(front.z,0,-front.x)
	var wide:=maxf(foot.x,foot.y)
	var deep:=minf(foot.x,foot.y)
	var face:=Basis(side,Vector3.UP,front)
	for sx_ in [-1.,1.]:
		for sz_ in [-1.,1.]:
			var post_h:float=m(2.5) if sz_>0. else m(2.1)
			var spot:Vector3=at+side*sx_*(wide*.5-m(.1))+front*sz_*(deep*.5-m(.1))
			_instance(out,"door",face*Basis.from_scale(Vector3(m(.12),post_h,m(.12))),spot+Vector3.UP*post_h*.5,wood)
	# Counter and its cloth.
	_instance(out,"window",face*Basis.from_scale(Vector3(wide-m(.3),m(.9),deep*.45)),at+front*deep*.2+Vector3.UP*m(.45),Color("8a6440"))
	_instance(out,"shutter",face*Basis.from_scale(Vector3(wide-m(.2),m(.06),deep*.5)),at+front*deep*.2+Vector3.UP*m(.93),cloth.lightened(.35))
	# Awning sloping down toward the customers, in two cloth colours.
	var slope:=atan2(m(.45),deep)
	for k in 4:
		var u:=(k+.5)/4.-.5
		var color:Color=cloth if k%2==0 else Color("efe6d2")
		_instance(out,"shutter",face*Basis(Vector3.RIGHT,slope)*Basis.from_scale(Vector3(wide/4.+m(.02),m(.05),deep+m(.5))),at+side*u*wide+Vector3.UP*m(2.35),color)
	return out
