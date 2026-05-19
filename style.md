# Style — read-fast cheat sheet for code

*Everything a programmer needs to parse this gist's code on sight.*

## Names (HINT: name = type)
- `i` = self (never int) | `n` = int/count/idx
- `s`/`v` = str/scalar | `fn`/`ok` = cb/bool
- `t` = generic table
- `num`/`sym`/`data`/`node`/`col`/`cut` = class instances
- `at` = idx | `err` = delta | `lo`/`hi` = bounds
- `mu`/`sd` = mean/stdev
- plural (`ss`,`vs`,`cols`,`rows`,`xs`=feats,`ys`=goals) = list

## Casing
- `Pascal` = class + ctor (`Sym`, `Num`, `Data`)
- `camel` = instance (`sym`, `num`, `data`)
- `m` = always "this module's export table" (file-local)
- `l` = always `require"lib"` import alias

## Function signatures + comments
- One-line `--` comment immediately above `function`
  (no blank line between)
- Locals declared in arg list after GAP (Lua perf idiom)
- GAP: 4 spaces separate args from locals; no spaces
  between locals
- Return type annotated `--> ...` in signature

**Type-hint rule** (preference order):
1. **Pass-through arg** → arg name. `push(t,x) --> x`
2. **Built local returned** → local name.
   `values(rows,at,    u) --> u`
3. **Multi-return** → list each, semantic where possible.
   `welford(...,d) --> n,mu,m2`
4. **Fresh inline value** → vocab from table below.
   `sd --> qty`, `head --> tbl`, `Sym.new --> sym`

**Type vocab** (for fresh-inline returns):

| Vocab | Meaning |
|---|---|
| `tbl` | generic table |
| `qty` | number |
| `bool` | boolean |
| `str` | string |
| `v` | polymorphic scalar (str/qty/bool) — last resort |
| `fn` | function/closure |
| `nil` | nil |
| `num`/`sym` | class instances |
| `cols`/`col`/`row`/`rows` | domain types |

Avoid `any`. Unions: `a|b` (e.g. `Num.bin --> v|qty`).

**Short funcs**: `-->` on same line.
```lua
-- shannon entropy in bits
function ent(t,    e,N) --> n
```

**Long funcs**: `-->` ends args line; locals wrap next.
```lua
-- partition rows by (col,v); → left,right,sums,ops,v
function divides(col,v,rows,y,Sumr,    --> ls,rs,lsum,rsum,op1,op2,v
                 ls,rs,lsum,rsum,x,match)
```

## Density
```lua
-- Lonely End: join if possible
function Tree(score) return new(TREE, {score=score}) end
-- pack with ; and and/or
if v~="?" then i:add(v,w or 1) end; return v
```

## Lifecycle grouping (OO)
Group methods by lifecycle, not class. Stack same-name
methods (polymorphism).
1. Struct (ctor) 2. Update (`add`,`sub`)
3. Query (`mid`,`spread`)
Tag stages: `-- ## update ---`

## Multi-file architecture
- `lib.lua` — generic helpers (list, stats, csv, cli, o).
  Self-contained, requires nothing. Returns module table.
- `lull.lua` — AI primitives (Num, Sym, head, cells, dist,
  cuts, divides, tree, relevant, show). `require"lib"`.
- App files (`ctree.lua`, `rtree.lua`, ...) —
  `require"lib"` + `require"lull"`. One task per file.

Each file is **standalone runnable** (`lua FILE.lua --eg`)
AND **importable** (`require"FILE"` returns module table).

## Module convention
Every file declares `local m = {}` near the top, then
`local eg = {}` near the eg section (declared where used).
Methods use `function m.foo(...)`. Bottom returns `return m`.
Saves width. Importers bind own name:
```lua
local l    = require"lib"
local lull = require"lull"
```

## File skeleton
```lua
#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m,the,help = {},{},[[
NAME, SYNOPSIS, OPTIONS, ACTIONS
]]
local floor,exp = math.floor, math.exp     -- aliases as needed
local l = require"lib"                     -- skip in lib.lua

-- ## section ---
function m.foo(...) ... end

-- ## eg ---
local eg = {}
eg["--foo"] = function() ... end
eg["--all"] = function(    ks)
  ks={}; for k in pairs(eg) do
    if k~="--all" then ks[1+#ks]=k end end
  for _,k in ipairs(l.sort(ks)) do
    seed(the.seed); print("--",k); eg[k]() end
  print("all pass") end

the = l.settings(help)        -- always run
if (arg[0] or ""):find"FILE%.lua$" then
  l.main(the, eg, b4) end
return m
```

Order rationale:
- `b4` snapshot **first** (before any require/globals)
- `m,the,help` chained (`the={}` placeholder; reassigned later)
- math aliases compact (group by signature line width ≤65)
- `require` after help (no functional reason for top placement)
- `local eg = {}` near eg section (declared where used)

`l.main` parses argv (updates `the` via `-x val`, runs egs
via `--name`), then rogue-checks `_G` against `b4`.

**Domain funcs take config as args**, not from `the`.
e.g. `lull.dist(cols,r1,r2,p)`, `Num:bin(v,bins)`. Caller
owns config; `the` only holds defaults for own egs/main.

## Help string (top of every source file)
SSOT. NAME matches filename. Sections: NAME, SYNOPSIS,
OPTIONS (`-x  key=default  desc`), ACTIONS (`--name  desc`).

## CLI standard
Settings live ONLY in help string. `lib.settings(help)`
scans for `key=default` pairs → builds `the` table. Values
coerced via `lib.thing()` (bool/num/str).

Two CLI verbs:
- **Update setting**: `-<first-char-of-key> <val>`
  e.g. `-b 20` sets `bins=20`. Collisions = bug.
- **Run eg**: `--<name>` invokes `eg["--<name>"]()`.
  Each ACTION has matching `eg` entry. `--all` runs every.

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

## Eg pattern: trace + assert
Every eg should:
- print ≥1 labeled line of output (visible signal it ran)
- check ≥1 `assert`

Use `m.o2(s,x) --> x` as a chainable trace helper.
Definition:
```lua
-- print "tag = pretty(x)"; return x (chainable in asserts)
function m.o2(s,x) --> x
  print(s.." =", m.o(x)); return x end
```

**Chain inside assert** when checking one simple value:
```lua
assert(m.o2("mid", num:mid()) == 3, "mu")
assert(m.o2("#all", #cols.all) == 5, "5 cols")
```

**Standalone trace + asserts** when checking multiple
properties:
```lua
m.o2("welford", {n=n, mu=mu, m2=m2})
assert(n==5 and mu==3, "n,mu")
assert(math.abs(m.sd(n,m2) - 1.5811) < 1E-3, "sd")
```

**Egs that already print** (like `m.show(tree)`) need no
extra `o2` — their natural output counts.

# Contributing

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
1. Re-read all rules in this file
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

## Makefile conventions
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
- Static-pattern rules for shared body: `cv-c cv-r: cv-%: ...`
- ANSI color: `\033[36m...\033[0m`
