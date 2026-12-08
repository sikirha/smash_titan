extends RefCounted
# 영구 성장. 스테이지에서 흡수한 재료가 누적되고, 누적 재료로 노드를 개방한다.
# 개방한 노드는 런이 끝나도 남는다. 효과는 싱글(공룡 시대) 거인에게만 적용된다.

const MATERIALS := ["wood","mineral","protein","special"]
const MATERIAL_NAMES := {"wood":"나무","mineral":"광물","protein":"단백질","special":"특수광물"}
const MATERIAL_COLORS := {"wood":Color("#c98a4b"),"mineral":Color("#a9b3b8"),"protein":Color("#e0705f"),"special":Color("#8fe3ff")}
# 광물 조각 하나를 흡수할 때 특수광물이 함께 나올 확률. 호박 원석 조각은 더 높다.
const SPECIAL_CHANCE := .035
const SPECIAL_CHANCE_AMBER := .25

# effect 키: reach(팔 리치 배율 가산), rise(넘어짐·회복 시간 배율 감산), wear(질량 손실 배율 감산),
# skill(해금 스킬 id), quake_radius / quake_cooldown(충격파 강화 배율 가산·감산).
const NODES := [
	{"id":"reach_1","name":"긴 팔 I","branch":"wood","cost":{"wood":30},"requires":[],
		"desc":"잡기·타격 리치 +8%","effect":{"reach":.08}},
	{"id":"reach_2","name":"긴 팔 II","branch":"wood","cost":{"wood":90},"requires":["reach_1"],
		"desc":"잡기·타격 리치 +8%","effect":{"reach":.08}},
	{"id":"flex_1","name":"유연한 관절 I","branch":"protein","cost":{"protein":30},"requires":[],
		"desc":"넘어진 뒤 회복 시간 -12%","effect":{"rise":.12}},
	{"id":"flex_2","name":"유연한 관절 II","branch":"protein","cost":{"protein":90},"requires":["flex_1"],
		"desc":"넘어진 뒤 회복 시간 -12%","effect":{"rise":.12}},
	{"id":"hide_1","name":"단단한 피부 I","branch":"mineral","cost":{"mineral":30},"requires":[],
		"desc":"맞아서 깎이는 질량 -10%","effect":{"wear":.10}},
	{"id":"hide_2","name":"단단한 피부 II","branch":"mineral","cost":{"mineral":90},"requires":["hide_1"],
		"desc":"맞아서 깎이는 질량 -10%","effect":{"wear":.10}},
	{"id":"quake","name":"지면 내려찍기","branch":"skill","cost":{},"requires":[],"default":true,
		"desc":"F · 기본 장착. 발로 땅을 내려찍어 주변을 밀어내고 사물을 부수는 충격파","effect":{"skill":"quake"}},
	{"id":"quake_plus","name":"충격파 증폭","branch":"special","cost":{"special":1,"mineral":60},"requires":["quake"],
		"desc":"충격파 범위 +35%, 재사용 대기 -30%","effect":{"quake_radius":.35,"quake_cooldown":.30}},
	{"id":"inhale","name":"들이마시기","branch":"skill","cost":{},"requires":["quake"],"planned":true,
		"desc":"주변 사물을 빨아들인 뒤 내려찍기 (준비 중)","effect":{}},
	{"id":"headbutt","name":"붙잡고 박치기","branch":"skill","cost":{},"requires":["flex_1"],"planned":true,
		"desc":"잡은 상대를 머리로 들이받기 (준비 중)","effect":{}},
	{"id":"eye_laser","name":"눈 레이저","branch":"special","cost":{},"requires":["quake_plus"],"planned":true,
		"desc":"특수광물로 개방하는 원거리 스킬 (준비 중)","effect":{}},
]

var totals := {"wood":0.,"mineral":0.,"protein":0.,"special":0.}
var unlocked: Array[String] = []
var save_path := "user://growth.save"
var persist := true

static func node_by_id(id:String) -> Dictionary:
	for n in NODES:
		if n.id==id: return n
	return {}

func add(material:String, amount:float) -> void:
	if not totals.has(material) or amount<=0.: return
	totals[material]=float(totals[material])+amount

func has(id:String) -> bool:
	return id in unlocked or node_by_id(id).get("default",false)

# Owned nodes: everything bought plus the skills every giant starts with.
func owned() -> Array[String]:
	var ids:Array[String]=unlocked.duplicate()
	for n in NODES:
		if n.get("default",false) and str(n.id) not in ids: ids.append(str(n.id))
	return ids

func prerequisites_met(id:String) -> bool:
	var n:=node_by_id(id)
	if n.is_empty(): return false
	for r in n.requires:
		if not has(r): return false
	return true

func affordable(id:String) -> bool:
	var n:=node_by_id(id)
	if n.is_empty(): return false
	for m in n.cost:
		if float(totals.get(m,0.))+.0001<float(n.cost[m]): return false
	return true

func can_unlock(id:String) -> bool:
	var n:=node_by_id(id)
	return not n.is_empty() and not n.get("planned",false) and not has(id) and prerequisites_met(id) and affordable(id)

func unlock(id:String) -> bool:
	if not can_unlock(id): return false
	var n:=node_by_id(id)
	for m in n.cost: totals[m]=float(totals[m])-float(n.cost[m])
	unlocked.append(id)
	save()
	return true

func _sum(key:String) -> float:
	var total:=0.
	for id in owned():
		total+=float(node_by_id(id).get("effect",{}).get(key,0.))
	return total

func reach_scale() -> float: return 1.+_sum("reach")
func rise_scale() -> float: return maxf(.4,1.-_sum("rise"))
func wear_scale() -> float: return maxf(.4,1.-_sum("wear"))
func quake_radius_scale() -> float: return 1.+_sum("quake_radius")
func quake_cooldown_scale() -> float: return maxf(.3,1.-_sum("quake_cooldown"))

func has_skill(skill:String) -> bool:
	for id in owned():
		if str(node_by_id(id).get("effect",{}).get("skill",""))==skill: return true
	return false

func apply_to(f) -> void:
	f.reach_scale=reach_scale()
	f.rise_scale=rise_scale()
	f.wear_scale=wear_scale()

static func clear_from(f) -> void:
	f.reach_scale=1.
	f.rise_scale=1.
	f.wear_scale=1.

func to_dict() -> Dictionary:
	return {"version":1,"totals":totals.duplicate(),"unlocked":unlocked.duplicate()}

func from_dict(d:Dictionary) -> void:
	for m in MATERIALS: totals[m]=float(d.get("totals",{}).get(m,0.))
	unlocked.clear()
	for id in d.get("unlocked",[]):
		if not node_by_id(str(id)).is_empty() and str(id) not in unlocked: unlocked.append(str(id))

func save() -> void:
	if not persist or save_path.is_empty(): return
	var file:=FileAccess.open(save_path,FileAccess.WRITE)
	if file==null: return
	file.store_string(JSON.stringify(to_dict()))

func load_saved() -> void:
	if save_path.is_empty() or not FileAccess.file_exists(save_path): return
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if parsed is Dictionary: from_dict(parsed)

static func amount_text(amount:float) -> String:
	return "%d" % floori(amount+.0001)
