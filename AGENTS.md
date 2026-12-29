# AGENTS.md

Repository guidelines, invariants, and pitfalls for `lapicidae/nvchecker-email`.

## Core Rules

- **KISS & DRY:** Keep changes minimal, idiomatic, and free of duplication. Edit existing files directly; do not introduce extra helper scripts, composite GitHub Actions, or `env.ACT` workflow hacks.
- **Stay in scope:** Only read and modify files inside this repository, and restrict edits strictly to what was requested. Do not refactor, reformat, clean up, delete, or revert unrelated files, untracked files, or untouched lines unless explicitly asked.
- **Decision making:** Prioritize consistency with the existing architecture. If a change deviates significantly or requires adjustments beyond the original scope, ask for clarification and approval first.
- **Workflow:** For non-trivial or multi-file changes, present a short plan for review and wait for approval before modifying files.
- **Language & commits:** Write code, comments, `README.md`, and single-line commit messages (Conventional Commits, imperative mood, <= 72 chars, no trailing period) in English; put issue-closing footers (e.g. `Closes #64`) on their own line after a blank line.
- **Verify changes:** Always run the relevant checks from _Validation & Local Testing_ after modifying shell scripts, Python scripts, or workflows.

## Repository Layout & Sync

- **Layout:** `Dockerfile` + `build.sh` (image build), `root/defaults/` (default configs: `email.toml`, `keyfile.toml`, `nvchecker.toml`, `nvchk-cron`), `root/usr/local/bin/` (runtime scripts: `nvchecker-email`, `docker-entrypoint.sh`, `cron_run`, `conf_watch`, `cron-human`), `.github/workflows/docker.yml` (CI build & push).
- **Script permissions:** Any new or renamed executable in `root/usr/local/bin/` must have `chmod 755` in `Dockerfile`.
- **Component sync:** When adding, renaming, or removing runtime dependencies, environment variables, or default configs, keep `Dockerfile`, `root/defaults/`, `root/usr/local/bin/docker-entrypoint.sh`, and `README.md` in sync.

## Image Build & OCI Labels

Files: `Dockerfile`, `.dockerignore`, `build.sh`, `.github/workflows/docker.yml`

- **Layered Alpine build:** Based on `alpine:latest` using `tini` as init (`/sbin/tini -- /docker-entrypoint`), `su-exec` for privilege drop, and `supercronic -no-reap -quiet -passthrough-logs /run/nvchk-cron` as the default `CMD`. Order layers from stable to volatile: base packages (`'!pyc'`, no `yq`) → `nvchecker` (`'!pyc'`) → `COPY --chmod=755 root/usr/local/bin/` & `COPY root/defaults/` → metadata `ARG`s + `LABEL`s. Keep `apk add --no-cache --upgrade`, `PYTHONDONTWRITEBYTECODE="1"`, and `rm -rf /var/cache/apk/*` intact.
- **Build context (`.dockerignore`):** Uses a deny-all `*` allowlist (`!root/`, `!root/**`) so `.git`, docs, workflows, and repo-root files stay out of the build context. Update `.dockerignore` if `Dockerfile` ever references files outside `root/`.
- **Layer caching (`.github/workflows/docker.yml`):** Keep `cache-from: type=registry` + `cache-to: type=inline` (gated `no_cache` dispatch input, never default `no-cache: true`), and keep metadata-only `ARG`s (`authors`, `baseDigest`, `dateTime`, `nvcRevision`, `nvcVersion`) directly above `LABEL` so unchanged runtime layers keep identical SHA256 digests across CI runs.
- **Image Config `LABEL`s (`Dockerfile`):**
  - Treat `Dockerfile` as the single source of truth for image `LABEL`s.
  - Keep standard `org.opencontainers.image.*` labels compliant: quote `${...}` or literal values, use `docker.io/library/alpine:latest` for `base.name`, omit trailing `/` on `source`/`url`, use RFC 3339 UTC timestamps (`date -u +'%Y-%m-%dT%H:%M:%SZ'`), and pass `baseDigest`, `dateTime`, `nvcRevision`, and `nvcVersion` via `--build-arg` in both `build.sh` and `.github/workflows/docker.yml`.
- **OCI Index/Manifest Annotations (`.github/workflows/docker.yml`):**
  - Combine `jobs.docker.env.commonANNOTATIONS` (using `|-` strip chomping) with dynamic `index,manifest:` annotations (`base.digest`, `base.name`, `created`, `description`, `revision`, `version`) directly in the `Build and push` step so GHCR displays accurate metadata.
- **Workflow pitfalls (`.github/workflows/docker.yml`):**
  - Never reference `secrets.*` in step `if:` conditions (invalid schema); pass via step `env:` and test `[ -n "$VAR" ]` inside `run:`.
  - Under `set -e`, avoid `cmd && ...` when `cmd` may return non-zero; use explicit `if ...; then ...; fi`.

## Script Conventions

- **Python (`root/usr/local/bin/nvchecker-email`, `root/usr/local/bin/conf_watch`):**
  - Use Python 3 with type hints and docstrings (`Args:`, `Returns:`).
  - Log via the configured `logging` logger rather than bare `print` for errors/diagnostics.
- **Bash (`build.sh`, `root/usr/local/bin/docker-entrypoint.sh`, `root/usr/local/bin/cron-human`):**
  - See _Bash Script Style_ below.
- **POSIX/ash (`root/usr/local/bin/cron_run`):**
  - Keep `#!/bin/ash` and `# shellcheck shell=dash` compatibility; avoid Bash-only syntax (`[[ ... ]]`, arrays, `mapfile`).

## Bash Script Style

Reference template: `root/usr/local/bin/cron-human`

- Follow the **Google Shell Style Guide** **without `main()`**, with all comments and docblocks in English.
- Start every script with a top-level file header comment below the shebang describing its purpose (and usage/attribution where applicable).
- Structure scripts with 77-dash section banners (`# -----------------------------------------------------------------------------`): `Global Constants`, `Functions` (omit if none), and `Execution`.
- Declare constants as `readonly` in `UPPER_SNAKE_CASE` at the top (`declare -rA` for readonly associative arrays).
- Name functions in `lower_snake_case()` with `#######################################` docblocks (`Globals:`, `Arguments:` using `$1 - ...` / `$@ - ...`, `Outputs:`, `Returns:`), `local` variables, and proper exit codes (do not echo `'0'`/`'1'`).
- Use `[[ ... ]]`, `"${var}"` quoting, and Bash arrays for command arguments instead of `eval` or unquoted strings.
- Prefer explicit `if ...; then ...; fi` over `&&`/`||` control-flow chaining.
- Indent with tabs and end files with the standard modelines:
  ```bash
  # vim: ts=4 sw=4 noet:
  # kate: space-indent off; indent-width 4; mixed-indent off;
  ```

## Validation & Local Testing

Run applicable checks before finishing:

```bash
# Shell scripts (syntax + static analysis)
bash -n build.sh root/usr/local/bin/docker-entrypoint.sh root/usr/local/bin/cron-human
sh -n root/usr/local/bin/cron_run
shellcheck -S warning build.sh root/usr/local/bin/docker-entrypoint.sh root/usr/local/bin/cron-human root/usr/local/bin/cron_run

# Python scripts (syntax + lint)
python3 -m py_compile root/usr/local/bin/nvchecker-email root/usr/local/bin/conf_watch
ruff check root/usr/local/bin/nvchecker-email root/usr/local/bin/conf_watch

# GitHub Workflows (YAML syntax)
python3 -c "import glob, yaml; [yaml.safe_load(open(f)) for f in glob.glob('.github/workflows/*.yml')]"

# Local Docker build
./build.sh
```
