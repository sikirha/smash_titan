#!/usr/bin/env bash
# 회귀 테스트 전체 실행. 사용법: GODOT=/path/to/godot giant-demo/tests/run_all.sh [테스트이름...]
# JOBS=동시에 돌릴 개수 (기본: 코어 수, 최대 4)
set -u
cd "$(dirname "$0")/.."
export GODOT="${GODOT:-godot}"
CORES=$(nproc 2>/dev/null || echo 2)
JOBS="${JOBS:-$((CORES < 4 ? CORES : 4))}"
TESTS=("$@")
if [ ${#TESTS[@]} -eq 0 ]; then
  TESTS=(fightback48 contact47 village39 modern45 egypt44 medieval43 iceage42 jurassic41 touch46 dojo40 growth27 tether35 arena_throw21 tutorial38 city33 story37 prologue28 weapon_hits24 pointer_grip24 grip_input26 crawl26 heel_assist26 dino_play25 duel_rounds25 rex_throw21 arena_rock22 balance29 natural_fall30 scale31 thrash32 mode_switch34 kick36)
fi
mkdir -p .godot/test-logs
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
run_one() {
  t=$1
  log=".godot/test-logs/$t.log"
  "$GODOT" --headless --path . -s "res://tests/$t.gd" >"$log" 2>&1
  code=$?
  pass=$(grep -c '^PASS' "$log"); fail=$(grep -c '^FAIL' "$log")
  if [ $code -ne 0 ] || [ "$fail" -ne 0 ] || [ "$pass" -eq 0 ]; then
    echo "FAIL $t (exit=$code, pass=$pass, fail=$fail) -> $log"; grep '^FAIL' "$log"; return 1
  fi
  echo "ok   $t ($pass checks)"
}
export -f run_one
# xargs returns non-zero when any test failed.
printf '%s\n' "${TESTS[@]}" | xargs -P "$JOBS" -I{} bash -c 'run_one {}' || exit 1
