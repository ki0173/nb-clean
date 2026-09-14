# nb-clean

Notebook files accumulate execution output, widget state, and stale execution counts when they are committed. nb-clean is a small dotfiles-friendly utility for normalizing `.ipynb` files before review or archival.

## What it does

- Removes stored `outputs` from code cells while keeping notebook structure valid.
- Clears `execution_count` so diffs do not depend on the last local run.
- Leaves markdown, raw cells, metadata, and cell sources untouched.
- Writes a sibling backup with `.bak` by default.
- Supports `--check` for pre-commit use and `--dry-run` for inspection.

## Usage

```bash
git clone https://github.com/ki0173/nb-clean.git
cd nb-clean
bin/nb-clean notebooks/*.ipynb
bin/nb-clean --check notebooks/*.ipynb
```

The `--check` mode prints notebooks that would change and exits with status 1 when any are dirty. A clean run exits 0. Configuration errors, unreadable files, and invalid notebook JSON exit 2.

## Configuration

`config/nb-clean.json` controls the defaults:

- `backup`: write a `.bak` copy before replacing a notebook.
- `backup_suffix`: suffix used for the backup copy.
- `strip_outputs`: replace code-cell outputs with an empty list.
- `strip_execution_count`: reset execution counts to `null`.
- `indent`: JSON indentation used when rewriting the notebook.

Pass `--config FILE` to use a project-specific file.

## Edge cases and limits

- Only JSON notebooks (`.ipynb`) are handled; scripts and markdown exports are out of scope.
- The tool rewrites the whole JSON document, so comments and non-standard JSON are rejected.
- Backups are not pruned automatically; archive or remove them according to your dotfiles policy.
- Outputs are discarded, not moved to a sidecar store.

## Tests

```bash
tests/run-tests.sh
```
