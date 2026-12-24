# 중세 시대 (scripts/medieval)

`res://medieval.tscn`. F5 메뉴의 "시대" 줄에서 고르거나, 선사 시대를 끝낸 카드에서 이어 간다. 키와 전투 규칙은 쥬라기·연습장과 같다(`scripts/brawl`). 진행 뼈대는 `scripts/jurassic/jurassic.gd`를 상속한다. 기존 마을 모드(F10)는 그대로 두었다.

흐름: 시장에서 깨어남(1.8 m) → 과일 훔치기, 사람 던지기 → 경비병 셋 → 말 탄 기사 셋 → 투석기 셋 → 성탑 넷과 성문 → 갑옷 거인(42 m). 끝나면 50 m.

- `medieval.gd`: 장(`TOWN_CHAPTERS`), 상대(`TOWN_BEASTS`), 대사, 도둑질, 경계 별과 종, 시작·보스 장면.
- `town.gd`, `town_shapes.gd`: 마을 건물 202채, 성, 밭, 풍차. 부서지는 규칙, 화살, 투석기의 돌, 장마다 바뀌는 햇빛.
- `people.gd`: 마을 사람 300명과 수비대 46명. 그리는 것은 F10과 같은 `crowd_look.gd`.
- `captive.gd`, `ruin_prop.gd`, `medieval_match.gd`: 손에 든 사람, 뽑아 든 건물, R이 무엇을 잡을지.
- `soldier.gd`, `soldier_bot.gd`, `soldier_rig.gd`, `rider_rig.gd`: 경비병과 기사.
- `armour_giant.gd`, `armour_bot.gd`, `armour_rig.gd`: 갑옷 거인.
- `town_pilot.gd`: 봇.

## 이 시대의 규칙
- **건물의 단단함(`tough`)**은 미터다. 키가 단단함의 2.1배를 넘으면 걸어 지나가기만 해도 무너지고, 그보다 작으면 때리거나 들이받아야 한다.
- **뽑기:** 단단함이 키의 78%(`HANDS`) 이하인 집·나무·투석기·수레를 R로 뽑아 머리 위로 든다. 던지면 닿는 곳에서 터지며 둘레의 건물과 사람을 친다. 성문과 아성은 못 뽑는다.
- **사람:** R로 집고 F로 먹는다. 5 m부터는 다가가면 저절로 먹히고, 7 m부터는 밟힌다.
- **경계 별:** 도둑질 1, 사람 3~4, 집 8. 별 2 궁수, 3 종, 4 쇠뇌, 5 성 안 투석기까지. 장마다 최소 별이 있다. 4장이 되면 온 마을이 성으로 피난하고, 성문이 무너지면 쏟아져 나온다.
- **기사:** 몸이 맞설 만큼 커지면(`ready`) 달려온다. 창 돌진은 옆으로 피하거나 Q로 막는다.
- **갑옷 거인:** 처음부터 성 뒤에 서 있다. 부위마다 갑옷이 있어 피해를 42%만 받고, 거듭 맞거나 던진 집에 맞으면 그 부위가 떨어진다. 이기면 50 m까지 자란다.

## 확인
- `tests/medieval43.gd`.
- 플레이 사진: `xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tools/medieval_play.gd -- <폴더> <장> <kg> <시드> <초,초,...>`
- 연출 사진: `... -s res://tools/medieval_film.gd -- <폴더> [person,house,castle,boss,end]`
- 봇: 처음부터 끝까지 15~16분, 0~1번 쓰러짐. 사람 손으로 한 확인은 아직 없다.
