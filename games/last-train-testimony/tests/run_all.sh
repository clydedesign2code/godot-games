#!/bin/sh
# 一次跑完《末班車證詞》灰盒的測試（無視窗）。任何一組失敗就回傳 1。
#   用法：games/last-train-testimony/tests/run_all.sh
#   換 Godot：GODOT=/path/to/Godot games/last-train-testimony/tests/run_all.sh
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
"$GODOT" --headless --path "$ROOT" --editor --import --quit >/dev/null 2>&1
failed=0
for suite in logic_smoke ui_smoke; do
	out="$(LTT_SEED=3 "$GODOT" --headless --path "$ROOT" --quit-after 60000 -s "res://tests/$suite.gd" 2>&1)"
	code=$?
	if [ "$code" -eq 0 ] && echo "$out" | grep -q "^PASS last-train"; then
		echo "$out" | grep "^PASS last-train"
	else
		failed=1
		echo "FAILED $suite"
		echo "$out" | grep -E "FAIL|ERROR|Error" | head -20
	fi
done
exit $failed
