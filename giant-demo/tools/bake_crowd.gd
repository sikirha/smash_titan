extends SceneTree
# Bakes the Quaternius villager and defender characters into vertex animation
# textures (VAT) so hundreds of animated people draw in one MultiMesh each.
#   godot --headless --path giant-demo --script res://tools/bake_crowd.gd -- <source dir>
# Sources (CC0, see assets/LICENSES.md): Modular Character Outfits - Fantasy,
# Universal Base Characters (head and hair), Universal Animation Library.
# Output in res://assets/crowd/: one mesh, one position texture and one normal
# texture per variant, plus crowd.json with the animation table and hand poses.

const OUT:="res://assets/crowd/"
const FPS:=10.
const MAX_FRAMES:=16
const TEX_W:=2048
const TEX_SIZE:=512
# name in game -> [source animation, loops]
const ANIMS:=[
	["idle","Idle_Loop",true],
	["walk","Walk_Loop",true],
	["jog","Jog_Fwd_Loop",true],
	["sprint","Sprint_Loop",true],
	["cower","Crouch_Idle_Loop",true],
	["attack","Sword_Attack",false],
	["shoot","Spell_Simple_Shoot",false],
	["hit","Hit_Chest",false],
	["death","Death01",false],
]
# Bones a head cut from the full body keeps.
const HEAD_BONES:=["head","neck_01","neck_02","Head","Neck"]

var src:=""
var anim_lib:AnimationLibrary
var tex_cache:={}
var report:=[]

func _init() -> void:
	src=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var ual:=_load(src+"/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb")
	var player:AnimationPlayer=ual.find_children("*","AnimationPlayer",true,false)[0]
	anim_lib=player.get_animation_library(player.get_animation_library_list()[0])
	var outfits:=src+"/Modular Character Outfits - Fantasy[Standard]/Exports/glTF (Godot-Unreal)/Outfits/"
	var base:=src+"/Universal Base Characters[Standard]/Base Characters/Godot - UE/"
	var hair:=src+"/Universal Base Characters[Standard]/Hairstyles/Rigged to Head Bone/glTF (Godot -Unreal)/"
	var variants:=[
		{"name":"male_peasant","outfit":outfits+"Male_Peasant.gltf","head":base+"Superhero_Male_FullBody.gltf","hair":hair+"Hair_SimpleParted.gltf","target":2800},
		{"name":"female_peasant","outfit":outfits+"Female_Peasant.gltf","head":base+"Superhero_Female_FullBody.gltf","hair":hair+"Hair_Buns.gltf","target":2800},
		{"name":"male_bearded","outfit":outfits+"Male_Peasant.gltf","head":base+"Superhero_Male_FullBody.gltf","hair":hair+"Hair_Beard.gltf","target":2800},
		{"name":"male_ranger","outfit":outfits+"Male_Ranger.gltf","head":base+"Superhero_Male_FullBody.gltf","hair":"","target":3200},
		{"name":"female_ranger","outfit":outfits+"Female_Ranger.gltf","head":base+"Superhero_Female_FullBody.gltf","hair":"","target":3200},
	]
	var table:={"fps":FPS,"tex_w":TEX_W,"anims":{},"variants":[]}
	var frame:=0
	for a in ANIMS:
		var anim:Animation=anim_lib.get_animation(a[1])
		var frames:=clampi(int(round(anim.length*FPS)),2,MAX_FRAMES)
		table.anims[a[0]]={"start":frame,"frames":frames,"length":anim.length,"loop":a[2]}
		frame+=frames
	table.total_frames=frame
	for v in variants: table.variants.append(_bake(v,table))
	# Far copies with far fewer vertices for people beyond the near ring.
	for v in variants.slice(0,3):
		var low:Dictionary=v.duplicate()
		low.name=v.name+"_far"
		low.target=700
		table.variants.append(_bake(low,table))
	var f:=FileAccess.open(OUT+"crowd.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(table,"\t"))
	f.close()
	for line in report: print(line)
	quit()

func _load(path:String) -> Node:
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	var err:=doc.append_from_file(path,state)
	if err!=OK: push_error("cannot load "+path)
	return doc.generate_scene(state)

# One skinned surface flattened to arrays with resolved bone indices.
class Part:
	var pos:PackedVector3Array
	var nrm:PackedVector3Array
	var uv:PackedVector2Array
	var bones:PackedInt32Array # 4 per vertex, skeleton bone ids
	var weights:PackedFloat32Array
	var index:PackedInt32Array
	var texture:Texture2D
	var kind:=0 # 0 cloth, 1 skin, 2 hair

func _bake(v:Dictionary,table:Dictionary) -> Dictionary:
	var outfit:=_load(v.outfit)
	var skel:Skeleton3D=outfit.find_children("*","Skeleton3D",true,false)[0]
	var parts:Array[Part]=[]
	for mi in outfit.find_children("*","MeshInstance3D",true,false):
		parts.append_array(_parts_of(mi,skel,false))
	var head_scene:=_load(v.head)
	for mi in head_scene.find_children("*","MeshInstance3D",true,false):
		parts.append_array(_parts_of(mi,skel,true))
	if v.hair!="":
		var hair_scene:=_load(v.hair)
		for mi in hair_scene.find_children("*","MeshInstance3D",true,false):
			for p in _parts_of(mi,skel,false):
				p.kind=2
				parts.append(p)
	# Simplify each part toward the vertex budget.
	var total:=0
	for p in parts: total+=p.pos.size()
	var keep:=minf(1.,float(v.target)/float(total))
	for p in parts: _simplify(p,keep)
	# Root chain of the skeleton (armature rotation/scale) into model space.
	var to_model:=Transform3D.IDENTITY
	var n:Node=skel
	while n!=outfit:
		if n is Node3D: to_model=(n as Node3D).transform*to_model
		n=n.get_parent()
	var vcount:=0
	for p in parts: vcount+=p.pos.size()
	var rows:=int(ceil(float(vcount*table.total_frames)/TEX_W))
	var pos_img:=Image.create_empty(TEX_W,rows,false,Image.FORMAT_RGBAH)
	var nrm_img:=Image.create_empty(TEX_W,rows,false,Image.FORMAT_RGBA8)
	var hands:=PackedFloat32Array()
	var lowest:=INF
	var tallest:=0.
	for a in ANIMS:
		var anim:Animation=anim_lib.get_animation(a[1])
		var info:Dictionary=table.anims[a[0]]
		for f in int(info.frames):
			var t:float=anim.length*f/float(info.frames) if a[2] else anim.length*f/float(int(info.frames)-1)
			var pose:=_pose(skel,anim,t)
			var frame:int=int(info.start)+f
			var base:=0
			for p in parts:
				for i in p.pos.size():
					var m:=Transform3D(Basis.from_scale(Vector3.ZERO),Vector3.ZERO)
					var acc_p:=Vector3.ZERO
					var acc_n:=Vector3.ZERO
					for k in 4:
						var w:=p.weights[i*4+k]
						if w<=0.: continue
						var b:Transform3D=pose[p.bones[i*4+k]]
						acc_p+=b*p.pos[i]*w
						acc_n+=b.basis*p.nrm[i]*w
					acc_p=to_model*acc_p
					acc_n=(to_model.basis*acc_n).normalized()
					if a[0]=="idle" and f==0:
						lowest=minf(lowest,acc_p.y)
						tallest=maxf(tallest,acc_p.y)
					var idx:int=frame*vcount+base+i
					pos_img.set_pixel(idx%TEX_W,idx/TEX_W,Color(acc_p.x,acc_p.y,acc_p.z,1.))
					nrm_img.set_pixel(idx%TEX_W,idx/TEX_W,Color(acc_n.x*.5+.5,acc_n.y*.5+.5,acc_n.z*.5+.5,1.))
				base+=p.pos.size()
			for hand in ["hand_r","hand_l"]:
				var bone:=skel.find_bone(hand)
				var h:Transform3D=to_model*pose[bone] if bone>=0 else Transform3D.IDENTITY
				hands.append_array([h.basis.x.x,h.basis.y.x,h.basis.z.x,h.origin.x, h.basis.x.y,h.basis.y.y,h.basis.z.y,h.origin.y, h.basis.x.z,h.basis.y.z,h.basis.z.z,h.origin.z])
	# Mesh: rest positions (idle frame 0 is used by the shader anyway), UV, UV2.x = VAT vertex id.
	var mesh:=ArrayMesh.new()
	var base:=0
	var textures:=tex_cache
	for p in parts:
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		var verts:=PackedVector3Array()
		var ids:=PackedVector2Array()
		for i in p.pos.size():
			var idx:int=int(table.anims.idle.start)*vcount+base+i
			var c:=pos_img.get_pixel(idx%TEX_W,idx/TEX_W)
			verts.append(Vector3(c.r,c.g,c.b))
			ids.append(Vector2(base+i,p.kind))
		arrays[Mesh.ARRAY_VERTEX]=verts
		arrays[Mesh.ARRAY_NORMAL]=p.nrm
		arrays[Mesh.ARRAY_TEX_UV]=p.uv
		arrays[Mesh.ARRAY_TEX_UV2]=ids
		arrays[Mesh.ARRAY_INDEX]=p.index
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var mat:=StandardMaterial3D.new()
		if p.texture!=null:
			var key:=p.texture.resource_name if p.texture.resource_name!="" else str(p.texture.get_rid())
			if not textures.has(key): textures[key]=_small_texture(p.texture,"tex_%d" % textures.size())
			mat.albedo_texture=textures[key]
		mesh.surface_set_material(mesh.get_surface_count()-1,mat)
		mesh.surface_set_name(mesh.get_surface_count()-1,["cloth","skin","hair"][p.kind])
		base+=p.pos.size()
	ResourceSaver.save(mesh,OUT+v.name+"_mesh.res",ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(ImageTexture.create_from_image(pos_img),OUT+v.name+"_pos.res",ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(ImageTexture.create_from_image(nrm_img),OUT+v.name+"_nrm.res",ResourceSaver.FLAG_COMPRESS)
	report.append("%s: %d verts, %d surfaces, tex %dx%d, height %.2f m" % [v.name,vcount,mesh.get_surface_count(),TEX_W,rows,tallest-lowest])
	return {"name":v.name,"vertices":vcount,"rows":rows,"height":tallest-lowest,"floor":lowest,"hands":Array(hands)}

func _small_texture(tex:Texture2D,name:String) -> Texture2D:
	var img:=tex.get_image()
	if img.is_compressed(): img.decompress()
	img.resize(TEX_SIZE,TEX_SIZE,Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	var out:=ImageTexture.create_from_image(img)
	ResourceSaver.save(out,OUT+name+"_albedo.res",ResourceSaver.FLAG_COMPRESS)
	return load(OUT+name+"_albedo.res")

# Bone poses (skeleton space) of the outfit skeleton at time t of a UAL animation.
func _pose(skel:Skeleton3D,anim:Animation,t:float) -> Array[Transform3D]:
	var count:=skel.get_bone_count()
	var local:Array[Transform3D]=[]
	var posv:=[]
	var rotv:=[]
	var sclv:=[]
	for b in count:
		posv.append(skel.get_bone_rest(b).origin)
		rotv.append(skel.get_bone_rest(b).basis.get_rotation_quaternion())
		sclv.append(skel.get_bone_rest(b).basis.get_scale())
	for tr in anim.get_track_count():
		var bone:=skel.find_bone(String(anim.track_get_path(tr).get_concatenated_subnames()))
		if bone<0: continue
		match anim.track_get_type(tr):
			Animation.TYPE_POSITION_3D: posv[bone]=anim.position_track_interpolate(tr,t)
			Animation.TYPE_ROTATION_3D: rotv[bone]=anim.rotation_track_interpolate(tr,t)
			Animation.TYPE_SCALE_3D: sclv[bone]=anim.scale_track_interpolate(tr,t)
	var global:Array[Transform3D]=[]
	global.resize(count)
	for b in count:
		var l:=Transform3D(Basis(rotv[b]).scaled(sclv[b]),posv[b])
		var parent:=skel.get_bone_parent(b)
		global[b]=global[parent]*l if parent>=0 else l
	# Times the inverse rest (skin bind) is applied per part, so fold it in here.
	for b in count: global[b]=global[b]*_inverse_rest(skel,b)
	return global

var rest_cache:={}
func _inverse_rest(skel:Skeleton3D,b:int) -> Transform3D:
	var key:=str(skel.get_instance_id())+":"+str(b)
	if rest_cache.has(key): return rest_cache[key]
	var g:=skel.get_bone_global_rest(b)
	rest_cache[key]=g.affine_inverse()
	return rest_cache[key]

# Surfaces of a mesh instance, skinned to bone ids of the outfit skeleton and
# brought into that skeleton's rest space (positions in skeleton space at rest).
func _parts_of(mi:MeshInstance3D,skel:Skeleton3D,head_only:bool) -> Array[Part]:
	var out:Array[Part]=[]
	var own_skel:Skeleton3D=mi.get_node_or_null(mi.skeleton) if mi.skeleton!=NodePath() else null
	if own_skel==null: own_skel=mi.get_parent() as Skeleton3D
	var skin:Skin=mi.skin
	var mesh:Mesh=mi.mesh
	for s in mesh.get_surface_count():
		var arr:=mesh.surface_get_arrays(s)
		var p:=Part.new()
		var src_pos:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var src_nrm:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
		var src_uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
		var src_b:PackedInt32Array=arr[Mesh.ARRAY_BONES]
		var src_w:PackedFloat32Array=arr[Mesh.ARRAY_WEIGHTS]
		var per:=src_b.size()/maxi(1,src_pos.size())
		var src_i:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
		var mat:=mesh.surface_get_material(s)
		if mat==null: mat=mi.get_surface_override_material(s)
		if mat is BaseMaterial3D: p.texture=(mat as BaseMaterial3D).albedo_texture
		var mname:=(String(mat.resource_name) if mat!=null else "").to_lower()
		if "skin" in mname or "regular" in mname or "superhero" in mname or "body" in mname: p.kind=1
		if head_only: p.kind=1
		# Map skin binds to the outfit skeleton's bones.
		var bind_bone:=PackedInt32Array()
		var bind_rest:Array[Transform3D]=[]
		for i in skin.get_bind_count():
			var bname:=skin.get_bind_name(i)
			if bname=="" and own_skel!=null: bname=own_skel.get_bone_name(skin.get_bind_bone(i))
			bind_bone.append(skel.find_bone(bname))
			bind_rest.append(skin.get_bind_pose(i))
		var keep:=PackedInt32Array()
		keep.resize(src_pos.size())
		keep.fill(-1)
		# Triangles to keep.
		var tris:=PackedInt32Array()
		for t in range(0,src_i.size(),3):
			var ok:=true
			if head_only:
				for c in 3:
					var vi:=src_i[t+c]
					var best:=0
					for k in per:
						if src_w[vi*per+k]>src_w[vi*per+best]: best=k
					var bone:=bind_bone[src_b[vi*per+best]]
					var bname:=skel.get_bone_name(bone) if bone>=0 else ""
					if not (bname in HEAD_BONES): ok=false
			if ok: tris.append_array([src_i[t],src_i[t+1],src_i[t+2]])
		if tris.is_empty(): continue
		for vi in tris:
			if keep[vi]>=0: continue
			keep[vi]=p.pos.size()
			# Rest-space position: bind pose of the strongest bone carries it into skeleton space.
			var best:=0
			for k in per:
				if src_w[vi*per+k]>src_w[vi*per+best]: best=k
			var bi:=src_b[vi*per+best]
			var to_rest:=skel.get_bone_global_rest(bind_bone[bi])*bind_rest[bi] if bind_bone[bi]>=0 else Transform3D.IDENTITY
			p.pos.append(to_rest*src_pos[vi])
			p.nrm.append((to_rest.basis*src_nrm[vi]).normalized())
			p.uv.append(src_uv[vi] if src_uv.size()>vi else Vector2.ZERO)
			# Strongest four weights, renormalized.
			var pairs:=[]
			for k in per: pairs.append([src_w[vi*per+k],src_b[vi*per+k]])
			pairs.sort_custom(func(x,y): return x[0]>y[0])
			var sum:=0.
			for k in 4: sum+=float(pairs[k][0]) if k<pairs.size() else 0.
			for k in 4:
				var w:=float(pairs[k][0])/maxf(sum,1e-6) if k<pairs.size() else 0.
				var bb:int=bind_bone[int(pairs[k][1])] if k<pairs.size() else 0
				p.bones.append(maxi(bb,0))
				p.weights.append(w if bb>=0 else 0.)
		for vi in tris: p.index.append(keep[vi])
		out.append(p)
	return out

# Fewer vertices through the importer's LOD generator, then compacted.
func _simplify(p:Part,keep:float) -> void:
	if keep>=.98 or p.index.size()<300: return
	var im:=ImporterMesh.new()
	var arr:=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=p.pos
	arr[Mesh.ARRAY_NORMAL]=p.nrm
	arr[Mesh.ARRAY_TEX_UV]=p.uv
	arr[Mesh.ARRAY_INDEX]=p.index
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES,arr)
	im.generate_lods(60.,25.,[])
	var best:=p.index
	for l in im.get_surface_lod_count(0):
		var ind:=im.get_surface_lod_indices(0,l)
		if absf(ind.size()-p.index.size()*keep)<absf(best.size()-p.index.size()*keep): best=ind
	if best==p.index: return
	var remap:={}
	var q:=Part.new()
	for vi in best:
		if remap.has(vi): continue
		remap[vi]=q.pos.size()
		q.pos.append(p.pos[vi]); q.nrm.append(p.nrm[vi]); q.uv.append(p.uv[vi])
		for k in 4:
			q.bones.append(p.bones[vi*4+k]); q.weights.append(p.weights[vi*4+k])
	for vi in best: q.index.append(remap[vi])
	p.pos=q.pos; p.nrm=q.nrm; p.uv=q.uv; p.bones=q.bones; p.weights=q.weights; p.index=q.index
