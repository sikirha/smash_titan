#!/usr/bin/env bash
# 회귀 테스트 전체 실행. 사용법: GODOT=/path/to/godot giant-demo/tests/run_all.sh [테스트이름...]
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
TESTS=("$@")
if [ ${#TESTS[@]} -eq 0 ]; then
  TESTS=(grip_input26 crawl26 pointer_grip24 heel_assist26 weapon_hits24 dino_play25 duel_rounds25 rex_throw21 arena_throw21 arena_rock22 growth27 prologue28 balance29 natural_fall30 scale31 thrash32 city33 mode_switch34 tether35 kick36 story37 tutorial38 village39 dojo40)
fi
mkdir -p .godot/test-logs
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
failed=0
for t in "${TESTS[@]}"; do
  log=".godot/test-logs/$t.log"
  "$GODOT" --headless --path . -s "res://tests/$t.gd" >"$log" 2>&1
  code=$?
  pass=$(grep -c '^PASS' "$log"); fail=$(grep -c '^FAIL' "$log")
  if [ $code -ne 0 ] || [ "$fail" -ne 0 ] || [ "$pass" -eq 0 ]; then
    echo "FAIL $t (exit=$code, pass=$pass, fail=$fail) -> $log"; grep '^FAIL' "$log"; failed=1
  else
    echo "ok   $t ($pass checks)"
  fi
done
exit $failed
