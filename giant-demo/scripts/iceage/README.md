# 선사(빙하기) 시대 (scripts/iceage)

`res://iceage.tscn`. 게임 안에서는 F5 메뉴의 "시대" 줄에서 고르거나, 쥬라기를 끝낸 카드에서 이어 간다. 전투 규칙과 키는 쥬라기·연습장과 같다(`scripts/brawl`). 진행 뼈대는 `scripts/jurassic/jurassic.gd`를 상속한다.

흐름: 눈 속에서 깨어남(130 kg, 70 cm) → 다이어울프 셋 → 스밀로돈 → 털코뿔소 → 엘라스모테리움 → 맘모스(4.5 m). 끝나면 약 3 m.

- `iceage.gd`: 장(`ICE_CHAPTERS`), 동물과 사람 배치(`ICE_ANIMALS`), 대사, 날씨(`STORMS`), 새의 수(`FLOCK`), 북소리, 시작 장면.
- `ice_beast.gd`: 몸과 공격(`ICE`). `ice_bot.gd`: 종류별 행동. `mammal_rig.gd`, `hunter_rig.gd`: 그림.
- `tundra.gd`: 설원, 빙벽, 강, 야영지, 함정, 창과 불화살, 떨어지는 돌, 눈보라.
- `terror_birds.gd`: 테러버드. `ice_pilot.gd`: 봇이 이 시대의 위험에 반응하는 부분.

## 이 시대의 규칙
- **힘겨루기:** 엘라스모테리움이 발을 긁고 돌진할 때 코앞에서 R → 머리를 잡는다(`head_taken`). 앞으로 밀며 좌클릭 초당 4번쯤이면 이긴다. 이기면 넘어뜨리고, 지면 튕겨 나간다. 내 키가 상대의 74%(`EVEN`)보다 작으면 못 잡는다.
- **스밀로돈:** 덮치면 매달려 살을 깎는다. Q로 막기, 매달렸으면 Q로 털기, E로 깔아뭉개기, R로 떼어 내기.
- **돌진하는 큰 짐승:** 거의 못 꺾는다. 옆으로 피하고, 바위에 머리를 박게 하면(`_butt`) 멍해져서 정면도 열린다.
- **테러버드:** 3장부터. 바닥의 원에 돌이 떨어진다. 피하거나 Q로 막는다. 떨어진 돌을 새 쪽으로 던지면 따라가 맞힌다.
- **사람:** 창(Q로 막힘), 불화살(불이 붙으면 E로 눈에 굴러 끄기), 덤불 덮인 함정. 주술사는 북으로 근처 짐승을 몰아올 뿐 초능력은 없다.
- 먹이가 살이 되는 비율(`rich`), 동물 고기의 양(`feast`), 받는 피해(`fierce`)는 시대마다 따로 정한다.
- 저장은 `user://iceage.save`, 깬 시대는 `user://eras.save`. 성장 노드는 모든 시대가 같이 쓴다.
- 만들지 않은 것: 메가테리움, 글립토돈.

## 새 시대를 만들 때
`jurassic.gd`를 상속하고 `_init`에서 `era, chapters, animals, words, ruler, waits`를 채운 뒤 `make_world, make_beast, make_rig, make_mind, stature, start_weight, _open_era`를 바꾼다. `Jurassic.ERAS`에 한 줄을 더하면 메뉴에 나온다.

## 확인
- `tests/iceage42.gd` (약 1분).
- 플레이 사진: `xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tools/iceage_play.gd -- <폴더> <장> <kg> <시드> <초,초,...>`
- 동물 사진: `... -s res://tools/iceage_lineup.gd -- <폴더> [종류,종류] [동작]`
- 봇: 처음부터 보스까지 7분 반~9분, 0~1번 쓰러짐. 사람 손으로 한 확인은 아직 없다.
