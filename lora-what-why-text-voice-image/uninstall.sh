#!/bin/bash
# LoRA on your Mac, part 1: remove everything install.sh created. That is only the .check/ folder of page copies
# next to this script: nothing was installed, no model was downloaded, no account or setting was touched.
# Works from any state (run twice, or before install.sh: it just reports there was nothing to remove).
# RIY_TEARDOWN (take | final) changes nothing here: there is no app to keep between takes.
set -uo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
removed=0
for d in "$DIR/.check" "$DIR/.state"; do
  if [ -e "$d" ]; then rm -rf "$d" && removed=$((removed + 1)); fi
done
[ ! -e "$DIR/.check" ] && [ ! -e "$DIR/.state" ] || { echo "FAIL: could not remove the page copies"; exit 1; }
if [ "$removed" -gt 0 ]; then echo "removed: the page copies (.check); nothing else was changed on this Mac"
else echo "removed: nothing to remove (already clean)"; fi
