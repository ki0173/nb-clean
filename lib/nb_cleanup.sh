#!/usr/bin/env bash
# shellcheck shell=bash

usage() {
  cat <<'USAGE'
Usage: nb-clean [--check] [--dry-run] [--config FILE] NOTEBOOK...

Remove stored outputs and execution counts from Jupyter notebook JSON.

Options:
  --check         Report notebooks that would change; exit 1 when any do.
  --dry-run       Print planned changes without writing files.
  --config FILE   JSON configuration path.
  -h, --help      Show this help.
USAGE
}

clean_notebooks() {
  local mode=$1
  local config=$2
  shift 2
  python3 - "$mode" "$config" "$@" <<'PY'
import json
import os
import shutil
import sys
import tempfile
from pathlib import Path

DEFAULTS = {
    'backup': True,
    'backup_suffix': '.bak',
    'strip_outputs': True,
    'strip_execution_count': True,
    'indent': 1,
}


def load_config(path):
    config = dict(DEFAULTS)
    config_path = Path(path)
    if not config_path.exists():
        raise ValueError(f'config not found: {config_path}')
    with config_path.open(encoding='utf-8') as handle:
        loaded = json.load(handle)
    if not isinstance(loaded, dict):
        raise ValueError('config root must be an object')
    for key in DEFAULTS:
        if key in loaded:
            config[key] = loaded[key]
    if not isinstance(config['backup'], bool):
        raise ValueError('backup must be true or false')
    if not isinstance(config['strip_outputs'], bool):
        raise ValueError('strip_outputs must be true or false')
    if not isinstance(config['strip_execution_count'], bool):
        raise ValueError('strip_execution_count must be true or false')
    if not isinstance(config['backup_suffix'], str) or not config['backup_suffix']:
        raise ValueError('backup_suffix must be a non-empty string')
    if not isinstance(config['indent'], int) or config['indent'] < 0:
        raise ValueError('indent must be a non-negative integer')
    return config


def clean_notebook(path, config, mode):
    notebook_path = Path(path)
    try:
        original = notebook_path.read_text(encoding='utf-8')
        notebook = json.loads(original)
    except OSError as exc:
        print(f'{notebook_path}: cannot read: {exc}', file=sys.stderr)
        return 2
    except json.JSONDecodeError as exc:
        print(f'{notebook_path}: invalid JSON: {exc}', file=sys.stderr)
        return 2

    if not isinstance(notebook, dict) or not isinstance(notebook.get('cells'), list):
        print(f'{notebook_path}: not a notebook object', file=sys.stderr)
        return 2

    changed = False
    for cell in notebook['cells']:
        if not isinstance(cell, dict) or cell.get('cell_type') != 'code':
            continue
        if config['strip_outputs'] and cell.get('outputs'):
            cell['outputs'] = []
            changed = True
        if config['strip_execution_count'] and cell.get('execution_count') is not None:
            cell['execution_count'] = None
            changed = True

    if not changed:
        return 0
    if mode == 'check':
        print(f'{notebook_path}: outputs present')
        return 1
    if mode == 'dry-run':
        print(f'{notebook_path}: would clean')
        return 0

    if config['backup']:
        backup_path = notebook_path.with_name(notebook_path.name + config['backup_suffix'])
        shutil.copy2(notebook_path, backup_path)

    rendered = json.dumps(notebook, indent=config['indent'], ensure_ascii=False) + chr(10)
    fd, temporary = tempfile.mkstemp(prefix=f'.{notebook_path.name}.', dir=str(notebook_path.parent))
    try:
        with os.fdopen(fd, 'w', encoding='utf-8') as handle:
            handle.write(rendered)
        os.replace(temporary, notebook_path)
    except Exception:
        try:
            os.unlink(temporary)
        except OSError:
            pass
        raise
    print(f'{notebook_path}: cleaned')
    return 0


def main(argv):
    if len(argv) < 3:
        print('nb-clean: missing notebook arguments', file=sys.stderr)
        return 2
    mode = argv[0]
    if mode not in {'write', 'check', 'dry-run'}:
        print(f'nb-clean: unsupported mode: {mode}', file=sys.stderr)
        return 2
    try:
        config = load_config(argv[1])
    except (OSError, ValueError, json.JSONDecodeError) as exc:
        print(f'nb-clean: configuration error: {exc}', file=sys.stderr)
        return 2

    status = 0
    for path in argv[2:]:
        result = clean_notebook(path, config, mode)
        if result != 0:
            status = result if status == 0 else status
    return status


if __name__ == '__main__':
    raise SystemExit(main(sys.argv[1:]))
PY
}
