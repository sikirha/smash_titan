extends SceneTree
# Prints what the Quaternius sources hold: animations, bones, mesh sizes.
# godot --headless --path giant-demo --script res://tools/inspect_assets.gd -- <source dir>

func _init() -> void:
	var src:String=OS.get_cmdline_user_args()[0]
	for path in [src+"/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb",
			src+"/Modular Character Outfits - Fantasy[Standard]/Exports/glTF (Godot-Unreal)/Outfits/Male_Peasant.gltf",
			src+"/Modular Character Outfits - Fantasy[Standard]/Exports/glTF (Godot-Unreal)/Outfits/Male_Ranger.gltf"]:
		var doc:=GLTFDocument.new()
		var state:=GLTFState.new()
		var err:=doc.append_from_file(path,state)
		print("== ",path.get_file()," err ",err)
		var root:=doc.generate_scene(state)
		_walk(root,"")
		var players:=root.find_children("*","AnimationPlayer",true,false)
		for p in players:
			var names:=(p as AnimationPlayer).get_animation_list()
			print("anims ",names.size(),": ",", ".join(names))
	quit()

func _walk(n:Node,pad:String) -> void:
	var info:=""
	if n is Skeleton3D: info=" bones %d" % (n as Skeleton3D).get_bone_count()
	if n is MeshInstance3D:
		var mesh:Mesh=(n as MeshInstance3D).mesh
		var verts:=0
		for s in mesh.get_surface_count(): verts+=mesh.surface_get_array_len(s)
		info=" verts %d surfaces %d aabb %s" % [verts,mesh.get_surface_count(),mesh.get_aabb().size]
	if info!="" or pad.length()<4: print(pad,n.name," <",n.get_class(),">",info)
	for c in n.get_children(): _walk(c,pad+"  ")
