# US English language pack

Keep this repository data-only and follow the [RPT Advanced project baseline](https://github.com/cpeter1207/rpt_advanced/blob/5751f384/AGENTS.md#shared-rpt_advanced-project-baseline).
Run Bash syntax checks, ShellCheck, Ruff lint and formatting, and the affected installed-pack tests before pushing. Exercise the prebuilt catalog v1 ABI from the signed native `librptadvmedia1` package. Keep controller checkouts and compiler steps out of the pack workflow. Use the latest verified Intel quality image through the shared labeled test launcher for local validation. Record local evidence in the ignored `.work/quality-progress.md`.

Both native Debian 13 pull-request jobs must pass before merging. Rebase on main before qualification. Release only a validated main tree. Keep validation tools in tests. The package owns one canonical Fluent file plus Debian documentation. Leave the running services, administrator files and site state alone. Use disposable package databases and never alter a live node.
