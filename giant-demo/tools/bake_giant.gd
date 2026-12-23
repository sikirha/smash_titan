extends SceneTree
# Bakes the fighting giant (skinned body, hair, eyes) and its animation clips from
# the CC0 Quaternius packs into res://assets/brawl/ (see assets/LICENSES.md).
#   godot --headless --path giant-demo --script res://tools/bake_giant.gd -- <source dir>

const OUT:="res://assets/brawl/"
const TEX_SIZE:=1024
# name in game -> source clip
const CLIPS:={
	"idle":"Idle_Loop","walk":"Walk_Loop","jog":"Jog_Fwd_Loop","sprint":"Sprint_Loop",
	"crouch":"Crouch_Idle_Loop","crouch_walk":"Crouch_Fwd_Loop","jab":"Punch_Jab","cross":"Punch_Cross",
	"push":"Push_Loop","hit_chest":"Hit_Chest","hit_head":"Hit_Head","death":"Death01",
	"roll":"Roll","jump_start":"Jump_Start","jump":"Jump_Loop","land":"Jump_Land",
	"swim":"Swim_Fwd_Loop","smash":"Sword_Attack","dance":"Dance_Loop","sit":"Sitting_Idle_Loop",
	"cast":"Spell_Simple_Idle_Loop","interact":"Interact","fists":"Sword_Idle",
}

func _init() -> void:
	var src:String=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_clips(src)
	_body(src)
	quit()

func _load(path:String) -> Node:
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	if doc.append_from_file(path,state)!=OK: push_error("cannot load "+path)
	return doc.generate_scene(state)

func _clips(src:String) -> void:
	var ual:=_load(src+"/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb")
	var player:AnimationPlayer=ual.find_children("*","AnimationPlayer",true,false)[0]
	var out:=AnimationLibrary.new()
	for name in CLIPS:
		var from:Animation=player.get_animation(CLIPS[name])
		var clip:Animation=from.duplicate(true)
		# Bone names only; fingers stay (fists), scale tracks go.
		for t in range(clip.get_track_count()-1,-1,-1):
			var bone:=String(clip.track_get_path(t).get_concatenated_subnames())
			var kind:=clip.track_get_type(t)
			if kind==Animation.TYPE_SCALE_3D or (kind==Animation.TYPE_POSITION_3D and bone!="pelvis"): clip.remove_track(t)
			else: clip.track_set_path(t,NodePath("Skeleton:"+bone))
		out.add_animation(name,clip)
	print("clips ",ResourceSaver.save(out,OUT+"clips.res",ResourceSaver.FLAG_COMPRESS))

func _texture(path:String,file:String,normal:=false,size:=TEX_SIZE) -> Texture2D:
	var img:=Image.load_from_file(path)
	img.resize(size,size,Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps(normal)
	img.compress(Image.COMPRESS_S3TC,Image.COMPRESS_SOURCE_NORMAL if normal else Image.COMPRESS_SOURCE_SRGB)
	ResourceSaver.save(ImageTexture.create_from_image(img),OUT+file+".res",ResourceSaver.FLAG_COMPRESS)
	return load(OUT+file+".res")

func _body(src:String) -> void:
	var pack:=src+"/Universal Base Characters[Standard]/"
	var tex:=pack+"Base Characters/Textures/"
	_texture(tex+"T_Superhero_Male_Ligh.png","skin_albedo")
	_texture(tex+"Normals Unity - Godot/T_Superhero_Male_Normal.png","skin_normal",true)
	_texture(tex+"T_Eye_Brown.png","eye_albedo",false,256)
	_texture(tex+"T_Hair_1_BaseColor.png","hair_albedo",false,512)
	var body:=_load(pack+"Base Characters/Godot - UE/Superhero_Male_FullBody.gltf")
	var skel:Skeleton3D=body.find_children("*","Skeleton3D",true,false)[0]
	var root:=Node3D.new()
	root.name="Giant"
	skel.get_parent().remove_child(skel)
	root.add_child(skel)
	skel.owner=null
	skel.name="Skeleton"
	skel.transform=Transform3D.IDENTITY
	_own(skel,root)
	for style in ["Hair_Beard","Hair_SimpleParted","Hair_Buzzed"]:
		var path:=pack+"Hairstyles/Rigged to Head Bone/glTF (Godot -Unreal)/%s.gltf" % style
		if not FileAccess.file_exists(path):
			print("no ",style)
			continue
		var hair:=_load(path)
		var own:Skeleton3D=hair.find_children("*","Skeleton3D",true,false)[0]
		for mi:MeshInstance3D in hair.find_children("*","MeshInstance3D",true,false):
			# Rebind by name so the skin fits the body's skeleton.
			var skin:Skin=mi.skin.duplicate()
			for b in skin.get_bind_count():
				if skin.get_bind_name(b)=="": skin.set_bind_name(b,own.get_bone_name(skin.get_bind_bone(b)))
			mi.get_parent().remove_child(mi)
			skel.add_child(mi)
			mi.name=style
			mi.skin=skin
			mi.skeleton=NodePath("..")
			_own(mi,root)
	for mi:MeshInstance3D in skel.find_children("*","MeshInstance3D",true,false):
		for s in mi.mesh.get_surface_count(): mi.mesh.surface_set_material(s,null)
		print(mi.name," ",mi.mesh.get_surface_count()," ",mi.mesh.surface_get_array_len(0))
	var packed:=PackedScene.new()
	print("pack ",packed.pack(root)," ",ResourceSaver.save(packed,OUT+"giant.scn",ResourceSaver.FLAG_COMPRESS))

func _own(n:Node,root:Node) -> void:
	n.owner=root
	for c in n.get_children(): _own(c,root)
