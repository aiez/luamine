# Style

## Header file (gist landing)
Filename starts with low-ASCII (e.g. `!name.md`) so it sorts
first in gist UI (gist title = first file alphabetically).
Contains: copyright HTML comment, hero image (right-aligned),
badge row (purpose/license/language/author), one-line subtitle
(`### A little X library`), short URL, **Files** TOC.
TOC anchors: gist format `#file-<name>-<ext>` (lowercase,
dots→dashes, leading `!` stripped).

## Help string (top of main source file)
SSOT. `local the,help = {},[[ ... ]]`. NAME must match
filename. Sections: NAME, SYNOPSIS, OPTIONS
(`-x  key=default  desc`), ACTIONS (`--name  desc`), FLAGS,
EXIT.

## CLI standard
Settings live ONLY in help string. `settings(help)` scans
for `key=default` pairs → builds `the` table. Values
coerced via `thing()` (bool/num/str).

Two CLI verbs:
- **Update setting**: `-<first-char-of-key> <val>`
  e.g. `-b 20` sets `bins=20`. Collisions = bug; pick
  unique first chars.
- **Run eg**: `--<name>` invokes `eg["--<name>"]()`.
  Convention: each `--name` action has matching test
  function in `eg` table. `--all` runs every eg.

Main block (bottom of file):
```lua
the = settings(help)
seed(the.seed)
cli(the, arg)
rogues()
```
`rogues()` warns on stray globals (compared to `b4`
snapshot taken at file top).

## CSV format
Header row names cols. First-letter caps = `Num`, else `Sym`.
Suffix `X`=skip, `-`=goal min, `+`=goal max, `!`=klass.
Unsuffixed = x (feature). Rows sorted ascending by `disty`
(distance to reference optimum) — row 1 = best.

```csv
Clndrs, Volume, HpX, Model, origin, Lbs-, Acc+, Mpg+
4,      90,     48,  78,    2,      1985, 21.5, 40
4,      91,     67,  82,    3,      1965, 15.7, 38
8,      350,    165, 72,    1,      4274, 12,   13
8,      400,    175, 73,    1,      5140, 12,   11
```
Note: rows sorted by disty (distance to reference optimum).

## On "update"
When user says `update`:
1. Re-read all rules in this file
2. Audit every file in gist (header, source, Makefile)
3. **Print plan** of proposed changes (file → what changes)
4. **Pause for confirmation** before any write
5. On approval: apply

## Rules
- COI: compose, not inherit
- SSOT: config from one help str
- BOB: funcs ≤5 lines — **warning, not mandatory**.
  Minor overruns OK if cohesive.
- BAIL: one-line guards
- KISS: one func one job
- ZIP: max logic/screen, min whitespace
- HINT: names act as types
- Indent 2, width ≤65, `local` all standalone funcs

## Function signatures + comments
- One-line `--` comment immediately above `function`
  (no blank line between)
- Return type annotation in signature via `--> type`.
  Multi-return: `--> t1,t2,t3`. Types use name conventions
  (`t`=table, `n`=int, `s`=str, `rows`=row list, etc.)

```lua
-- new instance bound to metatable
function new(mt,t) --> t
  mt.__index=mt; return setmetatable(t,mt) end

-- ctor for Sym col
function Sym.new(s,at) --> t

-- partition rows by (col,v); → left,right,sums,ops,v
function divides(col,v,rows,y,    --> rows,rows,col,col,s,s,v
                 ls,rs,lsum,rsum,x,match)
```

## Casing trinity
- `SHOUT` = class (`NUM`, `DATA`)
- `Pascal` = ctor (`Num()`, `Data()`)
- `camel` = instance (`num`, `data`)

## Names
- `i`=self (never int) | `n`=int/count/idx
- `s`/`v`=str/scalar | `fn`/`ok`=cb/bool | `t`=generic table
- `num`/`sym`/`data`/`node`/`col`/`cut` = instances
- `at`=idx | `err`=delta | `lo`/`hi`=bounds
- `mu`/`sd`=mean/stdev
- plural (`ss`,`vs`,`cols`,`rows`,`xs`=feats,`ys`=goals) = list

## Density
```lua
-- GAP: 4 spaces args→locals, no space between locals
function mink(vs,    err,n)
-- Lonely End: join if possible
function Tree(score) return new(TREE, {score=score}) end
-- pack with ; and and/or
if v~="?" then i:add(v,w or 1) end; return v
```

## OO
Group by lifecycle, not class. Stack same-name methods
(polymorphism).
1. Struct (ctor) 2. Update (`add`,`sub`)
3. Query (`mid`,`spread`)
Tag: `-- ## update ---`

## Known fossils
- Class names still PascalCase (`Sym`,`Num`); trinity wants
  SHOUT (`SYM`,`NUM`). Pending — touches every def + call.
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
