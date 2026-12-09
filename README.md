# Smash Titan

Godot 4 쿼터뷰 거인 전투 데모다. 질량, 크기, 충돌 부위, 균형과 넘어짐을 중심으로 전투를 만든다.

## 시작하기

- 개발 프로젝트: giant-demo/project.godot
- Windows 데모: giant-demo-windows/Play.cmd
- 엔진 기준: Godot 4.7.2

Windows 실행 파일은 100MB를 초과해 저장소에 넣지 않았다. PCK도 저장소에 넣지 않는다. giant-demo-windows/Build.cmd가 Godot 4.7.2 편집기로 PCK를 만들고(경로는 GODOT 환경변수나 godot-path.txt), Play.cmd는 PCK가 없으면 먼저 빌드한다. 실행 파일은 같은 폴더에 별도로 둬야 한다.

## 먼저 읽을 문서

- [Claude 인수인계서](docs/CLAUDE_GIANT_HANDOFF.md)
- [Claude 검증 테스트 복원 메모](docs/CLAUDE_TEST_RESTORE_NOTE.md)
- [질량·성장·균형 중심 기획](https://app.notion.com/p/42e5f9af082981d2a16de6dd78ae9ab4)
- [Claude 인수인계 Notion 페이지](https://app.notion.com/p/4305f9af08298147a6d8cf5041ed47c6)

## 현재 데모 핵심

마우스로 달리고, 키보드로 점프·태클·웅크리기·잡기를 수행한다. 뒤꿈치는 발 뒤쪽을 가리켜 해당 발을 잡을 수 있다. 뒤에서 R을 누른 채 E로 점프하면 허리나 골반에 붙은 뒤 R 유지로 등에 기어오른다. 자세한 입력과 물리 규칙은 인수인계서에 기록했다.

검증 기준은 실제 입력 18개, 등반 물리 19개, 기존 포인터 잡기 20개, 무기 타격 16개, 공룡 플레이 5개, 3인 대전 3개 통과다.
