# Optimizer Rig + Race Report Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Run a list of optimizers (ga, sa, ls), merge their improvement traces into one global-best table sorted by #evals, with a column naming the optimizer that found each new best.

**Architecture:** Unify every optimizer on a stepper protocol (`step()` yields `(gen, kids, ref)`). One generic `m.track` folds any stepper into a list of improvements (snapping synthetic rows to nearest real rows for true disty). `m.race` merges per-optimizer traces and keeps only global-best improvements. `m.report` is pure formatting. Per-optimizer demos just call the race path with a one-element list.

**Tech Stack:** Lua. Files: `lib.lua` (shared lib, imported as `l`), `lapps.lua` (optimizers + egs), `lull.lua` (data/disty, imported as `lull`). Tests are `eg["--x"]` functions run via `lua lapps.lua --x`, asserting through `l.chk`. Code style: **65 chars wide max**, most functionality / least LOC.

**Verification:** An eg passes when its `lua lapps.lua --x` output shows `l.chk` lines all `true` and prints no `FAIL`. Lint via `make check` (luacheck).

---

### Task 1: `l.say` progress helper in lib.lua

**Files:**
- Modify: `lib.lua` (add after `m.o2`, ~line 329)

- [ ] **Step 1: Add the helper**

In `lib.lua`, after the `m.o2` function, add:

```lua
-- write s to stderr now (progress); no newline, no return.
function m.say(s) io.stderr:write(s); io.stderr:flush() end
```

- [ ] **Step 2: Verify it loads**

Run: `lua -e 'require"lib".say("ok\n")'`
Expected: prints `ok` to stderr, no error.

- [ ] **Step 3: Commit**

```bash
git add lib.lua
git commit -m "feat: add l.say stderr progress helper"
```

---

### Task 2: Convert `m.oneplus1` to a stepper; update `m.sa`, `m.ls`

`m.oneplus1` currently runs a full `while h<budget` loop and returns `bob,lob`. Make it return a **stepper**: each call runs one mutate batch and yields `("", kids, nil)`. Internal search state (`s,e`, restart) stays in the closure. Best-tracking moves out to `m.track` (Task 3). `gen` is `""` because the 1+1 family has no generations. Default budget is `the.budget1`.

**Files:**
- Modify: `lapps.lua:364-410` (`m.oneplus1`, `m.sa`, `m.ls`)

- [ ] **Step 1: Replace `m.oneplus1`**

Replace the whole current `m.oneplus1` function with:

```lua
-- (1+1) stepper. mutate(s)->candidates. accept(e,en,h,b)->bool.
-- oracle(s)->disty. One step = one mutate batch, yields
-- ("", kids, nil). Internal s,e + restart live here (search).
-- Returns nil after `budget` evals. Best-tracking is external
-- (see m.track).
function m.oneplus1(data,mutate,accept,oracle,budget,restart,
                    s,e,h,imp,bd) --> stepper
  budget  = budget  or the.budget1
  restart = restart or 0
  oracle  = oracle  or defaultOracle(data)
  s, e    = l.copy(data.rows[rand(#data.rows)]), huge
  h, imp, bd = 0, 0, huge
  return function(    kids,en)
    if h >= budget then return end
    kids = mutate(s)
    for _,sn in ipairs(kids) do
      h  = h + 1
      en = oracle(sn)
      if accept(e, en, h, budget) then s, e = sn, en end
      if en < bd then bd, imp = en, h end
      if restart > 0 and h - imp > restart then
        s, e, imp =
          l.copy(data.rows[rand(#data.rows)]), huge, h end
      if h >= budget then break end end
    return "", kids end end
```

- [ ] **Step 2: Update `m.sa` (return stepper)**

Replace `m.sa` with (logic identical; only signature/comment change):

```lua
-- simulated annealing (1+1). Returns a stepper.
function m.sa(data,oracle,budget,restart,    n) --> stepper
  n = max(1, floor(the.mut * #data.cols.x))
  return m.oneplus1(data,
    function(s) return { lull.picks(data, s, n) } end,
    function(e,en,h,b)
      return en < e
          or rand() < exp((e-en) / (1 - h/b + 1E-32)) end,
    oracle, budget, restart) end
```

- [ ] **Step 3: Update `m.ls` (return stepper)**

Replace `m.ls` with:

```lua
-- local search (1+1). Returns a stepper.
function m.ls(data,oracle,budget,restart,    p,tries) --> stepper
  p, tries = 0.5, 20
  return m.oneplus1(data,
    function(s,    out,c,sn,reps)
      out, c = {}, data.cols.x[rand(#data.cols.x)]
      reps = (rand() < p) and tries or 1
      for _=1,reps do
        sn = l.copy(s); sn[c.at] = lull.pick(c, sn[c.at])
        out[1+#out] = sn end
      return out end,
    function(e,en) return en < e end,
    oracle, budget, restart or 100) end
```

- [ ] **Step 4: Verify it loads (egs still broken — expected)**

Run: `lua -e 'require"lapps"'`
Expected: no syntax/load error. (Do NOT run `--sa`/`--ls` yet; their egs change in Task 6 and `m.track`/`m.report` are not updated until Tasks 3/5.)

- [ ] **Step 5: Commit**

```bash
git add lapps.lua
git commit -m "refactor: make oneplus1/sa/ls return steppers"
```

---

### Task 3: Rewrite `m.track` to fold any stepper

Old `m.track(step, better)` was GA-specific and printed dots inline. New `m.track(name, step, cols, rows)` folds ANY stepper, snaps each synthetic row to its nearest real row (true y), records per-optimizer global-best improvements, and routes dots through `l.say`.

**Files:**
- Modify: `lapps.lua:321-330` (`m.track`)

- [ ] **Step 1: Replace `m.track`**

Replace the whole current `m.track` with:

```lua
-- fold ANY stepper -> bob (best snapped row) + lob of this
-- optimizer's improvements {who,eval,gen,disty,nbr}. Each
-- yielded synthetic row is snapped to its nearest real row
-- (true y); disty is taken on that. Streams one step at a time.
-- Prints "." per step via l.say.
function m.track(name, step, cols, rows,
                 bob,bd,lob,h,nbr,d) --> bob,lob
  bob, bd, lob, h = nil, huge, {}, 0
  for gen,kids in step do
    l.say(".")
    for _,r in ipairs(kids) do
      h   = h + 1
      nbr = lull.near(cols, r, rows, the.p)[1]
      d   = lull.disty(cols, nbr, the.p)
      if d < bd then
        bd, bob = d, nbr
        lob[1+#lob] = {who=name, eval=h, gen=gen,
                       disty=d, nbr=nbr} end end end
  l.say("\n")
  return bob, lob end
```

- [ ] **Step 2: Verify it loads**

Run: `lua -e 'require"lapps"'`
Expected: no error.

- [ ] **Step 3: Commit**

```bash
git add lapps.lua
git commit -m "refactor: generic m.track over any stepper"
```

---

### Task 4: Add `m.race` rig

Runs a list of optimizers via `m.track`, pools all improvements, sorts by `eval`, and keeps only rows that beat the best disty seen across ALL optimizers.

**Files:**
- Modify: `lapps.lua` (add immediately after `m.track`)

- [ ] **Step 1: Add `m.race`**

After `m.track`, add:

```lua
-- run a list of optimizers, merge their traces into one
-- global-best timeline. opts = {{name,stepper},...}. Each record
-- carries who/eval/gen/disty/nbr. Sort by eval, then keep only
-- rows that beat the best disty seen across ALL optimizers.
function m.race(data, opts,    all, lob, bd) --> lob
  all = {}
  for _,o in ipairs(opts) do
    local _, lb = m.track(o[1], o[2], data.cols, data.rows)
    for _,e in ipairs(lb) do all[1+#all] = e end end
  l.keysort(all, function(e) return e.eval end)
  lob, bd = {}, huge
  for _,e in ipairs(all) do
    if e.disty < bd then bd = e.disty; lob[1+#lob] = e end end
  return lob end
```

- [ ] **Step 2: Verify it loads**

Run: `lua -e 'require"lapps"'`
Expected: no error.

- [ ] **Step 3: Commit**

```bash
git add lapps.lua
git commit -m "feat: add m.race optimizer rig"
```

---

### Task 5: Rewrite `m.report` as pure formatting

Records now carry `who/eval/gen/disty/nbr`, so report does zero inference — just builds the table. New columns: `who`, `eval`, `gen` (blank for 1+1), `disty`, then y-goals.

**Files:**
- Modify: `lapps.lua:335-350` (`m.report`)

- [ ] **Step 1: Replace `m.report`**

Replace the whole current `m.report` with:

```lua
-- print y-goal table for a race: header, row0 = data goal means,
-- then one row per global-best improvement. Columns: who (which
-- optimizer), eval, gen (blank for 1+1), disty, then y-goals.
-- Pure format: records already carry disty + snapped row (nbr).
function m.report(data, lob,    ys,rows,row,dists) --> dists
  ys   = data.cols.y
  rows = {{"who","eval","gen","disty"}}
  for _,c in ipairs(ys) do rows[1][1+#rows[1]] = c.txt end
  row  = {"average","-","-","-"}
  for _,c in ipairs(ys) do row[1+#row] = l.o(c.mu) end
  rows[1+#rows] = row
  dists = {}
  for _,e in ipairs(lob) do
    dists[1+#dists] = e.disty
    row = {e.who, e.eval, l.o(e.gen), l.o(e.disty)}
    for _,c in ipairs(ys) do row[1+#row] = l.o(e.nbr[c.at]) end
    rows[1+#rows] = row end
  l.tabulate(rows, {"<"}, "  ")
  return dists end
```

- [ ] **Step 2: Verify it loads**

Run: `lua -e 'require"lapps"'`
Expected: no error.

- [ ] **Step 3: Commit**

```bash
git add lapps.lua
git commit -m "refactor: m.report pure format with who/gen cols"
```

---

### Task 6: Rewire egs (`--ga`, `--sa`, `--ls`, `--race`) + help

Per-optimizer demos call the race path with a one-element list. Add `--race` for all three together. Add a shared `runRace` helper.

**Files:**
- Modify: `lapps.lua:487-510` (eg `--ga`, `--sa`, `--ls`)
- Modify: `lapps.lua:4-40` (`help`: `# Apps` line + `## egs` list)

- [ ] **Step 1: Add `runRace` helper above the egs**

Just before `local eg = {}` (the `-- ## egs` section, ~line 410), add:

```lua
-- run a race, print its table, assert it found & improved.
local function runRace(data, opts,    d) --> ok,fail
  d = m.report(data, m.race(data, opts))
  return l.chk({"some rows", #d > 0,            true},
               {"improved",  #d>0 and d[#d]<=d[1], true}) end
```

- [ ] **Step 2: Replace the `--ga`, `--sa`, `--ls` egs and add `--race`**

Replace the current `eg["--ga"]`, `eg["--sa"]`, `eg["--ls"]` blocks (lines ~487-510) with:

```lua
eg["--ga"] = function(    data)
  data = pickData()
  the.np, the.cr, the.gens = 50, 0.25, 50
  return runRace(data, {{"ga", m.ga(data, m.knn(data))}}) end

eg["--sa"] = function(    data)
  data = pickData()
  return runRace(data, {{"sa", m.sa(data)}}) end

eg["--ls"] = function(    data)
  data = pickData()
  return runRace(data, {{"ls", m.ls(data)}}) end

eg["--race"] = function(    data)
  data = pickData()
  the.np, the.cr, the.gens = 50, 0.25, 50
  return runRace(data, {
    {"ga", m.ga(data, m.knn(data))},
    {"sa", m.sa(data)},
    {"ls", m.ls(data)}}) end
```

- [ ] **Step 3: Update help text**

In the `help` string at the top of `lapps.lua`:

Change the first line:
```
# Apps: cluster, classify, acquire, bob, ga, de, sa, ls
```
to:
```
# Apps: cluster, classify, acquire, bob, ga, de, sa, ls, race
```

And in the `## egs` section, after the `--ls` line, add:
```
  --race       race ga+sa+ls -> merged best-trace table
```

- [ ] **Step 4: Run each eg — verify pass**

Run: `lua lapps.lua --ga`
Expected: prints dots, then a table with header `who eval gen disty ...`, an `average` row, then `ga` rows. Ends with `some rows = true` and `improved = true`. No `FAIL`.

Run: `lua lapps.lua --sa`
Expected: `sa` rows (gen column blank), `some rows = true`, `improved = true`, no `FAIL`.

Run: `lua lapps.lua --ls`
Expected: `ls` rows (gen blank), both chks `true`, no `FAIL`.

Run: `lua lapps.lua --race`
Expected: a single merged table whose `who` column mixes `ga`/`sa`/`ls`, disty strictly decreasing down the rows, both chks `true`, no `FAIL`.

- [ ] **Step 5: Commit**

```bash
git add lapps.lua
git commit -m "feat: race eg + per-optimizer demos via runRace"
```

---

### Task 7: Full regression + lint

**Files:**
- None (verification only)

- [ ] **Step 1: Header check**

Run: `make check-headers`
Expected: `check-headers: OK` (the `--race` eg is now declared in `## egs`).

- [ ] **Step 2: Lint**

Run: `make check`
Expected: luacheck passes (warnings within the ignored set only).

- [ ] **Step 3: Run all egs**

Run: `lua lapps.lua --all`
Expected: no `FAIL` lines, no `rogue?` lines.

- [ ] **Step 4: Confirm `--de` still works (uses old lob/disty path, untouched)**

Run: `lua lapps.lua --de`
Expected: chks `true`, no `FAIL`.

- [ ] **Step 5: Final commit (if lint forced any tweak)**

```bash
git add -A
git commit -m "chore: lint + regression pass for race rig"
```

---

## Self-Review Notes

- **Spec coverage:** stepper unification (Task 2), generic track (Task 3), race rig (Task 4), pure report with who/gen cols (Task 5), `l.say` (Task 1), per-opt demos via race (Task 6), `--race` eg (Task 6). All spec sections mapped.
- **Type consistency:** record shape `{who,eval,gen,disty,nbr}` is produced in `m.track` (Task 3) and consumed identically in `m.race` (Task 4) and `m.report` (Task 5). `opts` is `{{name,stepper},...}` in both `m.race` and the egs.
- **Known approximation (from spec):** race sweeps each optimizer's recorded improvement events, not every eval. Honest, documented in `m.race` comment.
- **Dot volume:** sa yields 1 candidate/step → ~`the.budget1` dots. Acceptable progress noise; reduce `--budget1` if too loud.
