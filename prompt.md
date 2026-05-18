# Style

## Header file (gist landing)
Filename starts with low-ASCII (e.g. `!name.md`) so it sorts
first in gist UI (gist title = first file alphabetically).
Contains: copyright HTML comment, hero image (right-aligned),
badge row (purpose/license/language/author), one-line subtitle
(`### A little X library`), short URL, **Files** TOC.
TOC anchors: gist format `#file-<name>-<ext>` (lowercase,
dots→dashes, leading `!` stripped).

## Multi-file architecture
- `lib.lua` — generic helpers (list, stats, csv, cli, o).
  Self-contained, requires nothing. Exports `lib` table.
- `lull.lua` — AI primitives (Num, Sym, head, cells, dist,
  cuts, divides, tree, relevant, show). `require"lib"`.
  Exports `lull` table.
- Demo files (`tree.lua`, `sa.lua`, ...) —
  `require"lib"` + `require"lull"`. One algorithm per file.

Each file is **standalone runnable** (`lua FILE.lua --eg`)
AND **importable** (`require"FILE"` returns module table).

## Help string (top of every source file)
SSOT. NAME matches filename. Sections: NAME, SYNOPSIS,
OPTIONS (`-x  key=default  desc`), ACTIONS (`--name  desc`).

## CLI standard
Settings live ONLY in help string. `lib.settings(help)`
scans for `key=default` pairs → builds `the` table. Values
coerced via `lib.thing()` (bool/num/str).

Two CLI verbs:
- **Update setting**: `-<first-char-of-key> <val>`
  e.g. `-b 20` sets `bins=20`. Collisions = bug; pick
  unique first chars.
- **Run eg**: `--<name>` invokes `eg["--<name>"]()`.
  Convention: each ACTION has matching `eg` entry.
  `--all` runs every eg.

## File skeleton
```lua
#!/usr/bin/env lua
-- luacheck: ignore ...
local b4={}; for k,_ in pairs(_ENV) do b4[k]=k end
local l = require"lib"        -- skip in lib.lua itself
local mod, eg = {}, {}
local help = [[ ... ]]
local the                     -- forward decl for eg closures

-- ## section ---
function mod.foo(...) ... end
...

-- ## eg ---
eg["--foo"] = function() ... end
eg["--all"] = function()
  for k,fn in pairs(eg) do
    if k~="--all" then print("--",k); fn() end end
  print("all pass") end

the = l.settings(help)        -- always run (load-time defaults)
if (arg[0] or ""):find"FILE%.lua$" then
  l.main(the, eg, b4, _ENV) end
return mod
```

`l.main` parses argv (updates `the` via `-x val`, runs egs
via `--name`), then rogue-checks `_ENV` against `b4`. Replaces
old separate `cli` + `rogues`.

**Domain funcs take config as args**, not from `the`.
e.g. `lull.dist(cols,r1,r2,p)`, `lull.tree(cols,rows,leaf,p,bins)`,
`Num:bin(v,bins)`. Caller owns config; `the` only holds CLI
defaults for the file's own egs/main.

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
- Locals declared in arg list after GAP (Lua perf idiom)
- Return type annotation `--> ...` in signature

### Type-hint rule (in order of preference)
1. **Pass-through arg** → arg name. `push(t,x) --> x`
2. **Built local returned** → local name.
   `values(rows,at,    u) --> u`
3. **Multi-return** → list each. `welford(...,d) --> n,mu,m2`
4. **Fresh inline value** → type-convention name (`n`,`s`,`t`,
   `fn`,`v`). `lt(n) --> fn`, `sd(n,m2) --> n`

Avoid `any`. Pick most specific name. Unions: `a|b`
(e.g. `bin --> v|n`).

**Short funcs**: `-->` on same line as sig.
```lua
-- shannon entropy in bits
function ent(t,    e,N) --> n
```

**Long funcs**: `-->` ends the args line; locals wrap next.
```lua
-- partition rows by (col,v); → left,right,sums,ops,v
function divides(col,v,rows,y,    --> ls,rs,lsum,rsum,op1,op2,v
                 ls,rs,lsum,rsum,x,match)
```

More examples:
```lua
-- bind metatable; return decorated table
function new(mt,t) --> t
  mt.__index=mt; return setmetatable(t,mt) end

-- ctor for Sym col
function Sym.new(s,at) --> t
```

## Module convention
Every file declares its export as `local m, eg = {}, {}`.
Methods use `function m.foo(...)`. Bottom returns `return m`.
Saves width in long files. Importers bind own semantic name:
```lua
local l    = require"lib"
local lull = require"lull"
```
Internal name = `m`; external name = chosen by importer.

## luacheck
Ignores live in Makefile `check` target as `--ignore`
flags (var `Ignore`). No `.luacheckrc` file, no per-file
`-- luacheck: ignore ...` line. Single source. Override:
`make check Ignore="211 631"`.

## Casing
- `Pascal` = class + ctor (`Sym`, `Num`, `Data`)
- `camel` = instance (`sym`, `num`, `data`)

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
