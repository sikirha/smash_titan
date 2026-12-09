extends RefCounted
# 영구 성장. 스테이지에서 흡수한 재료가 누적되고, 누적 재료로 노드를 개방한다.
# 개방한 노드는 런이 끝나도 남는다. 효과는 싱글(공룡 시대) 거인에게만 적용된다.

const MATERIALS := ["wood","mineral","protein","special"]
const MATERIAL_NAMES := {"wood":"나무","mineral":"광물","protein":"단백질","special":"특수광물"}
const MATERIAL_COLORS := {"wood":Color("#c98a4b"),"mineral":Color("#a9b3b8"),"protein":Color("#e0705f"),"special":Color("#8fe3ff")}
# 광물 조각 하나를 흡수할 때 특수광물이 함께 나올 확률. 호박 원석 조각은 더 높다.
const SPECIAL_CHANCE := .035
const SPECIAL_CHANCE_AMBER := .25

# 노드 트리. col = 가지(0 나무 · 1 단백질 · 2 광물 · 3 스킬 · 4 특수광물), tier = 위에서부터 단계.
# effect 키: reach(팔 리치 배율 가산), rise(넘어짐·회복 시간 배율 감산), wear(질량 손실 배율 감산),
# skill(해금 스킬 id), quake_radius / quake_cooldown(충격파 범위 가산·재사용 감산),
# inhale_range / inhale_cooldown(들이마시기), headbutt_power(박치기 피해 가산), laser_power / laser_length(눈 레이저).
# 비용 단위는 흡수한 kg. 1단계는 한 판, 2단계는 몇 판, 3단계는 프롤로그·도시처럼 크게 자란 판에서 모이는 양.
const COLUMNS := ["나무 · 팔","단백질 · 관절","광물 · 피부","스킬","특수광물"]
const NODES := [
	{"id":"reach_1","name":"긴 팔 I","branch":"wood","col":0,"tier":0,"cost":{"wood":25},"requires":[],
		"desc":"잡기·타격 리치 +8%","effect":{"reach":.08}},
	{"id":"reach_2","name":"긴 팔 II","branch":"wood","col":0,"tier":1,"cost":{"wood":150},"requires":["reach_1"],
		"desc":"잡기·타격 리치 +8%","effect":{"reach":.08}},
	{"id":"reach_3","name":"긴 팔 III","branch":"wood","col":0,"tier":2,"cost":{"wood":700},"requires":["reach_2"],
		"desc":"잡기·타격 리치 +10%","effect":{"reach":.10}},
	{"id":"flex_1","name":"유연한 관절 I","branch":"protein","col":1,"tier":0,"cost":{"protein":25},"requires":[],
		"desc":"넘어진 뒤 회복 시간 -12%","effect":{"rise":.12}},
	{"id":"flex_2","name":"유연한 관절 II","branch":"protein","col":1,"tier":1,"cost":{"protein":150},"requires":["flex_1"],
		"desc":"넘어진 뒤 회복 시간 -12%","effect":{"rise":.12}},
	{"id":"flex_3","name":"유연한 관절 III","branch":"protein","col":1,"tier":2,"cost":{"protein":700},"requires":["flex_2"],
		"desc":"넘어진 뒤 회복 시간 -14%","effect":{"rise":.14}},
	{"id":"hide_1","name":"단단한 피부 I","branch":"mineral","col":2,"tier":0,"cost":{"mineral":25},"requires":[],
		"desc":"맞아서 깎이는 질량 -10%","effect":{"wear":.10}},
	{"id":"hide_2","name":"단단한 피부 II","branch":"mineral","col":2,"tier":1,"cost":{"mineral":150},"requires":["hide_1"],
		"desc":"맞아서 깎이는 질량 -10%","effect":{"wear":.10}},
	{"id":"hide_3","name":"단단한 피부 III","branch":"mineral","col":2,"tier":2,"cost":{"mineral":700},"requires":["hide_2"],
		"desc":"맞아서 깎이는 질량 -12%","effect":{"wear":.12}},
	{"id":"quake","name":"지면 내려찍기","branch":"skill","col":3,"tier":0,"cost":{},"requires":[],"default":true,
		"desc":"F · 기본 장착. 발로 땅을 내려찍어 주변을 밀어내고 사물을 부수는 충격파 (재사용 3초)","effect":{"skill":"quake"}},
	{"id":"inhale","name":"들이마시기","branch":"skill","col":3,"tier":1,"cost":{"wood":60,"mineral":60},"requires":["quake"],
		"desc":"V 누르고 있기 · 앞쪽 조각·작은 몸·소품을 빨아들이다 떼면 그 자리를 내려찍어 (재사용 7초)","effect":{"skill":"inhale"}},
	{"id":"headbutt","name":"붙잡고 박치기","branch":"skill","col":3,"tier":2,"cost":{"protein":80},"requires":["flex_1"],
		"desc":"잡고 있을 때 F · 끌어당겨 머리로 들이받아 크게 휘청이게 해 (재사용 2초)","effect":{"skill":"headbutt"}},
	{"id":"eye_laser","name":"눈 레이저","branch":"special","col":3,"tier":3,"cost":{"special":3,"mineral":200},"requires":["hide_1"],
		"desc":"C · 마우스 쪽으로 1.2초 동안 눈에서 열선을 쏴. 처음 닿는 관절·소품·건물을 태워 (재사용 8초)","effect":{"skill":"laser"}},
	{"id":"quake_plus","name":"충격파 증폭","branch":"special","col":4,"tier":0,"cost":{"special":1,"mineral":60},"requires":["quake"],
		"desc":"충격파 범위 +35%, 재사용 대기 -30%","effect":{"quake_radius":.35,"quake_cooldown":.30}},
	{"id":"inhale_plus","name":"폭풍 흡입","branch":"special","col":4,"tier":1,"cost":{"special":1,"wood":300},"requires":["inhale"],
		"desc":"들이마시기 범위 +40%, 재사용 대기 -30%","effect":{"inhale_range":.40,"inhale_cooldown":.30}},
	{"id":"headbutt_plus","name":"강철 이마","branch":"special","col":4,"tier":2,"cost":{"special":1,"protein":300},"requires":["headbutt"],
		"desc":"박치기 피해·충격 +60%","effect":{"headbutt_power":.60}},
	{"id":"laser_plus","name":"집광 레이저","branch":"special","col":4,"tier":3,"cost":{"special":2,"mineral":500},"requires":["eye_laser"],
		"desc":"레이저 위력 +50%, 사거리 +30%","effect":{"laser_power":.50,"laser_length":.30}},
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
func inhale_range_scale() -> float: return 1.+_sum("inhale_range")
func inhale_cooldown_scale() -> float: return maxf(.3,1.-_sum("inhale_cooldown"))
func headbutt_power() -> float: return 1.+_sum("headbutt_power")
func laser_power() -> float: return 1.+_sum("laser_power")
func laser_length_scale() -> float: return 1.+_sum("laser_length")

# Node state for the tree view: owned, open (buyable now), short (prerequisites met,
# materials missing), locked (prerequisite missing).
func node_state(id:String) -> String:
	if has(id): return "owned"
	if not prerequisites_met(id): return "locked"
	return "open" if affordable(id) else "short"

func has_skill(skill:String) -> bool:
	for id in owned():
		if str(node_by_id(id).get("effect",{}).get("skill",""))==skill: return true
	return false

func apply_to(f) -> void:
	f.reach_scale=reach_scale()
	f.rise_scale=rise_scale()
	f.wear_scale=wear_scale()
	f.set_meta("headbutt_power",headbutt_power())

static func clear_from(f) -> void:
	f.reach_scale=1.
	f.rise_scale=1.
	f.wear_scale=1.
	f.remove_meta("headbutt_power")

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
