<!-- Copyright (c) 2026 Tim Menzies, MIT License https://opensource.org/licenses/MIT -->
<a href="https://timm.fyi"><img align="right" alt="Author" src="https://img.shields.io/badge/Author-timm-dc143c?logo=readme&logoColor=white"></a><img align="right" alt="Language" src="https://img.shields.io/badge/Language-Lua-000080?logo=lua&logoColor=white"><img align="right" alt="License" src="https://img.shields.io/badge/License-MIT-32cd32?logo=open-source-initiative&logoColor=white"><img align="right" alt="Purpose" src="https://img.shields.io/badge/Purpose-AI·Applications·Teaching-7b68ee?logo=githubcopilot&logoColor=white">

### [https://github.com/aiez/luamine](https://github.com/aiez/luamine)
LUAMINE = LUA MINing Engines: lots of useful learners. Three
small files, each a few hundred lines long, no dependencies
beyond Lua 5.x: generic helpers, AI primitives (Num, Sym,
distance, trees, Bayes), and apps (clustering, classification,
active learning, GA/DE/SA/LS optimizers, synthetic data, anomaly
detection).

```bash
# install and test
git clone https://github.com/aiez/konfig ../konfig
git clone https://github.com/aiez/luamine luamine && cd luamine
lua lapps.lua --all
```

<a href="https://github.com/aiez/luamine"><img width="150" align="right" alt="qr" src="https://tiny.cc/tiny/qr-image/tiny.cc~luamine~l~150.png"></a>

**Sections:** [NAME](#name) | [SYNOPSIS](#synopsis) | [OPTIONS](#options) | [DATA](#data) | [TESTS](#tests) | [OUTPUT](#output) | [EXIT](#exit) | [SEE ALSO](#see-also) | [LICENSE](#license) | [AUTHOR](#author)

**Files:** [lib.lua](https://github.com/aiez/luamine#file-lib-lua) | [luamine.lua](https://github.com/aiez/luamine#file-luamine-lua) | [lapps.lua](https://github.com/aiez/luamine#file-lapps-lua) | [tut.md](https://github.com/aiez/luamine#file-tut-md) | [tut.html](https://github.com/aiez/luamine#file-tut-html) | [luamine-2.0.0-1.rockspec](https://github.com/aiez/luamine#file-luamine-2-0-0-1-rockspec) | [Makefile](https://github.com/aiez/luamine#file-makefile) | [style.md](https://github.com/aiez/luamine#file-style-md)

lib.lua = generic helpers (list, stats, csv, cli, o);
luamine.lua = AI primitives (Num, Sym, Cols, dist, tree, like,
pick, extrapolate); lapps.lua = apps (kmeans, classify, acquire,
bob, ga, de, sa, ls, sample, anomaly); tut.md/tut.html =
ten-lecture REPL tutorial (307 worked prompts; rebuild html:
`make tut.html`); style.md = read-fast cheat sheet.

## NAME

    luamine - multi-objective explanation, optimization, and
    anomaly detection via incremental stats, recursive
    bi-clustering, and active learning. Lua, three files, zero
    dependencies.

## SYNOPSIS

    lua lapps.lua   [-h] [--FLAG VALUE]... [--ACTION]...
    lua luamine.lua [-h] [--FLAG VALUE]... [--ACTION]...
    lua lib.lua     [-h] [--FLAG VALUE]... [--ACTION]...

    luarocks install luamine

## OPTIONS

    Shared:
      -t  --train=F   training CSV   ($MOOT/optimize/misc/auto93.csv)
      -T  --test=F    test CSV       (defaults to --train)
          --seed=N    RNG seed       (1)

    luamine.lua: --bins --leaf --p --cap --budget --k --m --F --cr
    lapps.lua:   --k_cluster --iter --few --start --wait --np
                 --gens --tour --mut --de_iter --budget --budget1
                 --dot --repeats --check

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

      lua lib.lua     --all  lists, rand, stats, sames, tabulate,
                             confuse, str, csv
      lua luamine.lua --all  cols, data, dist, cuts, tree, ftree,
                             bayes, mutate, body
      lua lapps.lua   --all  kmeans, kpp, classify, acquire, sample,
                             anomaly, bob, acq, ga, de, sa, ls, race

    Each prints `tag = value` check lines; runs end "all pass" or
    "N failed". Missing train CSV -> synthetic mock data (still runs).

## OUTPUT

    Check lines, tables, and trees. E.g. `lua luamine.lua --tree`:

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

    konfig    https://github.com/aiez/konfig      shared Makefile, dotfiles
    kah       https://github.com/aiez/kahlua     utility library, same style
    moot      http://github.com/timm/moot  optimization datasets
    style     https://github.com/aiez/luamine#file-style-md  coding conventions

## LICENSE

    MIT. https://choosealicense.com/licenses/mit/

## AUTHOR

    Tim Menzies <timm@ieee.org>
