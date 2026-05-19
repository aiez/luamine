#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m,the,help = {},{},[[
NAME
      rtree.lua - regression tree (train/test)

  SYNOPSIS
      rtree.lua [-t train.csv] [-T test.csv] [-b N] [-l N]
                [-p N] [-s N] [--ACTION]

  OPTIONS
      -t  train=~/gits/moot/optimize/misc/auto93.csv  train CSV
      -T  Test=~/gits/moot/optimize/misc/auto93.csv   test CSV
      -b  bins=10         Num.bin count
      -l  leaf=8          stop recursion when #rows<leaf
      -p  p=2             Minkowski exponent for NN at leaf
      -s  seed=1          RNG seed

  ACTIONS
      --the         print defaults
      --all         run all egs
      --run         train, predict via k=1 NN, err stats
]]
local l    = require"lib"
local lull = require"lull"
local abs = math.abs

function m.run(the,    cols,rows,root,y,ls,errs,mu,sd) --> nil
  cols,rows = lull.read(the.train)
  root,y = lull.cols2tree(the, cols, rows,
    function(c,t) return function(r)
      return lull.disty(c, r, t.p) end end,
    lull.Num.new)
  ls = lull.leafStats(root)
  print(("# leaves=%d  leafMu=%.1f"):format(ls.n, ls:mid()))
  errs = {}
  for r in lull.body(the.Test) do errs[1+#errs] = abs(y(r) -
    y(lull.near(cols,r,lull.relevant(root,r),the.p)[1])) end
  mu,sd = l.welfords(errs)
  print(("disty-err\tmu=%.3f\tsd=%.3f\tn=%d\tfile=%s"):format(
        mu, sd, #errs, the.Test)) end

-- ## eg -------------------------------------------------------
local eg = {}

eg["--run"] = function(    f)
  f = io.open(l.path(the.train))
  if not f then print("skip: no "..the.train); return true end
  f:close(); m.run(the); return true end

l.boot(the,help,eg,b4,"rtree")
return m
