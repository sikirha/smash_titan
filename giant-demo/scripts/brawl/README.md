# 새 대전 (scripts/brawl)

`res://dojo.tscn` 또는 기존 게임에서 F11. 기존 모드와 코드를 공유하지 않는다.

- `brawl_intent.gd`: 하고 싶은 동작. 키보드(`player_input.gd`)와 봇(`brawl_bot.gd`)이 같은 칸을 채운다.
- `brawler.gd`: 거인 한 명의 상태, 균형, 동작, 매달리기. 길이는 키(`h`), 시간은 `tempo`에 비례한다.
- `brawl_match.gd`: 거인 사이의 판정과 스킬. 수치는 `brawl_moves.gd`.
- `dojo.gd`: 연습장 조립(모드, 카메라, HUD, 소리).

## 타격 (2026-12-23)
- 주먹·발차기·덮치기·태클은 `Moves.TABLE`의 `touch`에 적힌 팔다리가 상대 몸에 닿는 순간에 맞는다(`BrawlMatch._touches`). 때리는 쪽 rig에 `limb()`, 맞는 쪽 rig에 `shapes()`가 있을 때만이고, 없으면(공룡) 이전처럼 거리로 잰다.
- 좌클릭 3연타: 왼손, 오른손, 크게 휘두르기. 빠른 클릭은 `clicks`에 쌓인다. 첫 클릭을 `PUSH_HOLD`(0.2초) 넘게 누르고 있으면 밀기.
- 우클릭: 앞차기, 이어서 한 번 더 누르면 다리 거는 돌려차기. 달리는 중엔 태클. 누운 상대는 밟고(누르고 있으면 제압), 2.2배 넘게 작은 적은 날려 보낸다.
- 맞으면 `take_blow(부위, 방향, 세기)`로 기록되고 `giant_rig._feel`이 용수철로 머리·가슴·배·다리를 꺾는다. 멈칫, 불꽃(`hit_spark.gd`), 화면 밀림, 소리는 `last_blow`의 세기를 따른다.
- 발은 `giant_rig._feet`가 땅에 붙잡아 둔다. `STRIDE`는 걷기 클립에서 잰 값이다.
- 동작 확인 사진: `tools/dojo_film.gd` (장면: combo kick sweep push knee spin dive slide arm shoulder mount hammer face behind club uplift lock teeter fall_back walk run).

## 질량이 곧 체력, 이전 대전의 동작 (2026-12-24, `BrawlMatch.full`)
- `full=true`일 때만 켜진다. 연습장(F11)과 쥬라기(F5) 모두 켠다. 공룡만의 규칙(꼬리 잡기, 정면 막기, 밟기)은 `scripts/jurassic/README.md`.
- `hp`가 기준이고 `mass`는 `weigh()`가 따라 맞춘다: 체력 0이면 시작 질량의 35%(`FLESH_FLOOR`). 맞은 만큼 `shed`에 쌓여 살점(`BrawlProp.flesh`)으로 떨어지고, 가까운 거인이 흡수하면 `gain()`. 체력은 최대의 2.6배까지 넘칠 수 있다.
- 다쳐서 작아질수록 `swift()`(달리기)와 `spring()`(점프)이 커진다.
- R은 `grab_choice()`가 고른 대상이 있을 때만 움직인다: 큰 거인은 커서가 가리킨 부위로 뛰어 매달리기(`leap`), 쓰러진 상대는 올라타 파운딩(`mount`), 그 밖은 잡기. 잡은 방향은 `hold_kind`(front, back, head).
- 달리며 좌클릭 누르기: 팔 뻗고 달리기(`arm`), 목에 걸리면 넘어진다. 가속이 붙은 채 부딪치면 어깨치기(아래 '달리기'). Q로 숙이면 덮치기가 지나가고, 머리 위에서 떼면 받아친다(`rising`). 맞잡기 중 우클릭은 발로 밀어내기.
- 3초 안에 최대 체력의 42%를 잃으면 1.2초 무적(`grace`).
- 상대 테두리: 초록은 내 힘이 통함, 노랑은 비슷함, 빨강은 안 통함(`threat_band`).

## 달리기, 어깨치기, 슬라이딩 (2026-12-24, 사용자 피드백)
- 속도는 1초에 자기 키의 몇 배인지로 정한다(`Brawler.START`, `TOP`, `SURGE`). 10cm는 3.0에서 5.5까지 1.5초, 3.3m는 1.9에서 3.2까지 3초. 자체 크기 법칙이 없는 연습장은 `PLAIN` 값(8m 거인: 2.1에서 3.5까지 2.5초)이다.
- `rush`가 달리기 에너지(0~1). 발이 목표 속도를 따라가면 차고, 급하게 꺾거나 막히거나 멈추면 빠진다(`_build_rush`). `CHARGE_ON`(최고 속도의 75%)을 넘으면 `charged`, 어깨를 낮춘 자세가 된다.
- 어깨치기(`BrawlMatch._shoulder`): 기본 피해 12에 에너지에 따라 0.5~1.5배. 맞히면 에너지를 다 쓴다. 나무와 집에도 부딪친다.
- 슬라이딩은 달리던 속도와 에너지를 이어받는다. `tackle_limit()`: 넘어뜨릴 수 있는 상대 키가 에너지 절반이면 내 키의 1.05배, 가득이면 2.05배. 더 크면 휘청인다. Q로 버티면 막힌다.
- 공룡의 추격 속도(`Beast.chase_pace`)는 주인공 최고 속도의 `keen`배를 넘지 않는다.

## 카메라와 미니맵 (2026-12-24, 사용자 결정: 카메라는 고정)
- `brawl_camera.gd`: 방향과 각도(31도)가 바뀌지 않는다. 적, 매달리기, 타격으로 돌거나 당겨지지 않는다. 거리는 거인 키에만 비례하고(화면 높이의 약 1/5), 나머지는 마우스 휠(`zoom`). 5배 큰 상대가 있는 판은 시작할 때부터 1.9배 멀다(`room`).
- 가리는 집과 나무는 셰이더가 거인 둘레를 반투명하게 연다(`dojo_world.VEIL_CODE`, `forest.LEAF_CODE`).
- 큰 몸 뒤편에 매달리면 A와 D를 화면 기준으로 뒤집는다(`player_input.round_body`).
- `mini_map.gd`: 화면 위가 지도 위. 키의 15배까지. 적은 초록·노랑·빨강(`threat_band`), 먹이는 점, 다음 목표는 금색.

## 다른 시대에 붙이기
- 월드 노드: `ground(at)`, `limit(f)`, `collide(f, force)`, `smash(at, r, force, dir, who)`, `step(dt)`. 예: `dojo_world.gd`.
- 몸(rig): (`shapes()`, `limb(name)`은 닿는 타격용, 없어도 됨) `sync(f, dt)`, `point(name)`, `climb_point(leg, s, phi)`, `climb_radius(s)`, `closest_climb(at, s)`. 예: `giant_rig.gd`. 모델을 바꿔도 이 함수만 맞추면 규칙은 그대로다.
- `Brawler.setup(mass, ref_height)`의 `ref_height`는 그 시대에서 보통 속도로 움직이는 키(m).

- 자체 크기 법칙이 있으면 `setup` 전에 `law=[키, 질량, 지수]`. 몸이 자라는 시대는 `set_reference()`로 기준 키를 따라 옮긴다.
- 사람 모양이 아닌 몸은 `core/feet/lying_line/lying_spot/head_ground`를 바꾼다. 예: `scripts/jurassic/beast.gd`.

## 남은 일 (2026-12-23)
- 거인 모델을 실제 사람 같은 모습에서 가벼운 카툰풍으로 바꾸기(사용자 요청, 나중에).
- 효과음은 전부 합성음. 파일을 `assets/brawl/sound/<이름>.ogg`로 넣으면 대신 쓴다.
- PC에서 `giant-demo-windows/Build.cmd`로 `GiantArena.pck` 다시 만들기, 실제 그래픽카드에서 FPS 재기.

## 방향 보정, 무게, 기절, 덮치기 (`full=true`)

- 방향: `BrawlMatch.pick_target()`이 고른다. 틈이 내 키의 0.45배 안이면 모든 방향, 1.2배까지는 커서 좌우 86도, 그 밖은 60도. 여럿이면 커서에 가까운 쪽. 연타 중에는 `Brawler.mark_foe`를 유지하고, 커서가 분명히 다른 상대를 가리킬 때만 바꾼다. 커서가 열매나 통나무 위면 그것을 친다.
- 무게: 맞은 쪽이 때린 쪽보다 오래 멈춘다. 훅·발차기·휘두르기·어깨치기는 약 2.1배 이상 가벼운 상대를 날린다. 밀려난 몸(`flung`)이 다른 몸에 부딪치면 `_crash`, 나무나 바위에 부딪치면 `_walls`·`_wreck`가 속도만큼 피해를 준다.
- 풀려나는 바: 잡은 쪽의 `grip`(0.62에서 시작). 화면의 바는 `1-grip`이다. 때리면 차고(`squeeze`), 1이 되면 상대가 기절한다(`limp`, `start_daze`). 올라타서 때릴 때는 `pummel`. 주인공(team 0)은 기절하지 않는다. 기절할수록 다음 기절은 어렵고 짧다.
- 마무리: 잡은 채 E = 머리 내려찍기(`finish`), 올라탄 채 E = 두 주먹(`ending`), 우클릭 길게 = 돌려 던지기, 기절한 몸이 부딪치면 피해 약 2.5배(`wrecked`).
- 덮치기: `coil`(웅크림) → `dive` → `ride`(안고 쓰러짐) → `mount`. 짧게 누르면 낮고 빠르게, 누르고 있으면 높이. 세기 `dive_power`는 달리던 힘, 웅크린 시간, 뛰어내린 높이로 정한다. 공중에서 좌클릭 `smash`, 우클릭 `dropkick`, R `air_grab`. 뒤에서 닿으면 목에 매달린다. 빗나가면 배로 미끄러지고, 방향키를 누르고 있으면 `roll`.
- 바위 위: 월드에 `perch()`와 `ledges=true`가 있으면 윗면에 설 수 있다. 숲과 툰드라만 켠다.

## 부딪치는 몸, 자동 파운딩, 쥔 채 돌리기 (2026-12-24, `full=true`)

- 발과 꼬리: `BrawlMatch._limbs`가 걷는 몸의 다리와 꼬리(`rig.shapes()`)를 틱마다 따라가며, 1.3배 넘게 가벼운 몸에 닿으면 그 부분의 속도와 무게(`LEG_SHARE`, `TAIL_SHARE`)로 밀기, 휘청임, 날리기를 정한다. 공격 동작이 아니어도 맞는다. 내려오는 발밑에 있으면 `_trodden`: 최대 체력의 약 3분의 1을 잃고 눕고, 밟은 쪽도 휘청인다. Q로 버티면 날아가지 않고 덜 다친다.
- 부서지기: `_crush`. 걷는 몸은 키의 절반, 돌진하거나 날아가는 몸은 키만 한 것까지 부순다. 물건에 `crush(who)`가 있을 때만이다(`Morsel`). 숲의 나무와 바위는 `forest.collide`가 같은 비율로 정한다.
- 자동 파운딩: `keen=true`인 몸(주인공)은 자기가 넘어뜨린(`mark_blow`) 상대가 키의 1.2배 안에 누우면 바로 올라탄다. 반대로 움직이거나 우클릭·Q를 누르고 있으면 하지 않는다. 키가 1.7배를 넘거나 절반이 안 되는 상대는 뺀다.
- 돌리기: 짐승은 잡힌 부위(`Beast.held_part`: tail, head, body)를 손에 고정하고(`rig.hold_off`) 나머지 몸이 바깥으로 돈다. 사람 모양은 발목, 머리를 잡았으면 머리.
- F: 손에 든 작은 적(내 무게의 35% 미만)을 삼킨다. 쓰러진 적을 뜯어 먹는 동작은 없앴다. 먹이는 다가가면 흡수된다.
- 깔린 동물의 저항: `tussle.gd`. 자세한 규칙은 `scripts/jurassic/README.md`의 "맞서는 공룡".
