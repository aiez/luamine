# Style + Contributing -- read fast, write compact

*Cheat sheet for parsing AND writing code in this gist.*

**Smoosh rule**: this doc itself follows the code style -- terse,
dense, no filler. When extending it, drop articles/redundancy,
favor fragments + tables, max info/line.

## Philosophy
Principles (COI LoB SSOT BOB BAIL KISS R3 DSL ZIP HINT, ASCII-only,
CSV schema, "update" workflow) are language-neutral --
see `../konfig/style_code.md`. Lua deltas only:
- Indent 2, width <=65 everywhere; `local` all top funcs

## DSLs
Concept (notation-as-data + one interpreter) in konfig. Lua parsers:

| notation | parser |
|---|---|
| CSV header | `Cols.new` |
| help string | `l.section`/`l.flags`/`l.help` |
| test triples | `l.chk` |
| Makefile self-doc | `help` gawk |

## Names (HINT)
Shared scalar vocab (`n s v at lo/hi mu/sd`, plurals=lists) in
`../konfig/style_code.md`. Lua specifics:
- `i` = self (every method; ctors don't take self)
- `t` = generic table | `fn`/`ok` = cb/bool
- `num`/`sym`/`col`/`node`/`row` = domain instances

## Casing
- `Pascal` = class + ctor (`Sym`,`Num`,`Confuse`)
- `camel` = instance | `m` = own module exports
- `l` = `require"lib"` | `luamine` = `require"luamine"`

## Function signatures
- One-line `--` comment above (no blank between)
- Optional args marked by 2-space gap; locals after 4-space GAP
- Return type via `--> ...`

**Short**:
```lua
-- entropy in bits
function ent(t,    e,N) --> qty
```

**Long arg/local list**: wrap; return type on the sig's last line:
```lua
-- best (col,v) minimizing weighted y-spread over a split
function m.cutsBest(cols,rows,y,Sumr,
                    best,score,bins,tot,s) --> best|nil
```

**Type vocab**: `tbl`/`qty`/`bool`/`str`/`v`/`fn`/`nil` +
domain types. Unions: `a|b`.

## Class-as-API (Sym/Num/Confuse pattern)
```lua
local Sym = {}
m.Sym = Sym
function Sym.new(s,at)   return l.new(Sym, {...}) end
function Sym.add(i,v)    i.has[v] = ... end   -- :add
function Sym.mid(i)      return ... end       -- :mid
```
- ctor `.new` returns instance via `l.new(mt, t)`
- methods take `i` as first arg -> callable as `sym:add(v)`
- group by lifecycle: ctor -> update -> query
- exports grouped before `l.boot` (`m.Sym,m.Num,... = Sym,Num,...`)
  so they exist when egs run

## File skeleton
```lua
#!/usr/bin/env lua
-- conventions:
--   https://github.com/aiez/luamine#file-style-md
local help = [[
# one-line title
(c) 2026 Tim Menzies <timm@ieee.org> MIT license
## options
  -t  --train=...  train CSV
      --seed=1     RNG seed
      --foo=42     this file's knob
## egs
  --foo   foo demo
]]
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m = {}
local floor = math.floor             -- aliases
local l    = require"lib"            -- skip in lib.lua
local the  = l.the                   -- shared config

-- ## section ----
function m.foo(...) ... end

-- ## eg ----
local eg = {}
eg["--foo"] = function() ... return l.chk(...) end

l.boot(eg,b4,"FILE",help)            -- tail = 2 lines
return m
```

Order: `help` string -> `b4` snapshot -> `m` -> aliases -> require
-> `the=l.the` -> funcs -> egs -> `l.boot` -> return. (`lib.lua`
differs: it owns `local m,the={},{}` and sets `m.the=the`.)

**`help` string is SSOT for help + defaults.** `l.boot` parses
its `## options` section and seeds `the`. Each file declares
every knob its CLI accepts -- including shared (`--seed`, `-t`,
`-T`) which appear redundantly in multiple files; keep them in
sync (mechanical or LLM-driven).

**Domain funcs take config as args** where it matters (multi-level
or per-call override: `y`/`leaf`/`Sumr`). Deep single-consumer
defaults may read `the` at the leaf (`bins`/`p`: `x or the.x`).

## CLI / help
Protocol (SSOT help string; long flags + canonical `-t -T -h`;
`--name` action; option lines seed config) in
`../konfig/style_code.md`. Lua impl:
- `l.boot(eg,b4,name,help)` parses `## options`/`## egs` via
  `m.section`/`m.flags`. Help string sections: `# title`, `(c)`,
  `## options`, `## egs`.
- Shared config `the` lives in `lib` (`l.the`); each file does
  `local the = l.the`. Each `l.boot` merges its own `## options`
  defaults (last loader wins on overlap).
- Option line: `[ -x ]  --longkey[=default]  desc`. Unknown flag =
  `assert` "bad flag"; no single-letter collisions.
- `l.main` auto-intercepts `--all`, `--the`, `-h`/`--help` -- don't
  define these as egs.
- `l.help(name,h)` prints `# title`, `(c)`, OPTIONS, ACTIONS from h.
- `make check-headers` lints: `eg["--X"]` not in `## egs` = FAIL;
  `## egs --X` with no `eg["--X"]` = warn.

## Eg pattern (chk + pcall driver)
Each eg returns `(flag,msg)` via `l.chk`. Driver pcalls + tracks.

```lua
eg["--Sym"] = function(    sym)
  sym = Sym.new()
  for _,v in ipairs{"a","a","b","a","c"} do sym:add(v) end
  return l.chk({"mid",      sym:mid(),      "a"},
               {"spread>0", sym:spread()>0, true},
               {"bin id",   sym:bin("z"),   "z"}) end
```

- Each case: `{tag, got, want}` triple
- `l.chk` prints each `tag = got` then asserts `got==want`
- First-fail returns `(false, tag)`; pass returns `true`
- Print-only egs (`m.show(root, cols)`): end with `return true`
- Single-eg run: silent on pass, "FAIL ..." on fail
- `--all`: prints `-- name` per eg, summary + fail list

## Module convention
("Standalone + importable" rule in konfig.) This gist's split:
- `lib.lua` -- generic helpers (list/stats/csv/cli/o/Confuse).
  Self-contained.
- `luamine.lua` -- AI primitives (Num/Sym/Cols/dist*/tree/...).
  `require"lib"`.
- Apps (`ltree.lua`, ...) -- one task per file.
  `require"lib" + "luamine"`.

## CSV
Schema (Caps=`Num`, `X/-/+/!`, rows sorted by `disty`) in
`../konfig/style_code.md`. Lua: header parsed by `Cols.new`.

## Header file (gist landing)
Structure (comma-prefix sort, badges, man-page sections, TOC
anchors `#file-name-ext`) in `../konfig/style_gist.md`.

## Section markers
Two levels:
- `-- ## name ----` subsection (groups related funcs; LoB)
- `-- @@ name ----` **column break** for `make pdf`. Place at the
  start of each PDF column-group (multiple `-- ##` may share one
  column). Awk in pdf target inserts `\f` here; line itself stripped.

## Makefile
- Modeline `# vim: ts=2 sw=2 sts=2 et :` + `SHELL := /bin/bash`
- Self-doc: `target: ## desc` parsed by `help` (gawk)
- Defaults: `Var ?= val # for <rule>` -- `help` shows them in
  auto-generated **defaults** section. SSOT.
- Silent recipes via `@` prefix; `$$` for shell vars
- Tool guard: `$(call need,tool,target)`
- Multi-line shell blobs: `define X ... endef` + `export X`
- No temp files in `~`. Use `mktemp -d`+`trap "rm -rf $$D" EXIT`
- Pattern rules: `~/tmp/%.pdf : %.lua Makefile`
- Static-pattern (shared body, multi-target):
  `cv-c cv-r: cv-%: $(DATA)`
- ANSI color: `\033[36m...\033[0m`

## luacheck
Ignores live in Makefile `check` target (var `Ignore`).
No `.luacheckrc`, no per-file `-- luacheck: ignore`. SSOT.

## On "update"
Workflow (re-read -> audit -> print plan -> pause -> apply) in
`../konfig/style_code.md`. Re-read THIS file too (Lua specifics).

## Known fossils
- Per-func `--` comments missing in older code
- `-->` return annotations not retro-applied everywhere
