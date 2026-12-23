# 쥬라기 시대 (scripts/jurassic)

`res://jurassic.tscn` 또는 기존 게임에서 F5. 전투 규칙은 `scripts/brawl`을 그대로 쓴다.

흐름: 추락(1 kg, 10 cm) → 쥐에게 맞아 0.4 kg → 조작 배우기 8단계 → 쥐 → 콤프 무리 → 랩터 한 쌍 → 딜로포사우루스 → 티라노 → 브라키오사우루스(12 m).

- `jurassic.gd`: 진행 전체. 장(`CHAPTERS`), 동물 배치(`ANIMALS`), 조작 배우기(`LESSONS`), 먹기, 쓰러짐과 부활, 저장, 오프닝 장면.
- `beast.gd`: 동물의 몸과 공격(`KINDS`). `beast_bot.gd`: 종류별 행동. `dino_rig.gd`, `sauropod_rig.gd`: 그림.
- `forest.gd`: 숲. 단위는 미터이고 나무는 어디서나 실제 크기. 키 h인 몸에 맞는 먹이와 사물은 추락지에서 약 14h 거리에 있다.
- `morsel.gd`: 먹이와 조각. `stage_hud.gd`: 목표, 대사, 키 비교 자, 성장 노드 화면.
- `pilot.gd`: 봇이 사람과 같은 입력으로 끝까지 플레이한다.

## 규칙
- 키 = 0.1 m × 질량(kg)^0.4 (브라키오만 ×1.47).
- 키의 38%보다 작은 먹이는 지나가면 먹고, 그보다 크면 쪼개거나 집어 먹는다. 한 입은 몸무게의 22%까지.
- 맞으면 체력과 함께 질량도 조금 깎인다(광물 노드로 줄어듦). 쓰러지면 같은 장에서 다시 일어나고, 같은 장에서 거듭 쓰러지면 받는 피해가 조금씩 준다.
- 저장은 장이 바뀔 때 `user://jurassic.save`. 성장 노드는 기존 모드와 같은 `user://growth.save`를 쓴다.

## 확인
- `tests/jurassic41.gd` (약 1분).
- 사진: `xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tools/jurassic_play.gd -- <폴더> <장> <kg> <시드> <초,초,...>`
- 봇 완주(실력 .5, 시드 21~24): 4판 모두 클리어, 13~16분, 1~3번 쓰러짐. 사람 손으로 한 확인은 아직 없다.
