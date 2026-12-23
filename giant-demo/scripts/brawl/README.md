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

## 남은 일 (2026-12-23)
- `dino_play25`가 이 브랜치에서 실패한다(PASS 7, FAIL 1). `dino_visual.gd:524`의 숨쉬기 위상이 `get_instance_id()%7`이라, 메뉴에 노드가 하나 늘면 값이 바뀐다. 이전 코드(6234a7f)에 위상을 직접 넣어 보면 0, 1, 5, 6은 통과하고 2, 3, 4는 물기 뒤 발이 4~6프레임 미끄러져 실패한다. 원래 있던 발 미끄러짐을 고치고 위상을 고정할 것.
- 거인 모델을 실제 사람 같은 모습에서 가벼운 카툰풍으로 바꾸기(사용자 요청).
- 급소·발목 조정 뒤 `dojo40`을 다시 돌리지 않았다.
- `GiantArena.pck` 다시 만들기.
