#!/bin/sh
# Tests for hooks/kinbar-hook. Runs with a temporary HOME; never touches your real ~/.claude.
#   scripts/test-hook.sh
set -u
cd "$(dirname "$0")/.."
HOOK="$(pwd)/hooks/kinbar-hook"
WORK=$(mktemp -d "${TMPDIR:-/tmp}/kinbar-hook-test.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
export HOME="$WORK/home"
mkdir -p "$HOME" "$WORK/bin"
STATE="$HOME/.claude/kinbar"
failures=0
pass() { printf 'ok   %s\n' "$1"; }
fail() { printf 'FAIL %s\n' "$1"; failures=$((failures + 1)); }
check() { if eval "$2"; then pass "$1"; else fail "$1"; fi; }
json_ok() { python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$1" 2>/dev/null; }
json_get() { python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(eval(sys.argv[2], {"d": d}))' "$1" "$2"; }

# A fake `claude` executable that runs the hook as a child, like Claude Code does
# (the hook's parent chain then contains a process whose args end in /claude).
cat > "$WORK/bin/claude" <<FAKE
#!/bin/sh
echo \$\$ > "$WORK/claudepid"
"$HOOK" < "\$1" > "$WORK/out" 2> "$WORK/err"
echo \$? > "$WORK/code"
FAKE
chmod +x "$WORK/bin/claude"

run() { # run <payload-json> : invoke the hook through the fake claude
  printf '%s' "$1" > "$WORK/payload"
  "$WORK/bin/claude" "$WORK/payload"
}
quiet() { [ "$(cat "$WORK/code")" = 0 ] && [ ! -s "$WORK/out" ] && [ ! -s "$WORK/err" ]; }

SID=0f4c2d1e-1111-2222-3333-444455556666

# 1. PreToolUse writes the state file with the raw payload.
run "{\"session_id\":\"$SID\",\"cwd\":\"/work/shop api\",\"hook_event_name\":\"PreToolUse\",\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"echo \\\"hi\\\"\\nls\",\"description\":\"Run unit tests\"}}"
check "exits 0 without output" quiet
check "writes <sid>.json" "[ -f '$STATE/$SID.json' ]"
check "state file is valid JSON" "json_ok '$STATE/$SID.json'"
check "records the event name" "[ \"\$(json_get '$STATE/$SID.json' 'd[\"event\"]')\" = PreToolUse ]"
check "keeps the raw payload" "[ \"\$(json_get '$STATE/$SID.json' 'd[\"payload\"][\"tool_input\"][\"description\"]')\" = 'Run unit tests' ]"
check "records an epoch timestamp" "[ \$(( \$(date +%s) - \$(json_get '$STATE/$SID.json' 'd[\"ts\"]') )) -le 5 ]"
check "leaves no temp files" "[ -z \"\$(ls -A '$STATE' | grep '^\\.')\" ]"

# 2. .proc holds "<pid> <tty>" of the claude process.
check "writes <sid>.proc" "[ -s '$STATE/$SID.proc' ]"
procpid=$(cut -d' ' -f1 "$STATE/$SID.proc" 2>/dev/null)
check ".proc pid is the fake claude process" "[ -n '$procpid' ] && [ '$procpid' = \"\$(cat '$WORK/claudepid')\" ]"
check ".proc has a tty column" "[ \$(wc -w < '$STATE/$SID.proc') -eq 2 ]"
check "no .turn before a prompt" "[ ! -f '$STATE/$SID.turn' ]"
echo "999999 ttys999" > "$STATE/$SID.proc"
run "{\"session_id\":\"$SID\",\"hook_event_name\":\"PostToolUse\"}"
check ".proc is looked up only once per session" "[ \"\$(cat '$STATE/$SID.proc')\" = '999999 ttys999' ]"

# 3. UserPromptSubmit records the start of the turn.
run "{\"session_id\":\"$SID\",\"hook_event_name\":\"UserPromptSubmit\",\"prompt\":\"fix the tests\"}"
check "writes <sid>.turn" "[ -s '$STATE/$SID.turn' ]"
check ".turn is epoch seconds" "[ \$(( \$(date +%s) - \$(cat '$STATE/$SID.turn') )) -le 5 ]"

# 4. The first session_id wins over nested ones (e.g. MCP tool input).
run "{\"session_id\":\"$SID\",\"hook_event_name\":\"PreToolUse\",\"tool_name\":\"mcp__x__y\",\"tool_input\":{\"session_id\":\"other\"}}"
check "nested session_id is ignored" "[ ! -f '$STATE/other.json' ]"

# 5. Invalid or missing session ids write nothing.
before=$(ls -A "$STATE" | wc -l)
for bad in '' '../escape' '.hidden' 'a/b'; do
  run "{\"session_id\":\"$bad\",\"hook_event_name\":\"Stop\"}"
done
run 'not json at all'
run ''
check "invalid input exits 0 quietly" quiet
check "invalid session ids write nothing" "[ \$(ls -A '$STATE' | wc -l) -eq $before ] && [ ! -e '$HOME/.claude/escape.json' ]"

# 6. SessionEnd removes every file of that session only.
run '{"session_id":"keep-me","hook_event_name":"Stop"}'
run "{\"session_id\":\"$SID\",\"hook_event_name\":\"SessionEnd\",\"reason\":\"other\"}"
check "SessionEnd removes .json/.proc/.turn" "[ ! -e '$STATE/$SID.json' ] && [ ! -e '$STATE/$SID.proc' ] && [ ! -e '$STATE/$SID.turn' ]"
check "SessionEnd keeps other sessions" "[ -f '$STATE/keep-me.json' ]"

# 7. An unwritable state directory never fails the hook.
chmod 500 "$STATE"
run '{"session_id":"ro","hook_event_name":"Stop"}'
check "read-only state dir still exits 0 quietly" quiet
chmod 700 "$STATE"
HOME=/nonexistent/home "$HOOK" < "$WORK/payload" > "$WORK/out" 2> "$WORK/err"; echo $? > "$WORK/code"
check "missing HOME still exits 0 quietly" quiet

# 8. Speed: the hook runs on every tool call, so it has to be quick.
rm -f "$STATE/speed.proc"
run '{"session_id":"speed","hook_event_name":"PreToolUse"}'   # first call does the process lookup
start=$(python3 -c 'import time; print(int(time.time()*1000))')
i=0; while [ $i -lt 20 ]; do run '{"session_id":"speed","hook_event_name":"PreToolUse","tool_name":"Read"}'; i=$((i + 1)); done
end=$(python3 -c 'import time; print(int(time.time()*1000))')
avg=$(( (end - start) / 20 ))
printf '     average run time: %d ms\n' "$avg"
check "average run time under 150 ms" "[ $avg -lt 150 ]"

if [ $failures -gt 0 ]; then printf '\n%d check(s) failed\n' $failures; exit 1; fi
printf '\nall hook checks passed\n'
