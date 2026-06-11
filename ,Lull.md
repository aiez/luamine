<!-- Copyright (c) 2026 Tim Menzies, MIT License https://opensource.org/licenses/MIT -->
<a href="https://timm.fyi"><img align="right" alt="Author" src="https://img.shields.io/badge/Author-timm-dc143c?logo=readme&logoColor=white"></a><img align="right" alt="Language" src="https://img.shields.io/badge/Language-Lua-000080?logo=lua&logoColor=white"><img align="right" alt="License" src="https://img.shields.io/badge/License-MIT-32cd32?logo=open-source-initiative&logoColor=white"><img align="right" alt="Purpose" src="https://img.shields.io/badge/Purpose-AI·Applications·Teaching-7b68ee?logo=githubcopilot&logoColor=white">

### [http://tiny.cc/lull](http://tiny.cc/lull)
LULL = Lots of Useful Learners (in Lua). Three small files, each a few hundred
lines long, no dependencies beyond Lua 5.x: generic helpers, AI
primitives (Num, Sym, distance, trees, Bayes), and apps (clustering,
classification, active learning, GA/DE/SA/LS optimizers, synthetic
data, anomaly detection).

```bash
# install and test
git clone http://tiny.cc/konfig ../konfig
git clone http://tiny.cc/lull lull && cd lull
lua lapps.lua --all
```

<img width="300" align="right" alt="image" src="https://gist.github.com/user-attachments/assets/3fe1b7c6-2673-4582-b3b1-5941a06d26ca" />

### Files
- [lib.lua](#file-lib-lua) — generic helpers (list, stats, csv, cli, o)
- [lull.lua](#file-lull-lua) — AI primitives (Num, Sym, Cols, dist, tree, like, pick, extrapolate)
- [lapps.lua](#file-lapps-lua) — apps (kmeans, classify, acquire, bob, ga, de, sa, ls, sample, anomaly)
- [tut.md](#file-tut-md) — ten-lecture REPL tutorial (307 worked prompts, glossary, Lua appendix)
- [tut.html](#file-tut-html) — same tutorial, styled + self-contained; download and open (rebuild: `make tut.html`)
- [Makefile](#file-makefile) — build, lint, pdf, sh, vi, cv, lull_acq targets
- [style.md](#file-style-md) — read-fast cheat sheet + contributing rules

## NAME

    lull - multi-objective explanation, optimization, and anomaly
    detection via incremental stats, recursive bi-clustering, and
    active learning. Lua, three files, zero dependencies.

## SYNOPSIS

    lua lapps.lua [-h] [--FLAG VALUE]... [--ACTION]...
    lua lull.lua  [-h] [--FLAG VALUE]... [--ACTION]...
    lua lib.lua   [-h] [--FLAG VALUE]... [--ACTION]...

## OPTIONS

    Shared:
      -t  --train=F   training CSV   ($MOOT/optimize/misc/auto93.csv)
      -T  --test=F    test CSV       (defaults to --train)
          --seed=N    RNG seed       (1)

    lull.lua:  --bins --leaf --p --cap --budget --k --m --F --cr
    lapps.lua: --k_cluster --iter --few --start --wait --np --gens
               --tour --mut --de_iter --budget --budget1 --dot
               --repeats --check

    `lua FILE.lua -h` lists every flag with its default. $MOOT =
    data repo root (env var; default ~/gits/moot).

## DATA

    CSV with self-describing header; no separate schema file:

      first char UPPER  -> numeric (Num)
      first char lower  -> symbolic (Sym)
      suffix '+'        -> numeric goal, maximize
      suffix '-'        -> numeric goal, minimize
      suffix '!'        -> symbolic goal (klass)
      suffix 'X'        -> ignore
      else              -> predictor
      missing value     -> '?'

    E.g. auto93.csv: Clndrs,Volume,HpX,Lbs-,Acc+,Model,origin,Mpg+

## TESTS

    Every action is a test; --all runs them in order:

      lua lib.lua   --all    lists, rand, stats, sames, tabulate,
                             confuse, str, csv
      lua lull.lua  --all    cols, data, dist, cuts, tree, ftree,
                             bayes, mutate, body
      lua lapps.lua --all    kmeans, kpp, classify, acquire, sample,
                             anomaly, bob, acq, ga, de, sa, ls, race

    Each prints `tag = value` check lines; runs end "all pass" or
    "N failed". Missing train CSV -> synthetic mock data (still runs).

## OUTPUT

    Check lines, tables, and trees. E.g. `lua lull.lua --tree`:

         n     Mpg+  disty  tree
      +  10      30   0.26  Volume <= 105 |  Lbs- <= 2130
      -   8      20   0.69  Volume >  191

    `lua lapps.lua --race` prints one merged best-so-far trace
    across ga/de/sa/ls, sorted by #evals.

## EXIT

    0 always (including test failures, which print as FAIL lines;
    grep FAIL to detect). Non-zero only on Lua errors (e.g. bad
    flag, missing required file for --acq).

## SEE ALSO

    konfig    http://tiny.cc/konfig      shared Makefile, dotfiles
    moot      http://github.com/timm/moot  optimization datasets
    style     http://tiny.cc/lull#file-style-md  coding conventions

## LICENSE

    MIT. https://choosealicense.com/licenses/mit/

## AUTHOR

    Tim Menzies <timm@ieee.org>
