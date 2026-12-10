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
varying vec4 tint;
varying float part;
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
}
void fragment() {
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

func load_assets() -> bool:
	if ready_: return true
	var f:=FileAccess.open(DIR+"crowd.json",FileAccess.READ)
	if f==null: return false
	table=JSON.parse_string(f.get_as_text())
	for v in table.variants: info.append(v)
	for n in VARIANTS.size():
		var mesh:ArrayMesh=load(DIR+VARIANTS[n]+"_mesh.res")
		var pos_tex:Texture2D=load(DIR+VARIANTS[n]+"_pos.res")
		var nrm_tex:Texture2D=load(DIR+VARIANTS[n]+"_nrm.res")
		for s in mesh.get_surface_count():
			var old:=mesh.surface_get_material(s)
			var mat:=ShaderMaterial.new()
			mat.shader=_vat_shader()
			mat.set_shader_parameter("vat_pos",pos_tex)
			mat.set_shader_parameter("vat_nrm",nrm_tex)
			mat.set_shader_parameter("vat_width",int(table.tex_w))
			mat.set_shader_parameter("vertex_count",int(info[n].vertices))
			if old is BaseMaterial3D: mat.set_shader_parameter("albedo",(old as BaseMaterial3D).albedo_texture)
			mesh.surface_set_material(s,mat)
		# Vertices move in the shader, so give the culling box room for a lying or reaching body.
		mesh.custom_aabb=AABB(Vector3(-1.2,-.2,-1.2),Vector3(2.4,2.4,2.4))
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.use_custom_data=true
		mm.mesh=mesh
		var node:=MultiMeshInstance3D.new()
		node.multimesh=mm
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		mms.append(mm)
	_gear_meshes()
	ready_=true
	return true

# Variant per person: villagers are peasants, defenders wear the ranger outfit.
func assign(variants:PackedInt32Array) -> void:
	variant_of=variants
	slot_of.resize(variants.size())
	var counts:=[0,0,0,0,0]
	for i in variants.size():
		slot_of[i]=counts[variants[i]]
		counts[variants[i]]+=1
	for n in mms.size():
		mms[n].instance_count=0
		mms[n].instance_count=counts[n]
		for s in counts[n]: mms[n].set_instance_transform(s,Transform3D(Basis.from_scale(Vector3.ZERO),Vector3(0,-50,0)))
	for g in gear_mm: (gear_mm[g] as MultiMesh).instance_count=0

func hide_person(i:int) -> void:
	if i>=variant_of.size(): return
	mms[variant_of[i]].set_instance_transform(slot_of[i],Transform3D(Basis.from_scale(Vector3.ZERO),Vector3(0,-50,0)))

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

func show_person(i:int,xf:Transform3D,height_units:float,anim:String,phase:float,cloth:Color,skin:float,hair:float) -> Transform3D:
	var n:=variant_of[i]
	var h:float=info[n].height
	var s:=height_units/h
	var placed:=Transform3D(xf.basis*Basis.from_scale(Vector3.ONE*s),xf.origin-xf.basis.y*float(info[n].floor)*s)
	var mm:=mms[n]
	mm.set_instance_transform(slot_of[i],placed)
	mm.set_instance_color(slot_of[i],Color(cloth.r,cloth.g,cloth.b,skin))
	var fr:=frames_for(anim,phase)
	mm.set_instance_custom_data(slot_of[i],Color(fr.x,fr.y,fr.z,hair))
	return placed

# Model-space hand transform (0 right, 1 left) at a frame of a person's variant.
func hand(i:int,frame:int,side:int) -> Transform3D:
	var hands:Array=info[variant_of[i]].hands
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
