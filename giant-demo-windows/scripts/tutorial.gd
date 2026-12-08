extends RefCounted

const LESSONS := [
	{"id":"weight","title":"한쪽 어깨 돌격","cue":"작은 교관이 직선 주로 끝에 서 있다.","task":"커서를 교관 뒤에 두고 달려. 어깨가 앞으로 나오면 그대로 맞혀.","result":"가속한 앞어깨가 닿자 작은 교관이 밀려났어.","retry":"급하게 꺾으면 돌격이 풀려. 뒤쪽 지면을 가리키고 곧게 달려.","gap":10.8},
	{"id":"brake","title":"달리다 멈추기","cue":"교관까지 직선으로 달릴 공간이 있다.","task":"신호가 뜨면 스페이스를 누르고 있어. 두 발이 멈추는 거리를 확인해.","result":"달리던 방향으로 감속해 두 발로 멈췄어. 스페이스를 떼면 다시 달려.","retry":"달려서 속도를 낸 뒤 스페이스를 계속 누르고 있어.","gap":14.0},
	{"id":"shove_dive","title":"날아오는 상체 밀기","cue":"같은 체급의 교관이 도약을 준비한다. 손을 준비하면 달려들 거야.","task":"스페이스로 자리를 지키고 좌클릭을 길게 눌러. 놓기 신호가 뜨면 손을 떼서 날아오는 상체를 밀어.","result":"두 손이 날아드는 상체를 밀자 두 거인 모두 반동을 받았어.","retry":"좌클릭을 0.26초 이상 누른 채 기다렸다가 교관의 도약에 맞춰 떼어 봐.","gap":5.2},
	{"id":"crouch_clear","title":"숙여서 점프 흘리기","cue":"같은 체급의 교관이 내 머리 위를 가로지른다.","task":"스페이스로 멈춰 선 채 Q를 눌러. 교관의 발이 머리 뒤로 지나갈 때까지 유지해.","result":"교관의 온몸이 머리 위를 지나갔어. 서로 닿지 않아 충격도 없었어.","retry":"푹 숙일 시간을 줘. 교관이 지나갈 때까지 Q와 스페이스를 유지해.","gap":16.8},
	{"id":"rise_contact","title":"점프 아래서 몸 일으키기","cue":"방금과 같은 체급, 같은 도약이다. 이번에는 아래에서 받아 본다.","task":"스페이스와 Q를 누르고 있어. 교관이 떠오르고 놓기 신호가 뜨면 Q만 떼.","result":"일어나는 도중 머리와 어깨가 비행 궤적에 닿아 충돌했어.","retry":"Q를 일찍 떼면 서서 맞고, 늦으면 그대로 통과해. 놓기 신호를 봐.","gap":16.8},
	{"id":"slide_clear","title":"슬라이딩을 점프로 넘기","cue":"달려들던 순간이 멈춰 있다. 교관이 다리를 뻗기 직전이다.","task":"정지 장면에서 E를 누르면 시간이 흐른다. 태클 위로 발이 지나가는지 봐.","result":"두 발이 태클 궤적에서 벗어났어. 이제 내 착지까지 살펴.","retry":"발이 충분히 뜨려면 시간이 걸려. 정면을 향해 신호에 E를 눌러.","gap":14.0},
	{"id":"slide_legs","title":"두 다리로 지지발 치기","cue":"교관이 높은 자세로 서 있다. 태클에는 달릴 거리가 필요해.","task":"교관 뒤를 가리키고 속도 3.4 이상까지 달려. 우클릭 신호가 뜨면 지지발로 미끄러져 들어가.","result":"상체보다 앞선 발이 교관의 지지하는 다리에 닿았어.","retry":"달릴 거리를 확보하고 우클릭 신호가 뜨면 두 다리를 뻗어.","gap":7.9},
	{"id":"grab","title":"뒤에서 붙잡고 흔든 뒤 놓기","cue":"같은 체급의 교관이 등을 보이고 서 있다.","task":"교관 뒤로 다가가 R로 붙잡아. 커서를 옆으로 옮겨 흔든 뒤 우클릭으로 놓아.","result":"등을 잡은 상대를 흔들고 원하는 순간에 놓았어.","retry":"뒤에서 R로 붙잡고 커서를 옆으로 옮겨. 교관이 움직인 다음 우클릭으로 놓아.","gap":1.60},
	{"id":"miss_jump","title":"점프를 빗맞힌 뒤 기상","cue":"교관이 비켜서 빈 착지 공간을 내준다.","task":"정면의 빈 땅으로 E를 눌러. 양팔부터 떨어진 뒤 두 발로 일어날 때까지 지켜봐.","result":"빈 땅에 엎어져 잠시 누워 있었고, 지면을 짚어 다시 일어났어.","retry":"교관이 없는 정면을 보고 E를 눌러. 빈 바닥에 착지해야 해.","gap":7.0},
	{"id":"miss_slide","title":"빗나간 태클의 회복","cue":"이미 달리던 거인 앞에 빈 공간이 있다.","task":"정면의 빈 땅으로 우클릭해. 다리를 접고 다시 일어날 때까지 지켜봐.","result":"태클이 빗나가도 슬라이딩이 끝난 자리에서 회복 시간이 필요해.","retry":"교관이 없는 정면으로 우클릭해 미끄러져.","gap":7.0},
	{"id":"ground_slam","title":"넘어진 상대 내려치기","cue":"교관이 태클을 빗맞혀 옆에 쓰러져 있다.","task":"넘어진 교관 곁에서 좌클릭해. 두 손이 내려가 맞는 순간을 봐.","result":"교관 곁에서 좌클릭해 두 손으로 내려쳤어.","retry":"상대가 완전히 일어나기 전에 손이 닿는 거리에서 좌클릭해.","gap":7.0},
	{"id":"clash","title":"두 손이 맞물린 힘겨루기","cue":"교관이 정면에 서 있다. 손을 준비하면 맞밀러 온다.","task":"스페이스로 자리를 지키고 좌클릭을 길게 눌러. 신호에 떼서 맞밀고, 두 손이 맞물리면 좌클릭을 연타해.","result":"손바닥이 서로 맞물린 뒤 계속 밀어 우위를 얻었어.","retry":"놓기 신호가 뜰 때까지 좌클릭을 누르고 있어. 두 손이 맞물리면 좌클릭을 연타해.","gap":4.1},
	{"id":"break_grip","title":"뒤에서 붙잡혔을 때 빠져나오기","cue":"질량 100인 교관이 질량 150인 내 거인의 등 뒤에 서 있다.","task":"등을 잡히면 스페이스를 떼고 교관 반대쪽 바닥을 가리켜. 좌클릭이나 우클릭을 연타하면 손아귀가 풀려.","result":"몸을 앞으로 밀며 교관의 손을 떼어 냈어.","retry":"등을 잡힐 때까지 멈춰 있어. 잡히면 스페이스를 떼고 빠져나갈 방향을 보며 좌클릭이나 우클릭을 연타해.","gap":1.53},
	{"id":"burst_escape","title":"큰 타격을 견디고 탈출하기","cue":"질량 40인 내 거인이 넘어져 있고, 교관이 곁에서 두 손을 들어 올린다.","task":"몸이 깜빡이면 교관 반대쪽 땅을 가리켜. 무적이 끝나기 전에 일어나 거리를 벌려.","result":"질량이 절반 아래로 떨어졌지만 남은 몸으로 일어나 사정거리를 벗어났어.","retry":"몸이 깜빡이면 스페이스를 떼고 교관 뒤가 아닌 내 거인 뒤쪽 땅을 가리켜.","gap":1.38},
	{"id":"head_finish","title":"뒤에서 스턴 걸고 머리 잡기","cue":"교관이 등을 보이고 서 있어. 스페이스를 누른 채 시작해.","task":"좌클릭으로 뒤에서 주먹을 맞혀. 스턴 숫자가 뜨면 R로 머리를 잡아.","result":"머리를 잡고 연속으로 주먹을 맞혔어. 교관은 질량 절반을 잃자 손에서 빠져나왔어.","retry":"교관 뒤에서 멈춰 주먹을 맞히고, 스턴이 끝나기 전에 R을 눌러.","gap":1.40},
	{"id":"mount_finish","title":"넘어진 상대에게 올라타기","cue":"교관이 넘어지는 순간이야. 두 거인 사이로 한 걸음이면 닿아.","task":"R을 눌러 올라타고 좌클릭으로 파운딩을 이어 가. 교관의 탈출 무적이 켜질 때까지 눌러 봐.","result":"파운딩을 이어 가 질량을 절반 깎았어. 교관의 몸이 깜빡이고 제압이 풀렸어.","retry":"쓰러진 교관 곁에서 바로 R을 누른 뒤, 두 손을 들 때마다 좌클릭해.","gap":1.45},
	{"id":"rear_head_dive","title":"최고속도로 뒤통수 덮치기","cue":"내 거인은 최고속도로 달리고 있고, 같은 체급의 교관이 등을 보이고 있어.","task":"정지된 장면에서 E를 눌러. 뒤통수에 맞은 순간의 질량과 머리 위 스턴 시간을 봐.","result":"무방비한 뒤통수에 덮치기가 들어갔어. 첫 타에 질량 약 20%가 떨어지고 긴 스턴이 생겼어.","retry":"교관 뒤의 직선 진로를 잡고 E로 뛰어들어.","gap":4.3},
	{"id":"support_sweep","title":"절반 키로 큰 거인 넘어뜨리기","cue":"교관은 내 키의 두 배야. 내 질량은 20, 걸어오는 교관은 160이야.","task":"정지 장면에서 교관의 앞발을 가리키고 우클릭해. 먼저 뻗은 발이 지지발에 닿는 순간을 봐.","result":"반동에 내 두 발은 뒤로 미끄러졌고, 지지발을 잃은 교관은 질량을 잃고 넘어졌어.","retry":"교관 옆으로 지나치지 않게 앞발을 향해서 우클릭해.","gap":3.15},
	{"id":"rear_takedown","title":"등 뒤에서 잡아 넘어뜨리기","cue":"앞의 교관은 등을 보이고 있어. 교관의 질량은 48, 내 질량은 100이야.","task":"스페이스로 자리를 지키고 R로 등을 잡아. 교관이 한쪽으로 따라오면 반대쪽 지면을 가리켜. 크게 번갈아 흔들어 봐.","result":"교관의 체중을 한 발에 싣고 반대쪽으로 당겨 넘어뜨렸어.","retry":"등을 잡고 한쪽으로 충분히 끌고 간 다음 반대쪽으로 흔들어. 커서를 작게 떨면 발을 뺏기 어려워.","gap":1.31},
	{"id":"matchup_run","title":"속도로 상대 외곽선 바꾸기","cue":"내 질량은 100, 마주 선 교관은 230이야. 둘이 멈춰 있으면 교관의 외곽선은 빨강이야.","task":"교관을 가리킨 채 스페이스를 떼고 곧장 달려. 노랑에서 Enter로 계속 달리면 녹색을 볼 수 있어.","result":"녹색 · 공격 유효. 내 속도가 붙어 무거운 교관도 밀 수 있어. 지금 스페이스를 누르면 감속하면서 다시 노랑과 빨강으로 돌아가.","retry":"교관 앞에서 정면을 유지해. 스페이스를 떼고 달리다 노랑에서 Enter를 눌러.","gap":10.0}
]
const READ := "read"
const ACTIVE := "active"
const SUCCESS := "success"
const RETRY := "retry"
const COMPLETE := "complete"

var game
var index := 0
var phase := READ
var clock := 0.0
var acted := false
var announced := false
var saw_prone := false
var saw_rise := false
var saw_clash := false
var swung := false
var fist_landed := false
var knee_landed := false
var brake_started := false
var stationary_start := false
var jump_command := false
var push_ready := false
var outline_band := -1

func start(scene, selected:int) -> void:
	game=scene
	index=clampi(selected,0,LESSONS.size()-1)
	_prepare(false)

func restart_current() -> void:
	if is_instance_valid(game): _prepare(true)

func _prepare(rebuild:bool) -> void:
	if rebuild: game.build_round()
	game.clear_input()
	var lesson:Dictionary=LESSONS[index]
	var player=game.fighters[0]
	var bot=game.fighters[1]
	var right:Vector3=game.camera.global_basis.x
	var axis:=Vector2(right.x,right.z).normalized()
	var offset:=Vector3(axis.x,0,axis.y)*float(lesson.gap)*.5
	player.position=-offset
	bot.position=offset
	player.facing=axis
	bot.facing=-axis
	bot.set_meta("opponent_name","대련 교관")
	if lesson.id=="weight": bot.configure(42,-axis)
	if lesson.id=="break_grip": player.configure(150,-axis)
	if lesson.id=="matchup_run": bot.configure(230,-axis)
	if lesson.id=="rear_takedown": bot.configure(48,axis)
	if lesson.id=="support_sweep":
		player.position=Vector3(-3.15,0,.30)
		bot.position=Vector3.ZERO
		player.configure(100,Vector2.RIGHT)
		player.mass=20.0
		player.refresh_size()
		bot.configure(160,Vector2.LEFT)
		player.move_speed=player.TOP_SPEED
		player.drive=player.facing*player.move_speed
		bot.move_speed=3.1
		bot.drive=bot.facing*bot.move_speed
	if lesson.id=="slide_clear":
		# Freeze an incoming running stride so the player can read the takeoff height.
		player.position=Vector3(-3.35,0,0)
		bot.position=Vector3.ZERO
		player.facing=Vector2.RIGHT
		bot.facing=Vector2.LEFT
		player.move_speed=player.TOP_SPEED
		player.drive=player.facing*player.move_speed
		bot.move_speed=3.55
		bot.drive=bot.facing*bot.move_speed
	if lesson.id=="ground_slam":
		# Start at touchdown so this drill isolates the hands-on-ground phase.
		player.position=Vector3.ZERO
		bot.position=Vector3(axis.x,0,axis.y)*1.54
		bot.fall(bot.facing,2.3,"slide")
	if lesson.id=="burst_escape":
		player.mass=40.0
		player.refresh_size()
		player.fall(-axis,3.0,"slide")
		player.action_time=.9
	if lesson.id in ["grab","head_finish"]: bot.facing=axis
	if lesson.id=="rear_head_dive":
		player.position=Vector3(-4.3,0,0)
		bot.position=Vector3.ZERO
		player.facing=Vector2.RIGHT
		bot.facing=Vector2.RIGHT
		player.move_speed=player.TOP_SPEED
		player.drive=player.facing*player.move_speed
	if lesson.id=="mount_finish":
		bot.fall(axis,1.4,"slide")
		bot.stun_left=1.4
		bot.stun_span=1.4
	if lesson.id in ["miss_jump","miss_slide"]:
		bot.position=Vector3(-axis.y,0,axis.x)*4.5
		if lesson.id=="miss_slide":
			player.move_speed=4.15
			player.drive=player.facing*player.move_speed
	game.field.rock.position=Vector3(-10,game.field.ROCK_RADIUS,7)
	for i in game.models.size():
		game.models[i].gait_valid=false
		game.models[i].sync(0.0,game.fighters[i])
	game.duel.technique.connect(_on_technique)
	phase=READ
	clock=0
	acted=false
	announced=false
	saw_prone=false
	saw_rise=false
	brake_started=false
	jump_command=false
	push_ready=false
	outline_band=-1
	saw_clash=false
	swung=false
	fist_landed=false
	knee_landed=false
	game.hud.lesson_select.select(index)
	stationary_start=lesson.id in ["shove_dive","crouch_clear","rise_contact","grab","clash","ground_slam","break_grip","head_finish","mount_finish","rear_takedown","matchup_run"]
	_show("준비   ·   Enter로 시작",("스페이스를 누른 채 Enter로 시작해. " if stationary_start else "")+str(lesson.cue),lesson.task)

func _show(status:String,cue:String,task:String) -> void:
	game.hud.lesson_banner(index,LESSONS[index].title,status,cue,task)

func _cue(status:String,cue:String) -> void:
	announced=true
	_show(status,cue,LESSONS[index].task)

func step(dt:float) -> bool:
	var lesson:Dictionary=LESSONS[index]
	if phase==READ:
		if game.taps.has(KEY_ENTER) or game.taps.has(KEY_KP_ENTER):
			if stationary_start and game.drive:
				_show("스페이스 유지   ·   Enter","연습이 시작되기 전에 스페이스를 누른 채 Enter를 눌러 자리를 지켜.",lesson.task)
				game.taps.clear()
				return true
			phase=ACTIVE
			_show("실습 중",lesson.cue,lesson.task)
		game.taps.clear()
		return true
	if phase==COMPLETE: return true
	clock+=dt
	if phase in [SUCCESS,RETRY]:
		if clock<(1.8 if phase==SUCCESS else 1.55): return false
		if phase==SUCCESS:
			index+=1
			if index>=LESSONS.size():
				index=LESSONS.size()-1
				phase=COMPLETE
				game.playing=false
				game.ended=true
				game.clear_input()
				game.cursor.hide()
				game.hud.open_menu("튜토리얼 완료","관심 있는 동작을 다시 연습하거나 자유 대련에서 조합해 봐.",true)
				return true
		_prepare(true)
		return true
	var player=game.fighters[0]
	var bot=game.fighters[1]
	if lesson.id in ["shove_dive","clash"] and not saw_clash:
		if not push_ready and game.hand_gesture and game.left_hold>=game.PUSH_HOLD_TIME:
			push_ready=true
			_show("준비 완료   ·   좌클릭 유지","교관이 다가와. 놓기 신호를 기다려.",lesson.task)
		var release_gap:=3.15 if lesson.id=="shove_dive" else 2.38
		if push_ready and not announced and player.position.distance_to(bot.position)<=release_gap:
			_cue("지금 좌클릭 떼기","두 손을 앞으로 뻗을 순간이야. 손을 떼면 시간이 흐른다.")
		if announced and game.hand_gesture:
			clock-=dt
			return true
		if not push_ready: clock=minf(clock,.66)
	match lesson.id:
		"matchup_run":
			var band:int=player.attack_band_against(bot)
			if band!=outline_band:
				outline_band=band
				match band:
					2: _show("빨강   ·   공격 막힘","지금 내 힘으로는 교관이 버텨. 교관을 가리키고 스페이스를 떼서 달려.",lesson.task)
					1: _show("노랑   ·   대등한 공방","지금은 서로 타격을 주고받을 수 있어. 교관의 노란 외곽선을 봐.","Enter를 눌러 계속 달려. 다음 색으로 바뀌는 순간을 봐.")
					0:
						if acted: _result(true)
			if band==2 and not game.drive: clock-=dt
			if band==1 and not acted:
				if not game.taps.has(KEY_ENTER) and not game.taps.has(KEY_KP_ENTER):
					clock-=dt
					return true
				acted=true
				_show("노랑   ·   계속 달리기","같은 교관을 향해 계속 달려. 질량은 그대로이고 속도가 오르고 있어.",lesson.task)
		"support_sweep":
			if not announced: _cue("정지 장면   ·   지금 우클릭",lesson.cue)
			if not acted:
				if not game.taps.has(&"foot") and not game.taps.has(KEY_W): return true
				acted=true
		"rear_head_dive":
			if not announced: _cue("지금 E   ·   뒤통수 덮치기",lesson.cue)
			if not acted:
				if not game.taps.has(KEY_E): return true
				acted=true
		"head_finish","mount_finish":
			if not announced:
				_cue("지금 좌클릭" if lesson.id=="head_finish" else "지금 R",lesson.cue)
			if bot.grace>0.0 and acted:
				_result(lesson.id=="mount_finish" or (fist_landed))
		"brake":
			if not announced and player.move_speed>=4.0:
				_cue("지금 스페이스 유지","속도가 붙었어. 스페이스를 눌러 감속해.")
			if announced and not game.drive and player.move_speed>.2: brake_started=true
			if brake_started and not game.drive and player.move_speed<=.02 and not player.grounded_target(): _result(true)
		"miss_jump","miss_slide":
			if player.state==("jump" if lesson.id=="miss_jump" else "slide"): acted=true
			if acted and player.state=="down":
				if player.special_hit: _result(false)
				else: saw_prone=true
			if saw_prone and player.state=="rise":
				if not saw_rise: _show("일어서는 중","지면을 짚은 팔에 체중이 실린다. 이때 충격을 받으면 다시 넘어지기 쉽다.","두 발에 무게가 돌아올 때까지 기다려.")
				saw_rise=true
			if saw_rise and player.state in ["idle","run","brake"]: _result(true)
		"slide_clear":
			if not announced: _cue("정지 장면   ·   지금 E","달리는 속도 그대로, 교관의 두 발이 내 앞에서 출발한다.")
			jump_command=game.taps.has(KEY_E)
			if not acted and not jump_command: return true
		"slide_legs":
			if not announced and player.move_speed>=player.slide_min_speed() and player.position.distance_to(bot.position)<3.65: _cue("지금 우클릭","태클 속도에 도달했어. 지지발이 사정거리에 들어오고 있어.")
		"clash":
			if not saw_clash and player.state=="clash":
				saw_clash=true
				_show("힘겨루기","두 손이 맞물렸다.","좌클릭을 반복해서 눌러 교관 쪽으로 밀어.")
		"burst_escape":
			if player.grace>0.0 and not announced:
				_cue("탈출 무적   ·   뒤쪽으로 달리기","지금은 붙잡히거나 다시 넘어지지 않아. 빈 곳을 가리켜.")
			if announced:
				if player.grace>0.0 and not player.grounded_target() and player.position.distance_to(bot.position)>3.65: _result(true)
				elif player.grace<=0.0: _result(false)
	if lesson.id not in ["miss_jump","miss_slide","slide_clear","brake","burst_escape"] and player.grounded_target(): _result(false)
	if clock>12.0: _result(false)
	return false

func _result(won:bool) -> void:
	if phase!=ACTIVE: return
	phase=SUCCESS if won else RETRY
	clock=0
	var lesson:Dictionary=LESSONS[index]
	_show("성공   ·   다음 연습" if won else "다시 시도",lesson.result if won else lesson.retry,"" if won else "잠시 뒤 같은 상황에서 다시 시작해.")

func on_defeat(_loser) -> void:
	_result(false)

func _on_technique(kind:String,actor,target) -> void:
	if phase!=ACTIVE: return
	var id:String=LESSONS[index].id
	if id=="break_grip" and target==game.fighters[0] and actor==game.fighters[1]:
		if kind=="grab_hold":
			_cue("등을 잡혔어   ·   클릭 연타","스페이스를 떼고 교관 반대쪽 바닥을 가리키면서 좌클릭이나 우클릭을 연타해.")
		elif kind=="grab_escape": _result(true)
		return
	if actor!=game.fighters[0] or target!=game.fighters[1]: return
	if id=="rear_takedown":
		if kind=="grab_hold" and game.duel.rear_grip:
			acted=true
			_show("등을 잡았어   ·   마우스 좌우로 크게","거인을 중심으로 왼쪽과 오른쪽 지면을 번갈아 가리켜.","교관이 한 발로 쏠리는 걸 보고 반대쪽으로 당겨.")
		elif kind=="grab_takedown" and acted: _result(true)
		elif kind in ["grab_slip","grab_release"]: _result(false)
		return
	if id=="head_finish":
		match kind:
			"punch":
				if target.stun_left>0.0: _show("스턴   ·   지금 R","상대가 발을 떼지 못해. 가까이서 R로 머리를 잡아.","잡은 뒤 좌클릭과 우클릭을 번갈아 눌러.")
			"head_grip":
				acted=true
				_show("머리 제압   ·   좌클릭","한 손으로 머리를 잡았어. 좌클릭으로 때려.","연속으로 타격해 교관의 탈출 무적까지 확인해.")
			"held_punch": fist_landed=true
			"held_kick": knee_landed=true
		return
	if id=="mount_finish":
		if kind=="mount_grab":
			acted=true
			_show("올라타기   ·   좌클릭","교관 위에 몸을 실었어. 기본 첫 타 뒤에 좌클릭으로 이어 가.","교관 몸이 깜빡이면 사정거리 밖으로 물러나.")
		return
	if id=="grab" and kind=="grab_hold":
		_show("붙잡기 성공   ·   커서로 흔들기","앞으로 뻗은 두 손이 교관의 상체를 잡았어.","커서를 내 거인의 왼쪽이나 오른쪽 지면으로 옮겨 봐.")
		return
	if id=="grab" and kind=="grab_swing":
		swung=true
		_show("흔들기 성공   ·   우클릭으로 놓기","교관이 커서를 따라 옆으로 밀렸어.","우클릭으로 놓아. 움직이다 놓으면 그 방향으로 관성이 남아.")
		return
	if id=="grab" and kind=="grab_slip":
		_result(false)
		return
	if id=="grab" and kind=="grab_release":
		_result(swung)
		return
	var expected:String={"weight":"shoulder_charge","clash":"clash_win","ground_slam":"pound"}.get(id,id)
	if kind==expected: _result(true)

func enemy_intent(_dt:float) -> Dictionary:
	var bot=game.fighters[1]
	var delta:Vector2=game.fighters[0].planar_position()-bot.planar_position()
	var intent:Dictionary={"aim":delta.normalized()}
	if phase!=ACTIVE: return intent
	var gap:=delta.length()
	var id:String=LESSONS[index].id
	match id:
		"crouch_clear","rise_contact","shove_dive":
			intent.move=clock>.65 and not acted and (id!="shove_dive" or push_ready)
			var takeoff:=2.65 if id=="shove_dive" else 3.65
			if not acted and gap<=takeoff:
				acted=true
				intent.jump=true

			if id=="rise_contact" and acted and not announced and gap<=2.42:
				_cue("지금 Q 떼기","교관이 내 앞까지 날아왔다. 몸을 일으킬 순간이야.")
		"slide_clear":
			if not acted and jump_command:
				intent.slide=true
				acted=true
		"ground_slam":
			if not announced and bot.grounded_target(): _cue("지금 좌클릭","교관이 손 닿는 곳에 쓰러져 있어.")
		"burst_escape":
			intent.act=not announced and clock>.35
		"grab","rear_takedown":
			if not announced: _cue("지금 R","교관의 등이 바로 앞에 있어. 손이 닿는 거리에서 R을 한 번 눌러.")
		"support_sweep":
			intent.move=true
		"break_grip":
			if bot.state in ["idle","brake"] and clock>.45 and not announced: intent.grab=true
		"clash":
			intent.move=clock>.55 and not acted and push_ready
			if not acted and gap<=2.28:
				intent.push=true
				acted=true
	return intent
