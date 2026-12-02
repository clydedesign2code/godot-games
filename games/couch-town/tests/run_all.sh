#!/bin/sh
# 一次跑完 Couch Town 的全部冒煙測試（無視窗）。任何一組失敗就回傳 1。
#   用法：games/couch-town/tests/run_all.sh
#   換 Godot：GODOT=/path/to/Godot games/couch-town/tests/run_all.sh
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SUITES="StreetCafeSmoke NpcSmoke TownSmoke NightSmoke RoomSmoke RoomBiteSmoke CoffinSmoke BurialSmoke FighterSmoke ExorcistSmoke SystemSmoke RegressionSmoke InputSmoke PartyEntitySmoke PartySmoke"
AUDIT_DIR="${COUCH_TEST_LOG_DIR:-}"
if [ -z "$AUDIT_DIR" ]; then
	AUDIT_DIR="$(mktemp -d "${TMPDIR:-/tmp}/couch-tests.XXXXXX")"
fi
mkdir -p "$AUDIT_DIR"
if ! "$GODOT" --headless --path "$ROOT" --editor --import --quit --log-file "$AUDIT_DIR/import.log" >"$AUDIT_DIR/import.stdout.log" 2>&1; then
	cat "$AUDIT_DIR/import.stdout.log"
	exit 1
fi
failed=0
for suite in $SUITES; do
	out="$("$GODOT" --headless --path "$ROOT" --log-file "$AUDIT_DIR/$suite.engine.log" --fixed-fps 60 --quit-after 30000 "res://tests/$suite.tscn" 2>&1)"
	code=$?
	printf '%s\n' "$out" >"$AUDIT_DIR/$suite.stdout.log"
	if [ "$code" -eq 0 ] && echo "$out" | grep -q "^PASS couch-town"; then
		echo "$out" | grep "^PASS couch-town" | sed "s/$/  ($(echo "$out" | grep -c '^  ok') checks)/"
	else
		failed=1
		echo "FAILED $suite"
		echo "$out" | grep -E "^  FAIL|^FAILED|ERROR|error" | head -20
	fi
	if echo "$out" | grep -qE "SCRIPT ERROR|Parse Error"; then
		failed=1
		echo "  script errors in $suite:"
		echo "$out" | grep -E "SCRIPT ERROR|Parse Error" -A2 | head -12
	fi
done
echo "Logs: $AUDIT_DIR"
exit $failed
