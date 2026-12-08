extends RefCounted

var ids:=PackedStringArray()
var parts:=PackedStringArray()
var offsets:=PackedVector3Array()
var radii:=PackedFloat64Array()
var tail_points:=PackedByteArray()
var indices:Dictionary={}
var bones:Array[Node3D]=[]
var bone_indices:=PackedInt32Array()
var transforms:Array[Transform3D]=[]
var changed:=PackedByteArray()
var orientations:Array[Basis]=[]
var with_basis:=false
var previous_scale:=-1.
var samples:Array[Dictionary]=[]
var bounds:=AABB()
var bounds_dirty:=true

func setup(source:Array[Dictionary],include_basis:bool) -> void:
	with_basis=include_basis
	for i in source.size():
		var anchor:=source[i]
		ids.append(anchor.id)
		parts.append(anchor.part)
		offsets.append(anchor.offset)
		radii.append(anchor.radius)
		tail_points.append(int(str(anchor.id).begins_with("tail_")))
		indices[anchor.id]=i
		var slot:=bones.find(anchor.joint)
		if slot<0:
			slot=bones.size()
			bones.append(anchor.joint)
			transforms.append(Transform3D.IDENTITY)
			orientations.append(Basis.IDENTITY)
			changed.append(1)
		bone_indices.append(slot)

func sample(index:int,pose:Transform3D,scale_factor:float,orientation:Basis) -> Dictionary:
	var result:={"id":ids[index],"part":parts[index],"center":pose*offsets[index],"radius":radii[index]*scale_factor}
	if with_basis: result.basis=orientation
	elif tail_points[index]: result.tangent=-pose.basis.z.normalized()
	return result

# A single grip or punch only needs the requested bone, even mid-animation.
func point(id:String,scale_factor:float) -> Dictionary:
	var index:int=indices.get(id,-1)
	if index<0: return {}
	var pose:=bones[bone_indices[index]].global_transform
	return sample(index,pose,scale_factor,pose.basis.orthonormalized() if with_basis else Basis.IDENTITY)

# A physics tick may move the same wrist several times while solving a grip.
# Check the actual bone transforms so the renderer, IK and collision see the
# same pose. Replace changed samples so earlier sweeps keep their old values.
func read(scale_factor:float) -> Array[Dictionary]:
	var resized:=scale_factor!=previous_scale
	var dirty:=resized
	for i in bones.size():
		var current:=bones[i].global_transform
		var moved:=current!=transforms[i]
		changed[i]=int(moved or resized)
		if moved:
			dirty=true
			if with_basis and (resized or current.basis!=transforms[i].basis): orientations[i]=current.basis.orthonormalized()
			transforms[i]=current
	if not dirty: return samples
	var next:Array[Dictionary]=samples.duplicate()
	next.resize(ids.size())
	for i in ids.size():
		var slot:=bone_indices[i]
		if changed[slot]:
			var entry:=sample(i,transforms[slot],scale_factor,orientations[slot])
			entry.make_read_only()
			next[i]=entry
	next.make_read_only()
	samples=next
	previous_scale=scale_factor
	bounds_dirty=true
	return samples

func world_bounds(scale_factor:float) -> AABB:
	var pose:=read(scale_factor)
	if bounds_dirty and not pose.is_empty():
		var first:Vector3=pose[0].center
		var low:=first
		var high:=first
		for entry in pose:
			var center:Vector3=entry.center
			var radius:=Vector3.ONE*float(entry.radius)
			low=low.min(center-radius)
			high=high.max(center+radius)
		bounds=AABB(low,high-low)
		bounds_dirty=false
	return bounds
