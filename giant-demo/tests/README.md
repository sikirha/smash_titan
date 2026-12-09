# 회귀 테스트

ChatGPT 개발 당시 로컬 `giant-demo/.godot/verification/`에만 있던 검증 스크립트 중, 인수인계 문서의 기준 묶음을 저장소로 옮겼다. 원본은 수정하지 않았고 `heel_assist26.gd`의 상속 경로만 `res://tests/`로 바꿨다.

## 실행

```
GODOT=/path/to/Godot_v4.7.2 giant-demo/tests/run_all.sh          # 전체
GODOT=/path/to/Godot_v4.7.2 giant-demo/tests/run_all.sh crawl26  # 하나만
```

Windows는 `set GODOT=C:\...\Godot_v4.7.2-stable_win64_console.exe` 후 `giant-demo\tests\run_all.cmd`. 로그는 `giant-demo/.godot/test-logs/`에 남는다. GitHub에 푸시하면 Actions가 같은 테스트를 돌린다. 전체 실행은 약 1분이다.

## 묶음과 인수인계 항목 대응

| 스크립트 | 검사 수 | 인수인계 항목 |
|---|---|---|
| grip_input26 | 18 | 실제 마우스·키 입력 18개 (양쪽 뒤꿈치, R→E, 허리 부착, 등반, R 해제·재개, 티라노 등반) |
| crawl26 | 19 | 등반 경로 물리 19개 |
| pointer_grip24 | 20 | 기존 포인터 잡기 20개 |
| heel_assist26 | 15 | 뒤꿈치 보조 선택 (문서에는 없던 추가 묶음) |
| dino_play25 | 8 | 공룡 플레이 5개 시나리오 (시나리오 5개, PASS 줄 8개) |
| duel_rounds25 | 3 | 3인 대전 3개 |
| weapon_hits24 | 16 | 무기 타격 16개 |
| rex_throw21 | 16 | 티라노 잡기·투척 |
| arena_throw21 | 76 | 투척·휘두르기 |
| arena_rock22 | 11 | 바위 집기·투척 |
| growth27 | 31 | 영구 성장: 재료 태그·누적·저장, 노드 개방, 능력 효과, F 내려찍기 |
| prologue28 | 33 | 추락 프롤로그: 10cm~3m 크기 비율, 쥐 습격·무시·복수, 소품 단계, 사다리 |
| balance29 | 8 | 균형: 작은 거인의 다리 슬라이딩, 맞은 뒤 흔들림, 연타 쓰러뜨림, 밟은 쪽 휘청임 |
| natural_fall30 | 5 | 강한 공격: 무게에 따라 휘청·쓰러짐, 넘어질 때 몸이 튀지 않음 |
| scale31 | 11 | 크기 비율: 그려진 키가 질량을 따름(1 kg 10 cm ~ 5 t 3 m), 무거운 쪽이 항상 더 큼, 나무·소품 실제 크기와 실제 질량, 구역별 먹이량 |
| thrash32 | 5 | 쓰러진 공룡: 70% 미만 무게가 올라타면 몸부림쳐 떨쳐내고 일어남, 무거우면 계속 눌림 |
| city33 | 26 | 도시 파괴 데모: 10만 채 생성, 걷기로 집 부수기, 고층 빌딩 몇 대에 붕괴, 미사일 살점·휘청·쓰러짐, 작살·그물 감속과 G 몸부림, R 헬기 낚아채기·던지기, 탱크 밟기, F 충격파, 성장 상한 없음·실제 크기 기준 질량 표시 |
| mode_switch34 | 5 | 모드 전환: 둘이 하는 모드에서 혼자인 도시로 넘어가도 전투 판정 객체가 살아 있음(소품·던짐 충돌로 멈추지 않음) |
| tether35 | 13 | 도시 물리: 작은 집은 타격 정지 없이 부서지고 큰 빌딩만 멈칫, 작살 줄은 밧줄처럼 헬기를 끌고 다님, 몸부림이 걸린 헬기를 관성으로 날려 떨어뜨림, 공중 충돌하면 둘 다 추락, 헬기는 줄만 걸고 기계 선회 속도로 움직임 |

## 새 테스트 규칙

`extends SceneTree`, `res://arena.tscn`을 직접 띄우고 `PASS `/`FAIL ` 줄을 출력한 뒤 `quit(failures)`로 끝낸다. 새 변경은 이 폴더에 작은 재현 테스트를 먼저 추가하고 `run_all.sh`의 목록에 넣는다. `tests/*`는 PCK 내보내기에서 제외된다.

`city_bench.gd`는 회귀 목록에 없는 성능 측정 스크립트다. 도시 크기별 건물 수·생성 시간, 150초 데모 시뮬레이션의 틱 비용, 강체 파편 150/400/800개의 물리 프레임 시간을 출력한다. 물리 엔진 비교는 `giant-demo/override.cfg`에 `[physics]` `3d/physics_engine="GodotPhysics3D"`를 적고 다시 돌린다.
