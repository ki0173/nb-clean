#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

fail() {
  echo "not ok: $1" >&2
  exit 1
}

assert_contains() {
  local needle=$1
  local file=$2
  grep -Fq "$needle" "$file" || fail "expected '$needle' in $file"
}

write_notebook() {
  local path=$1
  cat >"$path" <<'JSON'
{
 "cells": [
  {
   "cell_type": "markdown",
   "metadata": {},
   "source": ["# Demo"]
  },
  {
   "cell_type": "code",
   "execution_count": 4,
   "metadata": {},
   "outputs": [
    {
     "name": "stdout",
     "output_type": "stream",
     "text": ["hello"]
    }
   ],
   "source": ["print('hello')"]
  }
 ],
 "metadata": {},
 "nbformat": 4,
 "nbformat_minor": 5
}
JSON
}

test_clean_write() {
  local notebook="$WORK/write.ipynb"
  write_notebook "$notebook"
  "$ROOT/bin/nb-clean" "$notebook" >"$WORK/write.out"
  python3 - "$notebook" <<'PY'
import json
import sys
from pathlib import Path
data = json.loads(Path(sys.argv[1]).read_text(encoding='utf-8'))
code = data['cells'][1]
assert code['outputs'] == [], code['outputs']
assert code['execution_count'] is None, code['execution_count']
PY
  [[ -f "${notebook}.bak" ]] || fail "backup file missing"
  assert_contains "cleaned" "$WORK/write.out"
}

test_check_mode() {
  local notebook="$WORK/check.ipynb"
  write_notebook "$notebook"
  if "$ROOT/bin/nb-clean" --check "$notebook" >"$WORK/check.out"; then
    fail "check mode should exit non-zero"
  fi
  assert_contains "outputs present" "$WORK/check.out"
}

test_clean_check_after_write() {
  local notebook="$WORK/after.ipynb"
  write_notebook "$notebook"
  "$ROOT/bin/nb-clean" "$notebook" >/dev/null
  if ! "$ROOT/bin/nb-clean" --check "$notebook" >"$WORK/after.out"; then
    fail "check mode should accept cleaned notebook"
  fi
  [[ ! -s "$WORK/after.out" ]] || fail "clean check should be quiet"
}

test_dry_run_keeps_outputs() {
  local notebook="$WORK/dry.ipynb"
  write_notebook "$notebook"
  "$ROOT/bin/nb-clean" --dry-run "$notebook" >"$WORK/dry.out"
  assert_contains "would clean" "$WORK/dry.out"
  python3 - "$notebook" <<'PY'
import json
import sys
from pathlib import Path
data = json.loads(Path(sys.argv[1]).read_text(encoding='utf-8'))
code = data['cells'][1]
assert code['outputs'], code['outputs']
assert code['execution_count'] == 4, code['execution_count']
PY
}

test_invalid_json() {
  local notebook="$WORK/bad.ipynb"
  echo 'not-json' >"$notebook"
  if "$ROOT/bin/nb-clean" "$notebook" >"$WORK/bad.out" 2>"$WORK/bad.err"; then
    fail "invalid JSON should exit non-zero"
  fi
  assert_contains "invalid JSON" "$WORK/bad.err"
}

test_clean_write
test_check_mode
test_clean_check_after_write
test_dry_run_keeps_outputs
test_invalid_json
echo "ok: nb-clean"
