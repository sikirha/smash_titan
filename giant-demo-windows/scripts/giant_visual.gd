extends Node3D

# The rig faces local +Z. Contacts and the visible mesh use the same joints.
var turn := Node3D.new()
var pose_root := Node3D.new()
var hips := Node3D.new()
var chest := Node3D.new()
var neck := Node3D.new()
var jaw := Node3D.new()
var mouth_gap:MeshInstance3D
var throat:MeshInstance3D
var gulp_ring:MeshInstance3D
var arms: Array[Node3D] = []
var elbows: Array[Node3D] = []
var thighs: Array[Node3D] = []
var knees: Array[Node3D] = []
var ankles: Array[Node3D] = []
var wrists: Array[Node3D] = []
var fingers: Array[Node3D] = []
var thumbs: Array[Node3D] = []
var bootprints: Array[MeshInstance3D] = []
var print_cursor := 0
var last_foot_contact := Vector3.ZERO
var foot_targets: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var foot_anchors: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var swing_origins: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var planted: Array[bool] = [true,true]
var sole_angles: Array[float] = [0.0,0.0]
var sole_yaws: Array[float] = [0.0,0.0]
var gait_valid := false
var previous_center := Vector3.ZERO
var travel_heading := Vector3.FORWARD
var stride_clock := 0.0
var stride_speed := 0.0
var skid_distance := 0.0
var charge_pose := 0.0
var load_drop := 0.0
var support_mix := 0.0
var grip_load := 0.0
var grip_effort := 0.0
var grip_release := 0.0
var prop_pivoting:=false
var prop_step:=-1
var prop_step_time:=0.
var last_prop_axis:=Vector2.ZERO
var prop_winding:=0.
var last_prop_load:=0.
var throw_hand_offsets:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var carry_hip_pose:=Quaternion.IDENTITY
var carry_hip_position:=Vector3.ZERO
var carry_chest_pose:=Quaternion.IDENTITY
var carry_shoulder_pose:Array[Quaternion]=[Quaternion.IDENTITY,Quaternion.IDENTITY]
var carry_elbow_pose:Array[Quaternion]=[Quaternion.IDENTITY,Quaternion.IDENTITY]
var carry_wrist_pose:Array[Quaternion]=[Quaternion.IDENTITY,Quaternion.IDENTITY]
var was_support := false
var support_leg := 0
var support_origin: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var landed_this_frame := -1
var fall_local := Vector2(0,1)
var fall_blend := 0.0
var fall_entry := Quaternion.IDENTITY
var fall_entry_height := 1.23
var fall_entry_offset := Vector2.ZERO
var roll_entry := Quaternion.IDENTITY
var fall_seconds := .44
var support_side := 1.0
var breath_offset := 0.0
var recovery_hands: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var recovery_feet: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var initialized_pose := false
var skirt_tag := Node3D.new()
var aim_mark := MeshInstance3D.new()
var risk_mark := MeshInstance3D.new()
signal footfall(strength: float)
var ring := MeshInstance3D.new()
var ring_mat := ShaderMaterial.new()
var mats: Dictionary = {}
var escape_glow := 0.0
var line_pose := 0.0
var stun_pose := 0.0
var balance_struggle := 0.0
var clock := 0.0
var last_state := ""
var was_setup := false
var contact_anchors: Array[Dictionary] = []
var joint_pose:=preload("res://scripts/joint_pose.gd").new()
var grip_hover=preload("res://scripts/grip_marker.gd").new()
var threat_band := -1
var body_meshes: Array[MeshInstance3D] = []
var mask_meshes: Array[MeshInstance3D] = []
var threat_material := ShaderMaterial.new()

func set_threat_band(band: int) -> void:
	band = clampi(band,-1,2)
	if threat_band == band: return
	threat_band = band
	if DisplayServer.get_name() == "headless": return
	if band >= 0:
		var scene := get_parent().get_parent()
		var renderer = scene.get_node_or_null("ThreatOutlines")
		if renderer == null:
			renderer = preload("res://scripts/threat_outline.gd").new()
			renderer.name = "ThreatOutlines"
			scene.add_child(renderer)
		if mask_meshes.is_empty():
			threat_material.shader = renderer.surface_shader
			for part in body_meshes:
				var mask := MeshInstance3D.new()
				mask.mesh = part.mesh
				mask.material_override = threat_material
				mask.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mask.layers = renderer.MASK_LAYER
				part.add_child(mask)
				mask_meshes.append(mask)
		threat_material.set_shader_parameter("tag",renderer.MASK_COLORS[band])
	for mask in mask_meshes:
		preload("res://scripts/threat_outline.gd").show_surface_tag(mask,band>=0)

func _joint(parent: Node3D, node: Node3D, at: Vector3) -> Node3D:
	parent.add_child(node)
	node.position = at
	return node

func _material(name_key: String, value: String) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(value)
	m.roughness = 0.88
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats[name_key] = m

func _escape_flash(remaining: float) -> void:
	# Pulse only the fighter's surfaces and leave the silhouette readable.
	var glow := 0.0
	if remaining > 0.0:
		var elapsed:float = preload("res://scripts/fighter.gd").ESCAPE_DURATION - remaining
		glow = (.52 + .48*cos(elapsed*TAU*2.35)) * smoothstep(0.0,.13,remaining)
	if absf(glow-escape_glow)<.015 and (remaining>0.0 or escape_glow==0.0): return
	escape_glow=glow
	for material:StandardMaterial3D in mats.values():
		material.emission_enabled = remaining>0.0
		material.emission = Color(.53,.93,.90)
		material.emission_energy_multiplier = glow*.94

func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, mat: String) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mats[mat]
	parent.add_child(inst)
	inst.position = at
	body_meshes.append(inst)
	return inst

func _box(parent: Node3D, at: Vector3, sz: Vector3, mat: String, angles := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = sz
	var inst := _mesh(parent, mesh, at, mat)
	inst.rotation = angles
	return inst

# Rings specify height, width radius, depth radius and fore/aft offset.
func _sculpt(parent: Node3D, rings: Array, mat: String, sides := 7, spin := 0.0, at := Vector3.ZERO) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flesh := mat in ["skin","light","dark"]
	if flesh: sides=maxi(sides,10)
	var rows: Array = []
	var normals: Array = []
	for r in rings:
		var row := PackedVector3Array()
		for k in sides:
			var ang := TAU * float(k) / float(sides) + spin
			row.append(Vector3(sin(ang)*r[1],r[0],cos(ang)*r[2]+r[3]))
		rows.append(row)
	if flesh:
		for j in rows.size():
			var row_normals := PackedVector3Array()
			for k in sides:
				var across:Vector3=rows[j][(k+1)%sides]-rows[j][posmod(k-1,sides)]
				var along:Vector3=rows[mini(j+1,rows.size()-1)][k]-rows[maxi(j-1,0)][k]
				row_normals.append(across.cross(along).normalized())
			normals.append(row_normals)
	for j in range(rows.size()-1):
		for k in sides:
			var n := (k+1)%sides
			if flesh:
				for corner:Vector2i in [Vector2i(j,k),Vector2i(j+1,k),Vector2i(j,n),Vector2i(j,n),Vector2i(j+1,k),Vector2i(j+1,n)]:
					st.set_normal(normals[corner.x][corner.y])
					st.add_vertex(rows[corner.x][corner.y])
			else:
				_tri(st,rows[j][k],rows[j+1][k],rows[j][n])
				_tri(st,rows[j][n],rows[j+1][k],rows[j+1][n])
	for i in range(1,sides-1):
		_tri(st,rows[0][0],rows[0][i],rows[0][i+1])
		_tri(st,rows[-1][0],rows[-1][i+1],rows[-1][i])
	return _mesh(parent,st.commit(),at,mat)

func _tri(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3) -> void:
	var normal := (c-a).cross(b-a).normalized()
	for p in [a,b,c]:
		st.set_normal(normal)
		st.add_vertex(p)

func setup(is_player: bool, violet:=false) -> void:
	if was_setup: return
	was_setup = true
	breath_offset = .35 if is_player else 2.0
	_material("skin", "bf6745" if is_player else ("805c88" if violet else "437b78"))
	_material("light", "d7875e" if is_player else ("a67ba9" if violet else "669690"))
	_material("dark", "a8553c" if is_player else ("61456b" if violet else "376461"))
	_material("hair","37312e" if is_player else "293b3d")
	_material("metal","645141" if is_player else "394f5b")
	_material("cloth","f3d8a1" if is_player else "d9d6ba")
	_material("border","d39749" if is_player else "c69b62")
	_material("stripe","994e3a" if is_player else ("624366" if violet else "3f626f"))
	_joint(self,turn,Vector3.ZERO)
	_joint(turn,pose_root,Vector3.ZERO)
	_joint(pose_root,hips,Vector3(0,1.36,0))
	_joint(hips,chest,Vector3(0,0.08,0))
	_sculpt(chest,[[0,.37,.24,0],[.25,.41,.28,.01],[.76,.67,.36,.02],[1.0,.72,.31,0],[1.13,.33,.23,-.02]],"skin",8,PI/8)
	_sculpt(hips,[[-.40,.49,.28,.0],[-.12,.47,.31,.0],[.13,.38,.25,.0]],"cloth",8,PI/8)
	_sculpt(hips,[[-.03,.47,.32,0],[.10,.43,.29,0]],"stripe",8,PI/8)
	_joint(hips,skirt_tag,Vector3(.05,.02,.29))
	_box(skirt_tag,Vector3(0,-.24,0),Vector3(.32,.51,.075),"border")
	_box(skirt_tag,Vector3(0,-.22,.043),Vector3(.17,.42,.024),"stripe")
	_joint(chest,neck,Vector3(0,1.11,.02))
	_sculpt(neck,[[-.04,.17,.16,0],[.12,.22,.22,.03],[.28,.25,.24,.03],[.45,.25,.22,0],[.54,.15,.16,-.01]],"light",7,PI/7)
	_sculpt(neck,[[.36,.262,.235,-.035],[.54,.275,.24,-.035],[.66,.16,.16,-.07]],"hair",7,PI/7)
	_joint(neck,jaw,Vector3(0,.21,.015))
	_sculpt(jaw,[[-.16,.12,.08,.16],[-.07,.21,.13,.12],[0,.20,.10,.125]],"hair",7)
	mouth_gap=_box(neck,Vector3(0,.186,.255),Vector3(.29,.115,.055),"hair")
	mouth_gap.hide()
	throat=_sculpt(neck,[[-.075,.11,.08,.08],[.005,.15,.13,.095],[.070,.12,.07,.10]],"light",7)
	var ring:=TorusMesh.new()
	ring.inner_radius=.36
	ring.outer_radius=.395
	ring.rings=28
	ring.ring_segments=5
	gulp_ring=_mesh(neck,ring,Vector3(0,-.05,0),"border")
	var glint:=StandardMaterial3D.new()
	glint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glint.albedo_color=Color("#ffe397")
	gulp_ring.material_override=glint
	gulp_ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gulp_ring.hide()
	_box(neck,Vector3(0,.28,.245),Vector3(.10,.12,.115),"skin",Vector3(.20,0,0))
	# A swept crest and a plated brow give distinct readable profiles at contact.
	if is_player:
		_sculpt(neck,[[.35,.13,.21,-.09],[.52,.17,.27,-.12],[.73,.11,.22,-.17],[.80,.055,.13,-.22]],"hair",6)
	else:
		_sculpt(neck,[[.42,.27,.24,-.015],[.52,.29,.25,-.01],[.64,.21,.18,-.05],[.72,.065,.07,-.05]],"metal",8,PI/8)
		_sculpt(neck,[[.39,.264,.243,-.012],[.45,.284,.251,-.013]],"border",8,PI/8)
	for side:float in [-1.0,1.0]:
		_box(neck,Vector3(side*.125,.297,.234),Vector3(.106,.029,.025),"cloth")
		_sculpt(chest,[[.20,.13,.092,.21],[.31,.17,.12,.205],[.42,.16,.11,.215],
			[.52,.20,.13,.20],[.59,.15,.085,.20]],"skin",6,0,Vector3(side*.17,0,0))
	# A leather baldric, with the buckle high on the shoulder, is readable from behind.
	_box(chest,Vector3(-.02,.66,-.291),Vector3(.15,.93,.067),"stripe",Vector3(0,0,-.57))
	_box(chest,Vector3(.05,.67,.338),Vector3(.13,.87,.06),"stripe",Vector3(0,0,-.55))
	_box(chest,Vector3(.19,.88,.37),Vector3(.20,.16,.06),"border",Vector3(0,0,-.55))
	for i in 2:
		var sign_x := -1.0 if i==0 else 1.0
		_box(neck,Vector3(sign_x*.132,.33,.226),Vector3(.145,.038,.035),"hair",Vector3(0,sign_x*.18,sign_x*.10))
		_box(neck,Vector3(sign_x*.24,.22,.024),Vector3(.069,.115,.12),"skin")
		_box(neck,Vector3(sign_x*.252,.15,.03),Vector3(.054,.066,.056),"border")
		var pectoral := _sculpt(chest,[[.56,.19,.11,.21],[.72,.32,.20,.205],[.92,.28,.15,.19],[1.0,.12,.08,.18]],"light",6,0,Vector3(sign_x*.265,0,0))
		pectoral.rotation.z = sign_x * .06
		var arm := _joint(chest,Node3D.new(),Vector3(sign_x*.60,.88,.015))
		arms.append(arm)
		_sculpt(arm,[[-.52,.16,.16,0],[-.32,.22,.22,.005],[-.05,.255,.237,-.005],[.125,.182,.17,0]],"skin",7)
		if i == (0 if is_player else 1):
			_sculpt(arm,[[-.16,.262,.246,0],[.015,.29,.273,0],[.17,.184,.18,-.012]],"metal",7)
			_sculpt(arm,[[-.167,.264,.25,0],[-.118,.278,.259,0]],"border",7)
		var elbow := _joint(arm,Node3D.new(),Vector3(0,-.49,.0))
		elbows.append(elbow)
		_sculpt(elbow,[[-.12,.105,.12,0],[-.04,.16,.155,-.025],[.05,.15,.15,-.025],[.115,.08,.08,0]],"skin")
		_sculpt(elbow,[[-.53,.13,.13,.01],[-.28,.20,.20,0],[.01,.16,.165,0]],"dark",7)
		for j in 3:
			var yy := -.30 - j*.065
			var rr := .194-j*.012
			_sculpt(elbow,[[yy-.052,rr-.009,rr-.009,.01],[yy+.008,rr,rr,.012]],"cloth",7)
		var wrist := _joint(elbow,Node3D.new(),Vector3(0,-.48,.015))
		wrists.append(wrist)
		_sculpt(wrist,[[-.19,.158,.14,.03],[-.11,.169,.15,.02],[0,.13,.125,0]],"light",6)
		for knuckle in 3:
			var finger:=_joint(wrist,Node3D.new(),Vector3((knuckle-1)*.087,-.158,.045))
			fingers.append(finger)
			_box(finger,Vector3(0,-.066,.012),Vector3(.076,.145,.098),"skin")
		var thumb:=_joint(wrist,Node3D.new(),Vector3(-sign_x*.117,-.09,.092))
		thumbs.append(thumb)
		_box(thumb,Vector3(-sign_x*.026,-.061,.033),Vector3(.098,.145,.09),"dark")
		var thigh := _joint(hips,Node3D.new(),Vector3(sign_x*.265,-.13,0))
		thighs.append(thigh)
		_sculpt(thigh,[[-.53,.185,.19,.02],[-.30,.228,.22,.015],[.035,.245,.235,-.01]],"skin",7)
		var knee := _joint(thigh,Node3D.new(),Vector3(0,-.535,.015))
		knees.append(knee)
		_sculpt(knee,[[-.125,.11,.12,.015],[-.04,.168,.175,.015],[.05,.17,.165,.012],[.13,.10,.10,0]],"dark")
		_sculpt(knee,[[-.51,.132,.14,-.018],[-.27,.176,.175,-.04],[-.09,.195,.19,-.013],[.035,.18,.18,0]],"metal",7)
		_sculpt(knee,[[-.16,.185,.184,-.016],[-.09,.204,.20,-.014]],"border",7)
		var ankle := _joint(knee,Node3D.new(),Vector3(0,-.49,0))
		ankles.append(ankle)
		_sculpt(ankle,[[-.165,.19,.30,.112],[-.125,.19,.30,.112],[-.045,.175,.27,.10],[.065,.14,.155,.01]],"hair",7,PI/7)
		_box(ankle,Vector3(0,-.048,.16),Vector3(.29,.053,.17),"metal")
	_make_ring(is_player)
	_make_footprints()
	_build_contact_anchors()
	joint_pose.setup(contact_anchors,true)

func show_grip_joint(id:String,can_reach:bool) -> void:
	grip_hover.place(contact_anchors,body_meshes,id,can_reach)

func _anchor(id: String, part: String, joint: Node3D, offset: Vector3, radius: float) -> void:
	contact_anchors.append({"id":id,"part":part,"joint":joint,"offset":offset,"radius":radius})

func _build_contact_anchors() -> void:
	_anchor("head","head",neck,Vector3(0,.325,.02),.29)
	_anchor("chest","torso",chest,Vector3(0,.71,.04),.37)
	_anchor("hips","torso",hips,Vector3(0,-.12,0),.32)
	for i in 2:
		_anchor("left_foot" if i==0 else "right_foot","legs",ankles[i],Vector3(0,-.05,.19),.19)
	for i in 2:
		_anchor("left_hand" if i==0 else "right_hand","arms",wrists[i],Vector3(0,-.145,.035),.155)
	for i in 2:
		_anchor("left_arm" if i==0 else "right_arm","arms",arms[i],Vector3(0,-.23,0),.224)
	for i in 2:
		var side:="left_" if i==0 else "right_"
		_anchor(side+"shoulder","arms",arms[i],Vector3.ZERO,.248)
		_anchor(side+"elbow","arms",elbows[i],Vector3.ZERO,.163)
		_anchor(side+"forearm","arms",elbows[i],Vector3(0,-.24,.005),.183)
		_anchor(side+"hip","legs",thighs[i],Vector3.ZERO,.228)
		_anchor(side+"thigh","legs",thighs[i],Vector3(0,-.265,0),.23)
		_anchor(side+"knee","legs",knees[i],Vector3.ZERO,.186)
		_anchor(side+"shin","legs",knees[i],Vector3(0,-.235,-.005),.169)
		_anchor(side+"ankle","legs",ankles[i],Vector3.ZERO,.143)
		_anchor(side+"heel","legs",ankles[i],Vector3(0,-.085,-.106),.125)
		_anchor(side+"achilles","legs",ankles[i],Vector3(0,.09,-.137),.115)
		_anchor(side+"ribs","torso",chest,Vector3(-.31 if i==0 else .31,.77,.04),.31)
	_anchor("abdomen","torso",chest,Vector3(0,.24,.03),.28)
	_anchor("back","torso",chest,Vector3(0,.71,-.255),.235)
	_anchor("neck","head",neck,Vector3(0,.08,.02),.18)
	_anchor("nape","head",neck,Vector3(0,.11,-.158),.137)

func joint_contacts(f) -> Array[Dictionary]:
	return joint_pose.read(f.size_factor).duplicate(true)

func contact_pose(f) -> Array[Dictionary]:
	return joint_pose.read(f.size_factor)

func contact_bounds(f) -> AABB:
	return joint_pose.world_bounds(f.size_factor)

func contact_joint(id:String,f) -> Dictionary:
	return joint_pose.point(id,f.size_factor)

func grip_point(world_side: Vector3, toward_attacker: Vector3) -> Vector3:
	var sz:=pose_root.scale.x
	var center:=chest.to_global(Vector3(0,.77,.04))
	return center + toward_attacker.normalized()*.25*sz + world_side.normalized()*.41*sz

func temple_point(world_side:Vector3, toward_attacker:Vector3) -> Vector3:
	var sz:=pose_root.scale.x
	return neck.to_global(Vector3(0,.20,.04)) + (.19*world_side.normalized()+.10*toward_attacker.normalized())*sz

func _flat_marker(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _make_arrow(marker: MeshInstance3D, color: Color, inner: float, outer: float, width: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tri(st, Vector3(-width,0,inner), Vector3(0,0,outer), Vector3(width,0,inner))
	marker.mesh = st.commit()
	marker.material_override = _flat_marker(color)
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)
	marker.position.y = .065

func _make_ring(player: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 80:
		var p := Vector3(cos(TAU*i/80),0,sin(TAU*i/80))
		var q := Vector3(cos(TAU*(i+1)/80),0,sin(TAU*(i+1)/80))
		_tri(st,p*1.39,q*1.39,p*1.07)
		_tri(st,p*1.07,q*1.39,q*1.07)
	ring.mesh = st.commit()
	var shader := Shader.new()
	shader.code = """shader_type spatial;
	render_mode unshaded,cull_disabled;
	uniform vec2 lean_dir;
	uniform float level;
	uniform vec4 base_color : source_color;
	varying vec2 ground;
	void vertex(){ground=VERTEX.xz;}
	void fragment(){
		float radius=length(ground);
		float angle=dot(normalize(ground),lean_dir);
		float hot=smoothstep(.45-.36*level,.998,angle)*level;
		float tick=step(.83,cos(16.*atan(ground.x,ground.y)));
		float edge=1.122+.055*tick+hot*.212;
		if(radius>edge){discard;}
		ALBEDO=mix(base_color.rgb,mix(vec3(1.,.65,.12),vec3(.92,.12,.055),smoothstep(.48,.92,level)),hot);
	}"""
	ring_mat.shader=shader
	ring_mat.set_shader_parameter("base_color",Color("865030") if player else Color("254b53"))
	ring.material_override=ring_mat
	ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.position.y=.044
	_make_arrow(aim_mark,Color("703d22") if player else Color("214f56"),.99,1.37,.107)
	_make_arrow(risk_mark,Color("ad3727"),1.35,1.63,.148)
	risk_mark.hide()

func _make_footprints() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sole := [Vector2(-.107,-.18),Vector2(.10,-.18),Vector2(.16,.12),Vector2(.08,.22),Vector2(-.11,.21),Vector2(-.16,.1)]
	for j in range(1,sole.size()-1):
		_tri(st,Vector3(sole[0].x,0,sole[0].y),Vector3(sole[j].x,0,sole[j].y),Vector3(sole[j+1].x,0,sole[j+1].y))
	var shoe: Mesh = st.commit()
	var m := _flat_marker(Color("8a725c"))
	for j in 12:
		var n := MeshInstance3D.new()
		n.mesh=shoe
		n.material_override=m
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		n.top_level=true
		n.hide()
		bootprints.append(n)

func _print_sole(side: int, sz: float, force: float) -> void:
	var n := bootprints[print_cursor]
	print_cursor=(print_cursor+1)%bootprints.size()
	var p := foot_anchors[side]
	last_foot_contact=Vector3(p.x,.022,p.z)
	n.global_position = last_foot_contact
	n.rotation.y=sole_yaws[side]
	n.scale=Vector3.ONE*sz
	n.show()
	footfall.emit(force)

func _rest_foot(i: int, width: float, sz: float) -> Vector3:
	var pt := turn.to_global(Vector3((-width if i==0 else width)*sz,0,.025*sz))
	pt.y=.165*sz
	return pt

func _seed_feet(width: float, sz: float) -> void:
	for i in 2:
		foot_targets[i]=_rest_foot(i,width,sz)
		foot_anchors[i]=foot_targets[i]
		swing_origins[i]=foot_targets[i]
		planted[i]=true
		sole_angles[i]=0
		sole_yaws[i]=turn.global_rotation.y
	stride_clock=.16
	stride_speed=0
	previous_center=global_position
	travel_heading=turn.global_basis.z.normalized()
	gait_valid=true

func _support_footwork(f, width:float, sz:float) -> void:
	# After an impact the first foot catches the body; the other closes the stance.
	var direction := Vector3(f.support_dir.x,0,f.support_dir.y)
	if not was_support:
		var lateral: float = turn.global_basis.x.dot(direction)
		support_leg = 1 if lateral>.1 else 0
		for i in 2:
			support_origin[i]=foot_targets[i]
			support_origin[i].y=.165*sz
			planted[i]=true
	var stamp:float=f.support_time
	for i in 2:
		var first := i==support_leg
		var duration := .27 if first else .24
		var t := clampf((stamp-(0.0 if first else .30))/duration,0,1)
		if f.support_steps==1 and not first: t=0
		var anticip := .24 if first else .045
		var to := _rest_foot(i,width+.08,sz)+direction*anticip*sz
		if t<1:
			foot_targets[i]=support_origin[i].lerp(to,smoothstep(0,1,t))
			foot_targets[i].y+=sin(t*PI)*.18*sz
			if t>0: planted[i]=false
		elif not planted[i]:
			foot_anchors[i]=to
			foot_targets[i]=to
			planted[i]=true
			landed_this_frame=i
			load_drop=1.0
		sole_angles[i]=-.12*sin(t*TAU)
		sole_yaws[i]=turn.global_rotation.y
	was_support=true

func _advance_feet(dt:float,f,width:float,sz:float) -> void:
	var delta_world := global_position-previous_center
	delta_world.y=0
	if not gait_valid or delta_world.length()>2.0*sz:
		_seed_feet(width,sz)
		delta_world=Vector3.ZERO
	previous_center=global_position
	landed_this_frame=-1
	load_drop*=exp(-dt*9)
	if f.support_steps>0:
		_support_footwork(f,width,sz)
		return
	if was_support:
		for i in 2:
			foot_anchors[i]=foot_targets[i]
			foot_anchors[i].y=.165*sz
			swing_origins[i]=foot_anchors[i]
			planted[i]=true
		stride_clock=.14
		was_support=false
	var distance := delta_world.length()
	var speed_now := minf(9.5,distance/maxf(dt,.001))
	stride_speed=lerpf(stride_speed,speed_now,1-exp(-dt*13))
	if speed_now>.05:
		travel_heading=delta_world/distance
	var pace:=clampf(stride_speed/(6.8*sz),0,1)
	var length_per_cycle:=lerpf(.83,3.52,pow(pace,.64))*sz
	var stance:=lerpf(.63,.39,smoothstep(.20,.95,pace))
	var needs_finish:=not (planted[0] and planted[1])
	var progress:=distance/length_per_cycle
	if stride_speed<.32 and needs_finish:
		progress=maxf(progress,dt*1.32)
	stride_clock+=progress
	var settled:=speed_now<.12 and stride_speed<.32
	for i in 2:
		var cycle:=fposmod(stride_clock+.5*i,1.0)
		var on_floor:=cycle<stance or (settled and planted[i])
		if on_floor:
			if not planted[i]:
				foot_anchors[i]=foot_targets[i]
				foot_anchors[i].y=.165*sz
				landed_this_frame=i
				load_drop=maxf(load_drop,.33+.67*pace)
			planted[i]=true
			foot_targets[i]=foot_anchors[i]
			foot_targets[i].y=.165*sz
			var contact_t:=cycle/stance
			var roll:float=(-.13*(1-smoothstep(0,.20,contact_t))+.32*smoothstep(.64,1,contact_t))*(.4+.6*pace)
			sole_angles[i]=lerpf(sole_angles[i],0 if settled else roll,1-exp(-dt*22))
		else:
			if planted[i]: swing_origins[i]=foot_anchors[i]
			planted[i]=false
			var t:=(cycle-stance)/(1.0-stance)
			var predicted:=((1.0-cycle)+stance*.44)*length_per_cycle if not settled else 0.0
			var goal:=_rest_foot(i,width,sz)+travel_heading*predicted
			foot_targets[i]=swing_origins[i].lerp(goal,smoothstep(0,1,t))
			foot_targets[i].y=.165*sz+pow(sin(PI*t),1.25)*lerpf(.09,.35,pace)*sz
			sole_angles[i]=lerpf(.32,-.13,smoothstep(.12,.85,t))*(.4+.6*pace)
			sole_yaws[i]=lerp_angle(sole_yaws[i],turn.global_rotation.y,1-exp(-dt*16))
	# Positive weight loads the right hip while the left foot is in swing.
	var load_side:=float(planted[1])-float(planted[0])
	support_mix=lerpf(support_mix,load_side,1-exp(-dt*11))

func _skid_feet(f, sz: float) -> void:
	var travel := global_position.distance_to(previous_center)
	if last_state != "brake":
		_seed_feet(.37, sz)
		skid_distance = 0.0
	else:
		skid_distance += travel
	previous_center = global_position
	landed_this_frame = -1
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		foot_targets[i] = turn.to_global(Vector3(side*.38, .165, -side*.34) * sz)
		foot_anchors[i] = foot_targets[i]
		planted[i] = true
		sole_yaws[i] = turn.global_rotation.y
		sole_angles[i] = -.10 if i == 0 else .04
	if skid_distance >= .52 * sz and f.move_speed > 1.0:
		skid_distance = 0.0
		_print_sole(0, sz, .19)

func _pivot_with_prop(dt:float,sz:float,load:float,spin_rate:=0.) -> void:
	if not gait_valid: _seed_feet(.36,sz)
	if not prop_pivoting: prop_step=-1
	landed_this_frame=-1
	var width:=.39+.11*load
	var place: Array[Vector3]=[_rest_foot(0,width,sz),_rest_foot(1,width,sz)]
	for i in 2:
		place[i]+=turn.global_basis.z*(1. if i==0 else -1.)*.17*sz
	if prop_step<0:
		var left_gap:=foot_targets[0].distance_to(place[0])
		var right_gap:=foot_targets[1].distance_to(place[1])
		if maxf(left_gap,right_gap)>.22*sz:
			prop_step=0 if left_gap>right_gap else 1
			swing_origins[prop_step]=foot_targets[prop_step]
			prop_step_time=0.
	if prop_step>=0:
		var i:=prop_step
		var step_seconds:=lerpf(.15+.075*load,.12,smoothstep(1.2,4.5,absf(spin_rate)))
		prop_step_time=minf(1.,prop_step_time+dt/step_seconds)
		foot_targets[i]=swing_origins[i].lerp(place[i],smoothstep(0.,1.,prop_step_time))
		foot_targets[i].y+=sin(prop_step_time*PI)*.13*sz
		planted[i]=prop_step_time==1.
		sole_yaws[i]=lerp_angle(sole_yaws[i],turn.global_rotation.y,1.-exp(-dt*22.))
		if planted[i]:
			foot_anchors[i]=foot_targets[i]
			if absf(spin_rate)>.35: landed_this_frame=i
			prop_step=-1
	previous_center=global_position
	stride_speed=0.
	was_support=false

func _prop_handhold(item:Node3D, palm_side:Vector3, shoulder:Vector3, sz:float) -> Vector3:
	var near_hand:=shoulder+palm_side*.27*sz-Vector3.UP*.28*sz
	if item.has_meta("structure_mass"):
		var half:Vector3=item.size_box*.5
		var center:=Vector3.UP*half.y
		var local:=item.to_local(near_hand)-center
		var surface:=local.clamp(-half,half)
		if surface.is_equal_approx(local):
			var inset:=half-local.abs()
			var axis:=inset.min_axis_index()
			surface[axis]=half[axis]*(-1. if local[axis]<0. else 1.)
		return item.to_global(center+surface)
	var normal:=item.global_position.direction_to(near_hand)
	return item.global_position+normal*preload("res://scripts/battlefield.gd").ROCK_RADIUS

func _bone_basis(upper:Vector3, lower:Vector3, lateral:Vector3) -> Basis:
	var up:=(upper-lower).normalized()
	return Basis(lateral,up,lateral.cross(up).normalized()).orthonormalized()

func _place_leg(i:int,sz:float,weight:float) -> void:
	var thigh:=thighs[i]
	var knee:=knees[i]
	var ankle:=ankles[i]
	var hip_at:=thigh.global_position
	var goal:=foot_targets[i]
	var yaw_only:=Basis(Vector3.UP,sole_yaws[i])
	var pitch:=sole_angles[i]
	# Roll around the fixed heel/toe instead of translating the entire sole.
	var pivot:=Vector3(0,-.165,.36 if pitch>0 else -.16)
	var rolled:=Basis(Vector3.RIGHT,pitch)
	goal+=yaw_only*(pivot-rolled*pivot)*sz
	var offset:=goal-hip_at
	var axis:=offset.normalized()
	var leg_forward:=turn.global_basis.z.slide(axis).normalized()
	if leg_forward.length_squared()<.5: return
	var lateral:=leg_forward.cross(axis).normalized()
	var top:=knee.position.length()*sz
	var bottom:=ankle.position.length()*sz
	var span:=clampf(offset.length(),absf(top-bottom)+.001,top+bottom-.001)
	var along:=(span*span+top*top-bottom*bottom)/(2*span)
	var middle:=hip_at+axis*along+leg_forward*sqrt(maxf(0,top*top-along*along))
	var end:=hip_at+axis*span
	var thigh_global:=_bone_basis(hip_at,middle,lateral)*Basis(Vector3.RIGHT,atan2(knee.position.z,-knee.position.y))
	var shin_global:=_bone_basis(middle,end,lateral)
	var boot_global:=yaw_only*rolled
	thigh.quaternion=thigh.quaternion.slerp((hips.global_basis.orthonormalized().inverse()*thigh_global).get_rotation_quaternion(),weight)
	knee.quaternion=knee.quaternion.slerp((thigh.global_basis.orthonormalized().inverse()*shin_global).get_rotation_quaternion(),weight)
	ankle.quaternion=ankle.quaternion.slerp((knee.global_basis.orthonormalized().inverse()*boot_global).get_rotation_quaternion(),weight)

func _place_hand(i: int, fist_goal: Vector3, sz: float, weight: float, floor_support:=false) -> void:
	var shoulder:=arms[i]
	var elbow:=elbows[i]
	var shoulder_at:=shoulder.global_position
	var towards:=(fist_goal-shoulder_at).normalized()
	if towards.is_zero_approx(): return
	var outward:=turn.global_basis.x.normalized()*(-1.0 if i==0 else 1.0)
	var pole:=(outward*.90-Vector3.UP*.44).slide(towards).normalized()
	if floor_support: pole=(outward*.83+Vector3.UP*.65).slide(towards).normalized()
	if pole.length_squared()<.01: pole=turn.global_basis.z.slide(towards).normalized()
	var upper:=elbow.position.length()*sz
	var lower:=(wrists[i].position.length()+.15)*sz
	var reach:=clampf(shoulder_at.distance_to(fist_goal),absf(upper-lower)+.005,upper+lower-.005)
	var along:=(upper*upper-lower*lower+reach*reach)/(2.0*reach)
	var bend:=shoulder_at+towards*along+pole*sqrt(maxf(0.0,upper*upper-along*along))
	var end:=shoulder_at+towards*reach
	var normal:=towards.cross(pole).normalized()
	if normal.dot(turn.global_basis.x)<0.0: normal=-normal
	var upper_global:=_bone_basis(shoulder_at,bend,normal)
	var lower_global:=_bone_basis(bend,end,normal)
	var upper_local:=chest.global_basis.orthonormalized().inverse()*upper_global
	shoulder.quaternion=shoulder.quaternion.slerp(upper_local.get_rotation_quaternion(),weight)
	var lower_local:=shoulder.global_basis.orthonormalized().inverse()*lower_global
	elbow.quaternion=elbow.quaternion.slerp(lower_local.get_rotation_quaternion(),weight)
	wrists[i].quaternion=wrists[i].quaternion.slerp(Quaternion.IDENTITY,weight)

# The runner leads with an elevated shoulder. Both bones travel in a
# horizontal plane, with the elbow unlocked and the thumb facing forward.
func _level_right_arm(weight:float) -> void:
	var lateral:=turn.global_basis.x.normalized()
	var forward:=turn.global_basis.z.normalized()
	var upper:=_bone_basis(Vector3.ZERO,lateral-forward*.10,Vector3.UP)
	var lower:=_bone_basis(Vector3.ZERO,lateral+forward*.14,Vector3.UP)
	var chest_frame:=chest.global_basis.orthonormalized()
	arms[1].quaternion=arms[1].quaternion.slerp((chest_frame.inverse()*upper).get_rotation_quaternion(),weight)
	var arm_frame:=arms[1].global_basis.orthonormalized()
	elbows[1].quaternion=elbows[1].quaternion.slerp((arm_frame.inverse()*lower).get_rotation_quaternion(),weight)
	wrists[1].quaternion=wrists[1].quaternion.slerp(Quaternion(Vector3.RIGHT,-.04),weight)

func _align_ground_contact(weight: float, sz: float, lift_only: bool) -> void:
	# Follow the current support point as it shifts between hands, knees and heels.
	var floor_y := neck.to_global(Vector3(0,.30,0)).y - .35*sz
	floor_y = minf(floor_y, hips.global_position.y-.30*sz)
	for i in 2:
		floor_y = minf(floor_y, arms[i].global_position.y-.25*sz)
		floor_y = minf(floor_y, wrists[i].global_position.y-.20*sz)
		floor_y = minf(floor_y, knees[i].global_position.y-.19*sz)
		for end_z:float in [-.13,.36]:
			floor_y = minf(floor_y,ankles[i].to_global(Vector3(0,-.165,end_z)).y)
	var correction := global_position.y-floor_y
	pose_root.position.y += (maxf(0.0,correction) if lift_only else correction)*weight

func _remember_support(sz: float) -> void:
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		var place:=wrists[i].to_global(Vector3(0,-.145,.035))
		var base:=turn.to_global(Vector3(side*.58,0,.51)*sz)
		recovery_hands[i]=place.lerp(base,.35)
		recovery_hands[i].y=global_position.y+.14*sz
		var lead:=side==support_side
		recovery_feet[i]=turn.to_global(Vector3(side*.35,0,.40 if lead else -.32)*sz)
		recovery_feet[i].y=global_position.y+.165*sz

func _ground_support(i:int, rising:float, sz:float) -> void:
	var lead:=(-1.0 if i==0 else 1.0)==support_side
	var press:=smoothstep(.005,.20 if lead else .27,rising)*(1.0-smoothstep(.48 if lead else .37,.73 if lead else .58,rising))
	if press>.001: _place_hand(i,recovery_hands[i],sz,press,true)
	var set_sole:=smoothstep(.06 if lead else .14,.29 if lead else .40,rising)
	if set_sole>.001:
		foot_targets[i]=recovery_feet[i]
		sole_angles[i]=0.0
		sole_yaws[i]=turn.global_rotation.y
		_place_leg(i,sz,set_sole)

# The visible ankle follows a chamber, extension and return arc. The other
# sole stays in the normal planted gait; the collision rig reads both bones.
func _selected_surface(f, origin:Vector3, reach:float, fallback:Vector3) -> Vector3:
	var joint:String=f.get_meta("aim_joint","")
	if joint.is_empty(): return fallback
	var target=f.aimed_enemy
	var sample:Dictionary=target.joint_sample(joint)
	if not sample.is_empty():
		var surface:Vector3=sample.center+sample.center.direction_to(origin)*sample.radius
		if surface.distance_to(origin)<=reach: return surface
	return fallback

func _strike_leg(kind:String, t:float, f, sz:float, on_hold:bool) -> void:
	var chamber:=smoothstep(0.0,.19,t)
	var extension:=smoothstep(.18,.34,t)
	var withdraw:=smoothstep(.43,.68,t)
	var weight:=chamber*(1.0-smoothstep(.54,.76,t))
	var rest:=foot_targets[1]
	var yaw:=sole_yaws[1]
	var pitch:=sole_angles[1]
	var goal:=turn.to_global(Vector3(.28,.78,.32)*sz)
	if kind=="stomp":
		var drop:=smoothstep(.23,.39,t)
		var land:=turn.to_global(Vector3(.24,.21,.59)*sz)
		if is_instance_valid(f.slam_target):
			land=f.slam_aim-turn.global_basis.z*.13*sz+Vector3.UP*.13*sz
			land.y=maxf(land.y,global_position.y+.168*sz)
		var chambered:=land+Vector3.UP*.76*sz-turn.global_basis.z*.21*sz
		goal=chambered.lerp(land,drop)
		goal=goal.lerp(rest,smoothstep(.49,.78,t))
		sole_angles[1]=lerpf(.28,-.14,drop)*(1.0-withdraw)
	elif on_hold and f.link_owner.dual_clinch:
		var opponent=f.link_owner.partner if f.link_owner.rider==f else f.link_owner.rider
		var belly:Dictionary=opponent.joint_sample("hips")
		var center:Vector3=belly.get("center",opponent.global_position+Vector3.UP*opponent.size_factor)
		var end:=center+center.direction_to(thighs[1].global_position)*float(belly.get("radius",.3*sz))
		goal=goal.lerp(end,extension).lerp(rest,withdraw)
		sole_angles[1]=lerpf(.1,-.72,extension)*(1.-withdraw)
	elif on_hold:
		# Drive the thigh from the hip. Folding the shin keeps the boot
		# below the knee and leaves the patella as the leading surface.
		var strike:=smoothstep(.10,.28,t)*(1.-smoothstep(.42,.70,t))
		var thigh:=thighs[1]
		var knee:=knees[1]
		var relative:=turn.global_basis.orthonormalized()*Basis(Vector3.RIGHT,-1.69)
		var captive=f.link_owner.partner
		var rig:Node=captive.get_meta("joint_rig",null)
		if not f.link_owner.one_hand() and is_instance_valid(rig):
			var hip_at:=thigh.global_position
			var forward:=turn.global_basis.z.normalized()
			var closest:=1.8*sz
			var aim:=Vector3.ZERO
			for sample in captive.read_joint_pose(rig):
				if sample.part=="arms": continue
				var offset:Vector3=sample.center-hip_at
				if offset.dot(forward)<-.04*sz: continue
				var gap:=offset.length()-float(sample.radius)
				if gap<closest:
					closest=gap
					aim=offset.normalized()
			if not aim.is_zero_approx():
				var lateral:=turn.global_basis.x.slide(aim).normalized()
				if lateral.length_squared()>.5:
					relative=_bone_basis(hip_at,hip_at+aim,lateral)*Basis(Vector3.RIGHT,atan2(knee.position.z,-knee.position.y))
		var local:=hips.global_basis.orthonormalized().inverse()*relative
		thigh.quaternion=thigh.quaternion.slerp(local.get_rotation_quaternion(),strike)
		knee.quaternion=knee.quaternion.slerp(Quaternion(Vector3.RIGHT,2.05),strike)
		ankles[1].rotation.x=lerpf(ankles[1].rotation.x,.45,strike)
		return
	else:
		var sweeping:bool=f.strike_followup or f.low_kick
		var kick_end:=turn.to_global(Vector3(-.14 if sweeping else .22,.54 if sweeping else 1.10,1.33)*sz)
		if is_instance_valid(f.aimed_enemy):
			var other=f.aimed_enemy
			var line:=Vector2(other.position.x-f.position.x,other.position.z-f.position.z)
			if f.facing.dot(line.normalized())>.50:
				kick_end.x=other.global_position.x-f.facing.x*.13*other.size_factor
				kick_end.z=other.global_position.z-f.facing.y*.13*other.size_factor
				kick_end.y=other.global_position.y+minf(.98*sz,other.size_factor*(.48 if sweeping else .96))
				if sweeping:
					# Aim the shin through the near support. A raptor's feet
					# can be well behind its skull and to either side of its hips.
					var origin:=thighs[1].global_position
					var best:=1.84*sz
					var chosen:String=f.get_meta("aim_joint","")
					var rig=other.get_meta("joint_rig",null)
					if is_instance_valid(rig):
						for sample in other.read_joint_pose(rig):
							var id:String=sample.id
							if not (id.ends_with("_shin") or id.ends_with("_foot") or id.ends_with("_ankle") or id.ends_with("_knee")): continue
							var surface:Vector3=sample.center+sample.center.direction_to(origin)*sample.radius
							var reach:=surface.distance_to(origin)
							if reach>1.84*sz: continue
							var score:=reach-(.55*sz if id==chosen else 0.)
							if score>=best: continue
							best=score
							kick_end=surface
				else: kick_end=_selected_surface(f,thighs[1].global_position,1.62*sz,kick_end)
		elif f.has_meta("strike_prop_point"):
			kick_end=f.get_meta("strike_prop_point")
		if sweeping: goal+=turn.global_basis.x*.43*sz*chamber
		goal=goal.lerp(kick_end,extension)
		goal=goal.lerp(turn.to_global(Vector3(.27,.56,.36)*sz),withdraw)
		sole_angles[1]=lerpf(.54,-.26,extension)
	foot_targets[1]=goal
	sole_yaws[1]=turn.global_rotation.y
	_place_leg(1,sz,weight)
	foot_targets[1]=rest
	sole_yaws[1]=yaw
	sole_angles[1]=pitch

func _punch_arm(i:int, t:float, f, sz:float, on_hold:bool) -> void:
	var gather:=smoothstep(0.0,.09,t)
	var release:=smoothstep(.10,.255,t)
	var withdraw:=smoothstep(.29,.51,t)
	var weight:=gather*(1.0-smoothstep(.43,.56,t))
	var shoulder:=arms[i].global_position
	var side:=1. if i==1 else -1.
	var guard:=shoulder + (turn.global_basis.x*.10*side+Vector3.UP*.06+turn.global_basis.z*.22)*sz
	var end:=shoulder + (-turn.global_basis.x*.47*side+Vector3.UP*.23+turn.global_basis.z*1.14)*sz
	if on_hold and is_instance_valid(f.link_owner.partner):
		var victim=f.link_owner.partner if f.link_owner.rider==f else f.link_owner.rider
		var face=victim.get_meta("joint_rig",null)
		if is_instance_valid(face):
			end=face.temple_point(turn.global_basis.x,global_position-victim.global_position)
	elif is_instance_valid(f.aimed_enemy):
		var victim=f.aimed_enemy
		var surface=victim.get_meta("joint_rig",null)
		var line:=Vector2(victim.position.x-f.position.x,victim.position.z-f.position.z)
		if is_instance_valid(surface) and f.facing.dot(line.normalized())>.50:
			end=surface.grip_point(Vector3.ZERO,global_position-victim.global_position) if i==1 else surface.temple_point(turn.global_basis.x*side,global_position-victim.global_position)
			end=_selected_surface(f,shoulder,1.48*sz,end)
	elif f.has_meta("strike_prop_point"):
		end=f.get_meta("strike_prop_point")
	var goal:=guard.lerp(end,release).lerp(guard,withdraw)
	if i==0: goal+=turn.global_basis.x*side*.52*sz*sin(release*PI)
	_place_hand(i,goal,sz,weight)

func mouth_point() -> Vector3:
	return neck.to_global(Vector3(0,.17,.31))

func apply_carry_pose(f) -> void:
	turn.rotation.y=atan2(f.facing.x,f.facing.y)
	# Rotate around the trunk. The constraint then locates the whole body
	# from its captured ankle/wrist, even when the feet are above the head.
	pose_root.rotation.x=f.carry_pitch
	var center:=Vector3.UP*(1.22*float(f.size_factor))
	pose_root.position=Vector3.UP*(f.jump_height+f.launch_lift+f.mount_lift)+center-center.rotated(Vector3.RIGHT,f.carry_pitch)

func seat_carry_hand(index:int,point:Vector3, size_factor:float) -> void:
	_place_hand(index,point,size_factor,1.)

func seat_falling_hands(joint:Dictionary,f,height_adjustment:=0.) -> void:
	if joint.is_empty(): return
	pose_root.position.y+=height_adjustment
	for i in 2:
		var spread:=turn.global_basis.x*(1. if i==1 else -1.)
		var near_hand:Vector3=joint.center.direction_to(arms[i].global_position)
		var goal:Vector3=joint.center+(near_hand+.65*spread).normalized()*float(joint.radius)
		_place_hand(i,goal,f.size_factor,1.)

func seat_spin_hands(joint:Dictionary,f) -> void:
	if joint.is_empty(): return
	var sz:float=f.size_factor
	if str(joint.id).begins_with("tail_"):
		seat_tail_hands(joint,f)
	else:
		seat_falling_hands(joint,f)
	# Use the final constrained pose for the first frame after letting go.
	for i in 2:
		throw_hand_offsets[i]=(wrists[i].to_global(Vector3(0,-.145,.035))-global_position)/sz
		carry_shoulder_pose[i]=arms[i].quaternion
		carry_elbow_pose[i]=elbows[i].quaternion
		carry_wrist_pose[i]=wrists[i].quaternion

func seat_tail_hands(joint:Dictionary, f) -> void:
	if joint.is_empty(): return
	# The grip follows the length of the segment, even when a thin tip is
	# too narrow for the two palms to sit side by side on its cross-section.
	var along:Vector3=joint.get("tangent",turn.global_basis.z.normalized())
	var radius:float=joint.radius
	var spacing:=minf(.15*float(f.size_factor),.17*float(f.link_owner.partner.size_factor))
	var middle:Vector3=joint.center-along*(spacing*.7 if joint.id=="tail_tip" else 0.)
	for i in (1 if f.state=="pound" else 2):
		var side:=1. if i==1 else -1.
		var center:=middle+along*side*spacing
		var normal:=center.direction_to(arms[i].global_position).slide(along).normalized()
		if normal.is_zero_approx(): normal=Vector3.UP
		_place_hand(i,center+normal*(radius+.045*f.size_factor),f.size_factor,1.)

func sync(dt: float, f) -> void:
	_escape_flash(f.grace)
	if not was_setup: return
	clock+=dt
	var facing: Vector2=f.facing
	var state: String=f.state
	var sz: float=f.size_factor
	var vel: float=f.move_speed
	var tilt: Vector2=f.lean
	var right := Vector2(facing.y,-facing.x)
	var run := clampf(vel/5.9,0,1)
	var forward_lean := tilt.dot(facing)
	var side_lean := tilt.dot(right)
	# Fighting for balance: arms windmill and the hips shuffle under a lean.
	var struggle_target:=smoothstep(.10,.42,tilt.length())
	if state=="stagger": struggle_target=maxf(struggle_target,.8)
	if state in ["down","rise","out","held","holding","launched","caught","mounted","mount","pound","throwing"]: struggle_target=0.
	balance_struggle=lerpf(balance_struggle,struggle_target,1.0-exp(-dt*9.0))
	var blend := 1.0-exp(-dt*12.0) if initialized_pose else 1.0
	var down := state in ["down","rise","dead","out","ko"]
	var jump := state=="jump"
	var slide := state=="slide"
	var braking := state=="brake"
	var pound := state=="pound"
	var clash := state=="clash"
	var stagger := state=="stagger"
	var recover := state=="recover"
	var defending: float = f.brace_amount
	var act_time: float = f.action_time
	var grip_skin:Dictionary={}
	if state=="grab" and is_instance_valid(f.grab_target):
		var reach_point:Vector3=f.grip_reach_point()
		if f.grab_target.stun_left>0. and f.brace_amount<.35:
			reach_point.y+=.9*sz
		grip_skin=f.grip_joint_toward(f.grab_target,reach_point)
	var eating:float=f.swallow_time
	var open_jaw:=smoothstep(.06,.38,eating)*(1.-smoothstep(.49,.61,eating))
	var gulp_pulse:=smoothstep(.51,.62,eating)*(1.-smoothstep(.66,.86,eating))
	var impact: float = exp(-f.impact_age*9)*smoothstep(0.0,.048,f.impact_age)
	var hit_dir: Vector2 = f.impact_dir
	var shove := state=="shove"
	var ready_push:float=f.push_windup if f.get("push_windup")!=null and state in ["idle","run","brace","brake"] else 0.0
	var grab := state=="grab"
	var counterholding:bool=state=="held" and is_instance_valid(f.link_owner) and f.link_owner.dual_clinch
	var holding := state=="holding" or counterholding
	var held := state=="held" and not counterholding
	var action:String=f.held_strike if holding and f.get("held_strike")!=null else state
	var attack_time:float=f.held_strike_time if holding and not action.is_empty() and action!="holding" else act_time
	var punching:=action=="punch"
	var kicking:=action=="kick"
	var stomping:=action=="stomp"
	var line_target:=smoothstep(.015,.16,act_time) if state=="clothesline" else 0.0
	line_pose=move_toward(line_pose,line_target,dt*(11.0 if line_target>line_pose else 7.0))
	var stunned:bool=f.get("stun_left")!=null and f.stun_left>0.0
	stun_pose=move_toward(stun_pose,1.0 if stunned and not down and state!="launched" else 0.0,dt*8.0)
	var swinging:=0.0
	var strain_target:=0.0
	if (holding or held) and is_instance_valid(f.link_owner):
		swinging=clampf(float(f.link_owner.swing_speed)/2.8,-1.0,1.0)
		strain_target=clampf(float(f.link_owner.grip_strain),0.0,1.0)
	grip_load=lerpf(grip_load,swinging,1.0-exp(-dt*12.0))
	grip_effort=lerpf(grip_effort,strain_target,1.0-exp(-dt*10.0))
	if state=="recover" and last_state in ["holding","held"]: grip_release=1.0
	else: grip_release=move_toward(grip_release,0.0,dt*2.7)
	var throwing := state=="throwing"
	var caught := state=="caught"
	var launched := state=="launched"
	var mounting := state=="mount"
	var riding:bool = state=="mounted" or (pound and f.mount_lift>.005)
	var aboard:bool=is_instance_valid(f.link_owner) and f.link_owner.connection in ["ride","mount"] and f.link_owner.rider==f
	var pinning_dino:bool=aboard and f.link_owner.connection=="mount" and f.link_owner.partner.get_meta("dinosaur",false)
	var tail_grip:bool=aboard and f.link_owner.connection=="ride" and f.link_owner.ride_part=="tail"
	var tail_stance:bool=tail_grip and f.link_owner.tail_planted
	var tail_effort:float=f.link_owner.tail_pull.length() if tail_grip else 0.
	if tail_stance: riding=false
	var seat_lean:=Vector2.ZERO
	var cling_joint:Dictionary={}
	if aboard:
		var shift:Vector2=f.link_owner.rider_lean
		seat_lean=Vector2(shift.dot(right),shift.dot(facing)).limit_length(1.16)
		if f.link_owner.connection=="ride":
			cling_joint=f.link_owner.ride_contact_joint()
	var rolling:bool=launched and f.buck_roll_duration>0. and not f.buck_roll_dir.is_zero_approx()
	var roll_phase:=0.
	var roll_side:=0.
	var feet_grounded:=not (jump or slide or down or caught or launched or mounting or riding)
	if state=="held" and f.link_owner!=null and (f.link_owner.one_hand() or f.link_owner.spin_active): feet_grounded=false
	var carried:Node3D=f.get_meta("carried_prop") if f.has_meta("carried_prop") else null
	var prop_load:=0.
	var prop_bearing:=Vector2.ZERO
	var braced_swing:bool=is_instance_valid(carried) and f.get_meta("prop_braced",false) and feet_grounded and eating<0.
	var front_carry:bool=is_instance_valid(carried) and not braced_swing and eating<0. and feet_grounded
	var spinning:bool=holding and not counterholding and is_instance_valid(f.link_owner) and f.link_owner.spin_active
	var spin_rate:float=f.link_owner.spin_rate if spinning else 0.
	var spin_load:=0.
	if spinning:
		spin_load=clampf(float(f.link_owner.partner.mass)/maxf(1.,f.mass),0.,1.)
		last_prop_load=lerpf(.65,1.,spin_load)
	var facing_yaw:=atan2(facing.x,facing.y)
	if is_instance_valid(carried):
		var weight:=float(carried.get_meta("structure_mass",preload("res://scripts/battlefield.gd").ROCK_MASS))
		prop_load=smoothstep(.035,.31,weight/maxf(.01,f.mass))
		last_prop_load=prop_load
		prop_bearing=f.planar_position().direction_to(Vector2(carried.global_position.x,carried.global_position.z))
	var winding:=0.
	var prop_rate:=0.
	if braced_swing and not last_prop_axis.is_zero_approx() and not prop_bearing.is_zero_approx():
		prop_rate=-last_prop_axis.angle_to(prop_bearing)/maxf(.0001,dt)
		winding=clampf(prop_rate/5.0,-1.,1.)
	prop_winding=lerpf(prop_winding,winding,1.-exp(-dt*10.))
	last_prop_axis=prop_bearing if braced_swing else Vector2.ZERO
	var throw_age:float=f.prop_throw_age
	var throw_duration:=lerpf(.44,.62,last_prop_load)
	var following:bool=throw_age>=0. and throw_age<throw_duration and not is_instance_valid(carried) \
		and not f.prop_throw_dir.is_zero_approx() and feet_grounded and not stunned \
		and state in ["idle","run","brake","brace","recover"]
	var follow:=1.-smoothstep(.13,throw_duration,throw_age) if following else 0.
	var extension:=smoothstep(0.,lerpf(.15,.22,last_prop_load),throw_age) if following else 0.
	var throw_dir:Vector2=f.prop_throw_dir if following else Vector2.ZERO
	var throw_power:float=f.prop_throw_power if following else 0.
	if braced_swing and not prop_bearing.is_zero_approx():
		# A one-handed swing leads from the left shoulder; a heavier load
		# sits between both palms. Let the feet replant beneath that rotation.
		var toward_prop:=atan2(prop_bearing.x,prop_bearing.y)+lerpf(.48,0.,prop_load)
		facing_yaw=lerp_angle(turn.rotation.y,toward_prop+prop_rate*.035,1.-exp(-dt*24.))
	elif following:
		var throw_yaw:=atan2(throw_dir.x,throw_dir.y)
		var through:=lerp_angle(facing_yaw,throw_yaw,follow)
		var pivot_speed:=lerpf(2.,11.,smoothstep(0.,.16,throw_age))*(1.-.23*last_prop_load)
		facing_yaw=rotate_toward(turn.rotation.y,through,dt*pivot_speed)
	elif prop_pivoting and not spinning:
		facing_yaw=lerp_angle(turn.rotation.y,facing_yaw,1.-exp(-dt*12.))
	pose_root.scale=Vector3.ONE*sz
	apply_carry_pose(f)
	turn.rotation.y=facing_yaw
	if braced_swing or tail_stance or following or spinning:
		_pivot_with_prop(dt,sz,tail_effort if tail_stance else last_prop_load,prop_rate if braced_swing else spin_rate)
	elif braking or (feet_grounded and held and absf(grip_load)>.22):
		_skid_feet(f, sz)
	elif feet_grounded:
		_advance_feet(dt,f,.275+defending*.105+grip_effort*.13,sz)
	else:
		gait_valid=false
		was_support=false
		load_drop=0.0
		landed_this_frame=-1
	prop_pivoting=tail_stance or braced_swing or following or spinning or (prop_pivoting and absf(angle_difference(facing_yaw,atan2(facing.x,facing.y)))>.025)
	var phase_now: float = TAU*stride_clock
	var step := sin(phase_now)
	var load := cos(phase_now)
	var drive: float=clampf(stride_speed/5.9,0,1)*(1.0-defending*.65)
	if not feet_grounded or clash or stagger or shove or grab or throwing or held or holding or braking: drive=0
	var stride:=cos(phase_now-.08)*sqrt(drive)
	var breath:=sin(clock*2.05+breath_offset)
	var walking:=smoothstep(.02,.4,drive)*(1.0-charge_pose)
	var hip_height:=1.235-.13*drive-.12*load_drop+.014*breath*(1.0-drive)+.027*cos(phase_now*2.0-.65)*walking
	var hip_forward:=0.0
	var bend:=.065+drive*.30+forward_lean*.50+.020*breath*(1.0-drive)
	var spread_roll:float=-side_lean*.62
	var torso_yaw:=step*sqrt(drive)*.20
	var hip_twist:float=-stride*.15
	var sway:float=.108*support_mix*sqrt(drive)-side_lean*.14*balance_struggle
	var charged_target:=1.0 if f.shoulder_charged and state=="run" and not front_carry else 0.0
	charge_pose=move_toward(charge_pose,charged_target,dt*(5.5 if charged_target>0 else 12.0))
	var lead:float=f.lead_shoulder_sign
	torso_yaw=lerpf(torso_yaw-.13*drive,-lead*.77+.045*step,charge_pose)
	hip_height-=charge_pose*.11
	bend+=charge_pose*.26
	spread_roll-=lead*charge_pose*.22
	hip_height-=defending*.61
	bend+=defending*1.05
	hip_forward-=defending*.21
	if braking:
		var skid_load := clampf(vel / 5.0, 0.0, 1.0)
		hip_height -= .20 * skid_load
		hip_forward -= .16 * skid_load
		bend -= .47 * skid_load
	if clash:
		hip_height=1.10+.027*sin(clock*10)
		bend=.60+f.clash_meter*.09
		torso_yaw=.065*sin(clock*9)
	if stagger:
		hip_height=1.045-.12*load_drop
		bend=forward_lean*.68
		spread_roll=-side_lean*.67
		sway=side_lean*.20
	if recover:
		hip_height=1.03+.28*clampf(act_time/.5,0,1)
		bend=.56-act_time*.63
	if pound:
		var strike:=smoothstep(.20,.35,act_time)*(1-smoothstep(.37,.67,act_time))
		hip_height=.99-strike*.22
		bend=.35+strike*.79
		torso_yaw=.24-strike*.48
	var push_coil:=smoothstep(0,.14,act_time)*(1-smoothstep(.14,.23,act_time))
	var push_reach:float=f.shove_extension(act_time)
	var grab_open:float=f.grab_extension(act_time)
	var throw_turn:=smoothstep(.075,.39,act_time)
	var jump_turn:=0.0
	var dive:float=f.dive_extension(act_time) if jump else 0.0
	var tackle:=smoothstep(0.0,.16,act_time) if slide else 0.0
	var rising:float=f.recovery_fraction()
	var getting_up:=state=="rise"
	var starting_fall:=down and (last_state not in ["down","rise","dead","out","ko"] or state=="down" and last_state=="rise")
	if starting_fall:
		var world_fall:Vector2=f.fall_dir
		fall_local=Vector2(world_fall.dot(right),world_fall.dot(facing)).normalized()
		if fall_local.is_zero_approx(): fall_local=Vector2(0,1)
		fall_entry=hips.quaternion
		fall_entry_height=hips.position.y
		fall_entry_offset=Vector2(hips.position.x,hips.position.z)
		support_side=signf(fall_local.x) if absf(fall_local.x)>.24 else (-1.0 if planted[0] else 1.0)
		fall_seconds=clampf(.53-.026*f.recoil.length(),.31,.53)
		if last_state=="launched": fall_seconds*=.69
	if getting_up and last_state!="rise": _remember_support(sz)
	var falling_phase:=clampf(act_time/fall_seconds,0.0,1.0) if down and not getting_up else 1.0
	var fall_axis:=Vector3(fall_local.y,0,-fall_local.x).normalized()
	var body_fall:=Quaternion.IDENTITY
	var kneel:=sin(PI*smoothstep(.16,.94,rising))
	var push_off:=sin(PI*smoothstep(.03,.61,rising))
	var reaction:float=f.contact_strength*smoothstep(.0,.043,f.contact_age)*exp(-f.contact_age*7.0)
	var joint:String=f.contact_joint
	var local_blow:Vector3=turn.global_basis.inverse()*f.contact_direction
	if down and f.landing_style=="dive": dive=1.0-smoothstep(.18,.90,rising)
	if down and f.landing_style=="slide": tackle=1.0-smoothstep(.12,.92,rising)
	if jump:
		hip_height=lerpf(1.23,.79,dive)
		hip_forward=-.48*dive
		jump_turn=1.38*dive
		bend=.12*dive
	if slide:
		hip_height=lerpf(1.23,.37,tackle)
		jump_turn=-.90*tackle
		bend=.08*tackle
		hip_forward=.12*tackle
	var hammer:=smoothstep(.18,.294,act_time)*(1-smoothstep(.36,.62,act_time)) if pound else 0.0
	if shove:
		hip_height=1.20-push_coil*.18-push_reach*.08
		bend=.07-push_coil*.16+push_reach*.53
		hip_forward+=.15*push_reach
	if grab:
		hip_height=1.22-grab_open*.14
		bend=.11+grab_open*.48
		hip_forward+=grab_open*.14
		if is_instance_valid(f.grab_target):
			var lower_target:=clampf(1.0-f.grab_target.size_factor/sz,0.0,.60)
			if not grip_skin.is_empty(): lower_target=maxf(lower_target,clampf((1.6*sz+global_position.y-float(grip_skin.center.y))/sz,0.,1.))
			hip_height-=lower_target*.72*grab_open
			bend+=lower_target*.56*grab_open
	if holding or held:
		var strain:=sin(act_time*(6.7+grip_effort*4.0))*(.017+grip_effort*.040)
		hip_height=1.01+strain-.08*absf(grip_load)
		hip_height-=grip_effort*(.09 if holding else .19)
		hip_forward=.12-grip_effort*.13 if holding else -.10-grip_effort*.12
		bend=(.41+grip_effort*.23 if holding else -.17-grip_effort*.28)+strain+absf(grip_load)*(.09 if holding else -.13)
		torso_yaw=.04*sin(act_time*4)+grip_load*(.40 if holding else -.43)
		hip_twist=-grip_load*.18
		spread_roll=grip_load*(.21 if holding else -.32)
		sway=grip_load*(-.095 if holding else .15)
		if holding and not counterholding and f.link_owner.grip_part in ["tail","arms","legs"] and not f.link_owner.grip_joint.is_empty():
			var anchor:Dictionary=f.link_owner.partner.joint_sample(f.link_owner.grip_joint)
			if not anchor.is_empty():
				var low:=clampf((1.52*sz+global_position.y-float(anchor.center.y))/sz,0.,1.)
				hip_height-=.52*low
				bend+=.48*low
		if holding and kicking and not f.link_owner.dual_clinch and not f.link_owner.one_hand():
			var thrust:=smoothstep(.09,.25,attack_time)*(1.-smoothstep(.40,.61,attack_time))
			hip_height+=.10*thrust
			hip_forward+=.09*thrust
		if is_instance_valid(f.link_owner) and f.link_owner.get("head_grip")==true:
			if held:
				bend=.43+grip_effort*.11
				hip_height=.93
				hip_forward=-.12
			else:
				bend=.11+grip_effort*.11
				hip_height=1.18
				hip_forward=-.04
	if stun_pose>.001 and not down:
		var wobble:=sin(clock*4.5+breath_offset)*stun_pose
		hip_height-=.11*stun_pose
		bend+=.16*stun_pose
		spread_roll+=wobble*.09
		sway+=wobble*.028
	var dizzy:float=f.dizzy_amount
	if dizzy>.01 and not down:
		# Dazed: the body reels in slow circles under a head shaking side to side.
		spread_roll+=sin(clock*2.6)*.14*dizzy
		sway+=sin(clock*2.6)*.05*dizzy
		bend+=(.12+.05*cos(clock*2.6))*dizzy
	if punching:
		var draw:=smoothstep(0,.09,attack_time)*(1.-smoothstep(.10,.255,attack_time))
		var cross:=smoothstep(.10,.255,attack_time)*(1.-smoothstep(.29,.52,attack_time))
		var hand_side:float=-1. if f.strike_followup and not holding else 1.
		torso_yaw+=(.35*draw-.59*cross)*hand_side
		hip_twist+=(.14*draw-.17*cross)*hand_side
		hip_forward+=.13*cross
		bend+=.21*cross
		if not holding and is_instance_valid(f.aimed_enemy):
			var lower_target:float=clampf(1.-f.aimed_enemy.size_factor/sz,0.,.8)
			hip_height-=lower_target*.72*cross
			bend+=lower_target*.82*cross
		elif not holding and f.has_meta("strike_prop_point"):
			var point:Vector3=f.get_meta("strike_prop_point")
			var dip:=1.-smoothstep(.30,1.9,(point.y-global_position.y)/sz)
			hip_height-=.67*dip*cross
			bend+=.90*dip*cross
	if kicking or stomping:
		var load_leg:=smoothstep(0,.15,attack_time)*(1.-smoothstep(.48,.73,attack_time))
		sway-=.15*load_leg
		hip_height-=.07*load_leg
		hip_forward+=load_leg*(.12 if stomping else .15)
		if kicking and holding:
			var knee_drive:=smoothstep(.11,.28,attack_time)*(1.-smoothstep(.42,.67,attack_time))
			hip_forward+=knee_drive*.48
		spread_roll+=.16*load_leg
		torso_yaw-=.28*load_leg
		bend+=load_leg*(.23 if stomping else -.24)
	if line_pose>.001:
		torso_yaw-=line_pose*.17
		spread_roll+=line_pose*.33
		bend=lerpf(bend,.15+.09*drive,line_pose)
		hip_height+=(.16+.095*drive)*line_pose
	if ready_push>.0:
		hip_height-=.07*ready_push
		hip_forward-=.04*ready_push
		bend-=.07*ready_push
	if throwing:
		hip_height=1.07-.15*sin(throw_turn*PI)
		torso_yaw=-.23+throw_turn*1.06
		bend=.26+sin(throw_turn*PI)*.38
	if caught:
		jump_turn=-.35-throw_turn*.87
		bend=.36-throw_turn*.60
		spread_roll=-.23-throw_turn*.37
	if rolling:
		if last_state!="launched": roll_entry=hips.quaternion
		roll_phase=clampf(act_time/f.buck_roll_duration,0.,1.)
		roll_side=f.buck_roll_dir.dot(right)
		var roll_axis:=Vector3(f.buck_roll_dir.dot(facing),0,-roll_side).normalized()
		body_fall=roll_entry.slerp(Quaternion(roll_axis,1.30),smoothstep(0.,1.,roll_phase))
		hip_height=lerpf(.83,.56,roll_phase)
		bend=.29+.27*sin(roll_phase*PI)
		spread_roll=0.
	elif launched:
		var fling:Vector2=f.recoil.normalized()
		if fling.is_zero_approx(): fling=f.impact_dir
		var arc:=clampf(f.launch_lift/maxf(sz,.1),0,1)
		jump_turn=fling.dot(facing)*(.30+.66*arc)
		spread_roll=-fling.dot(right)*(.50+.50*arc)
		bend=jump_turn*.47
	if mounting or riding:
		var settle:=smoothstep(0,.3,act_time) if mounting else 1.0
		hip_height=lerpf(1.06,.82,settle)
		if not pound: bend=lerpf(.80,.31,settle)
	if pound:
		hip_height=(.83 if riding else .95)-hammer*.32
		# Keep the crown behind the knuckles as planted arms take the impact.
		bend=.35+hammer*.87
	if pinning_dino:
		# Keep the pelvis on the ribs. The blow comes from the shoulders and
		# spine, so repeated blows don't look like hops off the animal.
		var seated_height:=.64
		if mounting:
			var contact:=smoothstep(.22,1.,act_time/maxf(.01,f.link_owner.mount_duration))
			hip_height=lerpf(hip_height,seated_height,contact)
		else:
			hip_height=seated_height-hammer*.035
	var prone_landing:bool=f.landing_style in ["dive","slide"]
	if down and prone_landing:
		# Remain in the landed orientation. First plant the hands or seat,
		# then tuck the knees and drive the pelvis up over the planted feet.
		fall_blend=0.0
		var stand_lift:=smoothstep(.34,1.0,rising)
		var ground_time:=smoothstep(0,.14,act_time) if state=="down" and f.landing_style=="dive" else 1.0
		var floor_height:=lerpf(.70,.38,ground_time) if f.landing_style=="dive" else .43
		hip_height=lerpf(floor_height,1.23,stand_lift)
		hip_forward=-.48*dive
		jump_turn=1.51*dive-.90*tackle
		bend=.09*dive+.31*sin(rising*PI)
		sway=0.0
		hip_twist=0.0
		torso_yaw=0.0
		spread_roll=0.0
		if getting_up:
			# Gather onto one knee before raising the hips over the forward foot.
			var side_roll:=sin(PI*smoothstep(.01,.65,rising))
			bend+=kneel*.36
			spread_roll+=support_side*.21*side_roll
			torso_yaw-=support_side*.27*side_roll
			sway-=support_side*.16*kneel
			hip_forward+=.10*kneel
	elif down:
		# A support leg folds first. The pelvis drops while the spine and arms
		# still carry their previous motion; the second side settles later.
		fall_blend=smoothstep(.05,1.0,falling_phase)
		var drop:=smoothstep(.13,.94,falling_phase)
		var spring:=sin(PI*smoothstep(.72,1.0,falling_phase))
		var grounded:=Quaternion(fall_axis,1.48)
		body_fall=fall_entry.slerp(grounded,fall_blend)
		hip_height=lerpf(fall_entry_height,.40,drop)-.075*spring
		sway=lerpf(fall_entry_offset.x,fall_local.x*.33,drop)
		hip_forward=lerpf(fall_entry_offset.y,fall_local.y*.31,drop)
		bend=.10+.24*sin(falling_phase*PI)*fall_local.y+.035*breath*fall_blend
		torso_yaw=-support_side*(.12*drop+.18*sin(PI*falling_phase))
		hip_twist=0.0
		spread_roll=support_side*.13*sin(PI*falling_phase)
		if getting_up:
			# Back and side landings roll towards the supporting forearm;
			# the trunk comes over the knees before the hips straighten.
			var to_knees:=smoothstep(.01,.60,rising)
			var stand:=smoothstep(.47,1.0,rising)
			var side_kneel:=Quaternion(Vector3.FORWARD,support_side*.30)*Quaternion(Vector3.RIGHT,.58)
			body_fall=grounded.slerp(side_kneel,to_knees).slerp(Quaternion.IDENTITY,stand)
			hip_height=.40+.35*smoothstep(.16,.62,rising)+.48*stand
			sway=fall_local.x*.33*(1.0-to_knees)-support_side*.16*kneel
			hip_forward=fall_local.y*.31*(1.0-to_knees)+.10*kneel
			bend=.11+.35*kneel
			torso_yaw=-support_side*(.12*(1-to_knees)+.25*push_off)
			spread_roll=support_side*.13*push_off
	else:
		fall_blend=move_toward(fall_blend,0,dt*3.0)
	if f.link_owner!=null and f.link_owner.connection in ["mount","ride"]:
		var heave:Vector2=f.link_owner.buck_pose
		var side_shift:=heave.dot(right)
		var forward_shift:=heave.dot(facing)
		if f.link_owner.partner==f:
			hip_twist+=side_shift*.36
			spread_roll+=side_shift*.45
			torso_yaw-=side_shift*.55
			bend+=forward_shift*.38
			hip_height+=heave.length()*.09
			hip_forward+=forward_shift*.12
		elif tail_stance and not cling_joint.is_empty():
			var low:=clampf((1.65*sz+global_position.y-float(cling_joint.center.y))/sz,0.,1.)
			var weight:=clampf(.20+.8*tail_effort,0.,1.)
			hip_height=1.06-.40*low-.10*weight
			hip_forward=-.08-.12*weight
			bend=.16+.65*low-.29*weight
			sway+=seat_lean.x*.08
			spread_roll-=seat_lean.x*.31
			torso_yaw=.08+.12*f.link_owner.tail_pull.dot(right)
		else:
			# The seat slips with the impulse. The hand on the loaded side
			# braces while the hips and rib cage continue travelling over it.
			sway+=seat_lean.x*.22
			hip_forward+=seat_lean.y*.20
			hip_height-=seat_lean.length()*.13
			spread_roll-=seat_lean.x*.86
			jump_turn+=seat_lean.y*.39
			bend+=seat_lean.y*.38
			if not cling_joint.is_empty():
				hip_height-=.24*(1.-hammer)
				hip_forward-=.13*(1.-hammer)
				bend+=.59*(1.-hammer)
	if spinning:
		var speed_weight:=smoothstep(.2,4.2,absf(spin_rate))
		var outward_load:=(.30+.70*speed_weight)*(.50+.50*spin_load)
		hip_forward-=.20*outward_load
		hip_height-=.10*outward_load
		bend-=.38*outward_load
		hip_twist+=signf(spin_rate)*.18*speed_weight
		if prop_step>=0: sway+=(-1. if prop_step==1 else 1.)*.065*outward_load
	if is_instance_valid(carried) and eating<0. and feet_grounded:
		var relative:=turn.global_basis.inverse()*Vector3(prop_bearing.x,0,prop_bearing.y)
		var effort:=(.37+.63*prop_load)*(1. if braced_swing else .60)
		hip_height-=.26*effort
		bend+=.20*effort
		sway-=relative.x*.14*effort
		hip_forward-=relative.z*.16*effort
		torso_yaw+=relative.x*(.50+.21*effort)
		spread_roll+=relative.x*.23*effort
		# Load the trailing hip before the release; turning palms still
		# follow the mass along its measured arc.
		torso_yaw+=prop_winding*.23
		hip_twist-=prop_winding*.13
		hip_height-=absf(prop_winding)*(.055+.055*prop_load)
		sway-=prop_winding*(.035+.052*prop_load)
	if following:
		var into_throw:=Vector3(throw_dir.x,0,throw_dir.y)
		var local_throw:=turn.global_basis.inverse()*into_throw
		var push:=follow*(.3+.7*throw_power)
		hip_height+=lerpf(-.15,.045,extension)*push
		hip_forward+=local_throw.z*extension*.21*push
		sway+=local_throw.x*extension*.23*push
		spread_roll-=local_throw.x*.48*push
		bend+=local_throw.z*.43*push
		torso_yaw+=local_throw.x*.67*push
		hip_twist+=local_throw.x*.23*push
	var thrash:float=f.thrash_amount
	if thrash>.01:
		# Thrashing: the whole torso wrenches side to side and doubles over.
		var wrench:=sin(clock*13.)
		torso_yaw+=wrench*.95*thrash
		hip_twist-=wrench*.35*thrash
		spread_roll+=sin(clock*13.+1.1)*.55*thrash
		bend+=(.18+.22*sin(clock*6.5))*thrash
		sway+=wrench*.10*thrash
		hip_height-=.06*thrash
	if holding and action=="head":
		# Headbutt: rock the head back, then drive the forehead through the haul.
		var wind:=smoothstep(0.,.16,attack_time)*(1.-smoothstep(.16,.28,attack_time))
		var snap:=smoothstep(.18,.30,attack_time)*(1.-smoothstep(.46,.78,attack_time))
		bend+=-.32*wind+.70*snap
		hip_forward+=.12*snap-.05*wind
	var body_roll:=spread_roll*.35+support_mix*.060*walking
	hips.quaternion=body_fall*Quaternion.from_euler(Vector3(jump_turn,hip_twist,body_roll))
	var upper_blend:=1.0-exp(-dt*42.0) if pound or shove or grab or holding or held or jump or slide or down or punching or kicking or stomping or line_pose>.01 or defending>.001 or last_state=="brace" else blend
	if down and not getting_up and not prone_landing and falling_phase<1.0:
		# Toppling over: the limbs keep their flailing motion and only gradually
		# reach for the ground, instead of snapping into the landing pose.
		upper_blend=1.0-exp(-dt*lerpf(8.0,42.0,smoothstep(.15,1.0,falling_phase)))
	hips.position=hips.position.lerp(Vector3(sway,hip_height,hip_forward+hammer*.10),upper_blend)
	torso_yaw+=f.contact_twist*reaction*.44
	chest.rotation=chest.rotation.lerp(Vector3(bend+impact*hit_dir.dot(facing)*.28,torso_yaw,spread_roll*.65-impact*hit_dir.dot(right)*.2),upper_blend)
	if is_instance_valid(carried) or spinning:
		carry_hip_pose=hips.quaternion
		carry_hip_position=hips.position
		carry_chest_pose=chest.quaternion
	elif following and throw_age<.10:
		# Carry the final wind-up into the hand opening. A heavy two-hand
		# grip can end with the pelvis and shoulder line facing opposite ways.
		var opening:=smoothstep(0.,.10,throw_age)
		hips.quaternion=carry_hip_pose.slerp(hips.quaternion,opening)
		hips.position=carry_hip_position.lerp(hips.position,opening)
		chest.quaternion=carry_chest_pose.slerp(chest.quaternion,opening)
	var neck_pitch:float = -bend*(.49-.37*defending)-dive*.46+tackle*.20
	neck_pitch+=.16*smoothstep(0.,.1,eating)*(1.-smoothstep(.12,.30,eating))-.39*open_jaw-.12*gulp_pulse
	if down: neck_pitch+=-.27*fall_local.y*sin(PI*falling_phase)+.18*push_off
	var neck_target:=Vector3(neck_pitch+impact*hit_dir.dot(facing)*.22,-torso_yaw*(.53+charge_pose*.24),spread_roll*-.23)
	if stun_pose>.001 and not down:
		neck_target+=Vector3(.19+.07*sin(clock*3.8),.12*sin(clock*4.5),.11*cos(clock*3.8))*stun_pose
	if f.dizzy_amount>.01 and not down:
		neck_target+=Vector3(.10+.06*sin(clock*3.1),sin(clock*7.5)*.85,sin(clock*7.5+.7)*.22)*f.dizzy_amount
	if joint=="head": neck_target+=Vector3(local_blow.z*.53+local_blow.y*.21,f.contact_twist*.48,-local_blow.x*.53)*reaction
	neck.rotation=neck.rotation.lerp(neck_target,blend)
	jaw.rotation.x=.80*open_jaw
	mouth_gap.visible=open_jaw>.025
	mouth_gap.scale.y=maxf(.05,open_jaw)
	throat.scale=Vector3(1.+.31*gulp_pulse,1.+.44*gulp_pulse,1.+.70*gulp_pulse)
	gulp_ring.visible=gulp_pulse>.02
	if gulp_ring.visible:
		var passage:=smoothstep(.51,.85,eating)
		gulp_ring.scale=Vector3.ONE*lerpf(.58,1.34,passage)
		gulp_ring.position.y=lerpf(.16,-.18,passage)
		gulp_ring.material_override.albedo_color=Color(1.,.83,.48,gulp_pulse*.82)
	skirt_tag.rotation.x=lerpf(skirt_tag.rotation.x,-.10+drive*.30+stride*.21,blend)
	for i in 2:
		var side:float=-1 if i==0 else 1
		var swing:=stride*side
		var leg:=swing*.66
		var shin:=.12+maxf(0,-swing)*.92
		var heel:=clampf(-leg-shin,-.87,.46)
		var shoulder:float=-.22-swing*.61+.022*breath
		var elbow:float=-.60-.24*drive-maxf(0,cos(phase_now-.40)*side)*sqrt(drive)*.35-.026*breath
		var abduction:=side*.10
		var leg_spread:=side*.04
		var palm:float=sin(phase_now-.58)*side*walking*.18
		var loaded_limb:=joint.begins_with("left_" if i==0 else "right_")
		var limb_hit:=reaction if loaded_limb else 0.0
		var leg_hit:=0.0
		if shove:
			shoulder=-.31+push_coil*.33-push_reach*1.43
			elbow=-.58-push_coil*.82+push_reach*.44
			abduction=side*(.15+push_coil*.35-push_reach*.42)
			palm=-.5*push_reach
		elif grab:
			shoulder=-.28-grab_open*1.35
			elbow=-.73+grab_open*.53
			abduction=side*(.12-grab_open*.10)
			palm=-.19*grab_open
		elif holding or held:
			shoulder=-1.23 if holding else -.88
			elbow=-.74 if holding else -1.26
			abduction=side*(.19 if holding else .42)
			palm=-.16
		elif throwing:
			shoulder=-1.26-throw_turn*.76
			elbow=-.94+throw_turn*.47
			abduction=side*(.24+.20*throw_turn)
		elif clash:
			shoulder=-1.39+.04*side*load
			elbow=-.49+.08*sin(clock*9)*side
			palm=-.53
		else:
			shoulder+=-.35*drive if i==0 else .18*drive
			if state=="run" and charge_pose>.001:
				var front_arm:=side==lead
				shoulder=lerpf(shoulder,-.76 if front_arm else .45+.15*swing,charge_pose)
				elbow=lerpf(elbow,-1.43 if front_arm else -.78,charge_pose)
				abduction=lerpf(abduction,side*(.28 if front_arm else .39),charge_pose)
		if defending>.005 and state in ["idle","run","brace","stagger"]:
			leg=lerpf(leg,-.88+.11*side,defending)
			shin=lerpf(shin,1.36,defending)
			leg_spread+=side*.24*defending
			shoulder=lerpf(shoulder,-.66,defending)
			elbow=lerpf(elbow,-1.09,defending)
			heel=-leg-shin
		if braking:
			var skidding:=smoothstep(.1,3.8,vel)
			shoulder=lerpf(shoulder,.27+side*.15,skidding)
			elbow=lerpf(elbow,-.83,skidding)
			abduction=lerpf(abduction,side*.54,skidding)
		if bool(f.get_meta("carrying_rock",false)) and not (down or clash):
			shoulder=-2.05
			elbow=-.62
			palm=-.35
			abduction=side*.18
		if clash: leg=-.49+side*.33; shin=.79-side*.28; heel=-leg-shin
		if stagger:
			var brace_step:=sin(clampf(act_time/.42,0,1)*PI)
			leg= -.32 + side*side_lean*brace_step
			shin=.42+absf(side_lean)*brace_step*.55
			leg_spread=side*(.12+brace_step*.20)
			abduction=side*.85
			shoulder=-.54
		if balance_struggle>.02 and not (punching or kicking or stomping or grab or shove or clash or down):
			# Both arms circle out of phase to catch the body, the outside arm hardest.
			var effort:float=balance_struggle*(1.+.45*clampf(side*side_lean*2.,0.,1.))
			var w:=clampf(effort,0.,1.)
			shoulder=lerpf(shoulder,-.95+sin(clock*10.5+side*1.7)*1.05,w)
			elbow=lerpf(elbow,-.30-.25*cos(clock*10.5+side*1.7),w)
			abduction=lerpf(abduction,side*(.95+.30*sin(clock*8.+side)),w)
		if f.thrash_amount>.01 and not (caught or launched):
			# Arms flail wide out of phase; on the ground the legs kick too.
			var t:float=f.thrash_amount
			var beat:=clock*15.+side*2.3
			shoulder=lerpf(shoulder,-1.35+sin(beat)*1.55,t)
			elbow=lerpf(elbow,-.25-.75*(.5+.5*cos(beat*1.3)),t)
			abduction=lerpf(abduction,side*(1.15+.6*sin(beat*.8+1.)),t)
			if down:
				leg+=sin(clock*17.+side*2.)*.75*t
				shin+=(.5+.5*sin(clock*17.+side*2.+1.4))*.9*t
			else:
				leg_spread+=side*.18*t
				shin+=.15*t
		if recover: leg=-.43+side*.35; shin=.72-side*.24; shoulder=-.70+side*.27; elbow=-.83
		if recover and grip_release>0.0:
			shoulder=lerpf(shoulder,-1.15,grip_release)
			elbow=lerpf(elbow,-.29,grip_release)
			abduction=side*(.25+grip_release*.80)
			palm=.23*grip_release
		if pound:
			var wind:=smoothstep(0,.18,act_time)
			leg=-.70+side*.30; shin=1.22-side*.2
			shoulder=lerpf(-.98-wind*1.71,-1.54,hammer)
			elbow=lerpf(-.72,-.13,hammer)
			abduction=side*(.35-.19*hammer)
			if act_time>.37:
				var repose:=smoothstep(.37,.64,act_time)
				shoulder=lerpf(-1.54,-1.08,repose)
				elbow=lerpf(-.13,-.70,repose)
		if caught or launched:
			leg=-.55+side*.41
			shin=.72+side*.38
			shoulder=-.56+side*.42
			elbow=-.49
			abduction=side*(1.02 if launched else .68)
			if rolling:
				var reach_side:=maxf(0.,side*roll_side)
				var tuck:=sin(roll_phase*PI)
				leg=-.48-.66*tuck-.22*reach_side
				shin=1.09+.75*tuck
				shoulder=-.45-.60*tuck
				elbow=-.58-.38*tuck+.32*reach_side
				abduction=side*(.43+reach_side*.63+.21*tuck)
		if mounting or riding:
			leg=-.85+side*.12
			shin=1.72
			heel=-.54
			leg_spread=side*.70
			if not pound:
				shoulder=-1.19+side*.23
				elbow=-.69
				abduction=side*.34
			if aboard:
				var brace_side:=maxf(0.,side*seat_lean.x)
				leg_spread+=side*(brace_side*.21-seat_lean.length()*.10)
				shin+=seat_lean.length()*.17
				if not pound:
					abduction+=side*brace_side*.48
					elbow+=brace_side*.24
		if down:
			var lead_leg:=side==support_side
			var reach_for_ground:=sin(PI*smoothstep(.01 if lead_leg else .17,.88 if lead_leg else 1.0,falling_phase))
			leg=(-.33 if lead_leg else .16)-reach_for_ground*(.63 if lead_leg else .23)
			shin=(.68 if lead_leg else .28)+reach_for_ground*(.58 if lead_leg else .29)
			heel=-.24+reach_for_ground*.22
			shoulder=(-.90 if lead_leg else -.33)-reach_for_ground*(.83 if fall_local.y>-.3 else -.59)
			elbow=(-.88 if lead_leg else -.43)+reach_for_ground*.41
			abduction=side*((.69 if lead_leg else .39)+reach_for_ground*.38)
			leg_spread=side*(.10+reach_for_ground*.19)
			if getting_up:
				var tuck:=sin(PI*smoothstep(.04 if lead_leg else .14,.95,rising))
				leg=lerpf(leg,-.12,rising)-(.98 if lead_leg else .62)*tuck
				shin=lerpf(shin,.22,rising)+(.95 if lead_leg else 1.42)*tuck
				heel=lerpf(heel,-.14,rising)-.32*tuck
				shoulder=lerpf(shoulder,-.15,rising)-.68*push_off
				elbow=lerpf(elbow,-.34,rising)+.33*push_off
				abduction=lerpf(abduction,side*.16,rising)
		if dive>0.0:
			var plant:=smoothstep(0,.24,act_time) if state=="down" else (1.0 if state=="rise" else 0.0)
			leg=lerpf(leg,-.07+side*.11,dive)
			shin=lerpf(shin,.25-side*.08,dive)
			heel=lerpf(heel,-.18,dive)
			shoulder=lerpf(shoulder,-3.0+plant*.85,dive)
			elbow=lerpf(elbow,-.09-plant*.54,dive)
			abduction=lerpf(abduction,side*(.16+plant*.14),dive)
			palm=-.10*dive
		if tackle>0.0:
			leg=lerpf(leg,-.57 if i==0 else -1.28,tackle)
			shin=lerpf(shin,.08 if i==0 else 1.72,tackle)
			heel=lerpf(heel,.74 if i==0 else -.20,tackle)
			shoulder=lerpf(shoulder,.62 if i==0 else -.39,tackle)
			elbow=lerpf(elbow,-.48 if i==0 else -.84,tackle)
			abduction=lerpf(abduction,side*.56,tackle)
		if limb_hit>.001:
			if joint.ends_with("hand") or joint.ends_with("forearm") or joint.ends_with("elbow"):
				elbow-=limb_hit*(.48+.20*absf(local_blow.y))
				palm+=local_blow.z*limb_hit*.38
				abduction-=local_blow.x*limb_hit*.20
			elif joint.ends_with("shoulder") or joint.ends_with("arm"):
				shoulder-=local_blow.z*limb_hit*.54
				abduction+=local_blow.x*limb_hit*.44
			elif joint.ends_with("knee") or joint.ends_with("shin") or joint.ends_with("ankle") or joint.ends_with("foot") or joint.ends_with("thigh") or joint.ends_with("hip"):
				leg_hit=limb_hit
				shin+=limb_hit*.71
				leg-=limb_hit*(.38+.27*local_blow.z)
				leg_spread+=local_blow.x*limb_hit*.34
		thighs[i].rotation=thighs[i].rotation.lerp(Vector3(leg,0,leg_spread),blend)
		knees[i].rotation.x=lerpf(knees[i].rotation.x,shin,blend)
		ankles[i].rotation.x=lerpf(ankles[i].rotation.x,heel,blend)
		arms[i].position.x=side*(.60+(.095*line_pose if i==1 else .0))
		arms[i].position.y=.88+(.15*line_pose if i==1 else .0)
		arms[i].quaternion=arms[i].quaternion.slerp(Quaternion.from_euler(Vector3(shoulder,0,abduction)),upper_blend)
		elbows[i].quaternion=elbows[i].quaternion.slerp(Quaternion(Vector3.RIGHT,elbow),upper_blend)
		wrists[i].quaternion=wrists[i].quaternion.slerp(Quaternion(Vector3.RIGHT,palm),upper_blend)
		if feet_grounded:
			_place_leg(i,sz,1.0-clampf(leg_hit*.78,0.0,.80))
		if ready_push>.0:
			# Palms gather in front of the ribs while the elbows are still bent.
			var gathered:=chest.to_global(Vector3(side*.37,.68,.46))
			_place_hand(i,gathered,sz,ready_push)
		if feet_grounded and i==1 and (kicking or stomping):
			_strike_leg(action,attack_time,f,sz,holding)
		if jump and f.jump_entry_speed>f.TOP_SPEED*.55:
			var streamline:=smoothstep(f.TOP_SPEED*.55,f.TOP_SPEED*.93,f.jump_entry_speed)*dive
			var palm_goal:=arms[i].global_position+(turn.global_basis.z*.99-turn.global_basis.x*side*.44+Vector3.UP*.11)*sz
			_place_hand(i,palm_goal,sz,streamline)
		if jump and f.has_meta("air_reach_target") and is_instance_valid(f.get_meta("air_reach_target")):
			var air_target=f.get_meta("air_reach_target")
			var contact:Dictionary=f.grip_joint_toward(air_target,arms[i].global_position+turn.global_basis.z*sz)
			if not contact.is_empty() and preload("res://scripts/duel.gd").air_grip_in_front(f,contact):
				var skin:Vector3=contact.center+contact.center.direction_to(arms[i].global_position)*float(contact.radius)
				var reach:Vector3=arms[i].global_position.direction_to(skin)
				if reach.dot(turn.global_basis.z)>-.12:
					_place_hand(i,skin+.08*side*sz*turn.global_basis.x,sz,1.)
		if is_instance_valid(carried) and (front_carry or i==0 or prop_load>.21):
			var support:=1. if front_carry or i==0 else smoothstep(.21,.65,prop_load)
			var grip_point_world:=_prop_handhold(carried,turn.global_basis.x*side,arms[i].global_position,sz)
			_place_hand(i,grip_point_world,sz,support)
		elif following and (i==0 or last_prop_load>.21):
			var through:=Vector3(throw_dir.x,0,throw_dir.y)
			var start:=global_position+throw_hand_offsets[i]*sz
			var end:=arms[i].global_position+(through*1.02+Vector3.UP*.16+turn.global_basis.x*.06*side)*sz
			var release_reach:=extension*(.36+.64*throw_power)
			var target:=start.lerp(end,release_reach)+Vector3.UP*(sin(extension*PI)*.11*sz)
			_place_hand(i,target,sz,follow*(1. if i==0 else smoothstep(.21,.65,last_prop_load)))
			var opening:=smoothstep(0.,.10,throw_age)
			if opening<1.:
				arms[i].quaternion=carry_shoulder_pose[i].slerp(arms[i].quaternion,opening)
				elbows[i].quaternion=carry_elbow_pose[i].slerp(elbows[i].quaternion,opening)
				wrists[i].quaternion=carry_wrist_pose[i].slerp(wrists[i].quaternion,opening)
		elif grab and grab_open>.001:
			var side_world:=turn.global_basis.x.normalized()*side
			var forward_world:=turn.global_basis.z.normalized()
			var goal:=arms[i].global_position+forward_world*1.16*sz-side_world*.17*sz-Vector3.UP*.16*sz
			if not grip_skin.is_empty():
				var near_hand:Vector3=grip_skin.center.direction_to(arms[i].global_position)
				goal=grip_skin.center+(near_hand+side_world*.30).normalized()*float(grip_skin.radius)
			_place_hand(i,goal,sz,grab_open)
		elif (holding or held) and is_instance_valid(f.link_owner) and (not holding or not f.link_owner.one_hand() or i==f.link_owner.carry_hand_index):
			var other=f.link_owner.partner if f.link_owner.rider==f else f.link_owner.rider
			if is_instance_valid(other):
				var target_rig=other.get_meta("joint_rig",null)
				var to_self:Vector3=(global_position-other.global_position).normalized()
				var side_world:Vector3=turn.global_basis.x*side
				var goal:Vector3=other.global_position+Vector3.UP*1.86*other.size_factor+side_world*.55*other.size_factor+to_self*.25*other.size_factor
				if is_instance_valid(target_rig) and target_rig.has_method("grip_point"):
					goal=target_rig.temple_point(side_world,to_self) if holding and f.link_owner.get("head_grip")==true else target_rig.grip_point(side_world,to_self)
				if holding and not counterholding and not f.link_owner.grip_joint.is_empty():
					var anchor:Dictionary=other.joint_sample(f.link_owner.grip_joint)
					if not anchor.is_empty():
						var near_hand:Vector3=anchor.center.direction_to(arms[i].global_position)
						goal=anchor.center+(near_hand+side_world.normalized()*.30).normalized()*float(anchor.radius)
				if holding and f.link_owner.one_hand() and i==f.link_owner.carry_hand_index and f.swallow_target==null:
					goal=f.link_owner.pivot_hand
				if held:
					if f.link_owner.get("rear_grip")==true and is_instance_valid(target_rig):
						# Peel the captor's hands away from our own collar. Reaching
						# towards their chest would bend both elbows through our back.
						goal=target_rig.wrists[i].to_global(Vector3(0,-.13,.04))+turn.global_basis.z*.11*sz
						goal=goal.lerp(chest.to_global(Vector3(side*.40,.72,.39)),.29)
					else:
						goal=goal.lerp(arms[i].global_position,.35-grip_effort*.20)-Vector3.UP*.12*sz
				_place_hand(i,goal,sz,1.0)
		elif not tail_grip and not cling_joint.is_empty() and (not pound or i==0):
			# Wrap each palm around its own patch of the moving joint. The
			# shoulder-width offset stays reachable even on a very large skull.
			var sideways:=turn.global_basis.x*side
			var shoulder_contact:=arms[i].global_position+(sideways*.22+turn.global_basis.z*.21)*sz
			var surface_normal:Vector3=cling_joint.center.direction_to(shoulder_contact)
			if f.link_owner.follows_skin():
				var skin:Vector3=f.link_owner.ride_skin_point(cling_joint)
				var reach:Vector3=f.link_owner.back_hand_offset(side)
				surface_normal=cling_joint.center.direction_to(skin+sideways*.18*sz+reach)
			var palm_goal:Vector3=cling_joint.center+surface_normal*float(cling_joint.radius)
			_place_hand(i,palm_goal,sz,1.)
		elif pound and is_instance_valid(f.slam_target) and hammer>.001 and (not tail_grip or i==1):
			var strike_point:Vector3=f.slam_aim+turn.global_basis.x*side*.115*sz
			_place_hand(i,strike_point,sz,hammer)
		if punching and i==(0 if f.strike_followup and not holding else 1):
			_punch_arm(i,attack_time,f,sz,holding)
		elif (punching or kicking or stomping) and not holding:
			var guard_on:=smoothstep(0.,.10,attack_time)*(1.-smoothstep(.43,.68,attack_time))
			var guard_pos:=arms[i].global_position+(turn.global_basis.z*.34-turn.global_basis.x*.07*side+Vector3.UP*.02)*sz
			_place_hand(i,guard_pos,sz,guard_on*.92)
		if line_pose>.001 and i==1:
			_level_right_arm(line_pose)
		if defending>.005 and state in ["brace","brake","idle","run"] and not is_instance_valid(carried):
			# Each forearm covers a temple as the hips drop beneath the folded torso.
			_place_hand(i,neck.to_global(Vector3(side*.23,.43,.13)),sz,defending)
		if down and not prone_landing:
			# On the first impact the hand reaches down; the elbow then folds
			# and the arm rests alongside the trunk instead of propping it up.
			var settle:=smoothstep(.36 if side==support_side else .49,1.0,falling_phase)*(1.0-smoothstep(.0,.40,rising))
			if settle>.001:
				var rest_hand:=arms[i].global_position+((turn.global_basis.x*side*.29-turn.global_basis.z*.40)*sz)
				rest_hand.y=global_position.y+(.20 if side==support_side else .48)*sz
				_place_hand(i,rest_hand,sz,settle,true)
		if getting_up: _ground_support(i,rising,sz)
		if eating>=0. and not down:
			var guide:float=1.-smoothstep(.57,.83,eating)
			var center:Vector3=f.swallow_point()
			var palm_pos:=center+turn.global_basis.x*side*.125*sz-Vector3.UP*.06*sz
			_place_hand(i,palm_pos,sz,guide*(1. if i==0 else smoothstep(.12,.40,eating)))
		var prop_hand:bool=front_carry or i==0 or last_prop_load>.21
		var palm_open:=grab_open if grab else (1.0 if shove else (follow if following and prop_hand else 0.))
		var curl:=1.24 if holding or punching or line_pose>.45 or (tail_grip and (not pound or i==0)) or (is_instance_valid(carried) and prop_hand) else lerpf(.67,-.14,palm_open)
		for digit in 3:
			var finger:=fingers[i*3+digit]
			finger.rotation.x=lerpf(finger.rotation.x,-curl*(.88+.09*digit),upper_blend)
			finger.rotation.z=lerpf(finger.rotation.z,(digit-1)*.10*palm_open,upper_blend)
		thumbs[i].rotation=thumbs[i].rotation.lerp(Vector3(-.38-curl*.28,0,side*lerpf(.44,-.38,palm_open)),upper_blend)
		if is_instance_valid(carried):
			throw_hand_offsets[i]=(wrists[i].to_global(Vector3(0,-.145,.035))-global_position)/sz
			carry_shoulder_pose[i]=arms[i].quaternion
			carry_elbow_pose[i]=elbows[i].quaternion
			carry_wrist_pose[i]=wrists[i].quaternion
	if tail_grip: seat_tail_hands(cling_joint,f)
	if spinning: seat_spin_hands(f.link_owner.partner.joint_sample(f.link_owner.grip_joint),f)
	if down:
		var floor_weight:=1.0 if getting_up else smoothstep(.14,.8,falling_phase)
		if f.landing_style=="buck_roll": floor_weight=1.
		_align_ground_contact(floor_weight,sz,getting_up or prone_landing)
		if getting_up:
			# Floor correction moves the pelvis. Resolve the planted limbs again
			# in world space so the palms and soles do not rise with it.
			for i in 2: _ground_support(i,rising,sz)
	elif rolling:
		_align_ground_contact(smoothstep(.55,.95,roll_phase),sz,true)
	if landed_this_frame>=0:
		var stamp_force:=.67 if was_support else .24+run*.55
		_print_sole(landed_this_frame,sz,clampf(stamp_force*sz,.18,1))
	# The direction and balance indicators stay readable when a practice
	# giant shrinks to a fraction of the ordinary fighter height.
	var marker_scale:=maxf(.40,sz) if f.arena_survival else sz
	for marker in [ring,aim_mark,risk_mark]: marker.scale=Vector3.ONE*marker_scale
	aim_mark.rotation.y=turn.rotation.y
	risk_mark.visible=tilt.length()>.4 and not down
	risk_mark.rotation.y=atan2(tilt.x,tilt.y)
	ring_mat.set_shader_parameter("level",clampf(tilt.length(),0,1))
	ring_mat.set_shader_parameter("lean_dir",tilt.normalized())
	last_state=state
	initialized_pose=true
	grip_hover.update_pose()
