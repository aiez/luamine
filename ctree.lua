#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m,the,help = {},{},[[
NAME
      ctree.lua - classification tree (train/test)

  SYNOPSIS
      ctree.lua [-t train.csv] [-T test.csv] [-b N] [-l N]
                [-s N] [--ACTION]

  OPTIONS
      -t  train=~/gits/moot/classify/diabetes.csv  train CSV
      -T  Test=~/gits/moot/classify/diabetes.csv   test CSV
      -b  bins=10         Num.bin count
      -l  leaf=8          stop recursion when #rows<leaf
      -s  seed=1          RNG seed

  ACTIONS
      --the         print defaults
      --all         run all egs
      --run         train, predict via majority vote, abcd
]]
local l    = require"lib"
local lull = require"lull"

function m.run(the,    cols,rows,root,y,ls,t,g,w) --> nil
  cols,rows = lull.read(the.train)
  root,y = lull.cols2tree(the, cols, rows,
    function(c) return function(r) return r[c.klass.at] end end,
    lull.Sym.new)
  ls = lull.leafStats(root)
  print(("# leaves=%d  leafMu=%.1f"):format(ls.n, ls:mid()))
  t = {}
  for r in lull.body(the.Test) do
    w = y(r)
    g = lull.vote(lull.relevant(root,r), y, lull.Sym.new)
    t[w]    = t[w] or {}
    t[w][g] = (t[w][g] or 0) + 1 end
  l.abcd(t, the.Test) end

-- ## eg -------------------------------------------------------
local eg = {}

eg["--run"] = function(    f)
  f = io.open(l.path(the.train))
  if not f then print("skip: no "..the.train); return true end
  f:close(); m.run(the); return true end

l.boot(the,help,eg,b4,"ctree")
return m
