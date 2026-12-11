# CI notes

Use `bin/nb-clean --check notebooks/*.ipynb` in review or CI jobs. The command exits 0 when every notebook is already clean and exits 1 when at least one notebook still contains stored outputs.

Configuration errors, unreadable files, and invalid notebook JSON exit 2, which should be treated as a job failure rather than a dirty notebook.

Backups are sibling `.bak` files. CI workspaces should ignore or remove them after a successful rewrite.
