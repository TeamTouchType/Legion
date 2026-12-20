#!/bin/zsh
# Windowed Godot run (screenshots) that leaves the owner's focus alone (macOS). Godot brings itself to the front as it
# starts even when opened in the background, so a watcher runs for the whole run: the moment a test window is in front,
# the app the owner was last using gets the focus back (the last one seen in front, not only the one at launch).
# Muted (CLAUDECODE=1), waits for Godot to exit, then prints its output.
# GODOT_BG_HOME=<dir> runs the game with another home folder: none of the player's files are read or written.
# Usage: tools/godot_bg.sh --path legion -s res://src/dev/<driver>.gd -- <args>      (a relative --path is the repo's)
if [[ "$1" == "-h" || "$1" == "--help" ]]; then
  sed -n '2,/^# Usage/p' "$0" | sed 's/^# \{0,1\}//'
  exit 0
fi
ROOT=${0:A:h:h}
[[ -f "$ROOT/legion/project.godot" ]] || ROOT=/Users/fergusmullineux/Code/legion
# The Godot app comes from tools/godot_path.py (the GODOT variable, else /Applications/Godot.app).
GODOT_APP=$(python3 -I "$ROOT/tools/godot_path.py" --app) || { print -u2 "Godot not found: set GODOT (see tools/godot_path.py)"; exit 1; }
LOG=$(mktemp "${TMPDIR:-/tmp}/godot_bg.XXXXXX")

# `open` does not keep the working directory: make --path absolute.
args=("$@")
for i in {1..$#args}; do
  [[ "${args[$i]}" == "--path" && "${args[$((i+1))]}" != /* ]] && args[$((i+1))]="$ROOT/${args[$((i+1))]}"
done

front_pid() { lsappinfo info "$(lsappinfo front)" 2>/dev/null | sed -n 's/^ *pid = \([0-9][0-9]*\).*/\1/p' | head -1; }
# A test window: Godot running a script (-s). The owner's own Godot editor or game is never one.
is_test() { [[ "$(ps -o command= -p "$1" 2>/dev/null)" == */MacOS/Godot*" -s "* ]]; }
give_back() {
  [[ -n "$prev" ]] && osascript -e "tell application \"System Events\" to set frontmost of (first process whose unix id is $prev) to true" >/dev/null 2>&1
}

prev=$(front_pid)
[[ -n "$prev" ]] && is_test "$prev" && prev=""
extra=(); [[ -n "$GODOT_BG_HOME" ]] && extra=(--env "HOME=$GODOT_BG_HOME")
open -g -n -W --env CLAUDECODE=1 $extra -o "$LOG" --stderr "$LOG" -a "$GODOT_APP" --args "${args[@]}" &
opid=$!
last=""
while kill -0 $opid 2>/dev/null; do
  f=$(front_pid)
  if [[ -n "$f" ]]; then
    if [[ "$f" == "$prev" ]]; then
      :
    elif is_test "$f"; then
      give_back
      [[ -n "$GODOT_BG_TRACE" ]] && print -u2 "focus returned to $prev"
    else
      prev=$f
    fi
  fi
  sleep 0.1
done
wait $opid
rc=$?
cat "$LOG"
rm -f "$LOG"
exit $rc
