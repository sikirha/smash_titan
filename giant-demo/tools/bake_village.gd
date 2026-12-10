extends SceneTree
# Converts the pieces of Quaternius' Medieval Village MegaKit (CC0) that the village
# houses use into small mesh resources and shared textures.
#   godot --headless --path giant-demo --script res://tools/bake_village.gd -- <source dir>
# Output in res://assets/village/: <piece>.res (surfaces named after their kit
# material), mat_<material>_albedo.res / _normal.res, and kit.json with each
# material's base color and each piece's bounds.

const OUT:="res://assets/village/"
const TEX_SIZE:=1024
const PIECES:=[
	"Wall_Plaster_Straight","Wall_Plaster_Straight_Base","Wall_Plaster_WoodGrid",
	"Wall_Plaster_Window_Wide_Flat","Wall_Plaster_Window_Thin_Round","Wall_Plaster_Door_Flat",
	"Wall_UnevenBrick_Straight","Wall_UnevenBrick_Window_Wide_Round","Wall_UnevenBrick_Door_Round",
	"Window_Wide_Flat1","Window_Thin_Round1","Window_Wide_Round1",
	"WindowShutters_Wide_Flat_Open","WindowShutters_Wide_Flat_Closed",
	"Door_1_Flat","Door_1_Round",
	"Corner_Exterior_Wood","Corner_Exterior_Brick",
	"Roof_RoundTiles_4x4","Roof_RoundTiles_4x6","Roof_RoundTiles_4x8",
	"Roof_RoundTiles_6x6","Roof_RoundTiles_6x8","Roof_RoundTiles_6x10","Roof_RoundTiles_6x12",
	"Roof_RoundTiles_8x8","Roof_RoundTiles_8x10","Roof_RoundTiles_8x12",
	"Roof_Front_Brick4","Roof_Front_Brick6","Roof_Front_Brick8",
	"Prop_Chimney2","Prop_Crate","Prop_Wagon","Prop_WoodenFence_Single","Wall_BottomCover",
]

var materials:={}
var pieces:={}

func _init() -> void:
	var src:String=OS.get_cmdline_user_args()[0]+"/Medieval Village MegaKit[Standard]/glTF/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for name in PIECES:
		var doc:=GLTFDocument.new()
		var state:=GLTFState.new()
		if doc.append_from_file(src+name+".gltf",state)!=OK:
			push_error("missing "+name)
			continue
		var root:=doc.generate_scene(state)
		var groups:={}
		for mi in root.find_children("*","MeshInstance3D",true,false):
			var xf:=Transform3D.IDENTITY
			var n:Node=mi
			while n!=root:
				if n is Node3D: xf=(n as Node3D).transform*xf
				n=n.get_parent()
			var mesh:Mesh=(mi as MeshInstance3D).mesh
			for s in mesh.get_surface_count():
				var mat:=mesh.surface_get_material(s)
				var mname:=String(mat.resource_name) if mat!=null else "MI_Default"
				_material(mname,mat)
				if not groups.has(mname): groups[mname]=[]
				groups[mname].append([mesh,s,xf])
		var out:=ArrayMesh.new()
		for mname in groups:
			var st:=SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for g in groups[mname]: st.append_from(g[0],g[1],g[2])
			st.generate_tangents()
			out=st.commit(out)
			out.surface_set_name(out.get_surface_count()-1,mname)
		var box:=out.get_aabb()
		pieces[name]={"pos":[box.position.x,box.position.y,box.position.z],"size":[box.size.x,box.size.y,box.size.z]}
		ResourceSaver.save(out,OUT+name+".res",ResourceSaver.FLAG_COMPRESS)
		root.free()
	var f:=FileAccess.open(OUT+"kit.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"materials":materials,"pieces":pieces},"\t"))
	f.close()
	print("baked %d pieces, %d materials" % [pieces.size(),materials.size()])
	quit()

func _material(mname:String,mat:Material) -> void:
	if materials.has(mname): return
	var entry:={"color":[1,1,1,1],"albedo":false,"normal":false}
	if mat is BaseMaterial3D:
		var b:=mat as BaseMaterial3D
		entry.color=[b.albedo_color.r,b.albedo_color.g,b.albedo_color.b,b.albedo_color.a]
		entry.transparent=b.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED
		if b.albedo_texture!=null:
			_save_texture(b.albedo_texture,OUT+"mat_"+mname+"_albedo.res",false)
			entry.albedo=true
		if b.normal_enabled and b.normal_texture!=null:
			_save_texture(b.normal_texture,OUT+"mat_"+mname+"_normal.res",true)
			entry.normal=true
	materials[mname]=entry

func _save_texture(tex:Texture2D,path:String,normal:bool) -> void:
	var img:=tex.get_image()
	if img.is_compressed(): img.decompress()
	if img.get_width()>TEX_SIZE: img.resize(TEX_SIZE,TEX_SIZE*img.get_height()/img.get_width(),Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps(normal)
	img.compress(Image.COMPRESS_S3TC,Image.COMPRESS_SOURCE_NORMAL if normal else Image.COMPRESS_SOURCE_SRGB)
	ResourceSaver.save(ImageTexture.create_from_image(img),path,ResourceSaver.FLAG_COMPRESS)
