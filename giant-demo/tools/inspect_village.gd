extends SceneTree
func _init():
	var dir:String=OS.get_cmdline_user_args()[0]
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".gltf"): continue
		var doc:=GLTFDocument.new(); var st:=GLTFState.new()
		if doc.append_from_file(dir+"/"+f,st)!=OK: continue
		var root:=doc.generate_scene(st)
		var verts:=0; var aabb:=AABB(); var first:=true; var mats:=[]
		for mi in root.find_children("*","MeshInstance3D",true,false):
			var m:Mesh=mi.mesh
			for s in m.get_surface_count():
				verts+=m.surface_get_array_len(s)
				var mat=m.surface_get_material(s)
				mats.append(mat.resource_name if mat else "-")
			var b:AABB=mi.global_transform*m.get_aabb() if mi.is_inside_tree() else mi.transform*m.get_aabb()
			aabb=b if first else aabb.merge(b); first=false
		print("%s v%d pos%s size%s %s" % [f.get_basename(),verts,aabb.position.snapped(Vector3.ONE*.01),aabb.size.snapped(Vector3.ONE*.01),",".join(mats)])
	quit()
