<a name="contents"></a>
# tut.md — Ten Lectures on Data-Lite AI, at the REPL

(c) 2026 Tim Menzies <timm@ieee.org>, MIT license

Ryan Dahl says the era of human-written code is ending.
Jensen Huang advises against learning to code. The new
orthodoxy is that nobody needs to read programs anymore —
just fly over the details and let the machine drive. This
course disagrees, by demonstration: we read a few hundred
lines of Lua, carefully, at the REPL — and out falls a
toolkit that explains data, tunes systems, catches
anomalies, and optimizes under budgets that would bankrupt
fancier methods.

Some numbers to set the stakes. A real product-line config
table studied here has 86,000 rows over 88 options; one
label in such tables can cost a recompile and an hour-long
benchmark. Lecture 10's tool reaches a perfect win score on
that kind of problem after labeling ~34 rows of 398. And in
a recent 21-optimizer tournament across 90+ SE tasks, the
winner changed with the evaluation budget — while random
search beat two fashionable methods. Moral, and course
thesis: every optimizer is a falsifiable bet about the
shape of your problem, and a few hundred readable lines are
enough to run the experiment yourself.

The mechanics: 261 numbered REPL prompts (`[1]>` onward)
plus a 46-prompt Lua appendix (numbered from `[1000]>`).
Everything was executed against the real code; outputs
shown are real. Lectures mix lab blocks (prompts + check
questions) with theory and real-world sections; each ends
with exercises that reuse its prompts. One thread runs
through everything: reasoning from small samples — what
they show, what they hide, how much to trust them.

**Setup** (lecture 1 walks through this):

    git clone http://tiny.cc/lull lull
    git clone http://github.com/timm/moot ~/gits/moot
    cd lull && lua -i

Source files: [lib.lua](http://tiny.cc/lull#file-lib-lua) (helpers),
[lull.lua](http://tiny.cc/lull#file-lull-lua) (AI primitives),
[lapps.lua](http://tiny.cc/lull#file-lapps-lua) (applications) —
each a few hundred lines. Words in SMALL CAPS like
[ACQ](#glossary) are defined in the [glossary](#glossary),
cited in full in the [references](#refs); new to Lua? start
with the [Lua 101 appendix](#appendix); test yourself
against the [revision guide](#quiz) — each question unlocks
at a numbered prompt.

## Contents

| # | lecture | REPL | ideas |
|---|---------|------|-------|
| 1 | [Getting started](#l1) | 1-22 | BETS, SIMP, CONF, CSV, LIL, SEED |
| 2 | [Lists + incremental stats](#l2) | 23-45 | WEL, ENT, CLT, PDF/CDF |
| 3 | [Summaries: Num, Sym, Data](#l3) | 46-70 | NUM/SYM, POLY, NOIR |
| 4 | [Distance is all you need](#l4) | 71-95 | DIST, D2H, KNN, ZIT |
| 5 | [Naive Bayes + k-means](#l5) | 96-123 | NB, MEST, ACC, KM, XVAL |
| 6 | [Cuts, trees, interpretability, causality](#l6) | 124-146 | CUT, TREE, XPLN, INTERP, LADDER |
| 7 | [Projections, synthesis, anomalies](#l7) | 147-171 | FMAP, SYNTH, ANOM, MFID |
| 8 | [Mutation + (1+1) search](#l8) | 172-197 | MUT, SURR, SA, LS, MH |
| 9 | [Populations, racing, SBSE](#l9) | 198-220 | GA, DE, RACE, GP, PARETO, SBSE, APR |
| 10 | [Active learning + honest stats](#l10) | 221-261 | ACQ, BOB, EFF, KS, SAMP, TIER, BO, THOM |
|   | [Revision guide](#quiz) | gates 4-233 | 100 exam questions: recall + bug-hunt |
|   | [Answers](#answers) | | worked answers to all 100 |
|   | [Glossary](#glossary) | | all 51 acronyms |
|   | [Lua 101](#appendix) | 1000-1045 | just enough Lua, hands on |
|   | [References](#refs) | | every citation, with links |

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

**Where this bites.** A real product-line table in tonight's
data repo (SS-X) has 86,000 rows of configurations over 88
options. One open-source database exposes more option
combinations than there are stars in the observable
universe. Nobody reasons about such spaces unaided;
"configurability is a liability without tool support". The
tools start here.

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

One more framing tool, used all course. Every algorithm you
will meet is a BET about the shape of the search space.
Hill climbing (walk greedily uphill) bets that small steps
give small changes in solution quality; crossover (splice
two good candidates) bets that good solutions are built
from separable good parts; surrogate methods bet that a
cheap stand-in model can replace a dear evaluation. Bets can be wrong, per task — and that makes
optimizer choice an EXPERIMENT, not a brand preference.
Watch for "today's bet" notes at each algorithm.

> **BETS — optimizers are falsifiable bets.** The choice of
> optimizer is not a choice between names; it is a choice
> between beliefs about the landscape, and each belief can
> be tested. When a method loses, you learned a property of
> your task. Menzies 2026 (egs.pdf).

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

## 1.6 Preview: the whole movie

Fair warning: the next three lectures are groundwork —
lists, statistics, tables, distance. Worth doing properly,
but you signed up for AI. So here is where this road goes,
run from your shell right now, zero understanding required:

    $ lua lull.lua --tree
        n     Lbs-   Acc+   Mpg+  disty  tree
       32  3001.38  15.43  24.06   0.52  .
       16  2264.44  16.84  30.62   0.32  Clndrs <= 4
    +   8  2050.88  17.36  33.75   0.26  |  Volume <= 98
        8  2478.00  16.31  27.50   0.38  |  Volume > 98
        4  2334.25  16.80     30   0.30  |  |  Volume <= 112
        4  2621.75  15.83     25   0.46  |  |  Volume > 112
    -  16  3738.31  14.03  17.50   0.73  Clndrs > 4

A decision tree that found the good cars (`+`) and the bad
ones (`-`) from 32 labels — built by lecture 6's code. And:

    $ lua lapps.lua --race
    who      eval  gen  disty     Lbs-   Acc+   Mpg+
    average     -    -   0.50  2970.42  15.57  23.84
    ga          1    1   0.61     2330  13.50     20
    de          1    1   0.45     2620  14.40     30
    ga          3    1   0.15     1955  20.50     30
    ga         10    1   0.11     2110  19.20     40
    de         59    2   0.09     1975  19.40     40

Four optimizers racing; a near-optimal car by evaluation 59
of 2000+ — lecture 9's code. Every line of both programs
will be yours: the tree costs ~40 lines, the race ~80, and
they stand on the ~150 lines of "groundwork" we start now.
That ratio is the course: the boring parts ARE the AI.

**Check:** both commands run before you understand them.
What, in lecture 1 terms, made that possible? (Hint: `[5]`,
`[15]`.)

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
4. Field trip: `lua lib.lua -t $MOOT/optimize/config/SS-X.csv --the`
   then count its rows with the `[17]` loop. (86,058 — and your
   laptop shrugged.)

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

**Where this bites.** Project-health dashboards watch
streams of repository metrics — commits, churn, issue
close-times — and must summarize them as they fly past,
in constant memory. Today's thirty lines of list and stats
helpers are that machinery.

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

Two pictures of any distribution recur all course, so fix
them now. The PDF (probability density) is the histogram's
smooth limit: its height at x says how COMMON values near x
are; the gaussian's bell is a pdf. The CDF (cumulative
distribution) at x answers a different question: what
FRACTION of values fall at or below x? It runs 0 to 1,
always rising; medians and percentiles are just the CDF
read sideways. Watch for both: lecture 4's norm squashes
values through a gaussian-shaped CDF; lecture 5's `like`
reads heights off a gaussian PDF; lecture 7's anomaly
detector reports positions on an empirical CDF; lecture
10's KS test measures the gap between two CDFs.

> **PDF/CDF — density vs cumulation.** pdf(x) = how common
> is x; cdf(x) = what fraction sits at or below x. Same
> distribution, two views: heights answer likelihood
> questions, cumulations answer rank and percentile
> questions. en.wikipedia.org/wiki/Cumulative_distribution_function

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

**Coming attraction:** `lua lapps.lua --kmeans` — lecture 5
clusters cars using nothing but this lecture's sort, shuffle,
and Welford.

**Exercises.**

1. Redo `[34]`-`[37]` over the `Lbs-` column of auto93.csv
   (column 6; reuse the csv loop from `[17]`).
2. Time `l.keysort` vs naive comparator-sort on 10,000 random
   rows where the key calls `math.exp` twice. (os.clock.)
3. Plot (by hand) `l.ent{a=k, b=100-k}` for k = 0,10,...,100.
   Where is the peak, and why?
5. Field trip: welford the first numeric column of
   $MOOT/optimize/process/pom3a.csv (20,000 software-process
   simulations). mu, sd?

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

**Where this bites.** The MOOT repo holds 124 optimization
tasks from recent SE papers — config tuning, process
models, effort estimation — from 197 to 86,000 rows, 3 to
88 options. All share one shape: a CSV whose header names
inputs and goals. Today you build the type that eats all
124: summaries in O(columns), however many the rows.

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

**Coming attraction:** the Num and Sym you just built are the
entire data layer: `lua lull.lua --bayes` (lecture 5) and
`lua lull.lua --tree` (lecture 6) run on nothing else.

**Exercises.**

1. Build a Num over `Acc+` (column 7) of auto93 two ways:
   with `m.adds` + csv, and with `m.Data.new` + reading
   `d.cols.all[7]`. Same mu?
2. Make `weird.csv` with header `{"Up+","downX","size"}`.
   Check which columns land in x and y.
3. `d:clone(l.slice(d.rows,1,50))` — how do the centroids
   `[67]` shift? Why?
4. Field trip: `m.Data.new` on
   $MOOT/optimize/config/SQL_AllMeasurements.csv. How many x
   columns, y columns, rows? What did the header tell you for
   free?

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

**Where this bites.** Apache's server config table in MOOT:
192 configurations, each labeled with response time versus
CPU load. "Which config is best?" needs one number per row
that respects BOTH goals — and "which configs are similar?"
needs a distance that mixes numbers and symbols. Both ship
today.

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
gaussian CDF; the clamp at +-3 sd tames outliers. In
[PDF/CDF](#glossary) terms, norm(v) answers: what fraction
of this column sits below v?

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
> normed numerics + Hamming (count the mismatches) over
> symbolics + pessimistic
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
> "Pareto domination" (a beats b only if no worse on every
> goal, better on one — lecture 9); gives a total order
> even on trade-offs.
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

**Coming attraction:** distance is the last foundation. From
here every lecture is AI: `lua lapps.lua --acquire` already
runs on what you now know.

**Exercises.**

1. Find the two most similar cars in auto93 (min distx over
   all pairs — a double loop is fine at n=398).
2. Sort all rows by dy and print the top 5 and bottom 5 with
   `l.o`. Sanity-check them against your intuition.
3. For 50 random pairs, compare `dy(a) < dy(b)` with
   `m.better(d,a,b)`. How often do D2H and ZIT disagree?
4. Field trip: load
   $MOOT/optimize/config/Apache_AllMeasurements.csv; find its
   best and worst configs by dy (`[83]`/`[85]` style). Read
   them aloud: do they make engineering sense?

[contents](#contents)

---

<a name="l5"></a>
# Lecture 5: Two Classics — Naive Bayes and k-means

Sixty lines of code buys two famous learners: a Naive Bayes
classifier (supervised: learn from labels) and k-means
clustering (unsupervised: find structure without labels).
Both are thin loops over the machinery you already know:
Num/Sym summaries and distance.

**Where this bites.** Defect predictors and test-triage
bots are mostly classifiers under the hood — and in study
after study, naive Bayes remains the embarrassing baseline
that fancier models barely beat. Meanwhile workload
clustering (group similar configs, tune one per group) is
k-means wearing overalls. Both, today, in 60 lines.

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

(The `prior` argument is the class's base rate — what
fraction of all rows belong to the class asking; 0.5 here
is a placeholder until `[108]` supplies real ones.)
`[98]`: most cars are American (origin 1). `[102]`: an 80-mpg
car is ten-billion-to-one against, under this data. Note the
direction of the question: like reads HEIGHTS off the
gaussian pdf — "how common is this value?" — where lecture
4's norm read positions off the CDF ([PDF/CDF](#glossary)).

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
4. Field trip: kmeans (k=8) on
   $MOOT/optimize/config/SS-A.csv; print each cluster's
   centroid. Are the clusters' y-goals (`[119]` style)
   genuinely different?

[contents](#contents)

---

<a name="l6"></a>
# Lecture 6: Explanation — Cuts and Trees

Lecture 4 scored rows; this lecture explains the scores. We
discretize columns into candidate splits ("cuts"), pick the
cut that best separates good from bad, and recurse: a
decision tree. The payoff at `[140]` is a 13-line summary of
398 cars that you can read aloud to a manager.

**Where this bites.** A tuner tells a DBA: "flip these
three knobs on the production database." No competent DBA
obeys an unexplained model. The deliverable that survives
that meeting is not a score — it is a small tree the DBA
can read, argue with, and sign off on. Building it is
today's work.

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
type is pluggable — `m.Num.new` here (predicting a number — "regression" — on
[D2H](#glossary)), `m.Sym.new` for predicting a label
("classification"), where "spread" becomes entropy
([ENT](#glossary)).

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
4. Field trip: grow and `show` a tree (leaf=30) over
   $MOOT/optimize/config/X264_AllMeasurements.csv. Which two
   options dominate video-encoder performance?

[contents](#contents)

---

<a name="l7"></a>
# Lecture 7: Scale-Up — Random Projections, Synthesis, Anomalies

Lecture 6's tree consulted the y goals at every split:
supervised, and O(columns x rows x cuts) per level. This
lecture builds trees that never look at y, in near-linear
time — then spends the savings on two applications: making
fake data, and catching weird data.

**Where this bites.** That 86,000-row config table cannot
be exhaustively labeled. The bet of an entire family of
recent SE optimizers (SWAY, LINE, EZR) is that such spaces
COLLAPSE: most rows live in a few low-dimensional regions,
so a handful of well-placed probes maps the whole table.
Today you build that family's engine.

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

*Today's bet ([BETS](#glossary), A7): big spaces collapse to a few low-dimensional regions, so sparse geometric probes suffice. Falsified when all dimensions interact globally.*

> **FMAP — random projections / fastmap.** Distance to two
> far poles is a cheap 1-D embedding of structure; recursing
> on it gives O(n log n) clustering. Faloutsos & Lin 1995;
> kin to Johnson-Lindenstrauss and random-projection LSH.

**Check:** `ftree` sampled `cap` rows with replacement. What
goes wrong (subtly) in `[157]`'s counts if cap >> #rows?

## 7.3 sample: synthetic rows

To make a plausible fake row: pick a leaf of the ftree (a
coherent region), grab three of its rows a,b,c, and blend
them, dimension by dimension, with the formula `a + F*(b-c)`
(borrowed from differential evolution, an optimizer we meet
properly in lecture 9).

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
for every training row. Output is a CDF position ([PDF/CDF](#glossary)): ~0.5 =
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
land in a tail — synthesis mostly stays inside the regions
the real data occupies (its "manifold").

> **ANOM — anomaly = far from neighbors.** Score novelty by
> local distance, calibrate on training data, alarm on the
> tails. Same machinery as kNN + ftree; no labels needed.
> Kin to LOF (Breunig 2000) and isolation forests.

**Check:** `det` uses `the.p` and norm's +-3 sd clamp. Which
of the two keeps `[169]` from being even closer to 1.0?

## 7.5 Theory: spend evaluations like a search committee

This lecture's `cap` (sample before building) is one
instance of a general principle: don't spend equal effort
on all candidates. The literature on tuning learners' own
config knobs ("hyperparameters") made it famous. SUCCESSIVE HALVING: give n candidates a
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
4. Field trip: ftree + anomalyDetector over
   $MOOT/optimize/process/coc1000.csv; score 50 synth rows.
   Saner or stranger than auto93's 5/50 (`[171]`)?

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

**Where this bites.** Compiler-flag tuning is the classic
rugged landscape: one boolean flag flips a code path and
performance falls off a cliff. Greedy walking dies there —
which is why this lecture's two searchers differ exactly in
their willingness to step downhill. Each evaluation in that
world is a recompile plus a benchmark; budgets are real.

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

*The surrogate bet ([BETS](#glossary), A5): a cheap model can stand in for a dear evaluation. Falsified when training labels are themselves too costly, or workload drift forces retraining.*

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

*Today's bet ([BETS](#glossary), A1): the landscape is locally continuous — small steps, small changes. Falsified by rugged surfaces (compiler flags), which is why SA also gambles downhill.*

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

*Restart's bet ([BETS](#glossary), A2): escape needs memory or a fresh start, not tolerance. Falsified when whole neighborhoods are flat (test-suite minimization).*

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
4. Field trip: race sa vs ls on
   $MOOT/optimize/process/xomo_flight.csv (`-t` flag). Does
   the rugged-landscape story (`[191]` vs `[196]`) replay on
   a 23-option process model?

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

**Where this bites.** GenProg repaired real bugs by
evolving patches — and also showed the failure mode:
crossover happily splices two half-patches that edit the
same line, producing nonsense. Test-suite minimization
shows the opposite trap: remove any single test and
coverage barely moves, so greedy search sees a flat plain.
Today's operators are bets about which world you are in.

## 9.1 ga: a population stepper

`a.ga(d, better)` returns a stepper closure; each call evolves
one generation and returns `(gen, pop, ref)`. Inside: mutate
everyone ([MUT](#glossary)), select parents by tournaments
(draw `the.tour` members at random, keep the one the
`better` predicate — here [ZIT](#glossary) via kNN snapping
— likes most), then single-point crossover. `ref` is a stash of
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

*Today's bet ([BETS](#glossary), A3): good solutions are made of good parts that recombine. Falsified when parts couple — program-repair patches editing the same line.*

> **GA — genetic algorithm.** Population + selection +
> crossover + mutation. Crossover recombines partial
> solutions ("building blocks"); tournaments apply selection
> pressure without global sorting. Holland 1975, Goldberg
> 1989.

**Check:** with `the.tour=5`, what is the chance the WORST
of 50 rows survives one tournament? (Rough estimate.)

## 9.2 de: steady-state evolution

Differential evolution ("steady-state": members are replaced
one at a time as kids beat parents, not wholesale once per
generation): each member spawns a kid via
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

*The Pareto bet ([BETS](#glossary), A4): objectives are incomparable, keep the whole frontier. Wasteful when preferences are actually clear.*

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
4. Field trip: full `--race` on
   $MOOT/optimize/process/nasa93dem.csv (93 historical NASA
   projects). Who finds a good project plan first, and by
   which eval?

[contents](#contents)

---

<a name="l10"></a>
# Lecture 10: Less Is More — Active Learning and Honest Stats

Final lecture. Two endings: first, the engineering payoff —
optimization when LABELS, not CPU, are the scarce resource;
second, the scientific duty — how to claim "method A beats
method B" without lying to yourself.

**Where this bites.** A recent tournament (egs.pdf in the
repltut repo) raced 21 optimizers across 90+ MOOT tasks at
three label budgets. The winner MIGRATES with budget: cheap
warm-start sampling wins when labels are scarce; DE takes
over as budgets grow; no single method wins everywhere; and
random search embarrasses two fashionable samplers. Budget
is a first-class variable — and today's tools are how you
act on that.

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

## 10.3 Same or different? The mechanics

Stochastic methods give distributions, not numbers. Before
claiming A beats B you need machinery that compares SAMPLES
— and you need to know that machinery's moving parts, or it
will lie to you. Start tiny, where you can check by hand.
Cliff's delta asks: if I draw one value from each list, how
often does one side win? (Scaled: 0 = coin flip, 1 = total
separation.) KS asks: how far apart do the two cumulative
distributions ever get?

```
[235]> l.cliffsDelta({1,2,3}, {1,2,3})
0.0
[236]> l.cliffsDelta({1,2,3}, {4,5,6})
1.0
[237]> l.cliffsDelta({1,2,3,4}, {3,4,5,6})
0.75
[238]> l.ks({1,2,3}, {4,5,6})
1.0
[239]> l.ks({1,2,3,4}, {3,4,5,6})
0.5
```

KS deserves its own definition, because it is the course's
only two-sample shape test. Draw both samples' CDFs
([PDF/CDF](#glossary)) on one axis: each is a staircase
climbing 0 to 1. The KS statistic is the LARGEST VERTICAL
GAP between the staircases, anywhere. Identical samples:
staircases overlap, gap 0 (`[238]` inverted). Disjoint
samples: one staircase finishes before the other starts,
gap 1. The decision rule scales with sample size —
`l.same` uses gap <= 1.36*sqrt((n+m)/(n*m)), the classic
95% threshold — because small samples wobble more, so they
get more slack.

> **KS — Kolmogorov-Smirnov test.** Max vertical gap
> between two empirical CDFs; distribution-free (no
> gaussian assumptions); threshold shrinks as samples grow.
> Pairs with [EFF](#glossary): KS asks "plausibly
> different?", delta asks "different enough to care?".
> en.wikipedia.org/wiki/Kolmogorov%E2%80%93Smirnov_test

Identical lists: 0. Disjoint: 1. Half-overlapping: in
between, and you can verify `[237]` with a pencil (16 cross
pairs; count wins each way). Now the lesson most people
never get taught — the NOISE FLOOR. Draw two samples from
the SAME distribution and delta is not zero:

```
[240]> math.randomseed(l.the.seed);
[241]> mk = function(off) u = {}; for i = 1, 50 do u[i] = math.random() + off end; return u end
[242]> xs, ys, zs = mk(0), mk(0), mk(0.3)
[243]> l.cliffsDelta(xs, ys)
0.3648
[244]> l.cliffsDelta(xs, zs)
0.6424
[245]> l.same(xs, ys)
true
[246]> l.same(xs, zs)
false
```

`[243]`: two samples of the same uniform noise show delta
0.36 at n=50. Anyone eyeballing "0.36 > 0" would declare a
difference that does not exist; `l.same`'s thresholds
(cliffs 0.195 is the small/medium border, plus the KS gate
scaled by sample size) are calibrated to shrug at exactly
this. Shift one sample by 0.3 (`[244]`, `[246]`) and both
gates open.

How much you can see depends on how much you sampled:

```
[247]> mkn = function(n, off) u = {}; for i = 1, n do u[i] = math.random() + off end; return u end
[248]> math.randomseed(l.the.seed);
[249]> s1, s2 = mkn(10, 0), mkn(10, 0.1)
[250]> l.same(s1, s2)
true
[251]> b1, b2 = mkn(1000, 0), mkn(1000, 0.1)
[252]> l.same(b1, b2)
false
[253]> l.same(b1, b2, 0.2)
true
```

The same 0.1 shift is invisible at n=10 (`[250]`) and
glaring at n=1000 (`[252]`). Neither answer is wrong: tests
do not measure truth, they measure truth-given-this-much-
data. And `[253]` is the engineer's last word: an `eps`
argument that says differences under 0.2 are too small to
act on, however statistically real. Statistics proposes;
engineering disposes.

> **SAMP — everything is a sample.** This whole course is
> sampling: anys and shuffle (L2), ftree's cap (L7), kpp's
> few, acquire's budget (L10), and these tests. A sample's
> size sets what you can detect ([250] vs [252]); its
> source sets what you can generalize to. Every claim you
> make is a claim about a sample — say which one. Cohen
> 1990.

> **EFF — effect size before significance.** With enough
> samples, ANY difference is "significant"; the question is
> whether it is big enough to care. Cliff's delta + a
> nonparametric test is the standard prescription for
> stochastic SE experiments. Arcuri-Briand 2011.

**Check:** `l.same` also takes an `eps` "good enough" gap.
Why does engineering need that knob even when statistics
says "different"?

## 10.4 topTier: rank the optimizers honestly

The final tool: given `{name -> list of scores}`, sort by
mean, then walk down adding methods while they are
statistically `same` as the best. Everything in the returned
tier is "tied for first"; everything else lost.

```
[254]> l.the.budget1, l.the.dot = 256, 1e9
[255]> t = {sa = {}, ls = {}}
[256]> for s = 1, 5 do math.randomseed(s); t.sa[s] = y(a.track("sa", a.sa(d), d.cols, d.rows)) end
[257]> for s = 1, 5 do math.randomseed(s); t.ls[s] = y(a.track("ls", a.ls(d), d.cols, d.rows)) end
[258]> l.o(l.sort(t.sa))
{0.09, 0.09, 0.09, 0.09, 0.15}
[259]> l.o(l.sort(t.ls))
{0.07, 0.09, 0.14, 0.15, 0.27}
[260]> tier = l.topTier(t, nil, l.the.eps, l.the.cliffs, l.the.ksconf)
[261]> l.o(tier)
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

**Check:** rerun `[256]`-`[261]` with 20 seeds. Does ls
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

THOMPSON SAMPLING, the other classic, treats each option as
a slot-machine "arm" and keeps a posterior for each — a
belief about its payoff, updated as evidence arrives — then
picks by sampling from those beliefs — exploration emerges
from posterior noise rather than an explicit bonus. EZR's
acquire differs on three axes: it models a LANDSCAPE, not
independent arms (two NB classes over x-space, not one
posterior per candidate); its score is a likelihood RATIO,
not a sampled value; and its argmax is deterministic given
the data ([SEED](#glossary) still matters for shuffles).
The punchline of this whole research line: on MOOT-class
problems, that two-class NB acquirer — a dozen lines, none of
the GP machinery to configure — keeps landing within noise of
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

REPL prompts covered: 221-261. acquire turns NB into a label
shopper ([ACQ](#glossary)); bob chains acquire + tree +
check into near-optimal results from ~30 labels
([BOB](#glossary)); cliffs + ks decide same-vs-different on
distributions ([EFF](#glossary)); topTier turns repeated
runs into an honest leaderboard ([TIER](#glossary)).

**Exercises.**

1. By hand: list the 16 cross-pairs of {1,2,3,4} and
   {3,4,5,6}; count wins each way; verify `[237]`'s 0.75.
2. Find the flip point: for n in {10,20,40,80,...}, when
   does `l.same(mkn(n,0), mkn(n,0.1))` first go false?
   Repeat with shift 0.05. State the pattern ([SAMP]
   (#glossary)).
3. Seed shopping: run `l.same(mk(0), mk(0))` for seeds
   1..50. How often does the gate false-alarm on identical
   distributions? Why is hunting for the seeds where it
   fails (then reporting only those) a research crime?
4. topTier sensitivity: build t with four methods of equal
   mean but spreads sd, 2sd, 4sd, 8sd. Who makes the tier?
   Now shift one mean by 0.1*sd. Who drops out, and at what
   n?

5. Sweep `the.budget` in {10, 20, 40, 80} for `a.bob`, 20
   repeats each. Plot mean win vs labels spent. Where is
   the knee?
6. Run `lua lapps.lua --acq` on five different optimize/
   CSVs from $MOOT. Which datasets resist budgeted
   optimization, and what do they have in common?
7. Capstone: race ga/de/sa/ls on 20 seeds, collect final
   distys, and produce the topTier table. Write one
   paragraph, citing [EFF](#glossary) and [TIER](#glossary),
   defending your conclusion.
8. Corpus survey: write ~15 lines that load every
   $MOOT/optimize CSV and print #rows, #x, #y, binning
   each axis into small/med/hi. Which data shapes are
   over-represented? That sampling bias bounds every claim
   in this course — say so in your capstone write-up.
9. Field trip: `lua lapps.lua -t
   $MOOT/optimize/config/SS-A.csv --acq` — the one-line
   budget-aware optimizer report. Then the same for two more
   config tables. Stable win scores?

[contents](#contents)

---

<a name="glossary"></a>
# Glossary

51 ideas, each introduced by exactly one vignette at its
first use. SE principles trace to the course review notes
(tiny.cc: guru26spr review/one.md); AI principles cite a
primary source.

| acro | expansion | one-liner | first use | ref |
|------|-----------|-----------|-----------|-----|
| ACC | scores beyond accuracy | pd/pf/precision per class; accuracy lies under imbalance | [L5.3](#l5) | Fawcett 2006 |
| ACQ | active learning | spend the label budget on rows the model most wants | [L10.1](#l10) | Settles 2009 |
| ANOM | anomaly detection | calibrated distance-to-neighbors; alarm on CDF tails | [L7.4](#l7) | Breunig 2000 |
| APR | automated program repair | search/synthesize/generate patches; validation rules the cost | [L9.6](#l9) | Weimer 2009 |
| BETS | optimizers are bets | each method assumes a landscape shape; assumptions are testable | [L1.0](#l1) | Menzies 2026 |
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
| KS | Kolmogorov-Smirnov | max gap between two empirical CDFs; distribution-free | [L10.3](#l10) | Kolmogorov 1933 |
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
| PDF/CDF | density vs cumulation | pdf = how common is x; cdf = fraction at or below x | [L2.5](#l2) | Feller 1968 |
| POLY | polymorphic add | one add/mid/spread protocol for every summary type | [L3.3](#l3) | guru26spr |
| RACE | evals-to-quality | merge optimizers onto one best-so-far timeline | [L9.4](#l9) | guru26spr |
| SA | simulated annealing | accept bad moves early, almost never late | [L8.4](#l8) | Kirkpatrick 1983 |
| SAMP | everything is a sample | sample size sets what tests can see; source sets generality | [L10.3](#l10) | Cohen 1990 |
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

Full citations with links: [references](#refs).

[contents](#contents)

---

<a name="appendix"></a>
# Appendix: Lua 101

Everything the 261 lecture prompts assumed about Lua, as its
own mini-tutorial: 46 more REPL events (numbered from 1000,
so lecture edits never renumber them), `[1000]`-`[1045]`. Run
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
[1000]> x = 10
[1001]> x * 2.5
25.0
[1002]> type(x)
number
[1003]> 10 // 3
3
[1004]> 2^10
1024.0
[1005]> "abc" .. 123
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
[1006]> t = {10, 20, 30}
[1007]> #t
3
[1008]> t[#t+1] = 40
[1009]> table.concat(t, ",")
10,20,30,40
[1010]> d = {name="lull", n=3}
[1011]> d.name
lull
[1012]> print(d.missing)
nil
[1013]> for i,v in ipairs(t) do print(i, v) end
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
[1014]> n = 0
[1015]> for i = 1, 10, 2 do n = n + i end
[1016]> n
25
[1017]> big = 99 > 10 and "big" or "small"
[1018]> big
big
```

`[1017]` is Lua's ternary: `and`/`or` short-circuit AND
return their operands, so `cond and a or b` picks a or b —
with one trap: it breaks if `a` is false or nil. You saw it
throughout the sources (`Data.tree`, `l.o`, `m.tabulate`).
Also everywhere in lull: `x = x or default`.

**Check:** rewrite `[1017]` so it is correct even when the
"then" value is `false`.

## A.4 Functions and closures

Functions are ordinary values: store them, pass them, return
them. A function returning a function captures the enclosing
locals — a closure. This is lull's main structuring tool:
`l.lt(2)` builds comparators, `d:dxdy()` builds distance
views, every optimizer in lapps.lua is a closure ("stepper")
remembering its own population.

```
[1019]> add = function(a, b) return a + b end
[1020]> add(3, 4)
7
[1021]> counter = function() local n = 0; return function() n = n + 1; return n end end
[1022]> c1 = counter()
[1023]> c1()
1
[1024]> c1()
2
[1025]> spread = function(...) return select("#", ...), ... end
[1026]> spread("a", "b")
2	a	b
```

`[1021]`-`[1024]`: each call to `counter()` makes a fresh,
private `n` — state without objects. `[1025]`: `...` is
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
[1027]> ("%s=%d"):format("age", 42)
age=42
[1028]> ("hello world"):match("(%w+) (%w+)")
hello	world
[1029]> ("a,b,c"):gsub(",", ";")
a;b;c	2
[1030]> ("v1.2.3"):match("%d+")
1
[1031]> nums = {}; for k in ("10 20 30"):gmatch("%d+") do nums[#nums+1] = k end
[1032]> table.concat(nums, "+")
10+20+30
```

`match` returns captures (`[1028]`: two of them); `gsub`
returns the new string AND the replacement count (`[1029]`);
`gmatch` iterates all hits — that is exactly how `l.csv`
splits rows (`s:gmatch"[^,]+"`) and how `l.boot` reads
defaults out of the help text (`"%-%-(%w+)=(%S+)"`,
[CONF](#glossary)).

**Check:** why does `[1030]` return `1` rather than `1.2.3`?
What pattern WOULD capture `1.2.3`?

## A.6 Metatables: objects in five lines

A metatable customizes a table's behavior. The only field
you need for this course: `__index` — "if a key is missing,
look it up over there". Point instances' `__index` at a
class table and you have methods + inheritance:

```
[1033]> Account = {}
[1034]> Account.__index = Account
[1035]> function Account.new(b) return setmetatable({balance=b}, Account) end
[1036]> function Account.add(i, v) i.balance = i.balance + v; return i.balance end
[1037]> acc = Account.new(100)
[1038]> acc:add(50)
150
[1039]> acc.balance
150
[1040]> getmetatable(acc) == Account
true
```

`acc:add(50)` is sugar for `acc.add(acc, 50)` — the colon
passes the receiver as a first argument that the sources
conventionally call `i`. Now read lib.lua's entire object
system: `function m.new(mt,t) mt.__index=mt; return
setmetatable(t,mt) end` — `[1034]`+`[1035]` in one line. Every
Num, Sym, Cols, Data, Cut in the course is exactly an
`[1037]`.

**Check:** in `Sym.cuts(i,rows)` (lull.lua), which call
syntax reaches it — dot or colon — and what is `i` there?

## A.7 Errors, load, modules

`error` throws; `pcall(f)` calls f in protected mode,
returning ok plus either results or the error message. Code
is data: `load(s)` compiles a string to a function (the
tutorial harness that generated these very traces is 25
lines around one `load`).

```
[1041]> ok, err = pcall(function() error("boom") end)
[1042]> ok, err
false	[string "ok, err = pcall(function() error("boom") end)..."]:1: boom
[1043]> f = load("return 2 + 3")
[1044]> f()
5
[1045]> (pcall(require, "no_such_module"))
false
```

(The noisy `[string "..."]` prefix in `[1042]` names the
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

---

<a name="quiz"></a>
# Revision Guide: 100 Exam Questions

Each question is numbered by its REPL gate: once you have
grokked prompt `[N]`, you can answer every question numbered
up to N. Each has two parts, deliberately at the two ends of
Bloom's hierarchy. Part **a** is definitional — attempt it
from MEMORY first, then check the [glossary](#glossary);
recall practice beats re-reading. Part **b** shows a tiny
snippet of the real codebase with ONE planted error: name
the error, its consequence, and the fix — describe the fix
in English; never write Lua. [Answers](#answers) follow; a
further 20 questions (gates 236-1045) are held back for the
exam itself.

**Q4** — a. What two things does `require"lib"` do the first
time, and what does it do the second time?
b.
```lua
function m.boot(eg,b4,name,help)
  for k,v in m.section(help,"options"):gmatch"%-%-(%w+)=(%S+)" do
    the[k]=m.thing(v) end
  if (arg[0] or ""):find(name.."%.lua$") then
    m.main(eg,b4,name,help) end end
```

**Q5** — a. Where do the defaults in `l.the` come from, and
what is that pattern called ([CONF](#glossary))?
b.
```lua
function m.o2(s,x) print(s.." =", m.o(x)) end
```

**Q7** — a. Why does one shared `the` table serve all three
source files?
b.
```lua
function m.thing(s)
  return s=="true" or (tonumber(s) or s) end
```

**Q9** — a. State the [CSV](#glossary) header protocol rules
for `Lbs-`, `HpX`, and `origin`.
b.
```lua
function m.trim(s) return s:match"^%s*(.*)%s*$" end
```

**Q11** — a. What does `l.thing"42"` return, and why does
its TYPE matter downstream?
b.
```lua
function m.path(s,    home)
  home = os.getenv"HOME" or "~"
  s = s:gsub("%$MOOT",
             os.getenv"MOOT" or home.."/gits/moot")
  return (s:gsub("~",home)) end
```

**Q13** — a. `l.o{b=2,a=1}` prints `{a=1, b=2}`. Why does it
sort the keys ([SEED](#glossary) is involved)?
b.
```lua
function m.csv(filename,    f)
  filename = m.path(filename)
  f = io.open(filename)
  return function(    s,u)
    s = f:read()
    if s then
      u={}; for x in s:gmatch"[^,]+" do
              u[1+#u] = m.thing(m.trim(x)) end
      return u
    else f:close() end end end
```

**Q15** — a. `l.csv` is an iterator, not a loader. What does
that buy on an 86,000-row file?
b.
```lua
    if line:match"^%s*%-" then print("  "..line) end
-- from m.flags: prints option lines of a help section
```
(Suppose the pattern were `"%-"` instead. Same three
questions.)

**Q18** — a. Why is row count at `[18]` 399 when the table
has 398 cars?
b.
```lua
function m.run1(eg,the,    ok,flag,msg)
  ok, flag, msg = pcall(eg)
  if not ok      then return "ERR "..tostring(flag) end
  if flag==false then return tostring(msg) end end
```

**Q22** — a. Define [SEED](#glossary)ed randomness; why must
stochastic course results be rerunnable?
b.
```lua
elseif txt:sub(1,2)=="--" then
  key = txt:sub(3)
  the[key] = m.thing(a[n+1] or "")
  tSet = syncTest(key,tSet); n=n+2
-- from m.main: parse "--flag value"
```

**Q24** — a. What does `l.copy` copy, and what does it NOT
copy (depth, keys)?
b.
```lua
function m.sort(t,fn) table.sort(t,fn) end
```

**Q26** — a. Why `l.sort(l.copy(t))` rather than `l.sort(t)`
in `[24]`?
b.
```lua
function m.push(t,x) t[1+#t]=x; return t end
```

**Q27** — a. `l.map(t, fn)`: what is fn, and what Lua
feature makes passing it possible?
b.
```lua
function m.map(t,fn,    u)
  u={}; for _,v in pairs(t) do u[1+#u]=fn(v) end; return u end
```

**Q29** — a. Describe decorate-sort-undecorate. Why does
keysort call fn only n times?
b.
```lua
function m.keysort(t,fn,cmp,    d)
  d = function(x) return {fn(x),x} end
  return m.map(m.sort(m.map(t,d),(cmp or m.lt)(2)),m.nth(2)) end
```

**Q31** — a. `l.slice(t,1,-2)` — what does the negative
index mean?
b.
```lua
function m.slice(t,lo,hi,    u,n)
  n  = #t
  lo = lo or 1; if lo < 0 then lo = n + 1 + lo end
  hi = hi or n; if hi < 0 then hi = n + 1 + hi end
  u={}; for i=lo,hi do u[1+#u]=t[i] end
  return u end
```

**Q33** — a. Why reseed at `[32]` immediately before the
shuffle?
b.
```lua
function m.shuffle(t,    j)
  for i=#t,2,-1 do j=rand(#t); t[i],t[j] = t[j],t[i] end
  return t end
```

**Q35** — a. State Welford's update informally: what three
numbers summarize a stream ([WEL](#glossary))?
b.
```lua
function m.welford(v,n,mu,m2,w,    d)
  w = w or 1
  n=n+w; mu=mu+w*(v-mu)/n; d=v-mu
  return n,mu, m2+w*d*(v-mu) end
```

**Q37** — a. Why is constant-space mean/sd the load-bearing
property for this whole course?
b.
```lua
function m.sd(n,m2) return (m2/(n-1))^0.5 end
```

**Q39** — a. [ENT](#glossary): entropy of `{a=4}`? Of four
equally common symbols? Units?
b.
```lua
function m.ent(t,    e,N)
  e,N=0,0
  for _,n in pairs(t) do N=N+n end
  for _,n in pairs(t) do e=e - n/N * log(n/N) end
  return e end
```

**Q43** — a. `l.bisect(sorted, x)` returns what, and what
must be true of its input?
b.
```lua
function m.bisect(t,x,strict,    lo,hi,mid,go)
  lo,hi = 1,#t
  while lo<hi do mid=(lo+hi)//2
    go = strict and t[mid]<x or (not strict) and t[mid]<=x
    if go then lo=mid+1 else hi=mid-1 end end
  return lo-1 end
```

**Q45** — a. [PDF/CDF](#glossary): which answers "how
common is x?" and which "what fraction lies below x?"
b.
```lua
function m.mode(t,    out,N)
  N=0; for k,n in pairs(t) do if n>N then out,N=k,n end end
  return out end
```
(Hint: when could this return nil incorrectly — and is the
planted risk real for lull's `has` tables?)

**Q47** — a. A Num answers add/mid/spread with which three
statistics?
b.
```lua
function Num.add(i,v,w)
  i.n,i.mu,i.m2 = l.welford(v, i.n, i.mu, i.m2, w)
  return v end
```

**Q49** — a. Why do Sym and Num share the same three verbs
([POLY](#glossary))?
b.
```lua
function Sym.add(i,v,    w)
  if v=="?" or v==nil then return end
  w = w or 1
  i.n, i.has[v] = i.n + 1, w + (i.has[v] or 0) end
```

**Q50** — a. What is `sym.has` after adding
red,red,blue,red — and which field is the mode?
b.
```lua
function Sym.spread(i) return l.ent(i.n) end
```

**Q53** — a. `m.adds(src, it, fn)`: what are the roles of
its three arguments?
b.
```lua
function m.adds(src,it,fn)
  it = it or Num.new()
  if   type(src)=="function"
  then for x in src do it:add(fn and fn(x) or x) end
  else for _,x in ipairs(src or {}) do
         it:add(x) end end
  return it end
```

**Q55** — a. Which column does `Mpg+` land in (x or y), and
what does its `goal` field hold?
b.
```lua
for at,s in ipairs(names) do
  col = (s:match"^[A-Z]" and Num or Sym).new(s,at)
  l.push(i.all, col)
  if not s:find"X" then
    l.push(s:find"[-+!]$" and i.y or i.x, col)
    if s:find"!$" then i.klass = col end end end
-- from Cols.new
```

**Q57** — a. Why does `Cols.add` set `i.mids = nil` before
updating columns?
b.
```lua
function Cols.mid(i)
  return l.map(i.all,function(c) return c:mid() end) end
```
(The real code caches. Same three questions about the
uncached version — is it wrong, or just worse, and when?)

**Q60** — a. What happens to the FIRST row a Data ever
sees, and why is it never in `d.rows`?
b.
```lua
function Data.add(i,row)
  if not i.cols then i.cols = Cols.new(row) end
  i.cols:add(row); l.push(i.rows, row)
  return row end
```

**Q63** — a. `d:clone()` copies what and shares what?
b.
```lua
function Data.clone(i,rows)
  return m.adds(rows or {}, Data.new(i.cols.names)) end
```

**Q66** — a. The centroid at `[67]` is computed how, from
what, at what cost?
b.
```lua
function Num.new(s,at)
  return l.new(Num, {at=at or 0, txt=s or "", n=0, mu=0, m2=0,
                     goal=(s or ""):find"-" and 0 or 1}) end
```

**Q68** — a. [NOIR](#glossary): which scale is `origin`,
which is `Lbs-`, and which statistics does each license?
b.
```lua
function Sym.cuts(i,rows,    seen,cuts,x)
  seen,cuts = {},{}
  for _,r in ipairs(rows) do
    x = r[i.at]; seen[x]=true end
  for v in pairs(seen) do l.push(cuts, cut(i,eq,v,"==","~=")) end
  return cuts end
```

**Q70** — a. Why can lull treat ordinal data as numeric and
mostly get away with it?
b.
```lua
function Num.norm(i,v)
  v = (v - i.mu) / (i:spread() + 1E-32)
  return 1 / (1 + exp(-1.7 * max(-3, min(3, v)))) end
```
**Q72** — a. Why normalize before mixing columns in one
distance ([DIST](#glossary))?
b.
```lua
mpg = d.cols.all[8]
mpg:norm(24)
-- suppose norm used (v-lo)/(hi-lo) over the column's
-- min..max instead of the sigmoid. Same three questions,
-- for a column containing one 1E6 outlier.
```

**Q74** — a. norm answers what question, in
[PDF/CDF](#glossary) terms?
b.
```lua
v1, v2 = c:norm(v1), c:norm(v2)
if v1=="?" then v1 = v2 > 0.5 and 1 or 0 end
if v2=="?" then v2 = v1 > 0.5 and 0 or 1 end
d = d + abs(v1-v2)^p
-- from m.distx, numeric branch
```
(One of the two imputation lines is wrong. Which?)

**Q75** — a. Which columns does `m.distx` use — x, y, or
all — and why?
b.
```lua
function m.distx(cols,r1,r2,  p,    d,n,v1,v2)
  d,n,p = 0,0,p or the.p
  for _,c in ipairs(cols.x) do
    n = n+1
    v1, v2 = r1[c.at], r2[c.at]
    if v1=="?" and v2=="?" then d=d+0
    elseif c.mu then ...
```

**Q78** — a. Define [D2H](#glossary). What row has disty 0?
b.
```lua
function m.disty(cols,row,  p,    d,n)
  d,n,p = 0,0,p or the.p
  for _,c in ipairs(cols.x) do
    n,d = n+1, d + abs(c:norm(row[c.at]) - c.goal)^p end
  return (d/n)^(1/p) end
```

**Q80** — a. At `[84]`, nobody labeled the best car. What
did the work instead?
b.
```lua
best = l.keysort(l.copy(d.rows), dy, l.gt)[1]
-- intent: the BEST car (lowest disty)
```

**Q83** — a. Raising `the.p` toward infinity turns disty
into which function, caring about what?
b.
```lua
return (d/n)^p
-- last line of m.disty
```

**Q86** — a. [KNN](#glossary): where is the "training step",
and what is the model?
b.
```lua
function m.near(cols,query,rows,  p)
  return l.keysort(rows, function(r)
    return m.distx(cols,query,r,p) end) end
```

**Q88** — a. Why does `m.near` park the query itself at the
far end of its result?
b.
```lua
return r==query and 0 or m.distx(cols,query,r,p)
-- the keysort key inside m.near
```

**Q90** — a. What does the `win` view report, and what do
100 and 0 mean?
b.
```lua
win = function(r,    x,rng)
  prep()
  x = y(r)
  rng = mid - lo
  return max(-100, floor(100*(1-(x-lo)/rng))) end
-- from Data.dxdy (two guards removed; name one and answer
-- the three questions for it)
```

**Q93** — a. [ZIT](#glossary) versus [D2H](#glossary): name
one practical difference.
b.
```lua
function m.better(data,row1,row2,    s1,s2,n,w,a,b)
  s1, s2, n = 0, 0, #data.cols.y
  for _,col in pairs(data.cols.y) do
    a, b = col:norm(row1[col.at]), col:norm(row2[col.at])
    w    = col.goal==1 and 1 or -1
    s1   = s1 - exp(w * (a - b) / n)
    s2   = s2 - exp(w * (b - a) / n) end
  return s1/n > s2/n end
```

**Q95** — a. Can `better(a,b)` and `better(b,a)` both be
false? Why (one word: ties)?
b.
```lua
v = d:dxdy()
v.x(r1, r2)
-- suppose dxdy re-read the.p inside each call instead of
-- baking it at creation. A caller changes the.p mid-run.
-- Same three questions.
```

**Q97** — a. `m.like(col, v, prior)`: pdf or cdf? Heights
or fractions ([PDF/CDF](#glossary))?
b.
```lua
function m.like(col,v,prior,    sd,z)
  if not col.mu then
    return (col.has[v] or 0) / (col.n + the.k) end
  ...
```

**Q99** — a. [MEST](#glossary): what disaster does
m-estimate smoothing prevent?
b.
```lua
sd = col:spread(); z = 2 * sd * sd
return exp(-(v-col.mu)^2 / z) / sqrt(pi * z)
-- numeric branch of m.like, on a column where every
-- training value was identical
```

**Q101** — a. NB multiplies many small numbers. What goes
wrong, and what is the standard cure?
b.
```lua
out = prior
for _,c in ipairs(data.cols.x) do
  v = row[c.at]
  if v ~= "?" and v ~= nil then
    v = m.like(c,v,prior)
    if v > 0 then out = out * v end end end
return out
-- m.likes rewritten by a helpful intern
```

**Q103** — a. Why does `m.likes` skip cells holding `"?"`?
b.
```lua
prior = (#data.rows + the.m) / (nRows + the.m * nKlasses)
out = log(prior)
for _,c in ipairs(data.cols.all) do
  ...
-- m.likes, iterating cols.all
```

**Q105** — a. "Ranking, not probabilities": why is that
enough for classification?
b.
```lua
for i,row in ipairs(data.rows) do
  want = row[data.cols.klass.at]
  if not h[want] then h[want] = data:clone(); nKl = nKl+1 end
  h[want]:add(row)
  if i >= wait and nKl > 0 then
    ... cf:add(want, best) end end
-- m.classify, reordered
```

**Q107** — a. [XVAL](#glossary): name the three threats the
ritual counters.
b.
```lua
-- a colleague evaluates a learner by training on all 768
-- diabetes rows, then testing on the same 768 rows,
-- reporting 94% accuracy. Same three questions (the
-- "snippet" is the protocol).
```

**Q110** — a. [ACC](#glossary): define pd and pf. Why does
accuracy mislead at 1% prevalence?
b.
```lua
acc = 100*(tp+tn)/(n+1e-32)
pd  = 100*tp/(tp+fp+1e-32)
-- from Confuse.scores
```

**Q112** — a. k-means alternates which two steps
([KM](#glossary))?
b.
```lua
cents = {}
for _,kid in ipairs(out) do
  cents[1+#cents] = kid.cols:mid() end
-- kmeans, end of one iteration (guard removed)
```

**Q114** — a. Why must the errs sequence at `[118]` be
non-increasing?
b.
```lua
out[l.argmin(cents, function(c)
  return lull.distx(data.cols,c,r,the.p) end, l.gt)]:add(r)
-- kmeans assignment step
```

**Q117** — a. kmeans++ weights candidate seeds by what, and
why squared?
b.
```lua
for _,c in ipairs(out) do
  d = lull.distx(data.cols, t[j], c, the.p)
  if d*d < mn then mn = d*d end end
ws[j] = 1/mn
-- from m.kpp
```

**Q119** — a. Each cluster is a Data clone. What do you get
"for free" from that ([POLY](#glossary))?
b.
```lua
clusters, errs = a.kmeans(d, 5, 8)
-- run twice in one REPL session, no reseed between.
-- Results differ. Same three questions (error is in the
-- protocol, not the library).
```

**Q123** — a. State the test-then-train discipline in one
sentence.
b.
```lua
cf = a.classify(dd, #dd.rows)
-- intent: classify the diabetes table with default warm-up
```

**Q125** — a. A `Cut` is three things: name them
([CUT](#glossary)).
b.
```lua
for j = 1, the.bins do
  v = vs[max(1, floor(j * n / the.bins + 0.5))]
  if v ~= prev then
    l.push(cuts, cut(i,le,v,"<=",">")); prev = v end end
-- Num.cuts loop
```

**Q127** — a. Why percentile-spaced cuts rather than
equal-width?
b.
```lua
for _,r in ipairs(rows) do x = r[i.at]
  if i.op(x, i.val)
  then ls[1+#ls]=r; lsum:add(y(r))
  else rs[1+#rs]=r; rsum:add(y(r)) end end
-- Cut.apply ("?" handling gone)
```

**Q129** — a. Cut.score measures what, weighted how, and
lower means what?
b.
```lua
ls,rs,lsum,rsum = i:apply(rows,y,Sumr)
return (lsum.n*lsum:spread() + rsum.n*rsum:spread())
     / (lsum.n + rsum.n)
-- Cut.score (a guard is gone)
```

**Q131** — a. bestCut is "greedy". What does that mean here
and what does it risk?
b.
```lua
for _,c in ipairs(cols.x) do
  for _,cut in ipairs(c:cuts(rows)) do
    s = cut:score(rows,y,Sumr)
    if s>score then best,score = cut,s end end end
-- m.bestCut inner loops (score starts at huge)
```

**Q133** — a. What two conditions stop the tree recursion
([TREE](#glossary))?
b.
```lua
if cut then
  ls,rs = cut:apply(rows,y,Sumr)
  cut.rows  = rows
  cut.left  = m.bitree(cols,ls,leaf,pick)
  cut.right = m.bitree(cols,rs,leaf,pick)
  return cut end
-- m.bitree (a size check is gone)
```

**Q135** — a. In `[140]`, what do the `+` and `-` marks
flag, ranked by what?
b.
```lua
root = data:tree(y, m.Num.new, the.leaf)
-- intent: a CLASSIFICATION tree on diabetes (klass!)
```

**Q138** — a. [XPLN](#glossary): why does a 13-line tree
sometimes beat a +2%-accurate black box?
b.
```lua
while not node.leaf do
  x = row[node.at]
  node = node.op(x, node.val)
         and node.left or node.right end
return node.rows
-- m.relevant ("?" handling gone)
```

**Q140** — a. [INTERP](#glossary): interpretable vs
explainable — the one-sentence difference?
b.
```lua
ls = m.leafStats(root)
-- a student reports ls.mu as "the tree's accuracy".
-- Same three questions (error is conceptual).
```

**Q142** — a. Name two things the `[140]` tree CANNOT do.
b.
```lua
function m.leafStats(node,fn,ls)
  fn = fn or function(n) return #n.rows end
  ls = ls or Num.new()
  if node.leaf then ls:add(fn(node))
  else m.leafStats(node.left,fn,ls) end
  return ls end
```

**Q144** — a. [LADDER](#glossary): name the three rungs;
which one does the tree occupy?
b.
```lua
-- a manager reads "Clndrs <= 4 -> disty 0.35" in [140] and
-- orders engineering to remove cylinders from next year's
-- engines, expecting better cars. Same three questions.
```

**Q146** — a. Trees route rows to leaves. What does the
leaf RETURN, and what might a user compute from it?
b.
```lua
count = function(n) if n.leaf then return #n.rows end
                    return count(n.left) + count(n.right) end
-- a student claims count(root) can exceed #data.rows for
-- d:tree(). True for tree? For ftree? Same three questions.
```
**Q148** — a. Exact farthest-pair costs O(n^2). What does
[FMAP](#glossary) cost, and what is the trick?
b.
```lua
far = function(piv) return l.keysort(rows, function(r)
        return d.x(piv,r) end)[#rows] end
a = far(rows[rand(#rows)])
b = far(a)
-- m.poles
```

**Q150** — a. ftree consults which columns? So what makes
its leaves coherent anyway?
b.
```lua
function(rs,    a,b,y)
  if #rs < 2*leaf then return end
  a,b = m.poles(d,rs)
  y = function(r) return d.x(r,a) + d.x(r,b) end
  return y, Num.new end
-- the pick function inside Data.ftree
```

**Q153** — a. The A7 bet ([BETS](#glossary)): big config
spaces do what, so sparse probing works?
b.
```lua
ft = d:ftree(80, nil, 2048)
-- on auto93 (398 rows). The show counts at every node sum
-- to far more than 398. Same three questions.
```

**Q155** — a. [SYNTH](#glossary): why blend rows WITHIN a
leaf rather than sample each column independently?
b.
```lua
while #out < N do
  leaf = leafs[rand(#leafs)]
  rs = l.anys(leaf.rows, 3)
  out[1+#out] = lull.extrapolate(
    data.cols.x, rs[1], rs[2], rs[3], the.F) end
-- m.sample (a guard is gone)
```

**Q158** — a. Synthetic rows carry the y values of which
row, and why is that a lie?
b.
```lua
out[1+#out] = lull.extrapolate(
  data.cols.all, rs[1], rs[2], rs[3], the.F)
-- m.sample, but blending over cols.all
```

**Q160** — a. [ANOM](#glossary): the anomaly score of a row
is the CDF position of what quantity?
b.
```lua
d1 = function(row,    leaf,nn)
  leaf = lull.relevant(tree, row)
  nn   = lull.near(data.cols, row, leaf, the.p)[2]
  return nn and lull.distx(data.cols,row,nn,the.p) or huge end
-- inside m.anomalyDetector
```

**Q162** — a. Why is `det(realrow)` ~0.35 rather than ~0.5
on auto93 (`[166]`)?
b.
```lua
for _,row in ipairs(data.rows) do dn:add(d1(row)) end
return function(row) return d1(row) end
-- m.anomalyDetector's last two lines
```

**Q165** — a. [MFID](#glossary): state successive halving
in two sentences.
b.
```lua
-- a tuning farm gives every one of 1,000 candidate configs
-- the full 1-hour benchmark before comparing any of them.
-- Same three questions (the error is the protocol).
```

**Q168** — a. What single idea links ftree's cap, acquire's
budget, and Hyperband?
b.
```lua
fake = l.copy(d.rows[1])
for _,c in ipairs(d.cols.x) do fake[c.at] = 1E6 end
det(fake)
-- intent: an obvious outlier scoring near 1.0. (Hint:
-- what happens at the Sym column?)
```

**Q170** — a. 5 of 50 synth rows landed in the anomaly tail
(`[171]`). Is that failure? What would 45/50 mean?
b.
```lua
bad = 0
for _,r in ipairs(synth) do
  c = det(r); if c > 0.9 then bad = bad + 1 end end
-- the tail counter from [170]
```

**Q171** — a. Same machinery, two products: name the two
applications lecture 7 built from ftree + distance.
b.
```lua
det = a.anomalyDetector(d)
det2 = a.anomalyDetector(d)
-- det(r) ~= det2(r) for the same r, no reseed between.
-- Same three questions.
```

**Q173** — a. [MUT](#glossary): how does pick step a Num,
and what bounds the step?
b.
```lua
function m.pick(col,v,    tmp,lo,hi,new)
  if not col.mu then return l.pickDict(col.has) end
  tmp = (v and v ~= "?") and v or col.mu
  new = tmp + col:spread() * l.irwinHall()
  return new end
```

**Q175** — a. Why does `picks` copy the row before
mutating?
b.
```lua
function m.picks(data,row,n,    out,xs,col)
  out, xs = row, {}
  for _,col in ipairs(data.cols.x) do xs[1+#xs] = col end
  l.shuffle(xs)
  for j = 1, min(n, #xs) do
    col = xs[j]; out[col.at] = m.pick(col, out[col.at]) end
  return out end
```

**Q178** — a. `a + F*(b-c)`: in words, what direction does
DE's blend move, and why is that smart?
b.
```lua
keep = cols[rand(#cols)]
for _,col in ipairs(cols) do
  if rand() < CR then
    ...
-- m.extrapolate's loop (one comparison is gone from the
-- if; what was it?)
```

**Q180** — a. [SURR](#glossary): why can't we score a
mutant row by its own y cells?
b.
```lua
oracle = function(r) return y(r) end
-- a surrogate oracle for synthetic rows, where
-- y = function(r) return m.disty(d.cols, r) end
```

**Q182** — a. The kNN surrogate fails worst in which
regions ([ANOM](#glossary) connection)?
b.
```lua
near1 = function(r) return m.near(d.cols, r, d.rows) end
oracle = function(r) return y(near1(r)) end
```

**Q185** — a. [MH](#glossary): write the acceptance rule in
words, including what cools.
b.
```lua
function(e,d,h,b)
  return d < e
      or rand() < exp((d-e) / (1 - h/b + 1E-32)) end
-- a.sa's accept function
```

**Q187** — a. In `T = 1 - h/b`, what are h and b, and what
happens to acceptance as h -> b?
b.
```lua
if accept(e, d, h, budget) then s, e = kid, d end
if d < bd then bd, imp = d, h end
if restart > 0 and h - imp > restart then
  s, e = l.copy(data.rows[rand(#data.rows)]), huge end
-- oneplus1 inner loop (one assignment lost from restart)
```

**Q190** — a. SA beat LS at `[191]` vs `[196]`. The ONLY
difference between them is which function?
b.
```lua
bob, lob = a.track("sa", a.sa(d), d.cols, d.rows)
y(bob)
-- a student reports y(bob) as "the quality of SA's best
-- INVENTED row". Same three questions.
```

**Q193** — a. [LS](#glossary): why must every new optimizer
be raced against local search (and random)?
b.
```lua
function m.ls(data,oracle,budget,restart,    p,tries)
  p, tries = 0.5, 20
  return m.oneplus1(data,
    function(s, ...) ... end,
    function(e,d) return d <= e end,
    oracle, budget, restart or 100) end
```

**Q195** — a. track logs a record only when what happens?
b.
```lua
nbr = lull.near(cols, kid, rows, the.p)[1]
d   = lull.disty(cols, nbr, the.p)
if d <= bd then
  bd, bob = d, nbr
  lob[1+#lob] = {who=name, eval=h, gen=gen,
                 disty=d, nbr=nbr} end
-- m.track inner loop
```

**Q197** — a. The 2x2 experiment of L8.6 varies which two
factors?
b.
```lua
-- a student runs sa once (seed 1) and ls once (seed 1),
-- observes 0.09 < 0.27, and reports "SA is better than
-- LS on auto93". Same three questions.
```

**Q199** — a. [GA](#glossary): name the three operators a
generation applies, in order.
b.
```lua
good = function(t,    a,b)
  a = t[rand(#t)]
  for _ = 2,the.tour do
    b = t[rand(#t)]
    if better(a,b,ref) then a=b end end
  return a end
-- ga's tournament
```

**Q201** — a. Why does a stepper API (one generation per
call) cost the memory of ONE population?
b.
```lua
cut = rand(#data.cols.x)
for j,c in ipairs(data.cols.x) do
  u[#u][c.at]= (j <= cut and mum or dad)[c.at] end
-- ga crossover (intent: the cut must leave at least one
-- gene from EACH parent)
```

**Q203** — a. What is `ref` in `a.ga(d, a.knn(d))`, and who
consumes it?
b.
```lua
return function()
  gen = (gen or 0) + 1
  pop = crossOver(#pop, selects(l.map(pop,mutate)))
  return gen, pop, ref end
-- ga's stepper (its stopping condition is gone)
```

**Q205** — a. [DE](#glossary)'s step size needs no schedule.
What provides the auto-scaling?
b.
```lua
repeat a = l.anys(pop,3)
until a[1]~=a[2] and a[2]~=a[3]
kid = lull.extrapolate(data.cols.x, a[1],a[2],a[3], the.F)
-- de's parent pick
```

**Q208** — a. In de, a kid replaces its parent only if...?
What search style is that called?
b.
```lua
d = y(kid); kids[1+#kids] = kid
if d < es[i] then pop[i] = kid end
-- de's replacement (one update lost)
```

**Q211** — a. [RACE](#glossary): why merge optimizers onto
one evals-axis instead of comparing finals?
b.
```lua
all = l.keysort(all, function(e) return e.disty end)
lob, bd = {}, huge
for _,e in ipairs(all) do
  if e.disty < bd then bd = e.disty; lob[1+#lob] = e end end
-- m.race's merge
```

**Q214** — a. In the `[219]` table, what does the
`average` row anchor for the reader?
b.
```lua
row = {e.who, e.eval, l.o(e.gen), l.o(e.disty)}
for _,c in ipairs(ys) do row[1+#row] = l.o(e.nbr[c.at]) end
-- report's per-record row; a student swaps e.nbr for the
-- raw kid the optimizer generated. Same three questions.
```

**Q217** — a. [PARETO](#glossary): define domination; what
is the front?
b.
```lua
-- a tool returns the single row minimizing
-- 0.5*norm(Lbs) - 0.5*norm(Mpg) and calls it "the Pareto
-- front" of auto93. Same three questions.
```

**Q219** — a. [GP](#glossary) evolves what, with fitness
measured how — and which SE field grew from it?
b.
```lua
-- a GP repair system's fitness is "all failing tests now
-- pass". It ships a patch that deletes the buggy feature
-- entirely. Same three questions ([APR](#glossary)).
```

**Q220** — a. egs.pdf's tournament: what migrated as the
budget grew, and what floor did every winner have to beat?
b.
```lua
-- a paper proposes a new SBSE optimizer, comparing it to
-- NSGA-II on 3 datasets at one budget of 10,000 evals,
-- without a random-search arm. Same three questions
-- ([SBSE](#glossary), [BETS](#glossary)).
```

**Q224** — a. [ACQ](#glossary): the acquirer scores each
unlabeled row with what expression?
b.
```lua
top = l.keysort(unlab,
  function(r) return score(data,best,rest,r) end)
lab:add(top[1]); best:add(top[1])
-- m.acquire's pick (one argument is gone)
```

**Q228** — a. After 30 acquired labels vs 30 random labels
(`[227]` vs `[229]`), what differed and why?
b.
```lua
lab, best, rest, unlab = warmStart(data, data.rows, start)
-- m.acquire's first move (one preparation step is gone)
```

**Q233** — a. [BOB](#glossary): list the pipeline's five
stages in order.
b.
```lua
sorted = l.keysort(teH, function(r)
  return lull.disty(lab.cols, r, the.p) end)
best = l.keysort(l.slice(sorted, 1, the.check), d.y)[1]
-- m.bob's test-side ranking (intent: spend NO labels
-- beyond the.check on the test half)
```

[contents](#contents)

---

<a name="answers"></a>
# Answers

**4.** a) First time: runs lib.lua, returns its module table;
after: returns the cached table, free. b) Error: the RNG is
never seeded from `the.seed`. Consequence: every stochastic
result becomes unrepeatable run-to-run. Fix: seed the
generator from the parsed seed before dispatch.

**5.** a) Parsed from each file's help text (`--key=val`
lines); the CONF pattern — docs ARE the defaults. b) Error:
o2 no longer returns x. Consequence: chained uses
(`return m.o2(...)` style, chk's value plumbing) get nil.
Fix: return the value after printing it.

**7.** a) lib creates `the` once and exports it; lull/lapps
add their options into the same table at require time.
b) Error: the `s~="false"` test is gone. Consequence:
`thing"false"` returns the STRING "false" (truthy!), so
boolean flags can never be turned off. Fix: map the false
literal to boolean false before the number/string fallback.

**9.** a) `Lbs-`: numeric goal, minimize. `HpX`: ignored
entirely. `origin`: lower-case first letter, symbolic
predictor. b) Error: greedy `(.*)` swallows the trailing
spaces. Consequence: trailing whitespace survives trimming,
so `thing(" 42 ")` coerces but `"a "` ~= `"a"` — symbol
counts split. Fix: make the capture lazy so the trailing
spaces match the tail pattern.

**11.** a) The number 42 (not a string); arithmetic, Num vs
Sym typing, and comparisons all depend on real types.
b) Error: both gsubs lost their `^` anchors. Consequence:
a path like `/data/~old/$MOOT.csv` gets its INTERIOR `~`
and `$MOOT` rewritten. Fix: substitute only at the start of
the string.

**13.** a) `pairs` order is not deterministic; sorting keys
makes printed output stable so seeded runs diff cleanly.
b) Error: no assert on a failed open. Consequence: on a bad
path, `f` is nil and the first read crashes with a cryptic
"index a nil value" far from the cause. Fix: fail loudly at
open time, naming the file.

**15.** a) One row in memory at a time: constant memory,
results start immediately, works on files bigger than RAM.
b) Error: pattern unanchored to line start (whitespace
prefix rule lost). Consequence: any help line CONTAINING a
dash anywhere prints, so ACTIONS/OPTIONS listings show
junk. Fix: require the dash (after optional indent) at the
start of the line.

**18.** a) The header row is consumed by the iterator too —
398 cars + 1 header = 399 yields. b) Error: the seed reset
before pcall is gone. Consequence: each test's randomness
depends on which tests ran before it — failures appear and
vanish with test order. Fix: reseed from the.seed before
every test body.

**22.** a) Record and set RNG seeds so any stochastic result
can be re-run exactly; vary seeds only deliberately.
b) Error: unknown flags are accepted silently (the
assert-on-known-key is gone). Consequence: a typo like
`--sede 7` sets a junk key and the real seed stays default —
silently. Fix: reject flags that don't match an existing
setting, loudly.

**24.** a) The list part, one level deep (new outer table,
same inner references); dictionary keys are not copied.
b) Error: sort returns nothing. Consequence:
`l.sort(...)[1]` indexes nil and crashes every chained
caller. Fix: return the table after sorting.

**26.** a) Sorting is in-place; copying first preserves the
original order for later use (`[25]` proves it survived).
b) Error: push returns the table, not x. Consequence:
idioms like `rest:add(table.remove(...))`-style chains and
`return l.push(t, thing)` now hand back the wrong value.
Fix: return the pushed item.

**27.** a) fn is any function of one item; Lua functions are
first-class values, passable like numbers. b) Error: `pairs`
instead of `ipairs`. Consequence: order of results is no
longer the list's order (and dict keys would sneak in) —
map of a row scrambles the row. Fix: walk only the array
part, in order.

**29.** a) Wrap each item as {key,item}, sort wrapped pairs,
unwrap. fn runs once per item, not once per comparison.
b) Error: sorts on field 2 (the item) instead of field 1
(the key). Consequence: sorts by raw items — for rows,
nonsense or a crash comparing tables. Fix: compare the
computed keys.

**31.** a) Count from the end: -2 means "second-last", so
1..-2 is everything but the last element. b) Error: the
`hi > n` clamp is gone. Consequence: slice(t, 1, 999) walks
past the end, filling the result with nils (and #u lies).
Fix: cap hi at the table length.

**33.** a) So `[33]`'s shuffle is the same for every reader;
without it, your book and mine disagree. b) Error: swap
partner drawn from the whole table (`rand(#t)`) instead of
`rand(i)`. Consequence: still "shuffled" but BIASED — some
permutations more likely than others; statistics built on
it inherit the bias. Fix: draw the partner from positions
1..i (Fisher-Yates).

**35.** a) Count n, mean mu, and m2 (sum of squared
deviations); together they give mean and sd of everything
seen. b) Error: d computed AFTER mu was updated.
Consequence: m2 accumulates the wrong cross-term; sd is
silently wrong (try {1,2,3,4,5}: sd ~= 1.58). Fix: capture
the deviation from the OLD mean before updating mu, then
multiply by deviation from the new mean.

**37.** a) Learners can update per-row in O(cols), so
streaming, active learning, and test-then-train all become
cheap — no batch retraining anywhere. b) Error: the n<2
guard is gone. Consequence: first value yields division by
zero (m2/0) — every fresh Num poisons downstream math with
nan/inf. Fix: define spread as zero until two values arrive.

**39.** a) 0 bits; 2 bits; entropy is measured in bits
(log base 2). b) Error: natural log. Consequence: answers
in nats, not bits — `[40]`'s 2.0 becomes 1.386; any
threshold tuned in bits is now wrong. Fix: take logs base 2.

**43.** a) The count of elements <= x (rank); input must be
sorted ascending. b) Error: loop condition `lo<hi` instead
of `lo<=hi`. Consequence: terminates one probe early on
some inputs, returning off-by-one ranks; cliffs/ks built on
it shift subtly. Fix: continue while the bounds still
overlap (lo<=hi).

**45.** a) pdf answers "how common is x"; cdf answers "what
fraction lies at or below x". b) Error: N starts at 0, so a
key with count 0 can never win — but lull's has{} never
stores zero counts, so the planted risk never fires here.
Consequence: none in this codebase (it's a latent trap if
zero-count keys ever appear). Fix: initialize the best
count below any possible value (e.g. -1) so behavior is
correct by construction, not by accident.

**47.** a) n (count), mu (mean), m2 (for sd) — the welford
state. b) Error: the "?" guard is gone. Consequence: the
first missing cell feeds the string "?" into arithmetic and
crashes the load. Fix: skip don't-know values, returning
them unchanged.

**49.** a) So any container (Cols, Data, adds) can drive
either through one protocol: add, mid, spread — polymorphism
by convention. b) Error: count bumped by 1, not by w.
Consequence: weighted adds (w~=1) make has{} and n disagree;
mode still works but every n-based probability (like,
likes) is wrong. Fix: bump the total by the weight.

**50.** a) `{red=3, blue=1}`; mode = red (the argmax key,
not a field). b) Error: entropy of the COUNT (a number),
not the counts table. Consequence: l.ent iterates a number —
crash (or nonsense if pairs on non-table). Fix: pass the
frequency table, not the total.

**53.** a) src = list or iterator to fold; it = the summary
object (default fresh Num); fn = optional per-item
extractor. b) Error: list branch ignores fn. Consequence:
`m.adds(rows, Sym.new(), getterFn)` summarizes whole row
tables instead of the extracted field — type chaos.
Fix: apply the extractor in both branches.

**55.** a) y (it ends in +); goal = 1, meaning maximize.
b) Error: `find"X"` unanchored. Consequence: any name
CONTAINING X (`X264`, `eXtra`) is silently ignored as a
column. Fix: test for X only as the final character.

**57.** a) The cached centroid is stale the moment any
column updates; nil forces recompute on next request.
b) Not wrong — just recomputes every call. Consequence:
centroid cost goes from O(1) amortized to O(cols) per call;
kmeans (which calls mid per cluster per iteration) slows
measurably. Fix: cache the result and invalidate on add —
which is exactly what the real code does.

**60.** a) It becomes the schema: Cols.new(row) builds typed
columns from the names; it is metadata, not data. b) Error:
the header is also pushed into rows and added to columns.
Consequence: row 1 is a row of strings — every Num chokes
on (or pollutes with) column names. Fix: first row builds
columns only; data starts at row two.

**63.** a) Copies the schema (fresh empty columns from the
same names); shares the names table; copies no rows unless
seeded. b) Error: `Data.new(i.cols.names)` passes a LIST OF
STRINGS as src, so adds treats each name as a row.
Consequence: crash or one garbage "row" per column name.
Fix: wrap the names as the single header row of the new
source (a list containing one list).

**66.** a) Mid of every column — O(cols), read from the
running summaries; no pass over rows. b) Error: `find"-"`
unanchored. Consequence: any name containing a dash
anywhere (`pre-tax`, `Wt-2`) is treated as minimize —
goal=0 for columns that aren't even goals. Fix: match the
minus only at the end of the name.

**68.** a) origin: nominal (mode/entropy legal); Lbs-:
ratio (means/sds legal); means of nominals are nonsense.
b) Error: "?" no longer filtered when collecting seen
values. Consequence: a cut `origin == "?"` gets emitted —
splitting on ignorance; tree branches become unreadable and
misleading. Fix: skip missing cells when enumerating
values.

**70.** a) Digit-like ordinals (Model year) behave
acceptably under interval math; the CSV protocol makes the
choice visible and reversible. b) Error: the "?"
passthrough is gone. Consequence: norm("?") does arithmetic
on a string — crash on first missing cell in distance code.
Fix: return don't-know unchanged before any arithmetic.
**72.** a) Raw ranges differ wildly (lbs in thousands, mpg
in tens); unnormalized, the biggest-range column IS the
distance. b) Error/issue: min-max normalization.
Consequence: one 1E6 outlier crushes every other value into
a corner; distances between normal cars approach zero. Fix:
normalize by mean and spread through a bounded squashing
function (what norm actually does).

**74.** a) "What fraction of this column lies below v" —
a CDF position. b) Error: first imputation line assigns the
NEAR end (v2>0.5 -> 1) instead of the far end. Consequence:
optimistic missing-value handling — unknown cells pull rows
TOGETHER; clustering quietly glues ignorance. Fix: when one
side is unknown, assume it sits at the end of the scale
FARTHEST from the known value.

**75.** a) x columns only — distance in goal space would let
the answer leak into the question. b) Error: both-missing
case adds 0. Consequence: rows sharing missing cells look
identical there — total ignorance counted as perfect
similarity. Fix: when both are unknown, add the maximum
disagreement (1).

**78.** a) Distance from a row's normalized goals to the
ideal corner (heaven); a row already perfect on every goal.
b) Error: iterates cols.x. Consequence: "distance to heaven"
computed over inputs — goals ignored entirely; every
downstream ranking optimizes noise. Fix: walk the y columns.

**80.** a) The header's `+`/`-` marks plus norm — disty
ranked all 398 rows with no human labels. b) Error: `l.gt`
makes keysort descending. Consequence: [1] is the WORST
car; every "best" downstream is inverted. Fix: sort
ascending (drop the comparator) — heaven is distance 0.

**83.** a) Chebyshev: only the single worst goal matters.
b) Error: final root is `^p`, not `^(1/p)`. Consequence:
distances are raised to p not rooted — ordering survives
(monotone) but magnitudes are wrong; anything comparing
distances to thresholds (win, sd-scaled gaps) breaks. Fix:
take the p-th root of the mean.

**86.** a) There is none — the data is the model; queries
are answered at lookup time by neighbors. b) Error: no
self-park (query==r case gone). Consequence: when the query
is itself a member of rows, its nearest neighbor is ITSELF
at distance 0 — anomaly scores and surrogates silently
optimistic. Fix: detect identity and banish it past the
maximum distance.

**88.** a) So "nearest" never means "myself" — callers want
a NEIGHBOR, not the query back. b) Error: identity mapped
to 0, the FRONT. Consequence: opposite of intent — self is
always the 1-NN; `[90]`'s neighbor list starts with the
query. Fix: map identity to a value beyond the metric's
maximum (the code uses 2 > 1).

**90.** a) A 0..100 "how close to the best observed" score:
100 = at (or within noise of) the best, 0 = median. b) One
gone guard: the rng==0 check (also the near-best clamp).
Consequence: on a y-degenerate table (all rows equal),
mid-lo is 0 and win divides by zero -> nan percolates to
reports. Fix: when best and median coincide, declare
perfection (100) rather than divide.

**93.** a) ZIT compares two rows directly (a duel); D2H
scores one row absolutely. Duels resist scale weirdness;
absolute scores sort whole tables cheaply. b) Error: final
comparison flipped (`>`). Consequence: better() returns the
LOSER — tournament selection breeds the worst; `[94]`/`[95]`
both invert. Fix: smaller mean loss wins (less-than).

**95.** a) Yes — when neither direction's swap loses less,
both calls return false: a tie. b) Issue: late-read p.
Consequence: distances computed before and after the change
disagree — cached views, poles, and trees built earlier are
in a different metric than later queries; subtle
irreproducibility. Fix: bake p at view-creation (what dxdy
does) so a view is one consistent metric.

**97.** a) pdf — a height saying how common the value is
near v, not a rank. b) Error: the `the.k*prior` smoothing
term is gone from the numerator. Consequence: one unseen
symbol returns exactly 0; after logs, -inf erases all other
evidence — the zero problem. Fix: add k imaginary
prior-weighted observations to every count.

**99.** a) One unseen value zeroing out an entire product of
likelihoods. b) Error: the +1E-32 floor on sd is gone.
Consequence: a constant column has sd 0 — division by zero
in z, nan likelihoods everywhere. Fix: pad the spread with
a tiny epsilon so degenerate columns stay finite.

**101.** a) Products of many tiny numbers underflow to 0;
cure: add logs instead of multiplying. b) Error: that
intern multiplied raw likelihoods. Consequence: on wide
data (soybean: 35 columns) products underflow; all classes
score 0 and argmax is arbitrary. Fix: sum logarithms of the
likelihoods and of the prior.

**103.** a) "?" carries no evidence either way; skipping is
the honest treatment. b) Error: iterates all columns, not
x. Consequence: the klass cell itself joins the evidence —
the answer leaks into the question; accuracy becomes a lie.
Fix: score evidence over x columns only.

**105.** a) argmax needs only ORDER, not calibrated
probabilities; wrong absolute values with right order still
classify correctly. b) Error: train-then-test (add before
predict). Consequence: the classifier has already seen each
row it predicts — accuracy inflated; honest streaming
evaluation destroyed. Fix: predict and score first, then
learn the row.

**107.** a) Overfitting, order effects, learner variability.
b) Error: testing on training data. Consequence: 94% says
"memorized", not "learned"; production performance unknown.
Fix: hold out unseen rows for scoring (shuffle, split,
repeat — XVAL).

**110.** a) pd = of the actual positives, fraction caught;
pf = of the actual negatives, fraction falsely alarmed. At
1% prevalence, "always say no" has 99% accuracy and pd 0.
b) Error: pd's formula shown is precision (tp/(tp+fp)), not
recall. Consequence: report mislabels its columns —
decisions made on the wrong tradeoff. Fix: recall divides
tp by actual positives (tp+fn).

**112.** a) Assign rows to nearest centroid; recompute each
centroid as its cluster's mids. b) Error: empty-cluster
guard gone. Consequence: an empty cluster yields a
degenerate mid (fresh columns, n=0) — centroid of nothing;
next iteration crashes or warps. Fix: drop (or reseed)
clusters that captured no rows.

**114.** a) Each step (assign, recenter) cannot increase
mean within-cluster distance — it's coordinate descent on
that error. b) Error: argmin given the max comparator.
Consequence: rows assigned to their FARTHEST centroid;
"clusters" are anti-clusters, errs grows. Fix: assign to
the nearest centroid.

**117.** a) Squared distance to the nearest existing
centroid; squaring sharpens preference for far points.
b) Error: weights inverted (1/d^2). Consequence: new seeds
land ON TOP of existing centroids — the exact failure kpp
exists to prevent. Fix: weight proportional to squared
distance, not its reciprocal.

**119.** a) Centroids, counts, and per-cluster summaries
come free — a cluster knows its own mids and spreads.
b) Error: unseeded second run (protocol). Consequence: the
two runs are different samples of kmeans' randomness;
comparing them as if deterministic invites false
conclusions. Fix: reseed identically before each run, or
treat results as distributions (lecture 10).

**123.** a) For each arriving row: predict, score the
prediction, only then learn the row. b) Error: wait set to
#rows. Consequence: warm-up never ends — zero predictions
are ever scored; the confusion matrix is empty. Fix: keep
the warm-up a small constant (the.wait), then start
scoring.

**125.** a) A test: column position (at), an operator, and
a threshold value (plus display labels). b) Error: loop
runs to bins, not bins-1. Consequence: the last "percentile"
is the maximum — a cut `x <= max` matches everything; a
useless always-true split competes with real ones. Fix:
emit one fewer cut than bins.

**127.** a) Equal-width bins can be empty under skew;
percentile spacing guarantees populated candidates.
b) Error: "?" imputation gone. Consequence: missing cells
flow into op() — string vs number comparison crashes the
split. Fix: substitute the column's mid before testing.

**129.** a) Size-weighted mean spread of the two sides'
y-summaries; lower = purer split. b) Error: empty-side
guard gone. Consequence: a cut matching nothing scores as
its one side's spread — can look "best" while splitting
nothing; trees recurse on empty halves. Fix: return
infinitely-bad for any cut that fails to divide the rows.

**131.** a) Pick the best single cut now, never reconsider;
risks locally-good, globally-poor trees. b) Error:
keep-if-greater. Consequence: bestCut returns the WORST
cut; trees actively maximize impurity. Fix: keep the
minimizer.

**133.** a) Too few rows to split (leaf), or no cut leaves
both sides big enough. b) Error: the both-sides>=leaf check
is gone. Consequence: a cut putting 0 rows on one side
recurses forever on the other — stack overflow on real
data. Fix: recurse only when both halves meet the minimum.

**135.** a) Best and worst leaf, ranked by mean disty of
each leaf's rows. b) Error: Num summarizer on a klass!
task. Consequence: y is a symbol; Num:add chokes on strings
(or treats labels as numbers) — classification trees need
the entropy summarizer. Fix: summarize splits with the Sym
type when the goal is symbolic.

**138.** a) When humans must audit, debug, or be persuaded,
a readable artifact with slightly worse accuracy wins.
b) Error: "?" imputation gone from descent. Consequence: a
missing cell at any internal node crashes routing — or
mis-routes if comparison coerces. Fix: impute the node's
mid before applying its test.

**140.** a) Interpretable = the model itself is readable;
explainable = a second model tells stories about a black
box. b) Error: conceptual — ls.mu is the average LEAF SIZE
(the default leafStats statistic), not accuracy.
Consequence: a meaningless number presented as quality.
Fix: state what leafStats folds by default; compute
accuracy by scoring predictions, not by describing tree
shape.

**142.** a) Extrapolate beyond seen data; stay stable under
reshuffling (near-tied cuts flip); model trends within a
leaf. b) Error: right subtree never visited. Consequence:
leafStats sees only the left spine — counts, sizes, audits
all silently halved. Fix: recurse into both children.

**144.** a) Seeing, doing, imagining; the tree lives on
rung one (association). b) Error: rung-one pattern read as
rung-two policy. Consequence: cylinders correlate with
disty via design briefs and engine families; removing
cylinders by fiat need not improve anything. Fix: treat the
branch as a hypothesis; test it with an intervention (build
or A/B) before mandating ([LADDER](#glossary)).

**146.** a) The leaf's ROWS; users fold them into anything —
means, modes, counts ([POLY](#glossary)). b) Claim is false
for tree (each row lands in exactly one leaf; counts sum to
#rows) and TRUE for ftree (rows are cap-sampled WITH
replacement, so duplicates inflate counts). Consequence of
confusing them: bogus sanity checks. Fix: state that
ftree's counts describe its sample, not the table.
**148.** a) O(n): pick random row, find something far from
it, find something far from THAT. b) Error: takes [#rows]
(the absolute farthest) instead of the 90th percentile.
Consequence: poles snap to outliers; one freak row defines
the projection axis for a whole subtree. Fix: take a
far-but-not-extreme rank (the code uses 0.9).

**150.** a) Only x columns; coherence comes from distance —
near rows share structure, and (the A7 bet) structure
correlates with goals. b) Error: projection is d(r,a)+d(r,b)
(sum), not the difference. Consequence: the sum is roughly
constant along the a-b axis — the projection no longer
separates the poles; splits become noise. Fix: project by
the DIFFERENCE of distances to the two poles.

**153.** a) They collapse onto a few low-dimensional
regions, so a handful of geometric probes maps the space.
b) Error/issue: cap=2048 on a 398-row table samples WITH
replacement up to 2048. Consequence: node counts sum to
~2048, rows appear many times, leaf statistics describe the
resample — confusing anyone auditing against the table.
Fix: cap the sample at the table size (pass #rows) when the
table is small.

**155.** a) Independent column sampling makes incoherent
chimeras (4000-lb 40-mpg cars); leaf-local blending keeps
covariance. b) Error: the #leaf.rows>=3 guard is gone.
Consequence: anys(rows,3) on a 2-row leaf repeats a row;
extrapolate degenerates (b==c -> zero step) or worse on
1-row leaves. Fix: only synthesize from leaves with at
least three rows.

**158.** a) The first parent (a); its y cells describe a
DIFFERENT x-point — stale labels. b) Error: blending over
all columns including y. Consequence: synthetic rows get
invented goal values that LOOK measured — downstream code
can no longer tell real from fabricated labels. Fix: blend
x columns only; leave y visibly inherited (and suspect).

**160.** a) The distance to its nearest neighbor within its
ftree leaf — calibrated on every training row. b) Error:
takes the SECOND neighbor ([2]). Consequence: for training
rows, [1] is the parked self... actually [1] is the true
nearest non-self; [2] skips a real neighbor — scores
inflate, calibration shifts, alarms over-fire. Fix: take
the first (nearest non-self) neighbor.

**162.** a) auto93's x-space is coarse — many cars share
exact x values, so the typical NN distance is 0; the body
of the calibration sits low. b) Error: returns the raw
distance, not dn:norm(distance). Consequence: output is no
longer a 0..1 CDF position; thresholds like 0.9 are
meaningless against raw distances. Fix: pass the distance
through the calibrated Num's norm.

**165.** a) Give all candidates a small budget; keep the
best half; double the survivors' budget; repeat until one
remains. b) Error: uniform full-cost evaluation.
Consequence: 1,000 hours spent where ~970 candidates were
visibly bad after minutes — triage refused. Fix: cheap
shallow passes first, escalate only survivors (MFID).

**168.** a) Spend evaluations unevenly: cheap looks
everywhere, real budget only on the promising. b) Error:
the `if c.mu` check is gone — the Sym column (origin) also
gets 1E6. Consequence: pick/extrapolate-style code and
distx treat origin's 1E6 as just another unseen symbol
(distance contribution capped at 1), so the "obvious"
outlier scores LOWER than intended; worse, Sym frequency
tables now hold a numeric key. Fix: slam only numeric
columns; leave symbolic cells to legal values.

**170.** a) Not failure — synthesis should mostly stay in
the body; 45/50 in the tail would mean the generator
fabricates off-manifold rows. b) Error: only the upper tail
counted. Consequence: misses the LOWER tail (suspiciously
clustered duplicates, cdf<0.1) — half the alarm definition
gone. Fix: flag both tails of the calibrated CDF.

**171.** a) Synthetic data generation and anomaly
detection — both ftree + leaf-local nearest-neighbor
distance. b) Error/issue: each detector builds its own
randomized ftree without a shared seed. Consequence: two
detectors disagree on the same row — scores are
model-relative; comparing them across runs needs seed
discipline. Fix: reseed before construction (or build
once and share) when comparability matters.

**173.** a) A gaussian-ish step around the current value,
scaled by the column's sd, clamped to mu+-3sd. b) Error:
clamp gone. Consequence: ~0.3% of steps land outside any
seen data — mutants drift off-distribution and surrogate
scores there are fiction ([ANOM](#glossary)). Fix: clamp
mutated numerics into the column's plausible range.

**175.** a) The caller's row survives — search needs the
parent intact to compare child against. b) Error: out
aliases row (no copy). Consequence: mutation edits the
ORIGINAL — in search loops, the population corrupts itself;
in `[177]`, d.rows[1] itself changes. Fix: copy the row
before mutating.

**178.** a) Along the difference of two population members —
the population's own geometry suggests both direction and
scale. b) Error: the `col ~= keep` test is gone.
Consequence: no dimension is protected, so a kid can differ
from its parent in EVERY gene — DE loses its
one-dimension-guaranteed-inherited property; convergence
suffers. Fix: reserve one randomly chosen dimension that
always keeps the parent's value.

**180.** a) Their y cells were copied from a parent at a
different x — scoring them rewards fiction. b) Error: the
oracle scores the synthetic row's own (stale) y.
Consequence: search chases inherited labels — optimization
of a photocopier. Fix: score a mutant by the true disty of
its nearest REAL row.

**182.** a) Regions far from all labeled rows — exactly
where the anomaly detector fires; the surrogate
extrapolates worst where data is thinnest. b) Error: near1
returns the whole sorted LIST, not its first row.
Consequence: y(list) — disty of a list of rows — crash or
nonsense. Fix: take the first (nearest) row before scoring.

**185.** a) Accept better always; accept worse with
probability exp(-gap/T), where temperature T falls over the
budget. b) Error: exponent sign flipped (d-e for a worse
kid is positive). Consequence: exp(positive) > 1 — WORSE
kids are always accepted, better rarely matter; the walk is
a random stagger. Fix: the gap must enter negatively
(better minus worse) so probability shrinks with badness.

**187.** a) h = evaluations spent, b = budget; as h->b,
T->0 and exp(gap/T) -> 0 — late-phase SA is pure greed.
b) Error: restart no longer resets imp (the
last-improvement marker). Consequence: after the first
restart, h-imp stays large — the searcher restarts on
EVERY subsequent batch, never settling. Fix: on restart,
mark the restart point as the new last-improvement.

**190.** a) The accept function — same mutation, same
oracle, same budget. b) Error: bob is not an invented row —
track snaps every kid to its nearest REAL row and stores
that. Consequence: claiming invention misdescribes the
result; the number is the quality of a real row the search
FOUND. Fix: report bob as the best real row reached via
the surrogate walk.

**193.** a) If your method can't beat hill-climbing (or
random), the landscape didn't need it — baselines are the
floor that justifies complexity ([BETS](#glossary)).
b) Error: accept is d <= e. Consequence: plateau moves
accepted forever — on flat regions LS drifts without
improving, burning budget that the restart logic was meant
to rescue; can loop between equal-energy states. Fix:
accept strictly better only (or treat plateau acceptance as
a deliberate, bounded policy).

**195.** a) A kid's snapped disty beats the best seen so
far across ALL evaluations. b) Error: `<=` logs ties.
Consequence: every tie of the current best appends a
record — lob bloats with non-improvements; race tables
fill with noise rows. Fix: log strictly-better only.

**197.** a) Acceptance rule (greedy vs metropolis) and
restarts (on/off). b) Error: n=1 per arm, no repeats, no
test. Consequence: one seed's luck presented as a ranking —
lecture 10 exists because this is how false SBSE claims get
published. Fix: repeat over many seeds and compare
DISTRIBUTIONS (tier, effect size).

**199.** a) Mutate everyone; select parents by tournament;
crossover pairs to breed the next generation. b) Error:
tournament keeps a when better(a,b) — i.e. keeps the
INCUMBENT only testing if it beats the challenger... the
real code asks better(b,a) and replaces. As written,
challengers never win ties correctly and the comparison
direction inverts selection pressure. Consequence:
tournaments select weakly or wrongly; evolution stalls.
Fix: replace the incumbent exactly when the challenger
proves better.

**201.** a) Only one generation lives at a time; the
closure carries pop forward and discards the old one —
1000 generations, one population of memory. b) Error: cut
can equal #cols. Consequence: child copies mum entirely —
crossover silently becomes cloning at that draw; mixing
rate drops. Fix: draw the crossover point strictly inside
the gene list (1..#cols-1).

**203.** a) Unused real rows set aside as the surrogate's
reference pool; the knn better-predicate scores candidates
against it. b) Error: no gens bound. Consequence: the
stepper never returns nil — `for gen,pop in step` loops
forever; track never terminates. Fix: return nothing once
the generation budget is exhausted.

**205.** a) The population's own spread: b-c is large early
(diverse pop), small late (converged pop). b) Error:
distinctness check lost a[1]~=a[3]. Consequence: a and c
can coincide; then a+F*(b-c) with c==a biases steps, and
b==... degenerate triples slip through — extra duplicate
kids, slower convergence. Fix: require all three parents
distinct.

**208.** a) If the kid scores better than that parent —
steady-state, greedy replacement. b) Error: the score
cache es[i] is not updated with the kid's score.
Consequence: future kids compare against a stale (worse)
threshold — replacements accepted too easily; pop and es
drift apart. Fix: update the cached score whenever the
member is replaced.

**211.** a) Because in SE each evaluation is the cost
(builds, benchmarks, expert hours); "who improves first"
matters as much as "who wins at infinity". b) Error: merged
log sorted by disty, not eval. Consequence: the "timeline"
is no longer temporal — the best-so-far filter then keeps
only the single global best; the table loses its
who-improved-when story. Fix: sort the merged records by
evaluation count before filtering.

**214.** a) The do-nothing baseline: mean y values of the
raw table — every improvement row is read against it.
b) Error: printing the raw invented kid's cells.
Consequence: the table shows fabricated y values
([SURR](#glossary) lie) instead of the snapped real row's
measured ones. Fix: report the nearest real row that track
actually logged.

**217.** a) a dominates b if no worse on every goal, better
on at least one; the front is the set nothing dominates.
b) Error: a weighted scalar sum returns ONE point and the
front is a SET; calling one point "the front" erases every
other trade-off. Consequence: stakeholders never see the
menu. Fix: present the non-dominated set (or say plainly
that a scalarizer answers a narrower question).

**219.** a) Program trees / code, fitness = behavior on
tests; automated program repair. b) Error: fitness counts
only failing-tests-pass — no term protects existing
behavior or penalizes deletion. Consequence: the
delete-the-feature patch is optimal; APR's classic
overfitting-to-tests failure. Fix: fitness must also
require passing tests to keep passing (and penalize
trivial/destructive edits).

**220.** a) The winning method itself migrated (cheap
warm-start sampling at small budgets, DE at larger);
everyone had to beat random search. b) Error: one budget,
no random floor, three datasets. Consequence: the claim is
a bet about one landscape at one budget, untested against
the floor that defeats fashionable methods. Fix: index
results by budget, include random search, and report
per-task wins and losses ([RACE](#glossary)).

**224.** a) like(best) - like(rest): log-likelihood ratio
of "looks like the good rows" over "looks like the rest".
b) Error: keysort ascending (the l.gt is gone).
Consequence: the LOWEST-scoring row is labeled each round —
the acquirer studies what looks least promising; budget
buys the worst rows. Fix: take the top of a descending
sort.

**228.** a) Random gave 0.191; Bayes-guided gave 0.128 —
the acquirer steers labels toward the good corner.
b) Error: rows not shuffled before warm start.
Consequence: the first `start` rows in FILE ORDER seed the
model — file sorting (by year, by class) biases everything
after ([XVAL](#glossary)'s order effect). Fix: shuffle
(seeded) before splitting off the warm start.

**233.** a) Shuffle; split train/test; actively label ~30
train rows; tree the labels; route test rows to leaves;
truly label only the top `check` and return the best.
b) Error: test rows ranked by their own true disty —
labeling the entire test half. Consequence: the budget
story collapses (398 labels, not ~34); win=100 becomes
trivial and dishonest. Fix: rank test rows by their LEAF's
mean disty (model opinion), spending true labels only on
the final `check` few.

[contents](#contents)

---

<a name="refs"></a>
# References

Every vignette and glossary citation, with a link you can
click to verify the work exists and says what we claim.
DOIs resolve at doi.org; the rest are stable publisher,
preprint, or encyclopedia pages.

- Aha, Kibler & Albert 1991, *Instance-Based Learning
  Algorithms*, Machine Learning.
  https://doi.org/10.1007/BF00153759
- Arcuri & Briand 2011, *A practical guide for using
  statistical tests to assess randomized algorithms in SE*,
  ICSE. https://doi.org/10.1145/1985793.1985795
- Bentley 1986, *Little Languages*, CACM.
  https://doi.org/10.1145/6424.315691
- Breunig et al. 2000, *LOF: Identifying Density-Based
  Local Outliers*, SIGMOD.
  https://doi.org/10.1145/342009.335388
- Cestnik 1990, *Estimating Probabilities: A Crucial Task
  in Machine Learning*, ECAI.
  https://scholar.google.com/scholar?q=Cestnik+1990+estimating+probabilities
- Cohen 1990, *Things I Have Learned (So Far)*, American
  Psychologist. https://doi.org/10.1037/0003-066X.45.12.1304
- Cover & Hart 1967, *Nearest Neighbor Pattern
  Classification*, IEEE Trans. Information Theory.
  https://doi.org/10.1109/TIT.1967.1053964
- Deb et al. 2002, *A Fast and Elitist Multiobjective
  Genetic Algorithm: NSGA-II*, IEEE TEC.
  https://doi.org/10.1109/4235.996017
- Demsar 2006, *Statistical Comparisons of Classifiers over
  Multiple Data Sets*, JMLR.
  https://jmlr.org/papers/v7/demsar06a.html
- Domingos & Pazzani 1997, *On the Optimality of the Simple
  Bayesian Classifier*, Machine Learning.
  https://doi.org/10.1023/A:1007413511361
- Domingos 2012, *A Few Useful Things to Know about Machine
  Learning*, CACM. https://doi.org/10.1145/2347736.2347755
- Faloutsos & Lin 1995, *FastMap*, SIGMOD.
  https://doi.org/10.1145/223784.223812
- Fawcett 2006, *An Introduction to ROC Analysis*, Pattern
  Recognition Letters.
  https://doi.org/10.1016/j.patrec.2005.10.010
- Fayyad & Irani 1993, *Multi-Interval Discretization of
  Continuous-Valued Attributes*, IJCAI.
  https://scholar.google.com/scholar?q=Fayyad+Irani+1993+multi-interval+discretization
- Feller 1968, *An Introduction to Probability Theory and
  Its Applications*; see also
  https://en.wikipedia.org/wiki/Central_limit_theorem and
  https://en.wikipedia.org/wiki/Cumulative_distribution_function
- Fu & Menzies 2017, *Easy over Hard: A Case for Tuning
  Simple Learners*, FSE. https://arxiv.org/abs/1703.00133
- Gigerenzer 2008, *Why Heuristics Work*, Perspectives on
  Psychological Science.
  https://doi.org/10.1111/j.1745-6916.2008.00058.x
- Harman & Jones 2001, *Search-Based Software Engineering*,
  Information & Software Technology.
  https://doi.org/10.1016/S0950-5849(01)00189-3
- Holland 1975, *Adaptation in Natural and Artificial
  Systems*.
  https://scholar.google.com/scholar?q=Holland+1975+adaptation+natural+artificial+systems
- Holte 1993, *Very Simple Classification Rules Perform
  Well on Most Commonly Used Datasets*, Machine Learning.
  https://doi.org/10.1023/A:1022631118932
- Hutter, Hoos & Leyton-Brown 2011, *Sequential Model-Based
  Optimization (SMAC)*, LION.
  https://doi.org/10.1007/978-3-642-25566-3_40
- Jones, Schonlau & Welch 1998, *Efficient Global
  Optimization of Expensive Black-Box Functions (EGO)*,
  J. Global Optimization.
  https://doi.org/10.1023/A:1008306431147
- Karnin, Koren & Somekh 2013, *Almost Optimal Exploration
  in Multi-Armed Bandits (successive halving)*, ICML.
  https://proceedings.mlr.press/v28/karnin13.html
- Kirkpatrick, Gelatt & Vecchi 1983, *Optimization by
  Simulated Annealing*, Science.
  https://doi.org/10.1126/science.220.4598.671
- Kolmogorov 1933 / Smirnov 1948; modern statement:
  https://en.wikipedia.org/wiki/Kolmogorov%E2%80%93Smirnov_test
- Koza 1992, *Genetic Programming*.
  https://scholar.google.com/scholar?q=Koza+1992+genetic+programming
- Li et al. 2018, *Hyperband*, JMLR.
  https://jmlr.org/papers/v18/16-558.html
- Li et al. 2020, *A System for Massively Parallel
  Hyperparameter Tuning (ASHA)*, MLSys.
  https://arxiv.org/abs/1810.05934
- MacQueen 1967, *Some Methods for Classification and
  Analysis of Multivariate Observations*.
  https://scholar.google.com/scholar?q=MacQueen+1967+some+methods+classification
- Menzies, Dekhtyar, Distefano & Greenwald 2007, *Problems
  with Precision*, IEEE TSE.
  https://doi.org/10.1109/TSE.2007.70721
- Menzies 2026, *Taming the Search Space* (the optimizer
  tournament; egs.pdf) and *EZR/lull* notes — both at
  http://tiny.cc/repltut ; data: https://github.com/timm/moot
- Metropolis et al. 1953, *Equation of State Calculations
  by Fast Computing Machines*, J. Chemical Physics.
  https://doi.org/10.1063/1.1699114
- Pearl & Mackenzie 2018, *The Book of Why*.
  https://scholar.google.com/scholar?q=Pearl+Mackenzie+book+of+why
- Quinlan 1986, *Induction of Decision Trees*, Machine
  Learning. https://doi.org/10.1007/BF00116251
- Rudin 2019, *Stop Explaining Black Box Machine Learning
  Models for High Stakes Decisions*, Nature Machine
  Intelligence. https://doi.org/10.1038/s42256-019-0048-x
- Settles 2009, *Active Learning Literature Survey*.
  https://burrsettles.com/pub/settles.activelearning.pdf
- Shannon 1948, *A Mathematical Theory of Communication*,
  Bell System Technical Journal.
  https://doi.org/10.1002/j.1538-7305.1948.tb01338.x
- Stevens 1946, *On the Theory of Scales of Measurement*,
  Science. https://doi.org/10.1126/science.103.2684.677
- Stone 1974, *Cross-Validatory Choice and Assessment of
  Statistical Predictions*, JRSS-B.
  https://doi.org/10.1111/j.2517-6161.1974.tb00994.x
- Storn & Price 1997, *Differential Evolution*, J. Global
  Optimization. https://doi.org/10.1023/A:1008202821328
- Thompson 1933, *On the Likelihood that One Unknown
  Probability Exceeds Another*, Biometrika.
  https://doi.org/10.1093/biomet/25.3-4.285
- Weimer et al. 2009, *Automatically Finding Patches Using
  Genetic Programming*, ICSE.
  https://doi.org/10.1109/ICSE.2009.5070536
- Welford 1962, *Note on a Method for Calculating Corrected
  Sums of Squares and Products*, Technometrics.
  https://doi.org/10.1080/00401706.1962.10490022
- Zhang & Li 2007, *MOEA/D*, IEEE TEC.
  https://doi.org/10.1109/TEVC.2007.892759
- Zitzler & Kunzli 2004, *Indicator-Based Selection in
  Multiobjective Search*, PPSN.
  https://doi.org/10.1007/978-3-540-30217-9_84
- guru26spr course review notes:
  https://github.com/txt/guru26spr/blob/main/docs/review/one.md
- Lauer, *Lua 5.1 Short Reference*:
  https://web.archive.org/web/2023/http://thomaslauer.com/download/luarefv51single.pdf

[contents](#contents)
