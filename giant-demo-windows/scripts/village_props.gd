extends Node3D
# 마을의 잡을 수 있는 물건: 마당 상자·울타리·수레(집 꾸밈에서 넘겨받음), 무너진 건물 조각,
# 그리고 손에 잡힌 사람. 물건 하나는 배열 한 줄(조각 이름·자세·크기·질량)이고, 거인 곁에
# 있을 때만 기존 잡기 장치(R·우클릭 돌리기·R 던지기·3 먹기)가 쓰는 Structure 몸체를 얻는다.
# 모습은 조각마다 MultiMesh 하나로 그리고, 몸체가 있는 물건은 그 몸체 자세를 따라간다.
# 충돌층은 4(커서·잡기)만 쓰므로 거인의 걸음을 막지 않는다. 대신 발에 걸리면 차인다.

const Structure:=preload("res://scripts/structure.gd")
const UNIT_M:=1.8/3.248
# Real mass of each piece in kg (crate of goods, wattle fence panel, farm cart).
const PIECE_KG:={"Prop_Crate":28.,"Prop_WoodenFence_Single":18.,"Prop_Wagon":320.,"chunk":0.}
const PIECE_NAMES:={"Prop_Crate":"나무 상자","Prop_WoodenFence_Single":"울타리","Prop_Wagon":"수레","chunk":"건물 조각","person":"사람"}
const MAX_BODIES:=40
const MAX_CHUNKS:=40

var mode
var world
var piece:=PackedStringArray()
var xf:Array[Transform3D]=[]
var box:=PackedVector3Array()
var offset:Array[Transform3D]=[]
var kg_game:=PackedFloat32Array()
var alive:=PackedByteArray()
var color:=PackedColorArray()
var node:Array=[]
var slot:=PackedInt32Array()
var person_of:=PackedInt32Array()
var mms:Dictionary={}
var dirty:Dictionary={}
var pool:Array=[]
var yards_done:Dictionary={}
var chunk_ids:Array[int]=[]
var scan_clock:=0.
var held_people:Dictionary={}

func setup(owner_mode,village_world) -> void:
	mode=owner_mode
	world=village_world
	world.set_yard_external(true)
	clear()

func clear() -> void:
	for n in node: if n!=null: _release(n)
	piece.clear(); xf.clear(); box.clear(); offset.clear(); kg_game.clear(); alive.clear(); color.clear()
	node.clear(); slot.clear(); person_of.clear(); yards_done.clear(); chunk_ids.clear(); held_people.clear()
	for k in mms:
		(mms[k] as MultiMesh).instance_count=0
		dirty[k]=true

# --- Records ------------------------------------------------------------------------

func _add(name:String,pose:Transform3D,size:Vector3,off:Transform3D,game_mass:float,col:=Color.WHITE,person:=-1) -> int:
	var k:=piece.size()
	piece.append(name); xf.append(pose); box.append(size); offset.append(off); kg_game.append(game_mass)
	alive.append(1); color.append(col); node.append(null); person_of.append(person)
	slot.append(-1)
	if name!="person":
		_mm(name)
		slot[k]=0
		dirty[name]=true
	return k

func _mm(name:String) -> MultiMesh:
	if mms.has(name): return mms[name]
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	if name=="chunk":
		var mat:=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.roughness=.95
		var cube:=BoxMesh.new()
		cube.size=Vector3.ONE
		cube.material=mat
		mm.mesh=cube
	else:
		mm.mesh=world._kit_multimesh(name).mesh
	var inst:=MultiMeshInstance3D.new()
	inst.multimesh=mm
	inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	mms[name]=mm
	return mm

# Yard clutter of the houses near the giant, taken over from the house decoration.
func _scan_yards(center:Vector3,radius:float) -> void:
	if not world._kit_ready(): return
	for i in world.buildings_near(center,radius):
		if yards_done.has(i): continue
		yards_done[i]=true
		for entry in world.yard_props(i):
			var name:String=entry[0]
			var basis:Basis=entry[1]
			var at:Vector3=entry[2]
			var info:Dictionary=world.kit.pieces.get(name,{})
			var p:Array=info.get("pos",[-.5,0,-.5])
			var s:Array=info.get("size",[1,1,1])
			var scale:=basis.get_scale().x
			var size_m:=Vector3(s[0],s[1],s[2])*scale
			var centre_m:=Vector3(p[0]+s[0]*.5,p[1],p[2]+s[2]*.5)*scale
			var turn:=basis.orthonormalized()
			# Pose: bottom centre of the box on the ground; offset: from there to the kit origin.
			var pose:=Transform3D(turn,at+turn*(centre_m/UNIT_M))
			var off:=Transform3D(Basis.from_scale(Vector3.ONE*scale/UNIT_M),-centre_m/UNIT_M)
			var mass:=float(PIECE_KG.get(name,20.))*pow(scale,3.)*100./70.
			_add(name,pose,size_m/UNIT_M,off,mass)

# A broken building leaves a slab of wall that a big giant can pick up and throw.
func add_chunk(at:Vector3,foot:Vector2,height:float,building_mass:float,col:Color) -> void:
	var size:=Vector3(maxf(foot.x*.45,.3),maxf(height*.4,.3),maxf(foot.y*.3,.3))
	var turn:=Basis(Vector3.UP,randf()*TAU)
	var k:=_add("chunk",Transform3D(turn,Vector3(at.x,0,at.z)),size,Transform3D(Basis.from_scale(size),Vector3.UP*size.y*.5),building_mass*.12,col)
	chunk_ids.append(k)
	while chunk_ids.size()>MAX_CHUNKS:
		var old:int=chunk_ids.pop_front()
		if node[old]==null or not _carried(node[old]): retire(old)

func retire(k:int) -> void:
	if alive[k]==0: return
	alive[k]=0
	if node[k]!=null:
		var n=node[k]
		node[k]=null
		_release(n)
	if slot[k]>=0: dirty[piece[k]]=true

# --- Bodies -------------------------------------------------------------------------

func _carried(n) -> bool:
	return mode.game.carried_items.values().has(n) or mode.game.flying_props.any(func(f): return f.item==n)

func _take(k:int):
	var n:Structure=pool.pop_back() if not pool.is_empty() else null
	if n==null:
		n=Structure.new()
		var empty:=MeshInstance3D.new()
		n.setup(Vector3.ZERO,Vector3.ONE,1.,empty)
		add_child(n)
	(n.hull.shape as BoxShape3D).size=box[k]
	n.hull.position=Vector3.UP*box[k].y*.5
	n.size_box=box[k]
	n.mass=kg_game[k]
	# A thrown person lands and tumbles; only eating takes them (no impact wear).
	n.max_hp=1e12 if piece[k]=="person" else maxf(1.,kg_game[k]*.7)
	n.set_meta("structure_mass",kg_game[k])
	n.set_meta("material","protein" if piece[k]=="person" else ("mineral" if piece[k]=="chunk" else "wood"))
	n.set_meta("village_prop",k)
	n.display_name=PIECE_NAMES.get(piece[k],"물건")
	n.spawn=xf[k].origin
	n.reset()
	n.transform=xf[k]
	n.pos=xf[k].origin
	n.collision_layer=4
	n.set_meta("original_layer",4)
	n.visible=true
	node[k]=n
	return n

func _release(n) -> void:
	if not is_instance_valid(n): return
	n.collision_layer=0
	n.hull.disabled=true
	n.remove_meta("village_prop")
	if n.has_meta("village_person"): n.remove_meta("village_person")
	n.position=Vector3(0,-80,0)
	pool.append(n)

# A person in the giant's hand rides on a body of their own size.
func grab_person(i:int):
	var h:float=mode.tall[i]
	var k:=_add("person",Transform3D(Basis(Vector3.UP,mode.yaw[i]),mode.pos[i]),Vector3(.5/UNIT_M,h,.35/UNIT_M),Transform3D(),mode.kg[i]*100./70.,Color.WHITE,i)
	held_people[i]=k
	var n=_take(k)
	n.set_meta("village_person",i)
	return n

# --- Step ---------------------------------------------------------------------------

func step(dt:float,player,pose:Array[Dictionary],speeds:Dictionary) -> void:
	var g:Vector3=player.global_position
	var hg:float=mode.giant_units()
	scan_clock-=dt
	if scan_clock<=0.:
		scan_clock=.4
		# Clutter is worth taking over only while the giant is small enough to handle it.
		if mode.height_meters()<14.: _scan_yards(g,maxf(60.,hg*8.))
		_assign_bodies(g,hg)
	var carried:Dictionary={}
	for it in mode.game.carried_items.values(): carried[it]=true
	var flying:Dictionary={}
	for f in mode.game.flying_props: flying[f.item]=f
	for k in node.size():
		var n=node[k]
		if n==null: continue
		if not is_instance_valid(n) or n.broken or not n.visible:
			_finish(k,n)
			continue
		if not n.transform.is_equal_approx(xf[k]):
			xf[k]=n.transform
			if slot[k]>=0: dirty[piece[k]]=true
		if not carried.has(n) and not flying.has(n):
			if person_of[k]>=0:
				_land_person(k,n,0.)
				continue
			_kick(k,n,pose,speeds,player)
		elif flying.has(n): _flying_hits(n,flying[n],player)
	_flush()

func _assign_bodies(g:Vector3,hg:float) -> void:
	var reach:=maxf(14.,hg*3.2)
	var want:Array=[]
	for k in piece.size():
		if alive[k]==0 or person_of[k]>=0: continue
		var d:=Vector2(xf[k].origin.x-g.x,xf[k].origin.z-g.z).length()
		if d<reach: want.append(Vector2(d,k))
		elif node[k]!=null and not _carried(node[k]):
			_release(node[k])
			node[k]=null
	want.sort_custom(func(a,b): return a.x<b.x)
	var used:=0
	for n in node: if n!=null: used+=1
	for e in want:
		var k:=int(e.y)
		if node[k]!=null: continue
		if used>=MAX_BODIES: break
		_take(k)
		used+=1

# Feet sweep light clutter out of the way.
func _kick(k:int,n,pose:Array[Dictionary],speeds:Dictionary,player) -> void:
	var c:Vector3=n.transform*Vector3(0,box[k].y*.5,0)
	var r:=box[k].length()*.4
	for j in pose:
		if str(j.part)!="legs": continue
		var jc:Vector3=j.center
		var rr:float=float(j.radius)+r
		if jc.distance_squared_to(c)>rr*rr: continue
		var v:Vector3=speeds.get(j.id,Vector3.ZERO)
		if v.length()<1. or kg_game[k]>player.mass*.5: return
		var push:=Vector3(v.x,0,v.z)*1.3+Vector3.UP*(v.length()*.35+1.)
		mode.game.flying_props.append({"item":n,"owner":player,"velocity":push,"shape":_sphere(n),"spin":randf_range(-6.,6.),"struck":[]})
		n.collision_layer=0
		return

func _sphere(n) -> SphereShape3D:
	var s:=SphereShape3D.new()
	s.radius=clampf(minf(n.size_box.x,minf(n.size_box.y,n.size_box.z))*.5,.06,1.2)
	return s

# Something thrown or kicked through the crowd knocks people over, heavy things crush.
func _flying_hits(n,flight:Dictionary,player) -> void:
	var v:Vector3=flight.velocity
	var speed:=v.length()
	if speed<2.: return
	var c:Vector3=n.global_position+Vector3.UP*n.size_box.y*.5
	var r:float=n.size_box.length()*.5+.4
	for i in mode.pos.size():
		if mode.tier[i]==mode.GONE or mode.mood[i]==mode.HELD: continue
		var p:Vector3=mode.pos[i]
		if absf(p.x-c.x)>r or absf(p.z-c.z)>r or c.y>p.y+mode.tall[i]+r: continue
		mode.struck_by(i,v,float(n.mass))

func _land_person(k:int,n,speed:float) -> void:
	var i:=person_of[k]
	held_people.erase(i)
	mode.release_person(i,n.global_position,speed)
	alive[k]=0
	node[k]=null
	_release(n)

func _finish(k:int,n) -> void:
	node[k]=null
	if person_of[k]>=0:
		var i:=person_of[k]
		held_people.erase(i)
		if is_instance_valid(n) and n.broken: mode.person_swallowed(i)
		else: mode.release_person(i,n.global_position if is_instance_valid(n) else mode.pos[i],0.)
		alive[k]=0
		if is_instance_valid(n): _release(n)
		return
	alive[k]=0
	if slot[k]>=0: dirty[piece[k]]=true
	if is_instance_valid(n): _release(n)

# A person in the hand or in flight, for the crowd renderer.
func held_pose(i:int):
	var k:int=held_people.get(i,-1)
	if k<0 or node[k]==null: return null
	return node[k].global_transform

func _flush() -> void:
	for name in dirty:
		if not dirty[name]: continue
		dirty[name]=false
		var mm:MultiMesh=mms[name]
		var data:=PackedFloat32Array()
		for k in piece.size():
			if piece[k]!=name or alive[k]==0: continue
			var t:Transform3D=xf[k]*offset[k]
			var b:=t.basis
			var col:=color[k]
			data.append_array([b.x.x,b.y.x,b.z.x,t.origin.x,b.x.y,b.y.y,b.z.y,t.origin.y,b.x.z,b.y.z,b.z.z,t.origin.z,col.r,col.g,col.b,.5]) # 0.5: never fades with the house LOD rings
		mm.instance_count=data.size()/16
		if mm.instance_count>0: mm.buffer=data
