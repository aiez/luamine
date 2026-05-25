# Style + Contributing -- read fast, write compact

*Cheat sheet for parsing AND writing code in this gist.*

**Smoosh rule**: this doc itself follows the code style -- terse,
dense, no filler. When extending it, drop articles/redundancy,
favor fragments + tables, max info/line.

## Philosophy
- **COI** compose, not inherit
- **LoB** (Locality of Behavior) a type's methods + the funcs
  operating on it live together (wrapper next to its algorithm).
  Exception: cross-type families group by op -- all `.new`
  ctors, all `.add`/`adds` may cluster.
- **SSOT** config from one help str
- **BOB** funcs <=5 lines -- warn not mandatory
- **BAIL** one-line guards
- **KISS** one func, one job
- **R3** rule of three: don't wrap until 3rd use; 1-2 = inline
  (egs don't count as "real" uses)
- **DSL** when a pattern repeats, invent tiny notation + write
  ONE interpreter. Keep the notation as data (string/table);
  the engine stays small. See `## DSLs` below.
- **ZIP** max logic/screen, min whitespace
- **HINT** names = types
- **ASCII only** (no `->`, `x` etc -- break a2ps PDF)
- Indent 2, width <=65 everywhere; `local` all top funcs

## DSLs (notation + one parser)
Recurring shapes encoded as data, each read by one small engine:

| notation | example | parser |
|---|---|---|
| **CSV header** = schema | `Clndrs Lbs- Mpg+ klass!` (Caps=Num, `X/-/+/!`=skip/min/max/klass) | `Cols.new` |
| **per-file help string** = help+config | `local help=[[\n## options\n  --bins=10 desc\n## egs\n  --foo demo\n]]` | `l.section`/`l.flags`/`l.help` |
| **test cases** = triples | `{"mid", sym:mid(), "a"}` | `l.chk` |
| **Makefile self-doc** | `target: ## desc`, `Var ?= v # for X` | `help` gawk |

Spot the repetition -> minimal syntax -> single interpreter.
Adding a row/col/test/flag = new data, no new code.

## Names (HINT)
- `i` = self (every method; ctors don't take self)
- `n` = int/count/idx | `s`/`v` = str/scalar
- `t` = generic table | `fn`/`ok` = cb/bool
- `at` = col idx | `lo`/`hi` = bounds | `mu`/`sd` = stats
- `num`/`sym`/`col`/`node`/`row` = domain instances
- Plurals (`cols`,`rows`,`xs`=feats,`ys`=goals) = lists

## Casing
- `Pascal` = class + ctor (`Sym`,`Num`,`Confuse`)
- `camel` = instance | `m` = own module exports
- `l` = `require"lib"` | `lull` = `require"lull"`

## Function signatures
- One-line `--` comment above (no blank between)
- Locals declared in arg list after 4-space GAP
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
--   tiny.cc/lull#file-style-md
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
- Per-file `local help = [[...]]` string is the SSOT. Sections:
  `# title` (one line), `(c) ...` (one line), `## options` (flag
  decls), `## egs` (eg docs). `l.boot(eg,b4,name,help)` parses it
  via `m.section`/`m.flags`.
- One shared config: `the` lives in `lib` (`l.the`); each file
  does `local the = l.the`. Each file's `l.boot` merges its own
  `## options` defaults into `the` (last loader wins on overlap).
- Option line: `[ -x ]  --longkey[=default]  desc`. Lines with
  `=default` seed `the`; action lines (no `=`) don't.
- Flags are **long-only** (`--bins`) except canonical shorts
  `-t`(train), `-T`(test), `-h`(help). No first-char derivation;
  unknown flag = `assert` "bad flag". No single-letter collisions.
- Action: `--<name>` runs `eg["--<name>"]()`
- `l.main` auto-intercepts: `--all`, `--the`, `-h`/`--help`.
  Don't define these as egs.
- `l.help(name,h)` prints title (`# ...`), `(c)` line,
  OPTIONS (`## options`), ACTIONS (`## egs`) -- all from the
  caller's header `h`.
- `make check-headers` lints per-file: `eg["--X"]` defined but
  not in `## egs` = FAIL; `## egs --X` with no `eg["--X"]` = warn.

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
- `lib.lua` -- generic helpers (list/stats/csv/cli/o/Confuse).
  Self-contained.
- `lull.lua` -- AI primitives (Num/Sym/Cols/dist*/tree/...).
  `require"lib"`.
- Apps (`ltree.lua`, ...) -- one task per file.
  `require"lib" + "lull"`.

Each file standalone-runnable AND importable.

## CSV
Header row names cols. Caps first letter = `Num`, else `Sym`.
Suffix: `X`=skip, `-`=goal min, `+`=goal max, `!`=klass.
Rows sorted ascending by `disty` (lower = better).

```csv
Clndrs, Volume, HpX, Lbs-, Acc+, Mpg+
4,      90,     48,  1985, 21.5, 40
```

## Header file (gist landing)
Filename starts with `,` (comma, ASCII 44) so it sorts first.
Avoid `+` (vim cmd flag), `!` (shell history), `~` (ambiguous).
Contains: copyright HTML, hero image, badge row, recursive
subtitle, short URL, Files TOC.

TOC anchors: gist format `#file-<name>-<ext>` (lowercase,
dots/punct stripped).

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
1. Re-read this file
2. Audit every file in gist
3. **Print plan** of changes (file -> what)
4. **Pause for confirmation**
5. On approval: apply

## Known fossils
- Per-func `--` comments missing in older code
- `-->` return annotations not retro-applied everywhere
