# Contributing

## Reading the code
See **[style.md](style.md)** for the read-fast cheat sheet
(names, casing, signatures, file skeleton, CLI, eg pattern).

## Rules (philosophy)
- COI: compose, not inherit
- SSOT: config from one help str
- BOB: funcs ≤5 lines — **warning, not mandatory**.
  Minor overruns OK if cohesive.
- BAIL: one-line guards
- KISS: one func one job
- ZIP: max logic/screen, min whitespace
- HINT: names act as types
- Indent 2, width ≤65 **everywhere** (code, comments,
  help string, asserts), `local` all standalone funcs

## Header file (gist landing)
Filename starts with low-ASCII (e.g. `+name.md`) so it sorts
first in gist UI (gist title = first file alphabetically).
Contains: copyright HTML comment, hero image (right-aligned),
badge row (purpose/license/language/author), one-line subtitle
(`### A little X library`), short URL, **Files** TOC.
TOC anchors: gist format `#file-<name>-<ext>` (lowercase,
dots→dashes, leading punctuation stripped).

## On "update"
When user says `update`:
1. Re-read all rules in this file + style.md
2. Audit every file in gist (header, source, Makefile)
3. **Print plan** of proposed changes (file → what changes)
4. **Pause for confirmation** before any write
5. On approval: apply

## luacheck
Ignores live in Makefile `check` target as `--ignore`
flags (var `Ignore`). No `.luacheckrc` file, no per-file
`-- luacheck: ignore ...` line. Single source. Override:
`make check Ignore="211 631"`.

## Known fossils
- Per-func one-line `--` comments missing in older code
- Return type `-->` annotations not yet retro-applied

## Makefile
- Top modeline: `# vim: ts=2 sw=2 sts=2 et :`
- `SHELL := /bin/bash`
- Self-doc: `target: ## desc` + `help` parses `##` via gawk
- Silent recipes: `@` prefix; `$$` for shell vars
- Tool guard: `need = @command -v $(1) >/dev/null \`
  `|| { echo missing; exit 1; }`; call
  `$(call need,tool,target)`
- Overridable vars: `?=` (e.g. `Font ?= 5`); immediate: `:=`
- Cross-platform: `open || xdg-open || true`
- Multi-line shell blobs: `define X ... endef` + `export X`
- **No temp files in `~`**. Prefer process sub:
  `<(echo "$$X")`, `-c "$$X"` (fd, no file). If tool needs
  path: `D=$$(mktemp -d); trap "rm -rf $$D" EXIT;`
  `echo "$$X" > $$D/cfg; HOME=$$D tool ...` (override
  `HOME` to fake dotfiles)
- `doctor` target = tool check w/ install hints (mac+linux)
- Pattern rules: `~/tmp/%.pdf : %.lua Makefile`
- ANSI color: `\033[36m...\033[0m`
