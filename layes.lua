#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m,the,help = {},{},[[
NAME
      layes.lua - naive bayes classify

  SYNOPSIS
      layes.lua [-t train.csv] [-T test.csv] [-s N] [--ACTION]

  OPTIONS
      -t  train=~/gits/moot/classify/diabetes.csv  train CSV
      -T  Test=~/gits/moot/classify/diabetes.csv   test CSV
      -s  seed=1          RNG seed

  ACTIONS
      --the         print defaults
      --all         run all egs
      --run         train per-class, predict argmax, abcd
]]
-- API SKETCH:
--   m.fit(cols,rows) --> tbl of per-class Data (counts via :add)
--   m.like(klass,row) --> qty (prod of P(col=v|klass))
--   m.classify(klasses,row) --> v (argmax P(k)*like)
--     -- Num cols: gaussian PDF(mu,sd); Sym cols: smoothed freq
-- DEPENDS: lull.Num, lull.Sym, lull.head, lull.cells

local l = require"lib"

-- TBD; will require"lull" once body lands
function m.run(the) --> nil
  print("layes.lua: not yet implemented") end

-- ## eg -------------------------------------------------------
local eg = {}
eg["--run"] = function() m.run(the); return true end

l.boot(the,help,eg,b4,"layes")
return m
