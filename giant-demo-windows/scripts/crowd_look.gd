extends Node3D
# 마을 사람 모습: Quaternius 캐릭터(CC0)를 정점 애니메이션 텍스처로 구운 것을
# 변형(남녀 농민, 수염 농민, 남녀 레인저)마다 MultiMesh 하나로 그린다.
# 사람마다 변형과 칸을 한 번 정하고, 매 프레임 자세(위치·방향·크기)와
# 애니메이션 프레임 두 장과 섞는 비율만 넘긴다. 뼈대 계산은 굽는 도구가 이미 했다.
# 수비병 무기(창·활·방패)와 투구는 구워 둔 손 위치를 따라 별도 MultiMesh로 그린다.

const DIR:="res://assets/crowd/"
const VARIANTS:=["male_peasant","female_peasant","male_bearded","male_ranger","female_ranger"]
const NOMINAL:={"walk":1.35,"jog":3.,"sprint":5.2,"sneak":.9}

var table:Dictionary
var info:Array[Dictionary]=[]
var mms:Array[MultiMesh]=[]
var variant_of:=PackedInt32Array()
var slot_of:=PackedInt32Array()
var gear_mm:Dictionary={}
var gear_items:Dictionary={}
var ready_:=false

static var shader:Shader

func _vat_shader() -> Shader:
	if shader!=null: return shader
	shader=Shader.new()
	shader.code="""
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D vat_pos : filter_nearest;
uniform sampler2D vat_nrm : filter_nearest;
uniform sampler2D albedo : source_color, filter_linear_mipmap;
uniform int vat_width = 2048;
uniform int vertex_count = 1;
// Distance band in which this mesh level shows (in_start, in_end, out_start, out_end);
// next to the neighbouring level a screen-door dither hands one look to the other.
uniform vec4 lod_fade = vec4(-2.0, -1.0, 1e9, 2e9);
varying vec4 tint;
varying float part;
varying float lod_d;
vec3 fetch(sampler2D t, int frame, int v) {
	int idx = frame * vertex_count + v;
	return texelFetch(t, ivec2(idx % vat_width, idx / vat_width), 0).xyz;
}
void vertex() {
	int v = int(UV2.x + 0.5);
	part = UV2.y;
	int fa = int(INSTANCE_CUSTOM.r + 0.5);
	int fb = int(INSTANCE_CUSTOM.g + 0.5);
	float b = INSTANCE_CUSTOM.b;
	VERTEX = mix(fetch(vat_pos, fa, v), fetch(vat_pos, fb, v), b);
	NORMAL = normalize(mix(fetch(vat_nrm, fa, v), fetch(vat_nrm, fb, v), b) * 2.0 - 1.0);
	tint = COLOR;
	lod_d = distance((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, CAMERA_POSITION_WORLD);
}
float bayer4(vec2 frag) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	ivec2 q = ivec2(mod(floor(frag), 4.0));
	return (float(m[q.y * 4 + q.x]) + 0.5) / 16.0;
}
void fragment() {
	float b = bayer4(FRAGCOORD.xy);
	if (b < 1.0 - smoothstep(lod_fade.x, lod_fade.y, lod_d) || b >= 1.0 - smoothstep(lod_fade.z, lod_fade.w, lod_d)) discard;
	vec3 base = texture(albedo, UV).rgb;
	if (part < 0.5) {
		// Cloth: recolor by the instance tint while keeping the texture's shading.
		float l = dot(base, vec3(0.3, 0.55, 0.15));
		base = mix(base, tint.rgb * l * 2.1, 0.62);
	} else if (part < 1.5) {
		base *= mix(0.62, 1.08, tint.a);
	} else {
		float l = dot(base, vec3(0.3, 0.55, 0.15));
		vec3 hc = tint.a < 0.5 ? mix(vec3(0.07, 0.05, 0.04), vec3(0.36, 0.22, 0.12), tint.a * 2.0) : mix(vec3(0.36, 0.22, 0.12), vec3(0.78, 0.62, 0.38), tint.a * 2.0 - 1.0);
		base = hc * l * 2.4;
	}
	ALBEDO = base;
	ROUGHNESS = 0.9;
}
"""
	return shader

# Beyond this many units from the camera villagers use the lighter far mesh.
const FAR_LOD:=60.
# Beyond this a person is a few pixels tall and is drawn as a baked 8-direction
# sprite (a tinted capsule where sprites could not be baked, e.g. headless).
const DOT_LOD:=150.
# Width of the hand-over between levels, where both are drawn and dithered.
const LOD_BLEND:=12.
var dot_mm:MultiMesh
var dot_buf:=PackedFloat32Array()
var dot_count:=0
const FLOATS:=20
var by_name:Dictionary={}
var buffers:Array[PackedFloat32Array]=[]
var filled:PackedInt32Array=PackedInt32Array()
var far_of:PackedInt32Array=PackedInt32Array()
var frustum:Array[Plane]=[]
var eye:=Vector3.ZERO
var level_materials:Array=[]
var bake_materials:Array=[]

func load_assets() -> bool:
	if ready_: return true
	var f:=FileAccess.open(DIR+"crowd.json",FileAccess.READ)
	if f==null: return false
	table=JSON.parse_string(f.get_as_text())
	for v in table.variants:
		var n:=info.size()
		info.append(v)
		by_name[v.name]=n
		var mesh:ArrayMesh=load(DIR+String(v.name)+"_mesh.res")
		var pos_tex:Texture2D=load(DIR+String(v.name)+"_pos.res")
		var nrm_tex:Texture2D=load(DIR+String(v.name)+"_nrm.res")
		for s in mesh.get_surface_count():
			var old:=mesh.surface_get_material(s)
			var mat:=ShaderMaterial.new()
			mat.shader=_vat_shader()
			mat.set_shader_parameter("vat_pos",pos_tex)
			mat.set_shader_parameter("vat_nrm",nrm_tex)
			mat.set_shader_parameter("vat_width",int(table.tex_w))
			mat.set_shader_parameter("vertex_count",int(v.vertices))
			if old is BaseMaterial3D: mat.set_shader_parameter("albedo",(old as BaseMaterial3D).albedo_texture)
			bake_materials.append([mat.duplicate(),mesh,s])
			mesh.surface_set_material(s,mat)
			level_materials.append([mat,String(v.name)])
		# Vertices move in the shader; the instance list itself is culled per person.
		mesh.custom_aabb=AABB(Vector3(-1.2,-.2,-1.2),Vector3(2.4,2.4,2.4))
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.use_custom_data=true
		mm.mesh=mesh
		var node:=MultiMeshInstance3D.new()
		node.multimesh=mm
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.extra_cull_margin=16384.
		add_child(node)
		mms.append(mm)
		buffers.append(PackedFloat32Array())
	filled.resize(mms.size())
	far_of.resize(mms.size())
	for n in info.size(): far_of[n]=by_name.get(String(info[n].name)+"_far",-1)
	# Near models hand over to the far mesh (or straight to sprites), far to sprites.
	for pair in level_materials:
		var name:String=pair[1]
		var far:=name.ends_with("_far")
		var has_far:=by_name.has(name+"_far")
		var start:=Vector2(FAR_LOD-LOD_BLEND,FAR_LOD) if far else Vector2(-2.,-1.)
		var end:=Vector2(FAR_LOD-LOD_BLEND,FAR_LOD) if has_far else Vector2(DOT_LOD-LOD_BLEND,DOT_LOD)
		(pair[0] as ShaderMaterial).set_shader_parameter("lod_fade",Vector4(start.x,start.y,end.x,end.y))
	var cloth:=StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo=true
	cloth.roughness=.95
	var capsule:=CapsuleMesh.new()
	capsule.radius=.5
	capsule.height=2.
	capsule.radial_segments=6
	capsule.rings=1
	capsule.material=cloth
	dot_mm=MultiMesh.new()
	dot_mm.transform_format=MultiMesh.TRANSFORM_3D
	dot_mm.use_colors=true
	dot_mm.mesh=capsule
	var dots:=MultiMeshInstance3D.new()
	dots.multimesh=dot_mm
	dots.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dots.extra_cull_margin=16384.
	add_child(dots)
	_gear_meshes()
	ready_=true
	return true

# Variant per person (index into VARIANTS); buffers sized to the most that can show.
func assign(variants:PackedInt32Array) -> void:
	variant_of=variants
	var counts:=PackedInt32Array()
	counts.resize(mms.size())
	for i in variants.size():
		var n:int=by_name[VARIANTS[variants[i]]]
		counts[n]+=1
		if far_of[n]>=0: counts[far_of[n]]+=1
	for n in mms.size():
		mms[n].instance_count=0
		mms[n].instance_count=counts[n]
		mms[n].visible_instance_count=0
		buffers[n].resize(counts[n]*FLOATS)
	for g in gear_mm: (gear_mm[g] as MultiMesh).instance_count=0
	dot_mm.instance_count=0
	dot_mm.instance_count=variants.size()
	dot_mm.visible_instance_count=0
	dot_buf.resize(variants.size()*16)
	sprite_cap=variants.size()
	if sprite_mm!=null: _size_sprites()

func hide_person(_i:int) -> void:
	pass # people are drawn only when shown this frame

func begin_frame(cam:Camera3D) -> void:
	frustum=cam.get_frustum()
	eye=cam.global_position
	filled.fill(0)
	dot_count=0
	sprite_count=0

func end_frame() -> void:
	if dot_count>0: dot_mm.buffer=dot_buf
	dot_mm.visible_instance_count=dot_count
	if sprite_mm!=null:
		if sprite_count>0: sprite_mm.buffer=sprite_buf
		sprite_mm.visible_instance_count=sprite_count
	for n in mms.size():
		if filled[n]>0: mms[n].buffer=buffers[n]
		mms[n].visible_instance_count=filled[n]

func visible_at(at:Vector3,radius:float) -> bool:
	for p in frustum:
		if p.distance_to(at)>radius: return false
	return true

func anim_length(name:String) -> float:
	return float(table.anims[name].length)

# phase: cycles for loops, 0..1 for one-shots.
func frames_for(name:String,phase:float) -> Vector3:
	var a:Dictionary=table.anims[name]
	var n:=int(a.frames)
	var start:=int(a.start)
	if a.loop:
		var f:=fposmod(phase,1.)*n
		var i0:=int(f)%n
		return Vector3(start+i0,start+(i0+1)%n,f-floorf(f))
	var g:=clampf(phase,0.,1.)*(n-1)
	var j:=mini(int(g),n-1)
	return Vector3(start+j,start+mini(j+1,n-1),g-floorf(g))

# Adds a person to this frame's draw list if the camera sees them; returns the
# placed model transform (scale included) for hanging gear on, or a zero basis if culled.
func show_person(i:int,xf:Transform3D,height_units:float,anim:String,phase:float,cloth:Color,skin:float,hair:float) -> Transform3D:
	var n:int=by_name[VARIANTS[variant_of[i]]]
	if not visible_at(xf.origin+xf.basis.y*height_units*.5,height_units*.75): return Transform3D(Basis.from_scale(Vector3.ZERO),xf.origin)
	var dist:=xf.origin.distance_to(eye)
	if sprites_ready and dist>DOT_LOD-LOD_BLEND:
		_sprite(i,xf,height_units,anim,phase,cloth)
		if dist>DOT_LOD: return Transform3D(Basis.from_scale(Vector3.ZERO),xf.origin)
	elif dist>DOT_LOD:
		var w:=height_units*.24
		var b0:=xf.basis
		var c:=xf.origin+b0.y*height_units*.5
		var sx:=b0.x*w
		var sy:=b0.y*height_units*.5
		var sz:=b0.z*w*.8
		var d:=dot_count*16
		dot_count+=1
		dot_buf[d]=sx.x; dot_buf[d+1]=sy.x; dot_buf[d+2]=sz.x; dot_buf[d+3]=c.x
		dot_buf[d+4]=sx.y; dot_buf[d+5]=sy.y; dot_buf[d+6]=sz.y; dot_buf[d+7]=c.y
		dot_buf[d+8]=sx.z; dot_buf[d+9]=sy.z; dot_buf[d+10]=sz.z; dot_buf[d+11]=c.z
		dot_buf[d+12]=cloth.r; dot_buf[d+13]=cloth.g; dot_buf[d+14]=cloth.b; dot_buf[d+15]=1.
		return Transform3D(Basis.from_scale(Vector3.ZERO),xf.origin)
	if far_of[n]>=0 and dist>FAR_LOD-LOD_BLEND:
		if dist<FAR_LOD: _place(n,xf,height_units,anim,phase,cloth,skin,hair)
		n=far_of[n]
	return _place(n,xf,height_units,anim,phase,cloth,skin,hair)

func _place(n:int,xf:Transform3D,height_units:float,anim:String,phase:float,cloth:Color,skin:float,hair:float) -> Transform3D:
	var h:float=info[n].height
	var s:=height_units/h
	var placed:=Transform3D(xf.basis*Basis.from_scale(Vector3.ONE*s),xf.origin-xf.basis.y*float(info[n].floor)*s)
	var fr:=frames_for(anim,phase)
	var o:=filled[n]*FLOATS
	filled[n]+=1
	var b:=placed.basis
	var buf:=buffers[n]
	buffers[n]=PackedFloat32Array() # drop the second reference so the writes below stay in place
	buf[o]=b.x.x; buf[o+1]=b.y.x; buf[o+2]=b.z.x; buf[o+3]=placed.origin.x
	buf[o+4]=b.x.y; buf[o+5]=b.y.y; buf[o+6]=b.z.y; buf[o+7]=placed.origin.y
	buf[o+8]=b.x.z; buf[o+9]=b.y.z; buf[o+10]=b.z.z; buf[o+11]=placed.origin.z
	buf[o+12]=cloth.r; buf[o+13]=cloth.g; buf[o+14]=cloth.b; buf[o+15]=skin
	buf[o+16]=fr.x; buf[o+17]=fr.y; buf[o+18]=fr.z; buf[o+19]=hair
	buffers[n]=buf
	return placed

# Model-space hand transform (0 right, 1 left) at a frame of a person's variant.
func hand(i:int,frame:int,side:int) -> Transform3D:
	var hands:Array=info[by_name[VARIANTS[variant_of[i]]]].hands
	var o:=(frame*2+side)*12
	return Transform3D(Vector3(hands[o],hands[o+4],hands[o+8]),Vector3(hands[o+1],hands[o+5],hands[o+9]),Vector3(hands[o+2],hands[o+6],hands[o+10]),Vector3(hands[o+3],hands[o+7],hands[o+11]))

# --- Gear --------------------------------------------------------------------------

func _gear_meshes() -> void:
	var wood:=StandardMaterial3D.new()
	wood.vertex_color_use_as_albedo=true
	wood.roughness=.8
	var shaft:=CylinderMesh.new()
	shaft.top_radius=.5
	shaft.bottom_radius=.5
	shaft.height=1.
	shaft.radial_segments=5
	shaft.rings=1
	shaft.material=wood
	var tip:=CylinderMesh.new()
	tip.top_radius=0.
	tip.bottom_radius=.5
	tip.height=1.
	tip.radial_segments=4
	tip.rings=1
	tip.material=wood
	var helm:=SphereMesh.new()
	helm.radius=.5
	helm.height=1.
	helm.is_hemisphere=true
	helm.radial_segments=10
	helm.rings=3
	helm.material=wood
	var shield:=CylinderMesh.new()
	shield.top_radius=.5
	shield.bottom_radius=.5
	shield.height=1.
	shield.radial_segments=12
	shield.rings=1
	shield.material=wood
	var bow:=_bow_mesh()
	bow.surface_set_material(0,wood)
	for pair in [["shaft",shaft],["tip",tip],["helm",helm],["shield",shield],["bow",bow]]:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=pair[1]
		var node:=MultiMeshInstance3D.new()
		node.multimesh=mm
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		gear_mm[pair[0]]=mm
		gear_items[pair[0]]=[]

static func _bow_mesh() -> ArrayMesh:
	# A flat recurve arc, 1 unit tall along y, bowing toward +z.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps:=10
	for k in steps:
		var a0:=lerpf(-1.,1.,float(k)/steps)
		var a1:=lerpf(-1.,1.,float(k+1)/steps)
		var p0:=Vector3(0,a0*.5,(1.-a0*a0)*.16)
		var p1:=Vector3(0,a1*.5,(1.-a1*a1)*.16)
		var w:=Vector3(.02,0,0)
		var d:=Vector3(0,0,.025)
		for q in [[p0-w,p1-w,p1+w],[p0-w,p1+w,p0+w],[p0+d-w,p1+d+w,p1+d-w],[p0+d-w,p0+d+w,p1+d+w]]:
			for v in q: st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func begin_gear() -> void:
	for g in gear_items: gear_items[g].clear()

func add_gear(kind:String,xf:Transform3D,color:Color) -> void:
	gear_items[kind].append([xf,color])

func end_gear() -> void:
	for g in gear_items:
		var mm:MultiMesh=gear_mm[g]
		var list:Array=gear_items[g]
		if mm.instance_count!=list.size(): mm.instance_count=list.size()
		for k in list.size():
			mm.set_instance_transform(k,list[k][0])
			mm.set_instance_color(k,list[k][1])

# --- Far sprites -------------------------------------------------------------------
# Far people are pixel sprites baked once from the same animated models: 8 facings x
# 11 poses (idle, 4 walk, 4 run, cower, fallen) per base variant, rendered with an
# orthographic camera into an atlas twice, cloth black and cloth white, so the sprite
# shader can mix any cloth colour back in exactly as the models tint it.

const SPRITE_PX:=64
const SPRITE_DIRS:=8
const SPRITE_POSES:=11
const SPRITE_PITCH:=40.
var sprites_ready:=false
var sprite_mm:MultiMesh
var sprite_buf:=PackedFloat32Array()
var sprite_count:=0
var sprite_cap:=0
var sprite_cell:=1. # model units per cell side (twice the tallest model)

# Pose frame (VAT frame index) for each of the 11 sprite poses.
func _pose_frames() -> PackedInt32Array:
	var out:=PackedInt32Array()
	var a:Dictionary=table.anims
	out.append(int(a.idle.start))
	for k in 4: out.append(int(a.walk.start)+int(roundf(k*float(a.walk.frames)/4.)))
	for k in 4: out.append(int(a.sprint.start)+int(roundf(k*float(a.sprint.frames)/4.)))
	out.append(int(a.cower.start)+int(a.cower.frames)/2)
	out.append(int(a.death.start)+int(a.death.frames)-1)
	return out

static func _sprite_pose(anim:String,phase:float) -> int:
	match anim:
		"walk": return 1+int(fposmod(phase,1.)*4.)%4
		"jog","sprint": return 5+int(fposmod(phase,1.)*4.)%4
		"cower": return 9
		"death": return 10 if phase>.6 else 0
	return 0

func bake_sprites() -> void:
	if sprites_ready or not ready_ or DisplayServer.get_name()=="headless": return
	var bases:=VARIANTS.size()
	var cols:=bases*SPRITE_DIRS
	var size:=Vector2i(cols*SPRITE_PX,SPRITE_POSES*SPRITE_PX)
	var tallest:=0.
	for n in bases: tallest=maxf(tallest,float(info[by_name[VARIANTS[n]]].height))
	sprite_cell=tallest*2.
	var poses:=_pose_frames()
	var cam_basis:=Basis(Vector3.RIGHT,-deg_to_rad(SPRITE_PITCH))
	var views:Array[SubViewport]=[]
	for pass_ in 2:
		var vp:=SubViewport.new()
		vp.size=size
		vp.transparent_bg=true
		vp.own_world_3d=true
		vp.render_target_update_mode=SubViewport.UPDATE_ONCE
		vp.msaa_3d=Viewport.MSAA_DISABLED
		add_child(vp)
		var env:=WorldEnvironment.new()
		env.environment=Environment.new()
		env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color=Color(.55,.56,.6)
		env.environment.background_mode=Environment.BG_CLEAR_COLOR
		vp.add_child(env)
		var sun:=DirectionalLight3D.new()
		sun.rotation_degrees=Vector3(-52,-37,0)
		sun.light_color=Color("#fff0dd")
		sun.light_energy=.69
		vp.add_child(sun)
		var cam:=Camera3D.new()
		cam.projection=Camera3D.PROJECTION_ORTHOGONAL
		cam.size=SPRITE_POSES*sprite_cell
		cam.keep_aspect=Camera3D.KEEP_HEIGHT
		cam.near=.05
		cam.far=400.
		cam.transform=Transform3D(cam_basis,cam_basis.z*200.)
		vp.add_child(cam)
		cam.current=true
		var shade:=0. if pass_==0 else 1.
		for v in bases:
			var n:int=by_name[VARIANTS[v]]
			var mesh:ArrayMesh=(mms[n].mesh as ArrayMesh).duplicate()
			for entry in bake_materials:
				if entry[1]==mms[n].mesh: mesh.surface_set_material(entry[2],entry[0])
			var mm:=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.use_colors=true
			mm.use_custom_data=true
			mm.mesh=mesh
			mm.instance_count=SPRITE_DIRS*SPRITE_POSES
			var k:=0
			for pose in SPRITE_POSES:
				for d in SPRITE_DIRS:
					var col:=v*SPRITE_DIRS+d
					var center:=cam_basis.x*((col+.5)-cols*.5)*sprite_cell+cam_basis.y*(SPRITE_POSES*.5-pose-.5)*sprite_cell
					var feet:=center-Vector3.UP*float(info[n].floor)
					mm.set_instance_transform(k,Transform3D(Basis(Vector3.UP,d*TAU/SPRITE_DIRS),feet))
					mm.set_instance_color(k,Color(shade,shade,shade,.5))
					mm.set_instance_custom_data(k,Color(poses[pose],poses[pose],0.,.5))
					k+=1
			var node:=MultiMeshInstance3D.new()
			node.multimesh=mm
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.extra_cull_margin=16384.
			vp.add_child(node)
		views.append(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var dark:=views[0].get_texture().get_image()
	var light:=views[1].get_texture().get_image()
	for vp in views: vp.queue_free()
	if dark==null or light==null or dark.is_empty(): return
	var dump:=OS.get_environment("VILLAGE_SPRITE_DUMP")
	if dump!="":
		dark.save_png(dump.path_join("sprites_dark.png"))
		light.save_png(dump.path_join("sprites_light.png"))
	dark.generate_mipmaps()
	light.generate_mipmaps()
	_sprite_node(ImageTexture.create_from_image(dark),ImageTexture.create_from_image(light),Vector2(cols,SPRITE_POSES))
	sprites_ready=true

func _sprite_node(dark:Texture2D,light:Texture2D,grid:Vector2) -> void:
	var sh:=Shader.new()
	sh.code="""
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform;
uniform sampler2D dark : source_color, filter_nearest_mipmap;
uniform sampler2D light : source_color, filter_nearest_mipmap;
uniform vec2 grid = vec2(40.0, 11.0);
uniform float pitch = 0.7;
uniform vec2 fade = vec2(%s, %s);
varying vec2 cell_uv;
varying float lod_d;
void vertex() {
	// Feet at the instance origin; the quad faces the camera at the person's size.
	vec3 origin = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 cam_right = INV_VIEW_MATRIX[0].xyz;
	vec3 cam_up = INV_VIEW_MATRIX[1].xyz;
	vec3 world = origin + (cam_right * VERTEX.x + cam_up * VERTEX.y) * size;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	lod_d = distance(origin, CAMERA_POSITION_WORLD);
	// Facing relative to the camera picks one of 8 columns.
	vec3 back = INV_VIEW_MATRIX[2].xyz;
	float cam_yaw = atan(back.x, back.z);
	float rel = INSTANCE_CUSTOM.g - cam_yaw;
	int dir = int(mod(round(rel / (6.2831853 / 8.0)), 8.0));
	float col = INSTANCE_CUSTOM.r * 8.0 + float(dir);
	float row = INSTANCE_CUSTOM.b;
	cell_uv = (vec2(col, row) + vec2(UV.x, UV.y)) / grid;
}
float bayer4(vec2 frag) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	ivec2 q = ivec2(mod(floor(frag), 4.0));
	return (float(m[q.y * 4 + q.x]) + 0.5) / 16.0;
}
void fragment() {
	if (bayer4(FRAGCOORD.xy) < 1.0 - smoothstep(fade.x, fade.y, lod_d)) discard;
	vec4 d = texture(dark, cell_uv);
	if (d.a < 0.5) discard;
	vec3 l = texture(light, cell_uv).rgb;
	ALBEDO = mix(d.rgb, l.rgb, COLOR.rgb);
}
""" % [DOT_LOD-LOD_BLEND,DOT_LOD]
	var mat:=ShaderMaterial.new()
	mat.shader=sh
	mat.set_shader_parameter("dark",dark)
	mat.set_shader_parameter("light",light)
	mat.set_shader_parameter("grid",grid)
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE
	# The cell spans one cell size around the feet: centre the quad so feet sit mid-cell.
	quad.center_offset=Vector3.ZERO
	quad.material=mat
	sprite_mm=MultiMesh.new()
	sprite_mm.transform_format=MultiMesh.TRANSFORM_3D
	sprite_mm.use_colors=true
	sprite_mm.use_custom_data=true
	sprite_mm.mesh=quad
	var node:=MultiMeshInstance3D.new()
	node.multimesh=sprite_mm
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin=16384.
	add_child(node)
	_size_sprites()

func _size_sprites() -> void:
	sprite_mm.instance_count=0
	sprite_mm.use_custom_data=true
	sprite_mm.instance_count=sprite_cap
	sprite_mm.visible_instance_count=0
	sprite_buf.resize(sprite_cap*20)

func _sprite(i:int,xf:Transform3D,height_units:float,anim:String,phase:float,cloth:Color) -> void:
	if sprite_count>=sprite_cap: return
	var n:int=by_name[VARIANTS[variant_of[i]]]
	var s:=sprite_cell*height_units/float(info[n].height)
	var fwd:=xf.basis.z
	var yaw:=atan2(fwd.x,fwd.z)
	var o:=sprite_count*20
	sprite_count+=1
	var p:=xf.origin
	sprite_buf[o]=s; sprite_buf[o+1]=0.; sprite_buf[o+2]=0.; sprite_buf[o+3]=p.x
	sprite_buf[o+4]=0.; sprite_buf[o+5]=s; sprite_buf[o+6]=0.; sprite_buf[o+7]=p.y
	sprite_buf[o+8]=0.; sprite_buf[o+9]=0.; sprite_buf[o+10]=s; sprite_buf[o+11]=p.z
	sprite_buf[o+12]=cloth.r; sprite_buf[o+13]=cloth.g; sprite_buf[o+14]=cloth.b; sprite_buf[o+15]=1.
	sprite_buf[o+16]=variant_of[i]; sprite_buf[o+17]=yaw; sprite_buf[o+18]=_sprite_pose(anim,phase); sprite_buf[o+19]=0.
