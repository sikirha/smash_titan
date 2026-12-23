# 새 대전 (scripts/brawl)

`res://dojo.tscn` 또는 기존 게임에서 F11. 기존 모드와 코드를 공유하지 않는다.

- `brawl_intent.gd`: 하고 싶은 동작. 키보드(`player_input.gd`)와 봇(`brawl_bot.gd`)이 같은 칸을 채운다.
- `brawler.gd`: 거인 한 명의 상태, 균형, 동작, 매달리기. 길이는 키(`h`), 시간은 `tempo`에 비례한다.
- `brawl_match.gd`: 거인 사이의 판정과 스킬. 수치는 `brawl_moves.gd`.
- `dojo.gd`: 연습장 조립(모드, 카메라, HUD, 소리).

## 다른 시대에 붙이기
- 월드 노드: `ground(at)`, `limit(f)`, `collide(f, force)`, `smash(at, r, force, dir, who)`, `step(dt)`. 예: `dojo_world.gd`.
- 몸(rig): `sync(f, dt)`, `point(name)`, `climb_point(leg, s, phi)`, `climb_radius(s)`, `closest_climb(at, s)`. 예: `giant_rig.gd`. 모델을 바꿔도 이 함수만 맞추면 규칙은 그대로다.
- `Brawler.setup(mass, ref_height)`의 `ref_height`는 그 시대에서 보통 속도로 움직이는 키(m).

- 자체 크기 법칙이 있으면 `setup` 전에 `law=[키, 질량, 지수]`. 몸이 자라는 시대는 `set_reference()`로 기준 키를 따라 옮긴다.
- 사람 모양이 아닌 몸은 `core/feet/lying_line/lying_spot/head_ground`를 바꾼다. 예: `scripts/jurassic/beast.gd`.

## 남은 일 (2026-12-23)
- 거인 모델을 실제 사람 같은 모습에서 가벼운 카툰풍으로 바꾸기(사용자 요청, 나중에).
- 효과음은 전부 합성음. 파일을 `assets/brawl/sound/<이름>.ogg`로 넣으면 대신 쓴다.
- PC에서 `giant-demo-windows/Build.cmd`로 `GiantArena.pck` 다시 만들기, 실제 그래픽카드에서 FPS 재기.
