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
- `full=true`일 때만 켜진다. 연습장은 켜고, 쥬라기(F5)는 아직 꺼 두어 이전 규칙과 키(`player_input.use_first_layout()`)를 쓴다. 사용자가 연습장을 확인한 뒤 옮길 것.
- `hp`가 기준이고 `mass`는 `weigh()`가 따라 맞춘다: 체력 0이면 시작 질량의 35%(`FLESH_FLOOR`). 맞은 만큼 `shed`에 쌓여 살점(`BrawlProp.flesh`)으로 떨어지고, 가까운 거인이 흡수하면 `gain()`. 체력은 최대의 2.6배까지 넘칠 수 있다.
- 작을수록 `swift()`(달리기)와 `spring()`(점프)이 커진다.
- R은 `grab_choice()`가 고른 대상이 있을 때만 움직인다: 큰 거인은 커서가 가리킨 부위로 뛰어 매달리기(`leap`), 쓰러진 상대는 올라타 파운딩(`mount`), 그 밖은 잡기. 잡은 방향은 `hold_kind`(front, back, head).
- 달리며 좌클릭 누르기: 팔 뻗고 달리기(`arm`), 목에 걸리면 넘어진다. 전속력으로 부딪치면 어깨치기(`_shoulder`). Q로 숙이면 덮치기가 지나가고, 머리 위에서 떼면 받아친다(`rising`). 맞잡기 중 우클릭은 발로 밀어내기.
- 3초 안에 최대 체력의 42%를 잃으면 1.2초 무적(`grace`).
- 상대 테두리: 초록은 내 힘이 통함, 노랑은 비슷함, 빨강은 안 통함(`threat_band`).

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
