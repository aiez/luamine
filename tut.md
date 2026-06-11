<a name="contents"></a>
# tut.md — Ten Lectures on Data-Lite AI, at the REPL

(c) 2026 Tim Menzies <timm@ieee.org>, MIT license

A semester's tour of [lull](http://tiny.cc/lull): explainable
multi-objective AI in ~1,400 lines of Lua. 295 numbered REPL
prompts; everything here was executed against the real code
and the outputs shown are real. Each lecture mixes lab blocks
(numbered prompts, check questions) with theory sections
(where these ideas came from, and what the wider field does);
each lecture ends with exercises that reuse its prompts.

**Setup** (lecture 1 walks through this):

    git clone http://tiny.cc/lull lull
    git clone http://github.com/timm/moot ~/gits/moot
    cd lull && lua -i

Source files: [lib.lua](http://tiny.cc/lull#file-lib-lua) (helpers),
[lull.lua](http://tiny.cc/lull#file-lull-lua) (AI primitives),
[lapps.lua](http://tiny.cc/lull#file-lapps-lua) (applications).
Style notes: prompts are numbered `[1]>` ... `[295]>`; words
in SMALL CAPS like [ACQ](#glossary) are defined in the
[glossary](#glossary); new to Lua? start with the
[Lua 101 appendix](#appendix).

## Contents

| # | lecture | REPL | ideas |
|---|---------|------|-------|
| 1 | [Getting started](#l1) | 1-22 | SIMP, CONF, CSV, LIL, SEED |
| 2 | [Lists + incremental stats](#l2) | 23-45 | WEL, ENT, CLT |
| 3 | [Summaries: Num, Sym, Data](#l3) | 46-70 | NUM/SYM, POLY, NOIR |
| 4 | [Distance is all you need](#l4) | 71-95 | DIST, D2H, KNN, ZIT |
| 5 | [Naive Bayes + k-means](#l5) | 96-123 | NB, MEST, ACC, KM, XVAL |
| 6 | [Cuts, trees, interpretability, causality](#l6) | 124-146 | CUT, TREE, XPLN, INTERP, LADDER |
| 7 | [Projections, synthesis, anomalies](#l7) | 147-171 | FMAP, SYNTH, ANOM, MFID |
| 8 | [Mutation + (1+1) search](#l8) | 172-197 | MUT, SURR, SA, LS, MH |
| 9 | [Populations, racing, SBSE](#l9) | 198-220 | GA, DE, RACE, GP, PARETO, SBSE, APR |
| 10 | [Active learning + honest stats](#l10) | 221-249 | ACQ, BOB, EFF, TIER, BO, THOM |
|   | [Glossary](#glossary) | | all 47 acronyms |
|   | [Lua 101](#appendix) | 250-295 | just enough Lua, hands on |

---
<a name="l1"></a>
# Lecture 1: Getting Started

The only way to learn a new code base is to run it. This
lecture gets you to a working REPL with the lull code loaded,
shows you where all the configuration lives, and reads your
first data file. Everything else in this course builds on
these mechanics, so do not skip them. We are not trying to be
complete here; we want you running real code in the first ten
minutes.

You need three things: Lua 5.x, this repo, and the data repo.

    git clone http://tiny.cc/lull lull
    git clone http://github.com/timm/moot ~/gits/moot
    cd lull

## 1.0 The claim

Before any code, the bet this course makes. Software
engineering is mostly choice under competing goals: pick the
test order, the config, the release plan, the cloud layout —
maximizing some things (speed, coverage, mpg) while
minimizing others (cost, weight, risk). Three obstacles make
this hard: the spaces are huge (a 20-option config file has
more combinations than you will ever test); honest
evaluations are expensive (a build, a benchmark, an
engineer's afternoon); and humans systematically overlook
simple solutions while reaching for complex ones.

The hypothesis, tested all semester on real data: a few
dozen well-chosen evaluations, summarized by a few dozen
lines of code, get most of what exhaustive search would get.
You will see the thesis stated numerically in lecture 10
(`[234]`: win=100 after labeling ~34 rows of 398). If that
claim offends you — good. Every lecture hands you tools to
attack it.

Why these datasets? The MOOT collection (cloned below) holds
over a hundred multi-objective SE tables — config tuning,
effort estimation, process models — all in the same CSV
dialect you will meet at `[15]`. One format, one toolkit,
a hundred chances to falsify the hypothesis.

> **SIMP — simplicity first.** Benchmark the dumbest thing
> that could possibly work before believing anything fancier.
> Decades of SE model-building keep finding tiny models that
> match big ones; humans keep not noticing. Holte 1993 (1R);
> Fu & Menzies 2017; Rudin 2019.

**Check:** name one decision in your current project that is
secretly multi-objective search. What are its x columns and
its y columns?

## 1.1 Hello, REPL

Start Lua interactively from the lull directory and load the
three source files. By convention we bind them to one-letter
names: `l` for the generic library, `m` for the AI primitives,
`a` for the applications.

    lua -i

```
[1]> l = require"lib"
[2]> m = require"lull"
[3]> a = require"lapps"
[4]> print(_VERSION)
Lua 5.5
```

If `require"lib"` fails, you are not in the lull directory.
Fix that before reading on.

**Check:** what does `require` return? (Hint: each file ends
with `return m`.)

## 1.2 One table of settings

Every option in the system lives in one table, `l.the`. It is
built automatically by parsing each file's help text: any line
like `--seed=1` in the help string becomes a key in `the`.
Docs and defaults cannot drift apart, because the docs ARE the
defaults.

```
[5]> l.o(l.the)
{F=0.50, bins=2, budget1=1000, budget=512, cap=2048, check=4, cliffs=0.20, cr=0.90, dot=25, eps=0.35, few=128, gens=100, iter=10, k=1, ksconf=1.36, leaf=3, m=2, mut=0.80, np=20, p=2, repeats=20, seed=1, start=10, test=$MOOT/optimize/misc/auto93.csv, tour=5, train=$MOOT/optimize/misc/auto93.csv, wait=10}
[6]> l.the.train
$MOOT/optimize/misc/auto93.csv
[7]> l.the.seed
1
```

`l.o` is the pretty-printer; we will use it constantly. Note
that loading lull and lapps added their options (`bins`, `np`,
...) to the same table: one config, shared everywhere.

> **CONF — one config struct.** All knobs in one table, parsed
> from the help text, overridable from the command line
> (`lua lapps.lua --seed 42 ...`). No scattered constants, no
> separate config file to rot. See `l.boot` in lib.lua.

The same trick generalizes. The column-name protocol coming
at `[15]` is another little language: one header line is a
complete problem definition. So is pulling defaults from
help text. The SE pattern names for what you are looking
at: DRY ("don't repeat yourself" — one parsed source of
truth) versus WET ("write everything twice"); and the
refactoring rule of thumb — once is fine, twice can chill,
three times means extract.

> **LIL — little languages.** Encode policy in tiny
> declarative notations (a header row, a help string, a
> regex, a Makefile rule) parsed by small mechanisms. The
> spec separates from the machinery; behavior changes by
> editing a string. Bentley 1986.

**Check:** from the shell, what does
`lua lib.lua --the` print, and why?

## 1.3 Strings to things

CSV files give us strings. `l.thing` coerces a string to a
boolean, a number, or (failing those) leaves it as a string.
`l.o` renders any value compactly: lists in order, dictionary
keys sorted.

```
[8]> l.thing"42"
42
[9]> l.thing"true"
true
[10]> l.thing"hi"
hi
[11]> l.o{1,2,3}
{1, 2, 3}
[12]> l.o{name="v", age=10}
{age=10, name=v}
```

Two tiny functions, but they carry the whole I/O story: thing
on the way in, o on the way out.

**Check:** what is `l.thing"1.5"`? `l.thing""`?

## 1.4 Streaming a CSV

`l.csv(file)` returns an iterator: each call yields one row as
a list of coerced cells. `l.path` expands `~` and `$MOOT` (the
data repo root; set the `MOOT` env var to move it).

```
[13]> l.path"$MOOT/optimize/misc/auto93.csv"
/Users/timm/gits/moot/optimize/misc/auto93.csv
[14]> csv = l.csv(l.the.train)
[15]> l.o(csv())
{Clndrs, Volume, HpX, Model, origin, Lbs-, Acc+, Mpg+}
[16]> l.o(csv())
{8, 304, 193, 70, 1, 4732, 18.50, 10}
[17]> n = 0; for _ in l.csv(l.the.train) do n = n + 1 end
[18]> n
399
```

399 = one header plus 398 data rows. Note the iterator
streams: rows are processed one at a time, never all in
memory. That choice matters when, later, we insist all our
learners work incrementally.

> **CSV — self-describing header.** Column names carry the
> schema. First char upper-case = numeric, else symbolic.
> Suffix `+`/`-` = goal to maximize/minimize; `!` = class;
> `X` = ignore; cells with `?` are missing. `Lbs-` means
> "numeric, minimize". No separate schema file, ever.

**Check:** in the header at `[15]`, which columns are goals?
Which are ignored?

## 1.5 Seeds, or: science requires reproducibility

Much of this course uses random numbers (sampling, shuffling,
mutation). Runs are only debuggable and gradeable if they are
reproducible, so every script seeds its random number
generator from `the.seed`.

```
[19]> math.randomseed(l.the.seed);
[20]> math.random()
0.81558781554723059
[21]> math.randomseed(l.the.seed);
[22]> math.random()
0.81558781554723059
```

Same seed, same number. When an experiment "sometimes fails",
your first question is now: what was the seed?

> **SEED — seeded randomness.** Stochastic algorithms must be
> rerunnable: seed the generator, record the seed, vary it
> deliberately (and only deliberately). lull reseeds before
> every test action so each runs independent of the others.

**Check:** why does `lua lull.lua --all` reseed before every
test, rather than once at startup?

## Recap

REPL prompts covered: 1-22. You can now: load the system,
read and override its one config table ([CONF](#glossary)),
coerce and pretty-print values, stream a self-describing CSV
([CSV](#glossary)), and rerun any stochastic result exactly
([SEED](#glossary)).

**Exercises.**

1. Rerun `[15]`-`[16]` on a different file from
   `$MOOT/optimize/`. Which columns are goals?
2. From the shell: `lua lapps.lua --seed 7 --kpp`. Run it
   twice. Same output? Now drop the `--seed 7`. Explain.
3. Write a five-line REPL loop that counts the `?` cells in
   auto93.csv. (Hint: `[17]` plus an inner loop.)

[contents](#contents)

---

<a name="l2"></a>
# Lecture 2: Lists and Incremental Statistics

AI codes are mostly list-wrangling plus a little statistics.
This lecture covers both, in about thirty lines of library
code. The statistics half introduces the single most reused
function in the whole system: Welford's incremental update.
Master `[34]`-`[38]` and lectures 3 through 10 will feel easy.

Start your REPL as in `[1]`-`[3]`.

## 2.1 sort, map, copy

The list helpers are one-liners but they fix Lua's sharp
edges: `table.sort` returns nothing, so `l.sort` returns the
table; `l.copy` lets us sort without destroying the original.

    function m.sort(t,fn) table.sort(t,fn); return t end
    function m.map(t,fn,    u)
      u={}; for _,v in ipairs(t) do u[1+#u]=fn(v) end; return u end

```
[23]> t = {3,1,4,1,5}
[24]> l.o(l.sort(l.copy(t)))
{1, 1, 3, 4, 5}
[25]> l.o(t)
{3, 1, 4, 1, 5}
[26]> l.o(l.sort(l.copy(t), function(x,y) return x > y end))
{5, 4, 3, 1, 1}
[27]> l.o(l.map(t, function(x) return x * 10 end))
{30, 10, 40, 10, 50}
```

`[25]` shows `t` survived: copy first, then mutate. Functions
are values in Lua, so `[26]` passes the comparator inline.

**Check:** what breaks if you call `l.sort(t)` twice with two
different comparators, without copies?

## 2.2 keysort, slice, shuffle

`l.keysort(t, fn)` sorts by a derived key (decorate, sort,
undecorate). `l.slice` is Python's `t[lo:hi]` with negative
indexing. `l.shuffle` is the Fisher-Yates shuffle, in place.

```
[28]> rows = {{"bob",30}, {"alice",25}, {"carol",35}}
[29]> l.o(l.keysort(rows, l.nth(2))[1])
{alice, 25}
[30]> l.o(l.slice({10,20,30,40,50}, 2, 4))
{20, 30, 40}
[31]> l.o(l.slice({10,20,30,40,50}, -2))
{40, 50}
[32]> math.randomseed(l.the.seed);
[33]> l.o(l.shuffle{1,2,3,4,5,6})
{5, 3, 1, 4, 2, 6}
```

keysort is how this system does nearly everything: "rows
sorted by distance", "candidates sorted by score" are both
one keysort call. Note `[32]`: we reseed before the shuffle
so `[33]` is reproducible ([SEED](#glossary)).

**Check:** `keysort` calls `fn` once per item; naive
`sort(t, function(a,b) return fn(a)<fn(b) end)` calls it
O(n log n) times. When does that difference matter?

## 2.3 Running mean and sd: Welford

Here is the workhorse. Given a new value `v` and the state
`(n, mu, m2)`, Welford's rule updates the count, mean, and sum
of squared deviation in O(1), no stored list:

    function m.welford(v,n,mu,m2,w,    d)
      w = w or 1
      n=n+w; d=v-mu; mu=mu+w*d/n; return n,mu, m2+w*d*(v-mu) end

```
[34]> n, mu, m2 = 0, 0, 0
[35]> for _,x in ipairs{1,2,3,4,5} do n,mu,m2 = l.welford(x,n,mu,m2) end
[36]> mu
3.0
[37]> l.sd(n, m2)
1.5811388300841898
[38]> l.welfords{1,2,3,4,5}
3.0	1.5811388300841898
```

Standard deviation falls out as `(m2/(n-1))^0.5`. `welfords`
is the batch convenience wrapper; the incremental form is the
one the learners use.

> **WEL — Welford incremental moments.** Mean and sd updated
> per-arriving-value, constant space, no second pass, better
> numerical stability than the sum-of-squares shortcut. This
> is why every learner in this course can run on streams.
> Ref: Welford 1962; Knuth TAOCP v2.

**Check:** the textbook `sd = sqrt(E[x^2] - E[x]^2)` formula
can return negative numbers under floating point. Why can't
Welford's `m2`?

## 2.4 mode, entropy, rank

Symbols get counted in a dictionary `{key=count}`. Their
central tendency is the mode; their spread is entropy: the
number of bits needed to transmit the distribution.

```
[39]> l.mode{a=3, b=5, c=1}
b
[40]> l.ent{a=1, b=1, c=1, d=1}
2.0
[41]> l.ent{a=4}
0.0
[42]> sorted = {10,20,20,30,50}
[43]> l.bisect(sorted, 20)
3
[44]> l.bisect(sorted, 25)
3
[45]> l.bisect(sorted, 5)
0
```

`[40]`: four equally likely symbols need two bits. `[41]`: a
sure thing needs zero. `l.bisect` binary-searches a sorted
list, returning how many items are <= x — the building block
for the rank statistics in lecture 10.

> **ENT — entropy as spread.** For symbols, "variance" makes
> no sense; entropy `-sum(p log2 p)` plays the same role:
> zero when pure, maximal when uniform. Lecture 6 grows trees
> by cutting data to minimize it. Ref: Shannon 1948.

**Check:** which is "more spread": `{a=50,b=50}` or
`{a=98,b=1,c=1}`? Guess, then compute with `l.ent`.

## 2.5 Theory: why these statistics

Why do mean and sd summarize a Num? Because of the central
limit theorem: sums of many small independent effects drift
toward the normal (gaussian) distribution, the bell curve
fully described by exactly two numbers, mu and sd. That is
also why `l.irwinHall` works (`[35]`-ish, lecture 1 seeds):
the sum of three uniform randoms is already so close to
gaussian that we use it as a cheap normal generator — no
Box-Muller trigonometry required.

And why entropy, ranks, and (later, lecture 10) CDF gaps
instead of more gaussians? Because real SE data is routinely
skewed, multi-modal, and contaminated: effort datasets have
million-hour outliers; config landscapes have cliffs. The
gaussian summaries are cheap first sketches; whenever a
decision matters, this codebase switches to rank-based,
distribution-free machinery (bisect here; cliffs+ks in
lecture 10) that makes no shape assumptions at all.

> **CLT — central limit theorem.** Sums of independent
> effects tend gaussian, which is why (mu, sd) is a fair
> two-number sketch of well-behaved columns — and why
> Irwin-Hall(3) fakes a normal from three uniforms. When
> data stops being well-behaved, switch to ranks.

**Check:** `l.ent` and `l.sd` both measure "spread". Give
one concrete column where sd is the wrong choice and
entropy is the only option.

## Recap

REPL prompts covered: 23-45. Lists: sort/map/copy/keysort/
slice/shuffle. Numbers get mean and sd incrementally
([WEL](#glossary)); symbols get mode and entropy
([ENT](#glossary)); bisect ranks values in sorted lists.

**Exercises.**

1. Redo `[34]`-`[37]` over the `Lbs-` column of auto93.csv
   (column 6; reuse the csv loop from `[17]`).
2. Time `l.keysort` vs naive comparator-sort on 10,000 random
   rows where the key calls `math.exp` twice. (os.clock.)
3. Plot (by hand) `l.ent{a=k, b=100-k}` for k = 0,10,...,100.
   Where is the peak, and why?

[contents](#contents)

---

<a name="l3"></a>
# Lecture 3: Summaries — Num, Sym, Data

A learner does not need your data; it needs a summary of your
data. lull has exactly two summary types: `Num` for numbers,
`Sym` for symbols. Everything bigger — columns, tables, whole
models — is built by composing them. By the end of this
lecture, one line of code loads a 398-row CSV into a fully
summarized table.

## 3.1 Num

A `Num` watches a stream of numbers and maintains count `n`,
mean `mu`, and `m2` (for sd) via Welford ([WEL](#glossary)):

    function Num.add(i,v,w)
      if v=="?" or v==nil then return v end
      i.n,i.mu,i.m2 = l.welford(v, i.n, i.mu, i.m2, w)
      return v end

```
[46]> num = m.Num.new("Age")
[47]> for _,x in ipairs{20,30,40,50,60} do num:add(x) end
[48]> num:mid()
40.0
[49]> num:spread()
15.811388300841896
[50]> num:add("?")
?
```

`[50]`: missing values (`?`) pass straight through, ignored.
Every learner in this course inherits "don't know" handling
from this one line.

**Check:** after `[50]`, what is `num.n` — 5 or 6? Why does
that matter for the mean?

## 3.2 Sym

A `Sym` counts symbol frequencies in a hash. Its `mid` is the
mode; its `spread` is entropy ([ENT](#glossary)).

```
[51]> sym = m.Sym.new("color")
[52]> for _,x in ipairs{"red","red","blue","red"} do sym:add(x) end
[53]> l.o(sym.has)
{blue=1, red=3}
[54]> sym:mid()
red
```

Num and Sym answer the same three questions — `add(v)`,
`mid()`, `spread()` — with type-appropriate math. Same verbs,
different nouns.

**Check:** what is `sym:spread()` here? Compute by hand from
`{blue=1, red=3}`, then check in the REPL.

## 3.3 adds: one verb, any summary

`m.adds(src, it, fn)` folds anything — a list, or an iterator
like `l.csv` — into any summary. Default summary is a fresh
Num; `fn` extracts the value from each item.

```
[55]> m.adds({1,2,3,4,5}):mid()
3.0
[56]> m.adds({"a","a","b"}, m.Sym.new()):mid()
a
[57]> num2 = m.adds({{1,"a"},{2,"b"},{3,"c"}}, m.Num.new(), function(r) return r[1] end)
[58]> num2.mu
2.0
```

> **POLY — polymorphic add.** One `adds` loop serves Num, Sym,
> and (next block) whole Data tables, because they share the
> `add` protocol. New summary type? Write `new/add/mid/spread`
> and every existing pipeline accepts it. Liskov for poor
> people, in 7 lines.

**Check:** `m.adds(l.csv(file))` crashes. Why? (What does the
first csv row contain?)

## 3.4 Cols: the header is the schema

`Cols.new(names)` reads a header row and builds the right
summary per column, using the [CSV](#glossary) protocol from
lecture 1: leading capital = Num; `+`/`-`/`!` marks goals;
trailing `X` = ignore. Columns land in `all`, with the active
ones split into `x` (inputs) and `y` (goals).

```
[59]> cols = m.Cols.new{"Age","name","Mpg+","Lbs-","statusX"}
[60]> #cols.x
2
[61]> #cols.y
2
[62]> l.o(l.map(cols.y, function(c) return c.txt end))
{Mpg+, Lbs-}
[63]> cols.all[3].goal
1
[64]> cols.all[4].goal
0
```

`goal` records direction: 1 = maximize (`Mpg+`), 0 = minimize
(`Lbs-`). `statusX` was built but joined neither x nor y.

**Check:** which summary type did column `name` get, and from
which character in the protocol?

## 3.5 Data and clone

`Data` is rows plus their column summaries. Feed it the csv
iterator: first row builds Cols, every later row is stored and
summarized, one pass, constant extra memory.

    function Data.add(i,row)
      if not i.cols then i.cols = Cols.new(row)
      else i.cols:add(row); l.push(i.rows, row) end
      return row end

```
[65]> d = m.Data.new(l.csv(l.the.train))
[66]> #d.rows
398
[67]> l.o(d.cols:mid())
{5.46, 193.43, 104.47, 76.01, 1, 2970.42, 15.57, 23.84}
[68]> d2 = d:clone()
[69]> #d2.rows
0
[70]> l.o(d2.cols.names)
{Clndrs, Volume, HpX, Model, origin, Lbs-, Acc+, Mpg+}
```

`[67]` is the centroid: the mid of every column. `clone` gives
an empty table with the same schema — the trick that lets
lecture 5 build one sub-table per class, and lecture 7 build
one per cluster, all summarizing themselves as rows arrive.

> **NUM/SYM — incremental summaries everywhere.** The whole
> architecture is: streams update Nums and Syms; tables are
> just organized collections of them. Model update cost is
> O(columns) per row, so "relearn" is never a batch job.

**Check:** `d2 = d:clone(d.rows)` — predict `#d2.rows` and
`d2.cols:mid()`. Verify.

## 3.6 Theory: NOIR, and why two summaries suffice

Measurement theory (Stevens 1946) sorts every column you
will ever meet into four scales: Nominal (names; only == is
meaningful), Ordinal (ranks; < is meaningful, gaps are not),
Interval (gaps meaningful, no true zero: temperature in C),
Ratio (true zero: weight, time). The NOIR hierarchy decides
which math is legal: modes and entropy for nominal; medians
and ranks for ordinal; means and sds only from interval up.

lull's deliberate simplification: everything collapses to
Sym (nominal) or Num (interval/ratio), with ordinal data
treated as numeric when it is digits and nominal otherwise.
That is a modeling choice, not a law — and it is exactly the
kind of choice the [CSV](#glossary) header protocol makes
visible instead of burying in code.

One more design note. `Sym.add` and `Num.add` here only ever
ADD. A `sub` (forget one row) is a 6-line extension —
Welford runs backwards — and it buys incremental
cross-validation and sliding-window learning over streams.
The Python sibling of this codebase (ezr) has it; porting
`sub` is this lecture's hard exercise.

> **NOIR — know your scale.** Nominal, Ordinal, Interval,
> Ratio: each scale licenses some statistics and forbids
> others. Taking the mean of zip codes is not analysis.
> Stevens 1946.

**Check:** model-year (`Model`) in auto93 — which NOIR scale
is it really, and what does lull treat it as? What
information does that lose?

## Recap

REPL prompts covered: 46-70. Num and Sym summarize streams
([WEL](#glossary), [ENT](#glossary)); `adds` folds anything
into any summary ([POLY](#glossary)); Cols turns a header into
schema ([CSV](#glossary)); Data is rows + Cols, built in one
pass; clone copies structure without data.

**Exercises.**

1. Build a Num over `Acc+` (column 7) of auto93 two ways:
   with `m.adds` + csv, and with `m.Data.new` + reading
   `d.cols.all[7]`. Same mu?
2. Make `weird.csv` with header `{"Up+","downX","size"}`.
   Check which columns land in x and y.
3. `d:clone(l.slice(d.rows,1,50))` — how do the centroids
   `[67]` shift? Why?

[contents](#contents)

---

<a name="l4"></a>
# Lecture 4: Distance Is All You Need

An astonishing amount of AI is just "how far apart are these
two things?". This lecture builds distance for mixed numeric/
symbolic rows with missing values, then aims it in two
directions: row-to-row (clustering, nearest neighbor) and
row-to-heaven (multi-objective optimization). Lectures 5-10
are applications of these ~30 lines.

## 4.1 norm: putting columns on one scale

Raw columns have wild ranges (weight in thousands, mpg in
tens). Before mixing them in one distance, `Num.norm` squashes
a value to 0..1 with a sigmoid centered on the column's mean:

    function Num.norm(i,v)
      if v=="?" then return v end
      v = (v - i.mu) / (i:spread() + 1E-32)
      return 1 / (1 + exp(-1.7 * max(-3, min(3, v)))) end

```
[71]> d = m.Data.new(l.csv(l.the.train))
[72]> mpg = d.cols.all[8]
[73]> mpg:norm(10)
0.056161695829178689
[74]> mpg:norm(24)
0.507937020809722
[75]> mpg:norm(40)
0.964183055406073
```

Mean mpg is ~23.8 (`[67]`), so 24 lands near 0.5; 10 and 40
push to the tails. The 1.7 makes the sigmoid approximate a
gaussian CDF; the clamp at +-3 sd tames outliers.

**Check:** why normalize by mean and sd rather than min and
max? (What does one outlier do to each scheme?)

## 4.2 distx: distance between rows

`m.distx` is Minkowski distance (`the.p` = 2: Euclidean) over
the x columns only. Numbers are normed then differenced;
symbols differ 0-or-1; if both values are missing, assume the
worst (distance 1); if one is missing, assume the other end of
the scale.

```
[76]> r1 = d.rows[1]
[77]> r2 = d.rows[2]
[78]> l.o(r1)
{8, 304, 193, 70, 1, 4732, 18.50, 10}
[79]> l.o(r2)
{8, 360, 215, 70, 1, 4615, 14, 10}
[80]> m.distx(d.cols, r1, r1)
0.0
[81]> m.distx(d.cols, r1, r2)
0.039732519372580377
```

Two big 1970 American 8-cylinder cars: distance 0.04. Note
the dimensions used: `HpX` is ignored and the three goal
columns sit in y, so only Clndrs, Volume, Model, origin count.

> **DIST — one distance for messy data.** Minkowski over
> normed numerics + Hamming over symbolics + pessimistic
> missing-value rules = one metric that accepts any CSV.
> Aha's heterogeneous distance, 1991. Everything downstream
> (clustering, kNN, trees, anomaly) reuses it.

**Check:** prove from the code that distx is symmetric, then
verify with `m.distx(d.cols,r2,r1)`.

## 4.3 disty: distance to heaven

The same trick scores quality. Heaven is the row where every
goal is perfect: normed `Mpg+` = 1, normed `Lbs-` = 0. A row's
`disty` is its distance to that ideal (0 = best, ~1 = worst):

    function m.disty(cols,row,  p,    d,n)
      d,n,p = 0,0,p or the.p
      for _,c in ipairs(cols.y) do
        n,d = n+1, d + abs(c:norm(row[c.at]) - c.goal)^p end
      return (d/n)^(1/p) end

```
[82]> dy = function(r) return m.disty(d.cols, r) end
[83]> best = l.keysort(l.copy(d.rows), dy)[1]
[84]> l.o(best)
{4, 90, 48, 78, 2, 1985, 21.50, 40}
[85]> worst = l.keysort(l.copy(d.rows), dy, l.gt)[1]
[86]> l.o(worst)
{8, 455, 225, 73, 1, 4951, 11, 10}
[87]> dy(best)
0.074567827896622876
[88]> dy(worst)
0.956486240513437
```

The best car in auto93: light (1985 lbs), 40 mpg. The worst:
a 4951-lb 10-mpg monster. Nobody labeled these rows; the
header's `+`/`-` marks did all the work.

> **D2H — distance to heaven.** Collapse many goals into one
> number = distance to the ideal point. Cheap, smooth, and
> (unlike weighted sums) cares about balance: terrible on one
> goal can't hide behind great on another when p=2.

disty is one member of the aggregation-function family.
With `the.p=2` it is Euclidean distance to heaven; raise p
and large deviations dominate, until at p=infinity only the
WORST goal matters — that limit is the Chebyshev function
used by MOEA/D and by lull's Python sibling ezr. Same code,
one knob: how much may strength on one goal pay for
weakness on another?

**Check:** would `dy` change if `Acc+` were renamed `AccX`?
Where exactly in the code?

## 4.4 near: k nearest neighbors

Nearest neighbors = keysort rows by distance to a query. The
query itself (same table reference) is parked at the far end
so "nearest" never means "myself".

```
[89]> sorted = m.near(d.cols, r1, d.rows)
[90]> l.o(sorted[1])
{8, 304, 150, 70, 1, 3433, 12, 20}
[91]> l.o(sorted[2])
{8, 302, 140, 70, 1, 3449, 10.50, 20}
```

The closest car to r1 matches it on Volume=304, Clndrs=8,
Model=70, origin=1 — exact in nearly every x dimension.

> **KNN — instance-based learning.** No training step: the
> data is the model, queries are answered by their neighbors.
> Lecture 8 uses near() as a surrogate oracle; lecture 7 uses
> it for anomaly detection. Cover & Hart 1967.

**Check:** `m.near` cost is O(n) distances + a sort per query.
At what data size does that start to hurt? (Foreshadow:
lecture 7 fixes this with trees.)

## 4.5 dxdy views and Zitzler's better

`d:dxdy()` packages the distances into a view with `p` baked
in: `v.x(r1,r2)` for row-to-row, `v.y(r)` for row-to-heaven —
so downstream code never threads `p` around. Last, `m.better`
is an alternative to [D2H](#glossary): Zitzler's continuous
domination predicate, which compares two rows goal-by-goal,
summing exponential losses in both directions.

```
[92]> v = d:dxdy()
[93]> v.x(r1, r2)
0.039732519372580377
[94]> m.better(d, best, worst)
true
[95]> m.better(d, worst, best)
false
```

> **ZIT — continuous domination.** "a beats b" if swapping
> a for b loses less than swapping b for a, with losses
> exponentially weighted per goal. Smoother than boolean
> Pareto domination; gives a total order even on trade-offs.
> Zitzler & Kunzli 2004. Lecture 9's genetic algorithm
> selects parents with this.

**Check:** can `m.better(d,a,b)` and `m.better(d,b,a)` both
be false? Both true? Try a few row pairs.

## 4.6 Theory: normalization, three ways

`Num.norm`'s sigmoid (`[73]`-`[75]`) is one of three standard
moves, each with a failure mode:

    min-max    (v-lo)/(hi-lo)     one outlier crushes
                                  everything else into a
                                  corner of [0,1]
    z-score    (v-mu)/sd          unbounded; a distance built
                                  on it is dominated by its
                                  wildest column
    sigmoid    squash z through   bounded AND outlier-
               1/(1+e^-1.7z)      resistant; the 1.7 makes
                                  it track the gaussian CDF

So lull's norm is "z-score, then make it bounded": the worst
of a column's influence on `[81]`-style distances is capped,
no matter how broken one cell is. The +-3 clamp inside norm
is the same instinct one more time.

The missing-value rules in `m.distx` (`?` vs `?` = 1; `?` vs
v = assume the far end) are deliberately pessimistic: when
you do not know, assume the rows differ. The alternative —
assume similar — quietly glues unknown rows together and
poisons clustering. Pessimism degrades gracefully; optimism
fails silently.

**Check:** construct a 5-row column where min-max and
sigmoid normalization order two query rows DIFFERENTLY for
`[89]`-style nearest neighbor. (Hint: one huge outlier.)

## Recap

REPL prompts covered: 71-95. norm puts columns on one 0..1
scale; distx measures row-to-row over x cols
([DIST](#glossary)); disty measures row-to-ideal over y cols
([D2H](#glossary)); near sorts by distance
([KNN](#glossary)); better gives a goal-aware total order
([ZIT](#glossary)).

**Exercises.**

1. Find the two most similar cars in auto93 (min distx over
   all pairs — a double loop is fine at n=398).
2. Sort all rows by dy and print the top 5 and bottom 5 with
   `l.o`. Sanity-check them against your intuition.
3. For 50 random pairs, compare `dy(a) < dy(b)` with
   `m.better(d,a,b)`. How often do D2H and ZIT disagree?

[contents](#contents)

---

<a name="l5"></a>
# Lecture 5: Two Classics — Naive Bayes and k-means

Sixty lines of code buys two famous learners: a Naive Bayes
classifier (supervised: learn from labels) and k-means
clustering (unsupervised: find structure without labels).
Both are thin loops over the machinery you already know:
Num/Sym summaries and distance.

## 5.1 like: evidence from one column

Given a value, how likely is it under one column's summary?
Syms: frequency with m-estimate smoothing. Nums: gaussian
probability density at v.

    function m.like(col,v,prior,    sd,z)
      if not col.mu then
        return ((col.has[v] or 0) + the.k*prior)
               / (col.n + the.k) end
      sd = col:spread() + 1E-32; z = 2 * sd * sd
      return exp(-(v-col.mu)^2 / z) / sqrt(pi * z) end

```
[96]> d = m.Data.new(l.csv(l.the.train))
[97]> origin = d.cols.all[5]
[98]> m.like(origin, 1, 0.5)
0.62531328320802
[99]> m.like(origin, 3, 0.5)
0.19924812030075187
[100]> mpg = d.cols.all[8]
[101]> m.like(mpg, 24, 0.5)
0.047822334521731256
[102]> m.like(mpg, 80, 0.5)
6.8629444514890329e-12
```

`[98]`: most cars are American (origin 1). `[102]`: an 80-mpg
car is ten-billion-to-one against, under this data.

> **MEST — m-estimate smoothing.** Never let an unseen value
> zero out a whole product of probabilities: blend observed
> frequency with `k` imaginary prior-weighted samples
> (`the.k=1`, `the.m=2`). Cestnik 1990. The difference
> between a classifier and a divide-by-zero generator.

**Check:** with `the.k=0`, what is `m.like` of a never-seen
symbol? Why is that fatal in the next block?

## 5.2 likes: evidence from a whole row

Naive Bayes assumes columns are independent, so row
likelihood = product of column likelihoods x class prior.
Products of tiny numbers underflow; sums of logs do not:

    out = log(prior)
    ... out = out + log(m.like(c, row[c.at], prior))

We build one `clone` per class ([POLY](#glossary) at work),
then ask: which class makes this row least surprising?

```
[103]> dd = m.Data.new(l.csv(l.path"$MOOT/classify/diabetes.csv"))
[104]> #dd.rows
768
[105]> dd.cols.klass.txt
class!
[106]> h = {}
[107]> for _,r in ipairs(dd.rows) do k = r[dd.cols.klass.at]; h[k] = h[k] or dd:clone(); h[k]:add(r) end
[108]> m.likes(h.tested_positive, dd.rows[1], #dd.rows, 2)
-28.781348838488334
[109]> m.likes(h.tested_negative, dd.rows[1], #dd.rows, 2)
-29.490056111308817
[110]> dd.rows[1][dd.cols.klass.at]
tested_positive
```

Higher log-likelihood (less negative) wins: `[108]` beats
`[109]`, predicting tested_positive — and `[110]` confirms
that is the true label. One row, correctly classified.

> **NB — naive Bayes.** Assume feature independence (false,
> usually; harmless, usually), multiply per-column evidence,
> pick the max. Fast, incremental, shockingly competitive on
> small data. Domingos & Pazzani 1997 explain why being
> wrong about independence rarely hurts the argmax.

**Check:** why log-sum instead of multiplying probabilities?
What happens to 35 columns of soybean.csv without logs?

## 5.3 classify: test, then train

The incremental discipline: for each arriving row, predict
first, score the prediction, then learn the row. No
train/test split needed; every row is honest test data.

```
[111]> cf = a.classify(dd)
[112]> cf:show()
   tn    fn    fp    tp   acc  pred    pf    pd     n file     filename
  154    93   109   403    73    79    41    81   759 tested_negative 
  403   109    93   154    73    62    19    59   759 tested_positive 
[113]> s = cf:scores()[1]
[114]> l.o{klass=s.klass, acc=s.acc, pd=s.pd, pf=s.pf}
{acc=73.39, klass=tested_negative, pd=81.25, pf=41.44}
```

(One quirk: in `show`, the second-to-last column is the
class.) 73% accuracy on diabetes, no tuning, after a single
streaming pass.

> **ACC — score beyond accuracy.** Per class: recall pd
> (caught how many?), false alarm pf (cried wolf how often?),
> precision. Accuracy alone lies under class imbalance —
> here, "always say negative" scores 65% while catching no
> diabetes at all.

Three classic threats hide here, each countered by ritual.
OVERFITTING: a learner that memorizes training trivia aces
training data and flunks the future — so always score on
rows not yet learned (test-then-train does this by
construction). ORDER EFFECTS: if a hospital dump lists all
women before all men, an incremental learner is an expert
on half the problem — so shuffle first, reproducibly
([SEED](#glossary)). LEARNER VARIABILITY: n shuffles give n
models — so repeat and report distributions (lecture 10).
The standard packaging is m-by-n cross-validation: m
shuffles, n bins, train on n-1, test on the holdout. For
streaming data: train on the past, test on the next window,
slide forward (temporal validation).

> **XVAL — cross-validation ritual.** Shuffle (kills order
> effects), hold out test bins (catches overfitting),
> repeat m times (exposes variability). m=n=5 gives 25
> train/test pairs — distribution enough for lecture 10's
> statistics.

**Check:** which class is harder to catch (lower pd)? Is the
prior `(#rows+m)/(total+m*nKlasses)` part of the reason?

## 5.4 kmeans

Unsupervised now: pick k random rows as centroids, assign
every row to its nearest centroid ([DIST](#glossary)), make
each cluster's new centroid its column mids, repeat.

```
[115]> math.randomseed(l.the.seed);
[116]> clusters, errs = a.kmeans(d, 5, 4)
[117]> #clusters
5
[118]> l.o(errs)
{0.26, 0.14, 0.13, 0.13}
[119]> l.o(clusters[1].cols:mid())
{7.38, 317.21, 146.05, 72.25, 1, 3877.43, 13.57, 15.20}
```

`[118]`: mean intra-cluster distance falls each iteration,
then plateaus — four iterations did almost all the work.
`[119]`: cluster 1 found the heavy American gas-guzzlers,
without ever seeing a label. Each cluster is a `Data` clone:
its centroid is just `cols:mid()` ([POLY](#glossary) again).

> **KM — k-means.** Iterative centroid refinement; cost
> O(n*k) per pass; finds local optima of within-cluster
> variance. MacQueen 1967. The default first move on any
> unlabeled data.

**Check:** why must the errs sequence (`[118]`) be
non-increasing? When could it stall above zero?

## 5.5 kmeans++ seeding

Random initial centroids can land adjacent, wasting clusters.
kmeans++ picks seeds far apart: each new centroid is sampled
with probability proportional to squared distance from the
nearest existing one.

```
[120]> math.randomseed(l.the.seed);
[121]> cents = a.kpp(d, 5, 64)
[122]> #cents
5
[123]> l.o(cents[1])
{6, 199, 90, 70, 1, 2648, 15, 20}
```

`a.kpp` samples candidates from `the.few` random rows per
step, so seeding stays cheap even on big tables. Feed these
to kmeans: `a.kmeans(d, 5, 4, cents)`.

**Check:** in `a.kpp`, why weight by d^2 rather than d?
(What does squaring do to the preference for far points?)

## 5.6 Naive Bayes by hand

The REPL hides the arithmetic; do it once on paper. The
classic 14-row play-golf table: 9 yes, 5 no. Classify
`outlook=sunny, windy=true`:

    priors      P(yes)=9/14=.64        P(no)=5/14=.36
    sunny       P(sunny|yes)=2/9=.22   P(sunny|no)=3/5=.60
    windy       P(windy|yes)=3/9=.33   P(windy|no)=3/5=.60
    product     .64*.22*.33 = .047     .36*.60*.60 = .129

"no" wins, 0.129 to 0.047. Two things to notice. First,
these are NOT probabilities of anything (they don't sum to
1, and independence is false); they are RANKING scores, and
ranking is all classification needs. Second: had sunny
never occurred with yes, that zero would erase every other
piece of yes-evidence in the product — which is exactly why
`[98]`'s m-estimate ([MEST](#glossary)) and `[108]`'s log
space exist.

A warning for SE data: with skewed classes, report
per-class pd and pf (`[112]`), never just accuracy or
precision. Precision = tp/(tp+fp) swings wildly when the
target class is rare — at 1% prevalence, even a good
detector's precision can sit under 30% while pd is fine.
Chasing precision on rare-event SE data (defect prediction,
incident triage) is how teams talk themselves out of
working detectors. (Menzies et al., "Problems with
Precision", IEEE TSE 2007.)

**Check:** redo the arithmetic above with Laplace k=1
smoothing (add 1 to every count, adjust denominators).
Which class wins now?

## 5.7 Experiment design: does kmeans++ help?

`[118]` showed one run. One run proves nothing for any
seeded algorithm ([SEED](#glossary)). The honest protocol,
runnable tonight:

    for seed in 1..20:
      reseed; kmeans(d, 8, 10)        -> final err
      reseed; kmeans(d, 8, 10, kpp())  -> final err
    compare the two 20-number distributions

Random seeding's distribution is WIDE (sometimes lucky,
sometimes two centroids land adjacent and waste a cluster);
kpp's is tight. Whether the MEANS differ is a lecture-10
question (`l.same`, [EFF](#glossary)) — the protocol here,
distributions-not-anecdotes, is the result that generalizes.

Also worth knowing: clusters are models. Label each cluster
with its majority class and you have a classifier; predict
with each cluster's y-centroid and you have a regressor
(nearest-cluster lookup, `[119]`). Unsupervised structure +
a handful of labels = lecture 10's whole agenda, previewed.

**Check:** why must the comparison above reseed BOTH
variants identically per trial, rather than using seeds
1..20 for kmeans and 21..40 for kmeans++?

## Recap

REPL prompts covered: 96-123. like scores one value
([MEST](#glossary)); likes log-sums a row's evidence;
classify is test-then-train NB ([NB](#glossary)) scored
honestly ([ACC](#glossary)); kmeans/kpp cluster unlabeled
data with the lecture-4 distance ([KM](#glossary)).

**Exercises.**

1. Run `a.classify` on `$MOOT/classify/soybean.csv` (35
   columns, 19 classes). Report acc and the worst-pd class.
2. Vary `the.k` and `the.m` (0, 1, 2, 8) on diabetes. Plot
   accuracy. Where does smoothing stop mattering?
3. Re-run `[115]`-`[118]` with k=2 and k=20. How do the
   final errs compare, and why is "lower err" not the same
   as "better k"?

[contents](#contents)

---

<a name="l6"></a>
# Lecture 6: Explanation — Cuts and Trees

Lecture 4 scored rows; this lecture explains the scores. We
discretize columns into candidate splits ("cuts"), pick the
cut that best separates good from bad, and recurse: a
decision tree. The payoff at `[140]` is a 13-line summary of
398 cars that you can read aloud to a manager.

## 6.1 cuts: candidate splits

A `Cut` is one test: `op(row[at], val)`. Num columns emit
`bins-1` percentile-spaced `<=` cuts; Sym columns emit one
`==` cut per seen value.

```
[124]> d = m.Data.new(l.csv(l.the.train))
[125]> clndrs = d.cols.x[1]
[126]> cuts = clndrs:cuts(d.rows)
[127]> #cuts
1
[128]> l.o{txt=cuts[1].txt, val=cuts[1].val, yes=cuts[1].yes, no=cuts[1].no}
{no=>, txt=Clndrs, val=4, yes=<=}
[129]> #d.cols.x[4]:cuts(d.rows)
3
```

`the.bins=2`, so each Num offers a single median cut:
"Clndrs <= 4". The Sym column origin offers three one-vs-rest
cuts (origins 1, 2, 3).

> **CUT — discretization.** Replace continuous ranges with a
> few crisp tests. Costs precision, buys readability, speed,
> and resistance to noise. Percentile spacing (not equal
> width) keeps each candidate split populated.

**Check:** set `l.the.bins = 8` and rerun `[126]`-`[127]`.
How many cuts now, and at what values?

## 6.2 apply and score a cut

`apply` partitions rows (missing values fall on the side of
the column's mid). `score` is the size-weighted spread of the
two sides' y-summaries — i.e., "after this split, how
uncertain is the goal, on average?". Lower is better.

```
[130]> y = function(r) return m.disty(d.cols, r) end
[131]> ls, rs = cuts[1]:apply(d.rows, y, m.Num.new)
[132]> #ls, #rs
208	190
[133]> cuts[1]:score(d.rows, y, m.Num.new)
0.14690843447382176
```

Note the design: y is any function of a row, and the summary
type is pluggable — `m.Num.new` here (regression on
[D2H](#glossary)), `m.Sym.new` for classification, where
"spread" becomes entropy ([ENT](#glossary)).

**Check:** in `Cut.score`, why return `huge` when one side is
empty?

## 6.3 bestCut: the greedy choice

Try every cut of every x column; keep the minimizer.

```
[134]> best = m.bestCut(d.cols, d.rows, y, m.Num.new)
[135]> l.o{txt=best.txt, val=best.val}
{txt=Clndrs, val=4}
[136]> best:score(d.rows, y, m.Num.new)
0.14690843447382176
```

For predicting car quality, cylinder count beats volume,
model year, and origin. Greedy: we commit to this split and
never look back.

**Check:** how many (column, cut) pairs did `[134]` examine?
Count from `[127]`, `[129]`, and the number of x columns.

## 6.4 tree and show

Recurse bestCut on each half; stop when a side gets small.
`show` prints the result with per-node goal means, the n at
each node, and `+`/`-` tags on the best and worst leaves.

```
[137]> math.randomseed(l.the.seed);
[138]> tree = d:tree(nil, nil, 30)
[139]> l.o{txt=tree.txt, val=tree.val}
{txt=Clndrs, val=4}
[140]> m.show(tree, d.cols)
     n     Lbs-   Acc+   Mpg+  disty  tree              
   398  2970.42  15.57  23.84   0.53  .                 
   208  2309.87  16.54  29.33   0.35  Clndrs <= 4       
   107  2055.87  16.92  32.06   0.28  |  Volume <= 105  
+   56  1989.54  17.11  33.21   0.26  |  |  Volume <= 91
    51  2128.71  16.72  30.78   0.30  |  |  Volume > 91 
   101  2578.95  16.13  26.44   0.43  |  Volume > 105   
    45  2630.64  16.53     30   0.38  |  |  Model > 78  
    56  2537.41  15.80  23.57   0.48  |  |  Model <= 78 
   190  3693.56  14.51  17.84   0.72  Clndrs > 4        
   103  3281.84  16.09  20.58   0.61  |  Volume <= 302  
    87  4181.00  12.63  14.60   0.85  |  Volume > 302   
    32  4134.28  13.72  17.81   0.80  |  |  Model > 73  
    55  4208.18  12.00  12.73   0.88  |  |  Model <= 73 
```

Read it like a story: small engines (top half) are lighter
and thriftier (disty 0.35); among them, tiny volumes (<= 91)
are best of all (`+`, disty 0.26). Big old engines
(Clndrs > 4, Volume > 302, Model <= 73) are worst (disty
0.88). Each branch is an if-then rule a human can audit.

> **TREE — greedy recursive partitioning.** CART/C4.5 family:
> repeatedly split on the test that most purifies the goal;
> stop at small leaves. Quinlan 1986. Accuracy is decent;
> the structure itself is the product.

> **XPLN — explanation as model.** When models guide human
> decisions, a 13-line auditable summary often beats an
> opaque scorer that is 2% more accurate. Trees, cuts, and
> tiny rules are the price of admission for trust, debugging,
> and (increasingly) regulation.

**Check:** rerun `[138]` with leaf=10. How many rows does
`show` print? At what leaf size does the tree stop being
something you would read aloud?

## 6.5 relevant and leafStats

To use a tree on a new row, walk it: at each node apply the
cut, descend yes/no, return the leaf's rows.

```
[141]> leaf = m.relevant(tree, d.rows[1])
[142]> #leaf
55
[143]> m.adds(leaf, m.Num.new(), y).mu
0.88324782666756152
[144]> m.adds(d.rows, m.Num.new(), y).mu
0.52887164019089661
[145]> ls = m.leafStats(tree)
[146]> ls.n
7
```

Row 1 (our 4732-lb 10-mpg friend from `[78]`) lands in the
`-` leaf: mean disty 0.88 vs the global 0.53. The tree has
opinions about your car. `leafStats` folds any per-leaf
function into a Num — default: leaf sizes, over the 7 leaves.

**Check:** `m.relevant` imputes missing values with
`node.mid`. Trace what happens to a row with Clndrs = "?".

## 6.6 Interpretable, not explainable

Two words that sound alike and aren't. An EXPLAINABLE
system is a black box plus a second model that rationalizes
it after the fact; an INTERPRETABLE system is transparent
all the way down — `[140]` IS the model, not a story about
one. Rudin's argument (2019): post-hoc explanations of
black boxes are unfaithful by construction (if they matched
the box exactly, they'd be the box), so for high-stakes
decisions, build interpretable models instead. The folklore
"accuracy needs opacity" keeps failing empirically:
Gigerenzer (2008) showed fast-and-frugal heuristics —
trees three questions deep — matching regression in
medicine and finance; Holte (1993) showed 1-level rules
within a few points of full decision trees on most UCI
data.

Honesty about the other side: what `[140]` can't do. It
won't extrapolate outside the data; near-tied cuts make
trees unstable under reshuffling (rerun `[138]` after a
shuffle and watch branches swap); and each leaf is a flat
average, blind to trends within it. Interpretability is a
contract about what you can SEE, not a guarantee you'll
like what you see.

> **INTERP — interpretable beats explained.** For decisions
> that need auditing, prefer models readable in the original
> (trees, rules, scoring sheets) over post-hoc stories about
> black boxes. The accuracy cost is usually small; measure
> it before assuming it. Rudin 2019; Gigerenzer 2008.

**Check:** find a published "explanation" of an ML system
you use (a saliency map, a chat rationale). What would it
take to check that the explanation is faithful?

## 6.7 The causal ladder

Pearl's ladder has three rungs: SEEING (association — rows
where Volume<=105 also show high mpg), DOING (intervention —
if we BUILD smaller engines, will mpg rise?), IMAGINING
(counterfactual — would THIS car have scored better with a
smaller engine?). Everything in this course so far —
`[140]` included — lives on rung one. The tree's branches
read like causes, and that reading is unearned: maybe small
volume causes high mpg, or maybe both follow from a design
brief ("economy car") we never measured.

Why care, in SE? Because configuration tuning, process
change, and refactoring decisions are all rung-two
questions asked of rung-one data. The honest moves: treat
the tree as a hypothesis generator; test its best branch
with an actual intervention (lecture 10's `acquire` is
exactly that — spend a label to CHECK, don't just trust);
and prefer data where someone varied x on purpose
(experiments) over data where x varied on its own (logs).

> **LADDER — association is rung one.** See / do / imagine
> are different questions with different data requirements;
> models built from observation answer only the first.
> Climbing costs interventions — budget for them. Pearl
> 2018.

**Check:** in auto93, propose one branch of `[140]` that is
probably causal and one that is probably confounded. What
extra column would settle it?

## Recap

REPL prompts covered: 124-146. Columns emit candidate cuts
([CUT](#glossary)); cuts are scored by post-split y-spread;
bestCut is the greedy minimizer; recursion gives a readable
tree ([TREE](#glossary), [XPLN](#glossary)); relevant routes
new rows to leaves; leafStats summarizes the leaves.

**Exercises.**

1. Build the tree with `m.Sym.new` as the summarizer over
   diabetes.csv, y = the class column. Print it. (This is a
   classification tree.)
2. For every row, compare its leaf's mean disty (`[143]`
   style) with its true dy. How correlated are they?
3. `the.bins=2` forces binary median cuts. Try 4 and 8:
   measure tree size and root score. Where is the
   readability/accuracy sweet spot?

[contents](#contents)

---

<a name="l7"></a>
# Lecture 7: Scale-Up — Random Projections, Synthesis, Anomalies

Lecture 6's tree consulted the y goals at every split:
supervised, and O(columns x rows x cuts) per level. This
lecture builds trees that never look at y, in near-linear
time — then spends the savings on two applications: making
fake data, and catching weird data.

## 7.1 poles: two far points, fast

Finding the two most distant rows exactly costs O(n^2)
distances. The fastmap trick: pick any row, find something
far from it, then something far from THAT. Two passes, O(n).

```
[147]> d = m.Data.new(l.csv(l.the.train))
[148]> math.randomseed(l.the.seed);
[149]> v = d:dxdy()
[150]> p1, p2 = m.poles(v, d.rows)
[151]> l.o(p1)
{4, 119, 92, 80, 3, 2434, 15, 40}
[152]> l.o(p2)
{8, 318, 150, 72, 1, 4077, 14, 10}
[153]> v.x(p1, p2)
0.79067588824292734
```

A 1980 Japanese economy car versus a 1972 American 8-cylinder:
distance 0.79 of a possible 1. (`poles` uses the 90th
percentile of distance, not the max, to dodge outliers.)

**Check:** in `m.poles`, why take `[1 + floor(0.9 * #rows)]`
instead of the very farthest row?

## 7.2 ftree: clustering as a fast tree

`ftree` recursively splits rows by which pole they are nearer
to: project each row onto the p1-p2 axis (`d(r,p1)-d(r,p2)`),
then find the single cut that best separates low projections
from high. The y columns are never consulted — yet look at
the disty column it never saw:

```
[154]> math.randomseed(l.the.seed);
[155]> ft = d:ftree(80, nil, #d.rows)
[156]> l.o{txt=ft.txt, val=ft.val}
{txt=Volume, val=146}
[157]> m.show(ft, d.cols)
     n     Lbs-   Acc+   Mpg+  disty  tree            
   398  3019.29  15.59  23.52   0.54  .               
+  200  2304.03  16.60  29.15   0.35  Volume <= 146   
   198  3741.78  14.57  17.83   0.72  Volume > 146    
   100  3283.50  16.48  21.00   0.59  |  Volume <= 302
-   98  4209.41  12.63  14.59   0.86  |  Volume > 302 
[158]> m.leafStats(ft).n
3
```

Unsupervised structure recovered the supervised story of
lecture 6: small engines good (0.35), huge engines bad
(0.86). When labels are expensive (lecture 10), this is how
we will decide WHICH rows are worth labeling.

> **FMAP — random projections / fastmap.** Distance to two
> far poles is a cheap 1-D embedding of structure; recursing
> on it gives O(n log n) clustering. Faloutsos & Lin 1995;
> kin to Johnson-Lindenstrauss and random-projection LSH.

**Check:** `ftree` sampled `cap` rows with replacement. What
goes wrong (subtly) in `[157]`'s counts if cap >> #rows?

## 7.3 sample: synthetic rows

To make a plausible fake row: pick a leaf of the ftree (a
coherent region), grab three of its rows a,b,c, and blend
them with differential evolution's formula `a + F*(b-c)`,
dimension by dimension.

```
[159]> math.randomseed(l.the.seed);
[160]> synth = a.sample(d, 50)
[161]> #synth
50
[162]> l.o(synth[1])
{4, 97, 71, 76, 2, 1825, 12.20, 30}
[163]> l.o(synth[2])
{5, 164.50, 105, 80, 1, 2800, 14.40, 30}
```

`[163]` is a 5-cylinder car that never existed, but its
weight, volume and mpg are mutually consistent — because all
three came from near-neighbors in one leaf.

> **SYNTH — model-based data synthesis.** Generate by
> recombining within local structure, not by sampling
> columns independently (which makes 4000-lb 40-mpg
> chimeras). Used for augmentation, privacy-preserving
> sharing, and stress-testing.

**Check:** y columns of synth rows are copied from parent
`a`, not blended. Find the line in `m.extrapolate`'s caller
(`a.sample`) that makes this true, and say why it matters.

## 7.4 Anomaly detection

Reverse the question: how UNLIKE the training data is this
row? Score = distance to the row's nearest neighbor within
its ftree leaf, calibrated against the same score computed
for every training row. Output is a CDF position: ~0.5 =
typical, tails = strange.

```
[164]> math.randomseed(l.the.seed);
[165]> det = a.anomalyDetector(d)
[166]> det(d.rows[1])
0.349454323010633
[167]> fake = l.copy(d.rows[1])
[168]> for _,c in ipairs(d.cols.x) do if c.mu then fake[c.at] = 1E6 end end
[169]> det(fake)
0.974577509733156
[170]> bad = 0; for _,r in ipairs(synth) do c = det(r); if c < 0.1 or c > 0.9 then bad = bad + 1 end end
[171]> bad
5
```

`[166]`: a real row sits in the body. (Why 0.35 and not 0.5?
auto93's x-space is coarse — many cars share exact Clndrs/
Volume/Model/origin values, so the typical nearest-neighbor
distance is 0.) `[169]`: the million-pound car is past the
97th percentile. `[170]`-`[171]`: only 5 of 50 synthetic rows
land in a tail — synthesis mostly stays on the data manifold.

> **ANOM — anomaly = far from neighbors.** Score novelty by
> local distance, calibrate on training data, alarm on the
> tails. Same machinery as kNN + ftree; no labels needed.
> Kin to LOF (Breunig 2000) and isolation forests.

**Check:** `det` uses `the.p` and norm's +-3 sd clamp. Which
of the two keeps `[169]` from being even closer to 1.0?

## 7.5 Theory: spend evaluations like a search committee

This lecture's `cap` (sample before building) is one
instance of a general principle: don't spend equal effort
on all candidates. The hyperparameter-tuning literature
made it famous. SUCCESSIVE HALVING: give n candidates a
tiny budget each, keep the best half, double their budget,
repeat — most contenders die cheap, champions get the full
treatment. HYPERBAND runs several halving brackets at
different aggressiveness so no single "how fast to kill"
guess is fatal. ASHA does it asynchronously across workers,
promoting on the fly.

The shared bet is the [SIMP](#glossary) bet: bad candidates
reveal themselves early, so deep evaluation of everything
is mostly waste. ftree's cap, acquire's tiny label budget
(lecture 10), and Hyperband's brackets are one idea at
three scales: triage first, examine later.

> **MFID — multi-fidelity triage.** Evaluate cheaply and
> shallowly everywhere; spend real budget only on
> survivors. Successive halving (Karnin 2013), Hyperband
> (Li 2018), ASHA (Li 2020).

**Check:** successive halving can kill a slow-starting
eventual winner. Which of its parameters controls that
risk, and what does raising it cost?

## Recap

REPL prompts covered: 147-171. poles finds far rows in O(n)
([FMAP](#glossary)); ftree clusters by pole-projection,
recovering goal structure without goals; sample blends
leaf-local rows into plausible fakes ([SYNTH](#glossary));
anomalyDetector calibrates leaf-local NN distance into a CDF
alarm ([ANOM](#glossary)).

**Exercises.**

1. Run `[154]`-`[157]` five times without reseeding. How
   stable are the root cut and the leaf distys?
2. Generate 500 synth rows; run `a.classify`-style NB with
   classes {real, synth}. If NB can't tell them apart,
   what does that say about the generator?
3. Hand-craft three "subtle" anomalies (one wrong unit, one
   impossible combo, one merely rare). Which does `det`
   catch? At what CDF?

[contents](#contents)

---

<a name="l8"></a>
# Lecture 8: Search I — Mutation and (1+1) Optimizers

Optimization, finally. We have a scorer ([D2H](#glossary))
and a space of car-like rows; now we search that space for
rows better than any we were given. This lecture: how to
mutate a candidate, how to score candidates we invented (and
hence have no true y for), and the simplest searchers that
work — one parent, one kid, repeat.

## 8.1 pick and picks: mutating rows

`m.pick(col, v)` samples a new value for one column: Syms by
observed frequency; Nums by a gaussian step around v, clamped
to mu +- 3 sd. `m.picks(data, row, n)` copies a row and
mutates n random x columns.

```
[172]> d = m.Data.new(l.csv(l.the.train))
[173]> math.randomseed(l.the.seed);
[174]> clndrs = d.cols.x[1]
[175]> m.pick(clndrs, 4)
5.2979932869912
[176]> row = l.copy(d.rows[1])
[177]> mut = m.picks(d, row, 2)
[178]> l.o(row)
{8, 304, 193, 70, 1, 4732, 18.50, 10}
[179]> l.o(mut)
{8, 132.36, 193, 71.99, 1, 4732, 18.50, 10}
```

`[179]`: Volume and Model changed; everything else (including
the y columns) is untouched parent. Mutants stay near the
data distribution because steps are scaled by column sd.

> **MUT — distribution-aware mutation.** Mutate within the
> observed spread of each dimension (sd steps, frequency
> draws), not uniformly over the type's range. Garbage-free
> neighborhoods make every later search dramatically cheaper.

**Check:** run `[175]` twenty times. Roughly what range do
you see, and how does that follow from clndrs.mu and sd?

## 8.2 extrapolate: blending rows

The other mutation operator: differential evolution's
`a + F*(b-c)`. Per dimension (with probability `the.cr`),
move A by F times the b-to-c difference; Syms flip to b's
value with probability F.

```
[180]> math.randomseed(l.the.seed);
[181]> A, B, C = d.rows[1], d.rows[100], d.rows[200]
[182]> kid = m.extrapolate(d.cols.x, A, B, C)
[183]> l.o(kid)
{8, 304, 193, 72, 1, 4732, 18.50, 10}
```

Where `picks` wanders blindly, `extrapolate` moves along
directions the population itself suggests: if b beats c, then
"b minus c" points somewhere interesting.

**Check:** `extrapolate` wraps out-of-range values into
mu +- 4 sd instead of clamping. Why is wrapping better here
than `[175]`'s clamp? (Hint: what does clamping do to
diversity at the boundary?)

## 8.3 The surrogate oracle

Mutants are invented rows: their y cells are stale parent
copies, so scoring them directly would be lying. The honest
cheap trick: score a mutant by the TRUE disty of its nearest
real row ([KNN](#glossary)).

```
[184]> y = function(r) return m.disty(d.cols, r) end
[185]> near1 = function(r) return m.near(d.cols, r, d.rows)[1] end
[186]> oracle = function(r) return y(near1(r)) end
[187]> oracle(mut)
0.59674175419134334
[188]> y(d.rows[1])
0.78632158205466041
```

Our two-column mutation already "moved" the row to a
better neighborhood: 0.60 vs the parent's 0.79.

> **SURR — surrogate evaluation.** When true evaluation is
> impossible or expensive (here: nobody will build the
> mutant car), substitute a cheap estimator — nearest
> labeled neighbor, a leaf mean, a regression. All of
> search-based SE leans on this. Jones et al. 1998 (EGO).

**Check:** what failure mode does a kNN surrogate have in
regions far from all real rows? Connect to [ANOM](#glossary).

## 8.4 Simulated annealing

`a.sa(d)` is a (1+1) searcher: one current solution s; each
step mutates s, accepts the kid if better — or, sometimes,
even if worse, with probability `exp((e-d)/T)` where the
temperature T cools as the eval budget drains. Early chaos,
late greed. `a.track` drives any searcher and logs each new
global best.

```
[189]> math.randomseed(l.the.seed);
[190]> bob, lob = a.track("sa", a.sa(d), d.cols, d.rows)
ssssssssssssssssssssssssssssssssssssssss
[191]> y(bob)
0.092563557578469374
[192]> #lob
4
[193]> l.o{eval=lob[#lob].eval, disty=lob[#lob].disty}
{disty=0.09, eval=169}
```

(One progress letter per `the.dot=25` evals, on stderr.)
From a random start, SA found disty 0.09 — versus 0.075 for
the best of all 398 real cars (`[87]`) — and its last
improvement landed at eval 169 of a 1000-eval budget.

> **SA — simulated annealing.** Accept some bad moves early
> (escape local optima), almost none late (converge).
> One tunable schedule instead of restarts. Kirkpatrick
> 1983. Still a brutal baseline to beat.

**Check:** in `a.sa`'s accept function, what happens to the
acceptance probability as h approaches the budget b? Find
the `1 - h/b` term.

## 8.5 Local search

Same skeleton, greedy accept (`d < e` only), plus a restart
rule: if nothing improved for 100 evals, jump to a fresh
random row. One mutated column per step, occasionally
line-searched 20 times along a single dimension.

```
[194]> math.randomseed(l.the.seed);
[195]> bob2, lob2 = a.track("ls", a.ls(d), d.cols, d.rows)
llllllllllllllllllllllllllllllllllllllll
[196]> y(bob2)
0.27280390552451428
[197]> l.o{eval=lob2[#lob2].eval, disty=lob2[#lob2].disty}
{disty=0.27, eval=22}
```

Greedy stalled at 0.27, last improving at eval 22 — then 978
evals of nothing. Same budget, same mutation operators, very
different outcome: the accept rule is the algorithm.

> **LS — local search + restarts.** Hill-climbing is the
> degenerate (1+1): cheap, simple, and the standard control
> group for any fancier searcher. If your new optimizer
> can't beat LS, you don't have an optimizer.

**Check:** both searchers share `a.oneplus1`. List exactly
what a caller can vary (mutate, accept, oracle, budget,
restart) and which choices reproduce sa vs ls.

## 8.6 Theory: landscapes, temperature, and one honest experiment

Picture search as walking a FITNESS LANDSCAPE: x-space is
the terrain, the oracle's score is altitude, and we want
the lowest valley. Why not calculus? Because SE landscapes
are mixed symbolic/numeric (no gradient through `origin ==
2`), rugged (cliffs where a config flips a code path), and
mostly unmeasured (each altitude reading costs a build).
Hence derivative-free methods: walk, sample, compare.

SA's accept rule is the Metropolis criterion (1953): take a
worse move with probability exp((e-d)/T) — e the current
score, d the candidate's, T the temperature. Early, T is
high and the walker bounds across valleys; late, T -> 0 and
it commits. lull's schedule is `T = 1 - h/b` (fraction of
budget left, plus epsilon): linear cooling, two lines of
code, no tuning. Fancier schedules exist; on small budgets
they rarely beat linear.

You now have a clean 2x2 EXPERIMENT: acceptance (greedy vs
metropolis) x restarts (on vs off), 20 seeds each, four
distributions of final disty. `[191]` vs `[196]` was one
cell each. The full grid separates two often-confused
escape mechanisms: tolerated bad moves (SA) and teleporting
(restarts) — and on many MOOT datasets, restarts do more
work than temperature.

> **MH — metropolis acceptance.** Accept worse solutions
> with probability exp(-delta/T), cooling T over time:
> early exploration, late exploitation, one knob.
> Metropolis 1953; Kirkpatrick 1983.

**Check:** at h = b/2 with e-d = -0.1 (a slightly worse
kid), what is lull's acceptance probability? Compute from
the `a.sa` source.

## Recap

REPL prompts covered: 172-197. picks/extrapolate generate
neighbors ([MUT](#glossary)); invented rows are scored by
nearest-real-neighbor ([SURR](#glossary)); a.track folds any
stepper into best-so-far records; SA beats greedy LS here by
escaping early local optima ([SA](#glossary),
[LS](#glossary)).

**Exercises.**

1. Rerun `[189]`-`[193]` with seeds 2..6. Report
   mean/sd of final disty for sa and ls ([WEL](#glossary)).
   Is the sa > ls gap real or luck? (Foreshadows lecture 10.)
2. `a.ls(d, nil, nil, 0)` disables restarts. How much worse
   does ls get?
3. Write `a.sa`-style accept that NEVER takes worse moves
   but keeps the same mutation. Compare to both. Where does
   it land between sa and ls, and why?

[contents](#contents)

---

<a name="l9"></a>
# Lecture 9: Search II — Populations and Racing

(1+1) searchers carry one candidate. Population methods carry
dozens, letting candidates share information — by crossover
(GA) or by difference vectors (DE). This lecture builds both
as steppers, then races everything from lecture 8 and 9 on
one timeline to ask the only question that matters: who finds
good rows in the fewest evaluations?

## 9.1 ga: a population stepper

`a.ga(d, better)` returns a stepper closure; each call evolves
one generation and returns `(gen, pop, ref)`. Inside: mutate
everyone ([MUT](#glossary)), select parents by tournaments
(the `better` predicate, here [ZIT](#glossary) via kNN
snapping), then single-point crossover. `ref` is a stash of
unused real rows that the kNN surrogate scores against.

```
[198]> d = m.Data.new(l.csv(l.the.train))
[199]> y = function(r) return m.disty(d.cols, r) end
[200]> l.the.np, l.the.cr, l.the.gens = 50, 0.25, 50
[201]> math.randomseed(l.the.seed);
[202]> step = a.ga(d, a.knn(d))
[203]> gen, pop, ref = step()
[204]> gen, #pop, #ref
1	50	348
[205]> (step())
2
```

Note what a stepper buys: only ONE population is alive at a
time, so a thousand generations cost the memory of one, and
the caller decides when to stop.

> **GA — genetic algorithm.** Population + selection +
> crossover + mutation. Crossover recombines partial
> solutions ("building blocks"); tournaments apply selection
> pressure without global sorting. Holland 1975, Goldberg
> 1989.

**Check:** with `the.tour=5`, what is the chance the WORST
of 50 rows survives one tournament? (Rough estimate.)

## 9.2 de: steady-state evolution

Differential evolution: each member spawns a kid via
`extrapolate(a,b,c)` over three distinct others (`[182]`);
the kid replaces its parent only if it scores better. No
explicit mutation rate schedule — step sizes come from the
population's own spread, shrinking automatically as it
converges.

```
[206]> math.randomseed(l.the.seed);
[207]> l.the.de_iter, l.the.np = 30, 20
[208]> dstep = a.de(d)
[209]> gen, kids = dstep()
[210]> gen, #kids
1	20
```

> **DE — differential evolution.** Mutation = scaled
> difference of population members: self-adapting step
> sizes, two knobs (F, cr), embarrassingly simple, and the
> default first choice for numeric optimization. Storn &
> Price 1997.

**Check:** why must a, b, c be three DISTINCT members in
`a.de`'s repeat-until loop? What does `a + F*(b-b)` do?

## 9.3 track: drive any stepper

Same harness as lecture 8 — sa, ls, ga, de all speak
"stepper", so one driver fits all. Every yielded kid is
snapped to its nearest real row and scored with true disty.

```
[211]> math.randomseed(l.the.seed);
[212]> bobg, lobg = a.track("ga", a.ga(d, a.knn(d)), d.cols, d.rows)
gggggggggggggggggggggggggggggggggggggggg
[213]> y(bobg)
0.074567827896622876
[214]> #lobg
7
```

`[213]` is a number you have seen before: 0.0746 is the best
real car in the table (`[87]`). The GA's surrogate search
walked to the global optimum of the snapped space in seven
improvement steps.

**Check:** could y(bobg) ever be LOWER than `[87]`'s value,
given how track snaps kids? Why not?

## 9.4 race: all four, one timeline

`a.race` runs each optimizer, merges their improvement logs,
sorts by evaluation count, and keeps only records that beat
every earlier record from ANY method. `a.report` prints the
result above a baseline row of column means.

```
[215]> math.randomseed(l.the.seed);
[216]> opts = {{"ga", a.ga(d, a.knn(d))}, {"de", a.de(d)}}
[217]> opts[3] = {"sa", a.sa(d)}; opts[4] = {"ls", a.ls(d)}
[218]> lob = a.race(d, opts)
gggggggggggggggggggggggggggggggggggggggg
dddddddddddddddddddddddd
ssssssssssssssssssssssssssssssssssssssss
llllllllllllllllllllllllllllllllllllllll
[219]> dists = a.report(d, lob)
who      eval  gen  disty     Lbs-   Acc+   Mpg+
average     -    -   0.50  2970.42  15.57  23.84
ga          1    1   0.15     2035  22.20     30
de         16    1   0.09     2130  24.60     40
[220]> #dists
2
```

Read the table: the average car weighs 2970 lbs and does 24
mpg. GA's very first evaluation found a 2035-lb 30-mpg car
(disty 0.15); DE's 16th found 2130 lbs at 40 mpg (0.09); and
then 2000+ further evaluations — across all four methods —
improved nothing. The interesting result is not who won; it
is HOW EARLY everything good happened.

> **RACE — compare on evals-to-quality.** Optimizers are
> compared on one merged best-so-far-vs-evaluations
> timeline, not final scores alone: in SE, each "evaluation"
> may be a build, a test run, or an engineer's afternoon.
> The cheap question "who improves first?" often has a
> different answer than "who wins eventually?".

**Check:** report's `gen` column shows blank-ish values for
sa/ls records when they appear. Why do (1+1) methods have no
generation?

## 9.5 Sixty years of optimization, five eras

Where today's two methods sit in the family tree:

    era 1  trajectory     hill climbing, SA (`[190]`):
                          one walker, minimal memory
    era 2  populations    GA (`[202]`), genetic programming:
                          crossover recombines partial wins
    era 3  vectors        evolution strategies, DE (`[208]`):
                          steps self-scale to the population
    era 4  many goals     the Pareto revolution: NSGA-II
                          and kin return FRONTS, not points
    era 5  budget-aware   surrogates + multi-fidelity
                          ([MFID](#glossary), lecture 10)

The table names two methods per era; the field is thicker.
Era 1's missing baseline is RANDOM SEARCH — always run it,
since any method that cannot beat random sampling is
decoration. Tabu search adds memory (forbid recent moves,
escape cycles); MaxWalkSat mixes greedy and random steps
for SAT-shaped problems. Era 2 grew swarm cousins: ant
colony optimization (pheromone trails; test-sequence
generation) and particle swarm (velocities toward personal
and global bests). Era 4's other names: SPEA2
(strength-based fitness), IBEA (optimize hypervolume
directly). Era 5 is where this course lives: TPE and SMAC
model p(good|x) for tuning; FLASH runs sequential
model-based search with a CART tree as surrogate; and SWAY
approximates a Pareto front by recursive random-projection
sampling — which you have already built: SWAY is `ftree`
(`[155]`) wearing an optimization hat.

Era 2's other child matters to SE: GENETIC PROGRAMMING
evolves program trees, not parameter rows — crossover swaps
subtrees, fitness is "passes the tests". Twenty years later
that became automated program repair (below).

Era 4 deserves its own paragraph. A row DOMINATES another
if it is no worse on every goal and better on at least one;
the non-dominated set is the PARETO FRONT — the menu of
defensible trade-offs. NSGA-II (Deb 2002) made this
practical: sort the population into dominance layers, keep
diversity along the front via crowding distance; NSGA-III
and MOEA/D extend past ~3 goals, where domination itself
goes blind (almost nothing dominates anything in 10-D).
lull takes the scalarizing shortcut instead —
[D2H](#glossary) and [ZIT](#glossary) collapse goals to one
number — trading the menu for speed and simplicity on its
small-data, few-goal problems. Know what the trade is: a
scalarizer returns ONE point of the front and hides the
rest.

> **PARETO — fronts, not winners.** With many goals, the
> honest answer is the non-dominated set; algorithms like
> NSGA-II return it. Scalarizers (D2H, ZIT) are cheaper
> and answer a narrower question. Deb 2002.

> **GP — genetic programming.** Evolve code: populations
> of program trees, subtree crossover, fitness = behavior.
> Koza 1992. Grandparent of automated program repair.

**Check:** construct two auto93 rows where neither
dominates the other but D2H ranks them decisively. What
information did the scalarizer add — and where did it come
from?

## 9.6 Search-based software engineering

Everything in this lecture has shipped against real SE
problems. The canon, one line each:

    test generation     EvoSuite: GA over test suites,
                        fitness = coverage
    program repair      GenProg: GP over patches, fitness
                        = failing tests pass, passing stay
    next release        knapsack-with-politics: pick
                        features maximizing value within
                        cost; classic NSGA-II territory
    config tuning       FLASH, SMAC: find fast/small/cheap
                        configs of big systems (era 5
                        methods shine — builds are dear)
    test prioritization order suites so faults surface
                        early; effort estimation; cloud
                        resource allocation; energy tuning

Two case studies worth retelling. Ambulance placement
(multi-goal: response time vs fleet cost) gives the
PHYSICAL intuition for fronts — no single best, a dense
menu of trade-offs. And cloud migration of legacy systems:
search proposes decompositions, but raw Pareto-optimal
answers proved BRITTLE (tiny spec shifts flip the
"optimal" answer — Yedida) and ignored maintainer taste
(Carvalho: developers reject mathematically-optimal
modules that cut across team boundaries). The fix in both:
cluster the frontier and show humans a handful of
representative, stable regions — [XPLN](#glossary) applied
to optimizer output. Optimization proposes; people and
re-checks dispose.

Program repair's own arc previews lecture 10's themes:
GenProg's GP era (search over edits), the semantic era
(constraint solvers synthesize patches), today's LLM era
(generate candidates from learned priors, validate against
tests) — each generation cheapens CANDIDATE GENERATION
while leaving VALIDATION the bottleneck. Budgeting
validation is exactly the [ACQ](#glossary)/[MFID](#glossary)
problem.

> **SBSE — search-based SE.** Reformulate an SE decision as
> fitness over a candidate space, then search. Harman &
> Jones 2001 named the field; by now every SE lifecycle
> phase has a search formulation.

> **APR — automated program repair.** Search/synthesize/
> generate candidate patches; validate against tests. GP
> origins (Weimer et al. 2009), constraint middle age,
> LLM present. Validation cost rules the economics.

**Check:** pick one task from your last work week.
Write its SBSE formulation: candidate space, mutation
operator, fitness, and what one evaluation costs.

## Recap

REPL prompts covered: 198-220. Steppers yield one generation
per call; ga = tournaments + crossover ([GA](#glossary)),
de = difference-vector blending ([DE](#glossary)); track
drives any stepper through the kNN surrogate
([SURR](#glossary)); race merges all logs into one
evals-vs-quality timeline ([RACE](#glossary)) — where, on
auto93, everything good happened in the first ~16 evals.

**Exercises.**

1. Rerun the race with seeds 2..6. Which method appears most
   often in the merged table? Is eval-of-last-improvement
   stable?
2. Set `the.cr=0.9` (heavy crossover) and rerun `[212]`.
   Better or worse than cr=0.25? Hypothesize, test, explain.
3. Add a fifth racer: pure random search (mutate a random
   real row each step). How embarrassing is the comparison?

[contents](#contents)

---

<a name="l10"></a>
# Lecture 10: Less Is More — Active Learning and Honest Stats

Final lecture. Two endings: first, the engineering payoff —
optimization when LABELS, not CPU, are the scarce resource;
second, the scientific duty — how to claim "method A beats
method B" without lying to yourself.

## 10.1 acquire: spend labels wisely

The setting: y values cost money (a build, a survey, a wet
lab). You may only "open" a few dozen rows. `a.acquire` warm
starts on `the.start` random labels, splits them into best/
rest tables ([NB](#glossary) again — two clones), then
repeatedly labels the unlabeled row whose like(best) most
exceeds like(rest).

```
[221]> d = m.Data.new(l.csv(l.the.train))
[222]> y = function(r) return m.disty(d.cols, r) end
[223]> math.randomseed(l.the.seed);
[224]> l.the.budget, l.the.start = 20, 10
[225]> lab = a.acquire(d)
[226]> #lab.rows
30
[227]> l.sort(l.map(lab.rows, y))[1]
0.12777883390997957
[228]> r30 = l.slice(l.shuffle(l.copy(d.rows)), 1, 30)
[229]> l.sort(l.map(r30, y))[1]
0.19098891502534715
```

Thirty labels either way: Bayes-guided labeling found a
0.128 car; random labeling's best is 0.191. The acquirer
steers toward the good corner of the space while mostly
ignoring the rest.

Why believe labels are the bottleneck? Count the
asymmetries in everyday SE:

    cheap x                       dear y
    mine GitHub: code size,       development time; what
    dependencies per function     people will pay for it
    count classes in a system     org's true maintenance cost
    enumerate 20 yes/no design    stakeholder reaction to
    options (2^20 candidates)     each one
    list configuration flags      runtime + energy of every
                                  configuration
    list data-miner parameters    the best setting for YOUR
                                  local data
    generate random test inputs   a human judging each output

Every row has the same shape — x nearly free, y costly —
which is precisely acquire's operating assumption.

> **ACQ — active learning.** When labeling is the cost,
> choose queries by expected usefulness (here: likelihood
> ratio best/rest), not at random. Budgets of 20-50 labels
> often suffice to nearly optimize hundreds of rows.
> Settles 2009; this acquirer follows Menzies' "data-lite"
> line of work.

**Check:** `acquire` re-sorts `best` and evicts its worst
row whenever |best| > sqrt(|labeled|). What would go wrong
if best grew without bound?

## 10.2 bob: the whole pipeline

`a.bob` is the course in one function: shuffle; hold out half
as a test set; actively label ~30 training rows
([ACQ](#glossary)); grow a tree on those labels
([TREE](#glossary)); route every test row to a leaf
([XPLN](#glossary)); truly label only the `the.check=4` most
promising test rows; return the best.

```
[230]> math.randomseed(l.the.seed);
[231]> best, v = a.bob(d)
[232]> l.o(best)
{4, 86, 65, 80, 3, 2110, 17.90, 50}
[233]> y(best)
0.14101485261864971
[234]> v.win(best)
100
```

Total labels spent: about 34 of 398. Result: a 1980 Japanese
50-mpg car, disty 0.14, win score 100 — meaning it matches
the best you could do labeling EVERYTHING. That asymmetry —
near-optimal results from ~9% of the labels — is the thesis
of this whole course.

> **BOB — budgeted optimization via surrogates.** Label a
> little, model the labels, let the model nominate the next
> labels. The pattern behind Bayesian optimization, MLOps
> data triage, and every "which test do I run next?" tool.

**Check:** `v.win` clamps scores so that "within 0.35 sd of
the best" counts as 100. Why tolerate that slack instead of
demanding the exact optimum?

## 10.3 Same or different? cliffs + ks

Stochastic methods give distributions, not numbers. Before
claiming A beats B, ask two questions: is the difference
LARGE enough to matter (effect size — Cliff's delta), and is
it UNLIKELY under chance (Kolmogorov-Smirnov)? `l.same`
demands both.

```
[235]> math.randomseed(l.the.seed);
[236]> mk = function(off) u = {}; for i = 1, 50 do u[i] = math.random() + off end; return u end
[237]> xs, ys, zs = mk(0), mk(0), mk(0.3)
[238]> l.cliffsDelta(xs, ys)
0.3648
[239]> l.cliffsDelta(xs, zs)
0.6424
[240]> l.same(xs, ys)
true
[241]> l.same(xs, zs)
false
```

Two samples from the same distribution: `same` (correctly)
true. Shift one by 0.3: different. No gaussian assumptions
anywhere — both tests work on ranks and CDF gaps.

> **EFF — effect size before significance.** With enough
> samples, ANY difference is "significant"; the question is
> whether it is big enough to care. Cliff's delta + a
> nonparametric test is the standard prescription for
> stochastic SE experiments. Arcuri & Briand 2011.

**Check:** `l.same` also takes an `eps` "good enough" gap.
Why does engineering need that knob even when statistics
says "different"?

## 10.4 topTier: rank the optimizers honestly

The final tool: given `{name -> list of scores}`, sort by
mean, then walk down adding methods while they are
statistically `same` as the best. Everything in the returned
tier is "tied for first"; everything else lost.

```
[242]> l.the.budget1, l.the.dot = 256, 1e9
[243]> t = {sa = {}, ls = {}}
[244]> for s = 1, 5 do math.randomseed(s); t.sa[s] = y(a.track("sa", a.sa(d), d.cols, d.rows)) end
[245]> for s = 1, 5 do math.randomseed(s); t.ls[s] = y(a.track("ls", a.ls(d), d.cols, d.rows)) end
[246]> l.o(l.sort(t.sa))
{0.09, 0.09, 0.09, 0.09, 0.15}
[247]> l.o(l.sort(t.ls))
{0.07, 0.09, 0.14, 0.15, 0.27}
[248]> tier = l.topTier(t, nil, l.the.eps, l.the.cliffs, l.the.ksconf)
[249]> l.o(tier)
{sa=0.10}
```

Five seeds each at a 256-eval budget: ls actually found the
single best run (0.07) — but its spread is wild (0.07-0.27),
while sa is steady. The tier holds sa alone. One lucky run
is an anecdote; a tight distribution is a result.

> **TIER — rank by distribution, report ties.** Compare
> methods by their score distributions over repeated seeded
> runs ([SEED](#glossary)); cluster the statistically
> indistinguishable; report the top tier, not a single
> winner. Demsar 2006 for the general protocol.

**Check:** rerun `[244]`-`[249]` with 20 seeds. Does ls
join the tier or leave it further behind? Which statistic
moved?

## 10.5 The wider acquisition world

`acquire`'s like(best)-like(rest) rule is one member of a
famous family. BAYESIAN OPTIMIZATION fits a surrogate with
uncertainty — classically a Gaussian process, which returns
both a prediction mu(x) and a doubt sigma(x) — then picks
the next evaluation by an ACQUISITION FUNCTION that trades
exploitation against exploration: expected improvement
(EI), or optimism in the face of uncertainty (UCB =
mu + k*sigma). GPs choke past a few thousand points, so
practical tools (SMAC) swap in random-forest surrogates;
variance across trees plays the role of sigma.

THOMPSON SAMPLING, the other classic, keeps a posterior per
arm and picks by sampling from it — exploration emerges
from posterior noise rather than an explicit bonus. EZR's
acquire differs on three axes: it models a LANDSCAPE, not
independent arms (two NB classes over x-space, not one
posterior per candidate); its score is a likelihood RATIO,
not a sampled value; and its argmax is deterministic given
the data ([SEED](#glossary) still matters for shuffles).
The punchline of this whole research line: on MOOT-class
problems, that two-class NB acquirer — a dozen lines, no
GP, no kernel tuning — keeps landing within noise of
Bayesian optimization at a fraction of the machinery
([SIMP](#glossary), final appearance).

> **BO — Bayesian optimization.** Surrogate with
> uncertainty + acquisition function (EI, UCB) chooses
> each expensive evaluation. Jones 1998; SMAC (Hutter
> 2011) for the random-forest variant.

> **THOM — Thompson sampling.** Sample from each option's
> posterior; act on the sample. Optimal exploration with
> almost no code — when options are independent arms.
> Thompson 1933.

The field's vocabulary, so its papers read easily: EXPLORE
(sample where uncertainty is highest), EXPLOIT (sample
where predictions look best — acquire's bias), ADAPTIVE
(slide from explore to exploit as evidence accumulates);
DIVERSITY sampling (cover x-space, ignore y),
REPRESENTATIVENESS (sample regions in proportion), and
perversity (deliberately probe where nothing has been
tried). COLD-START begins with zero labels (acquire does);
WARM-START seeds from prior knowledge — one recent result:
given a diversity-sampled warm start, plain exploit beats
adaptive. POOL-BASED learners see all unlabeled x up front
(this course); STREAM-BASED ones see a sliding window;
MODEL-QUERY SYNTHESIS invents its own query rows —
[SYNTH](#glossary) is the ingredient that makes that
possible here.

**Check:** acquire's best/rest threshold is deterministic;
Thompson's choice is stochastic. Name one situation where
the stochasticity is worth paying for.

## 10.6 Where next

Six directions, each one course-project sized, all
launchable from this codebase tonight:

    harder data      run --acq over every MOOT optimize/
                     CSV; characterize where budgeted
                     search fails (the interesting result)
    better acquire   swap acquireBayes for UCB-flavored or
                     Thompson-flavored scoring; race them
                     ([RACE](#glossary), [TIER](#glossary))
    fronts           return clustered Pareto fronts
                     ([PARETO](#glossary)) instead of one
                     bob row; show humans the menu
    explanation      compress trees to 3-question
                     fast-and-frugal rules ([INTERP]
                     (#glossary)); measure the accuracy tax
    streams          implement sub() (lecture 3) and make
                     every learner forget as well as learn
    causality        treat tree branches as hypotheses;
                     design the cheapest intervention that
                     tests one ([LADDER](#glossary))

The semester's claim, restated one last time: on a broad
class of SE problems, thirty labels, a tree, and honest
statistics beat both intuition and most heavyweight
machinery. You now hold every line of code needed to prove
that wrong. Try.

## Recap

REPL prompts covered: 221-249. acquire turns NB into a label
shopper ([ACQ](#glossary)); bob chains acquire + tree +
check into near-optimal results from ~30 labels
([BOB](#glossary)); cliffs + ks decide same-vs-different on
distributions ([EFF](#glossary)); topTier turns repeated
runs into an honest leaderboard ([TIER](#glossary)).

**Exercises.**

1. Sweep `the.budget` in {10, 20, 40, 80} for `a.bob`, 20
   repeats each. Plot mean win vs labels spent. Where is
   the knee?
2. Run `lua lapps.lua --acq` on five different optimize/
   CSVs from $MOOT. Which datasets resist budgeted
   optimization, and what do they have in common?
3. Capstone: race ga/de/sa/ls on 20 seeds, collect final
   distys, and produce the topTier table. Write one
   paragraph, citing [EFF](#glossary) and [TIER](#glossary),
   defending your conclusion.
4. Corpus survey: write ~15 lines that load every
   $MOOT/optimize CSV and print #rows, #x, #y, binning
   each axis into small/med/hi. Which data shapes are
   over-represented? That sampling bias bounds every claim
   in this course — say so in your capstone write-up.

[contents](#contents)

---

<a name="glossary"></a>
# Glossary

47 ideas, each introduced by exactly one vignette at its
first use. SE principles trace to the course review notes
(tiny.cc: guru26spr review/one.md); AI principles cite a
primary source.

| acro | expansion | one-liner | first use | ref |
|------|-----------|-----------|-----------|-----|
| ACC | scores beyond accuracy | pd/pf/precision per class; accuracy lies under imbalance | [L5.3](#l5) | Fawcett 2006 |
| ACQ | active learning | spend the label budget on rows the model most wants | [L10.1](#l10) | Settles 2009 |
| ANOM | anomaly detection | calibrated distance-to-neighbors; alarm on CDF tails | [L7.4](#l7) | Breunig 2000 |
| APR | automated program repair | search/synthesize/generate patches; validation rules the cost | [L9.6](#l9) | Weimer 2009 |
| BO | Bayesian optimization | uncertainty-aware surrogate + acquisition fn picks each eval | [L10.5](#l10) | Jones 1998 |
| BOB | budgeted optimization | label a little, model, let the model pick the next labels | [L10.2](#l10) | Jones 1998 |
| CLT | central limit theorem | sums of small effects go gaussian; why (mu,sd) sketches work | [L2.5](#l2) | Feller 1968 |
| CONF | one config struct | all knobs in one table parsed from the help text | [L1.2](#l1) | guru26spr |
| CSV | self-describing header | column names carry type + goal + ignore markers | [L1.4](#l1) | guru26spr |
| CUT | discretization | replace ranges with a few crisp, populated tests | [L6.1](#l6) | Fayyad-Irani 1993 |
| D2H | distance to heaven | many goals -> one number: distance to the ideal point | [L4.3](#l4) | Zitzler 2004 |
| DE | differential evolution | mutate by scaled member differences; self-tuning steps | [L9.2](#l9) | Storn-Price 1997 |
| DIST | mixed-type distance | Minkowski + Hamming + pessimistic missing values | [L4.2](#l4) | Aha 1991 |
| EFF | effect size first | demand differences be large, then unlikely | [L10.3](#l10) | Arcuri-Briand 2011 |
| ENT | entropy as spread | symbolic "variance": 0 pure, max uniform | [L2.4](#l2) | Shannon 1948 |
| FMAP | fastmap projections | two far poles give a cheap 1-D embedding; recurse | [L7.1](#l7) | Faloutsos-Lin 1995 |
| GA | genetic algorithm | population + tournaments + crossover + mutation | [L9.1](#l9) | Holland 1975 |
| GP | genetic programming | evolve program trees; fitness = behavior | [L9.5](#l9) | Koza 1992 |
| INTERP | interpretable > explained | audit-ready models beat post-hoc stories about black boxes | [L6.6](#l6) | Rudin 2019 |
| KM | k-means | iterative centroid refinement on unlabeled rows | [L5.4](#l5) | MacQueen 1967 |
| KNN | nearest neighbors | data is the model; neighbors answer queries | [L4.4](#l4) | Cover-Hart 1967 |
| LADDER | causal ladder | see/do/imagine; observational models stop at rung one | [L6.7](#l6) | Pearl 2018 |
| LIL | little languages | tiny declarative notations (headers, help strings, regexes) carry the spec | [L1.2](#l1) | Bentley 1986 |
| LS | local search | greedy (1+1) + restarts; the baseline to beat | [L8.5](#l8) | guru26spr |
| MEST | m-estimate smoothing | blend frequencies with imaginary prior samples | [L5.1](#l5) | Cestnik 1990 |
| MFID | multi-fidelity triage | cheap shallow evals everywhere; real budget only on survivors | [L7.5](#l7) | Li 2018 |
| MH | metropolis acceptance | accept worse w.p. exp(-delta/T); cool T over the budget | [L8.6](#l8) | Metropolis 1953 |
| MUT | distribution-aware mutation | step inside each column's observed spread | [L8.1](#l8) | Storn-Price 1997 |
| NB | naive Bayes | independence-assuming argmax of log-summed evidence | [L5.2](#l5) | Domingos 1997 |
| NOIR | measurement scales | nominal/ordinal/interval/ratio each license different stats | [L3.6](#l3) | Stevens 1946 |
| NUM/SYM | incremental summaries | streams update Nums + Syms; tables are collections of them | [L3.5](#l3) | Welford 1962 |
| PARETO | non-dominated fronts | many goals -> report the trade-off menu, not one winner | [L9.5](#l9) | Deb 2002 |
| POLY | polymorphic add | one add/mid/spread protocol for every summary type | [L3.3](#l3) | guru26spr |
| RACE | evals-to-quality | merge optimizers onto one best-so-far timeline | [L9.4](#l9) | guru26spr |
| SA | simulated annealing | accept bad moves early, almost never late | [L8.4](#l8) | Kirkpatrick 1983 |
| SBSE | search-based SE | SE decisions reformulated as fitness + search | [L9.6](#l9) | Harman-Jones 2001 |
| SEED | seeded randomness | stochastic results must be rerunnable; record seeds | [L1.5](#l1) | guru26spr |
| SIMP | simplicity first | benchmark the dumbest viable thing before believing fancier | [L1.0](#l1) | Holte 1993 |
| SURR | surrogate evaluation | score invented rows via nearest labeled neighbor | [L8.3](#l8) | Jones 1998 |
| SYNTH | data synthesis | recombine within local structure, not per-column | [L7.3](#l7) | guru26spr |
| THOM | Thompson sampling | sample each option's posterior; act on the sample | [L10.5](#l10) | Thompson 1933 |
| TIER | rank by distribution | repeated seeded runs; report the statistical top tier | [L10.4](#l10) | Demsar 2006 |
| TREE | recursive partitioning | greedily split on the goal-purifying cut | [L6.4](#l6) | Quinlan 1986 |
| WEL | Welford moments | mean + sd per arriving value, constant space | [L2.3](#l2) | Welford 1962 |
| XPLN | explanation as model | a 13-line auditable summary beats +2% opaque accuracy | [L6.4](#l6) | guru26spr |
| XVAL | cross-validation | shuffle + hold out + repeat: kills order effects, catches overfitting | [L5.3](#l5) | Stone 1974 |
| ZIT | continuous domination | exponential-loss comparison; total order on trade-offs | [L4.5](#l4) | Zitzler 2004 |

[contents](#contents)

---

<a name="appendix"></a>
# Appendix: Lua 101

Everything the 249 lecture prompts assumed about Lua, as its
own mini-tutorial: 46 more REPL events, `[250]`-`[295]`. Run
them in a bare `lua -i` — no lull code needed. Deeper
references: Lauer's *Lua 5.1 Short Reference* (archived:
web.archive.org/web/2023/http://thomaslauer.com/download/luarefv51single.pdf)
and the manual at lua.org/manual.

## A.1 Values

Lua has eight types; you will mostly touch five: nil,
boolean, number, string, table. Variables are global unless
declared `local` (one of Lua's two famous traps; the other
is 1-based indexing).

```
[250]> x = 10
[251]> x * 2.5
25.0
[252]> type(x)
number
[253]> 10 // 3
3
[254]> 2^10
1024.0
[255]> "abc" .. 123
abc123
```

`//` is integer division; `^` is power (always float); `..`
concatenates, coercing numbers. `25.0` vs `25`: Lua keeps
integer and float subtypes and shows the difference.

**Check:** what is `type(type)`?

## A.2 Tables

The only data structure. The same table can be an array
(consecutive integer keys from 1) and a dictionary (any other
keys). `#t` is the array length; reading a missing key gives
nil, never an error; writing nil deletes.

```
[256]> t = {10, 20, 30}
[257]> #t
3
[258]> t[#t+1] = 40
[259]> table.concat(t, ",")
10,20,30,40
[260]> d = {name="lull", n=3}
[261]> d.name
lull
[262]> print(d.missing)
nil
[263]> for i,v in ipairs(t) do print(i, v) end
1	10
2	20
3	30
4	40
```

`t[#t+1] = v` is the idiomatic append — lib.lua wraps it as
`l.push`. `ipairs` walks the array part in order; its sibling
`pairs` walks every key but in NO guaranteed order, which is
why lull sorts keys before printing ([SEED](#glossary)ed runs
demand deterministic output) and why `l.o` exists at all.
`d.name` is sugar for `d["name"]`.

**Check:** after `t[2] = nil`, what is `#t`? (Careful — the
answer is allowed to surprise you. Arrays with holes are
undefined territory; lull never makes them.)

## A.3 Control

`if/then/elseif/else/end`, `while`, `repeat/until`, and two
`for` forms: numeric (`for i = lo, hi, step`) and generic
(`for k,v in iterator`). No braces; blocks end with `end`.

```
[264]> n = 0
[265]> for i = 1, 10, 2 do n = n + i end
[266]> n
25
[267]> big = 99 > 10 and "big" or "small"
[268]> big
big
```

`[267]` is Lua's ternary: `and`/`or` short-circuit AND
return their operands, so `cond and a or b` picks a or b —
with one trap: it breaks if `a` is false or nil. You saw it
throughout the sources (`Data.tree`, `l.o`, `m.tabulate`).
Also everywhere in lull: `x = x or default`.

**Check:** rewrite `[267]` so it is correct even when the
"then" value is `false`.

## A.4 Functions and closures

Functions are ordinary values: store them, pass them, return
them. A function returning a function captures the enclosing
locals — a closure. This is lull's main structuring tool:
`l.lt(2)` builds comparators, `d:dxdy()` builds distance
views, every optimizer in lapps.lua is a closure ("stepper")
remembering its own population.

```
[269]> add = function(a, b) return a + b end
[270]> add(3, 4)
7
[271]> counter = function() local n = 0; return function() n = n + 1; return n end end
[272]> c1 = counter()
[273]> c1()
1
[274]> c1()
2
[275]> spread = function(...) return select("#", ...), ... end
[276]> spread("a", "b")
2	a	b
```

`[271]`-`[274]`: each call to `counter()` makes a fresh,
private `n` — state without objects. `[275]`: `...` is
varargs; `select("#", ...)` counts them; functions return
MULTIPLE values, callers take what they need
(`n,mu,m2 = l.welford(...)`), extras vanish, parentheses
truncate to one: `(f())`.

One house convention to re-read now: in the lull sources,
`function m.slice(t,lo,hi,    u,n)` — everything after the
4-space gap is a LOCAL pre-declared in the signature, not an
argument. Lua permits calling with fewer args (missing ones
are nil), so the gap is free local-declaration space.

**Check:** what does `print(c1, counter())` tell you about
how many closures exist?

## A.5 Strings and patterns

Strings are immutable; methods chain off literals if you
parenthesize. Lua patterns are regex-lite: `%d` digit, `%w`
alphanumeric, `%s` space, `+`/`*`/`-` greedy/greedy/lazy
repeats, `(...)` captures. No alternation `|` — patterns are
deliberately smaller than regex.

```
[277]> ("%s=%d"):format("age", 42)
age=42
[278]> ("hello world"):match("(%w+) (%w+)")
hello	world
[279]> ("a,b,c"):gsub(",", ";")
a;b;c	2
[280]> ("v1.2.3"):match("%d+")
1
[281]> nums = {}; for k in ("10 20 30"):gmatch("%d+") do nums[#nums+1] = k end
[282]> table.concat(nums, "+")
10+20+30
```

`match` returns captures (`[278]`: two of them); `gsub`
returns the new string AND the replacement count (`[279]`);
`gmatch` iterates all hits — that is exactly how `l.csv`
splits rows (`s:gmatch"[^,]+"`) and how `l.boot` reads
defaults out of the help text (`"%-%-(%w+)=(%S+)"`,
[CONF](#glossary)).

**Check:** why does `[280]` return `1` rather than `1.2.3`?
What pattern WOULD capture `1.2.3`?

## A.6 Metatables: objects in five lines

A metatable customizes a table's behavior. The only field
you need for this course: `__index` — "if a key is missing,
look it up over there". Point instances' `__index` at a
class table and you have methods + inheritance:

```
[283]> Account = {}
[284]> Account.__index = Account
[285]> function Account.new(b) return setmetatable({balance=b}, Account) end
[286]> function Account.add(i, v) i.balance = i.balance + v; return i.balance end
[287]> acc = Account.new(100)
[288]> acc:add(50)
150
[289]> acc.balance
150
[290]> getmetatable(acc) == Account
true
```

`acc:add(50)` is sugar for `acc.add(acc, 50)` — the colon
passes the receiver as a first argument that the sources
conventionally call `i`. Now read lib.lua's entire object
system: `function m.new(mt,t) mt.__index=mt; return
setmetatable(t,mt) end` — `[284]`+`[285]` in one line. Every
Num, Sym, Cols, Data, Cut in the course is exactly an
`[287]`.

**Check:** in `Sym.cuts(i,rows)` (lull.lua), which call
syntax reaches it — dot or colon — and what is `i` there?

## A.7 Errors, load, modules

`error` throws; `pcall(f)` calls f in protected mode,
returning ok plus either results or the error message. Code
is data: `load(s)` compiles a string to a function (the
tutorial harness that generated these very traces is 25
lines around one `load`).

```
[291]> ok, err = pcall(function() error("boom") end)
[292]> ok, err
false	[string "ok, err = pcall(function() error("boom") end)..."]:1: boom
[293]> f = load("return 2 + 3")
[294]> f()
5
[295]> (pcall(require, "no_such_module"))
false
```

(The noisy `[string "..."]` prefix in `[292]` names the
compiled chunk; in plain `lua -i` it reads `stdin`.) lull
uses pcall twice, both load-bearing: `l.run1` wraps every
test so one failure cannot kill `--all`, and `--acq` wraps
whole runs so a bad CSV prints one ERR line instead of
crashing a batch job.

Modules: a file IS a function; its final `return m` is what
`require"lib"` hands back, cached forever after (second
require: free). `require` searches `package.path`, which
includes `./?.lua` — hence "run the REPL from the lull
directory", lecture 1's first instruction.

**Check:** `l.run1` reseeds BEFORE each pcall'd test. What
ordering bug does that prevent when `--all` runs 9 tests in
sequence?

## What was deliberately skipped

Coroutines (lull never yields), goto, the C API, integer
overflow rules, weak tables, `__newindex` and the other
fifteen metamethods. You can read all three source files
without them. When you meet one in the wild: lua.org/manual,
then Lauer's two-page card.

[contents](#contents)
