extends Node3D

const Outline=preload("res://scripts/threat_outline.gd")
const Rig=preload("res://scripts/body_rig.gd")
var structures:Array=[]
# Half the playable floor size (x, z). Rubble, drops and the minimap clamp to it.
var half_extent:=Vector2(17.,12.)
var hover_target
var outline:Node

func _renderer() -> Node:
	if DisplayServer.get_name()=="headless": return null
	if is_instance_valid(outline): return outline
	var scene:=get_parent()
	outline=scene.get_node_or_null("ThreatOutlines")
	if outline==null:
		outline=Outline.new()
		outline.name="ThreatOutlines"
		scene.add_child(outline)
	return outline

func clear_hover() -> void:
	if is_instance_valid(hover_target): hover_target.set_hover(-1,outline)
	hover_target=null

func prop_contact(camera:Camera3D,cursor:Vector2,player) -> Dictionary:
	var start:=camera.project_ray_origin(cursor)
	# Layer 4 is shared only by visible forage and stone. The invisible arena
	# boundary should stop feet, while the cursor still sees past it.
	var ray:=PhysicsRayQueryParameters3D.create(start,start+camera.project_ray_normal(cursor)*camera.far,6)
	ray.collide_with_areas=true
	ray.exclude=[player.get_rid()]
	var result:=get_world_3d().direct_space_state.intersect_ray(ray)
	var collider:Node=result.get("collider")
	var item=collider.get_parent() if collider is Area3D else collider
	if item==null or not item.has_method("band_for") or item.broken: return {}
	return {"item":item,"point":result.position}

func hover_info(camera:Camera3D,cursor:Vector2,player) -> String:
	var item=prop_contact(camera,cursor,player).get("item")
	if item!=hover_target: clear_hover()
	if item==null or item.broken: return ""
	hover_target=item
	var band:int=item.band_against(player) if item.has_method("band_against") else item.band_for(player.combat_power())
	item.set_hover(band,_renderer())
	if item.has_method("too_heavy_for") and item.too_heavy_for(player):
		return "%s   ·   빨강 · 아직 너무 커서 꿈쩍도 안 해" % item.display_name
	return "%s   ·   내구도 %d / %d   ·   %s" % [item.display_name,ceili(item.hp),ceili(item.max_hp),["녹색 · 즉시 파괴","노랑 · 파손 가능","빨강 · 충격 막힘"][band]]

func strike_props(f) -> void:
	if f.hand_spent or f.grace>0 or f.stun_left>0 or f.link_owner!=null: return
	var limbs:Array=[]
	match f.state:
		"punch":
			if f.action_time<.095 or f.action_time>.43: return
			limbs=["left_hand","left_forearm"] if f.strike_followup else ["right_hand","right_forearm"]
		"kick":
			if f.action_time<.155 or f.action_time>.54: return
			limbs=["right_foot","right_shin"]
		"shove":
			if not f.hand_active(): return
			limbs=["left_hand","right_hand"]
		"clothesline":
			if f.action_time<.15: return
			limbs=["right_hand","right_forearm"]
		_: return
	var model:Node=f.get_meta("joint_rig",null)
	var contact_points:Array=f.read_joint_pose(model) if is_instance_valid(model) else Rig.estimated_points(f)
	for sphere in contact_points:
		if sphere.id not in limbs: continue
		for prop in structures:
			if prop.broken or prop.collision_layer==0: continue
			var local:Vector3=prop.to_local(sphere.center)
			var extent:Vector3=prop.size_box*.5
			var clamped:=local.clamp(Vector3(-extent.x,0,-extent.z),Vector3(extent.x,prop.height,extent.z))
			var reach:float=sphere.radius+.18*f.size_factor
			var gap:=local-clamped
			# A fist swings through an arc, not a point: it also strikes the top of a
			# prop lower than the shoulder (a berry at a small giant's knee).
			if f.state in ["punch","shove","clothesline"] and gap.y>0.: gap.y=maxf(0.,gap.y-.55*f.size_factor)
			if gap.length_squared()>reach*reach: continue
			var speed:float=3.3+f.move_speed+f.shove_strength(f.action_time) if f.state=="shove" else (4.6 if f.state=="kick" else 3.5)
			if not contact_structure(prop,prop.to_global(clamped),f.facing,speed,f.mass,f,f.state): continue
			if f.state=="shove":
				f.move_speed*=.55
				f.recoil-=f.facing*.58
			f.hand_spent=true
			return

func contact_structure(_body:Node,_point:Vector3,_dir:Vector2,_speed:float,_mass:float,_owner:Node,_kind:String) -> bool:
	return false

# A torso capsule cannot see a rotating tail or the legs of a captive.
# Sweep each animated joint against the structure's oriented bounds.
func strike_carried_body(f,dt:float) -> void:
	if f.swing_owner()==null:
		if not f.last_wall_joints.is_empty():
			var empty:Array[Dictionary]=[]
			f.last_wall_joints=empty
		return
	var rig:Node=f.get_meta("joint_rig",null)
	var points:Array[Dictionary]=f.read_joint_pose(rig) if is_instance_valid(rig) else Rig.estimated_points(f)
	var old:Array[Dictionary]=f.last_wall_joints
	f.last_wall_joints=points
	if points.is_empty() or old.size()!=points.size() or dt<=0.: return
	var time:=2.
	var first:Dictionary={}
	var swept:=AABB(Vector3(points[0].center),Vector3.ZERO)
	var max_radius:=0.
	for i in points.size():
		swept=swept.expand(old[i].center).expand(points[i].center)
		max_radius=maxf(max_radius,points[i].radius)
	swept=swept.grow(max_radius+.001)
	for prop in structures:
		if prop.broken or prop.collision_layer==0: continue
		if f.swing_wall_contacts.get(prop.get_instance_id(),-1.)>f.damage_clock: continue
		var half:=Vector3(prop.size_box)*.5
		var center:=Vector3.UP*half.y
		var bounds:=AABB(center-half,prop.size_box)
		if not swept.intersects(prop.global_transform*bounds): continue
		var inverse:Transform3D=prop.global_transform.affine_inverse()
		for i in points.size():
			var ball:=points[i]
			var start:Vector3=old[i].center
			var motion:Vector3=ball.center-start
			if motion.length_squared()<pow(dt*1.5,2): continue
			var a:=inverse*start
			var local_motion:Vector3=inverse.basis*motion
			var distance:=local_motion.length()
			var direction:=local_motion/distance
			var entry:=Rig.box_joint_entry(a-center,-direction,half,ball.radius,distance*minf(1.,time))
			if entry==INF: continue
			var contact:=a+direction*entry
			var face:Vector3=contact.clamp(bounds.position,bounds.end)
			var normal:Vector3=face-contact
			# The root capsule handles deep overlap. A flat roof cannot
			# receive horizontal momentum from an arm passing over it.
			if normal.length_squared()<.00001 or normal.length_squared()>pow(float(ball.radius)+.01,2): continue
			normal=prop.global_basis*normal.normalized()
			var inward:=Vector2(normal.x,normal.z)
			if inward.length_squared()<.2: continue
			inward=inward.normalized()
			var speed:=Vector2(motion.x,motion.z).dot(inward)/dt
			var fraction:=entry/distance
			if speed<1.5 or fraction>time: continue
			time=fraction
			first={"prop":prop,"point":prop.to_global(face),"dir":inward,"speed":speed,"joint":ball}
	if not first.is_empty():
		f.hit_swing_wall(first.prop,first.point,first.dir,first.speed,first.joint)
