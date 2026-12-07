#!/usr/bin/env bash
# Requires `agent-browser install` and a running dev server (`npm run dev`).
set -euo pipefail

browser() {
  agent-browser --session dev-ui-dismiss "$@"
}

trap 'browser close >/dev/null' EXIT

picker='form[action^="/api/switch-user"]'
failures=0

toggle_picker() {
  browser find role button click --name 'Switch user' >/dev/null
}

open_picker() {
  toggle_picker
  browser wait "$picker" >/dev/null
}

assert_closed() {
  if ! browser wait "$picker" --state detached --timeout 3000 >/dev/null 2>&1; then
    echo "FAIL: $1"
    browser screenshot "screenshots/dev-ui-dismiss-failed.png" >/dev/null
    failures=$((failures + 1))
    toggle_picker
    return
  fi
  echo "PASS: $1"
}

mkdir -p screenshots
browser open >/dev/null
# Third-party avatars and fonts are irrelevant to these interactions.
browser network route 'https://*' --abort >/dev/null
browser open "${1:-http://localhost:5173/courses}" >/dev/null
# Absorb Vite's first-load dependency optimization before interacting.
browser wait --load networkidle >/dev/null
browser reload >/dev/null
browser wait --load networkidle >/dev/null

open_picker
browser click 'main h1' >/dev/null
assert_closed 'clicking outside the DevUI dismisses the picker'

open_picker
browser click 'div.mt-3.border-t > div' >/dev/null
assert_closed 'clicking elsewhere inside DevUI dismisses the picker'

open_picker
selected_name=$(browser eval 'document.querySelector("form[action^=\"/api/switch-user\"] button span").textContent')
browser find first "$picker button" click >/dev/null
assert_closed 'selecting a person dismisses the picker'
browser wait --fn "document.querySelector('div.mb-3 > span')?.textContent === $selected_name" >/dev/null
echo 'PASS: the selected person becomes the current person'
browser wait --load networkidle >/dev/null

open_picker
browser focus 'form[action^="/api/switch-user"]:first-child button' >/dev/null
browser press Enter >/dev/null
assert_closed 'selecting the current person with Enter dismisses the picker'
browser wait --load networkidle >/dev/null

open_picker
browser press Escape >/dev/null
assert_closed 'Escape dismisses the picker'

open_picker
toggle_picker
assert_closed 'the trigger toggles the picker closed'

open_picker
browser focus 'button[aria-label="Minimize DevUI"]' >/dev/null
browser press Enter >/dev/null
browser find role button click --name DevUI --exact >/dev/null
assert_closed 'minimizing and restoring DevUI leaves the picker closed'

browser screenshot 'screenshots/dev-ui-dismiss-after.png' >/dev/null
test "$failures" -eq 0
