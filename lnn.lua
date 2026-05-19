#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m,the,help = {},{},[[
NAME
      lnn.lua - k-nearest-neighbors (classify/regress)

  SYNOPSIS
      lnn.lua [-t train.csv] [-T test.csv] [-k N] [-p N]
              [-s N] [--ACTION]

  OPTIONS
      -t  train=~/gits/moot/classify/diabetes.csv  train CSV
      -T  Test=~/gits/moot/classify/diabetes.csv   test CSV
      -k  k=5             num neighbors (skip self at [1])
      -p  p=2             Minkowski exponent
      -s  seed=1          RNG seed

  ACTIONS
      --the         print defaults
      --all         run all egs
      --run         train, predict via majority vote, abcd
]]
-- API SKETCH:
--   m.classify(cols,train,query,k,p) --> v
--     -- vote over slice(near(cols,query,train,p), 2, k+1)
--   m.regress(cols,train,query,k,p)  --> qty
--     -- mean y over slice(near(cols,query,train,p), 2, k+1)
-- Self at near()[1] (dist 0); skip -> start at 2.
-- DEPENDS: lull.near, lull.distx, lull.Sym, lull.Num

local l = require"lib"

-- TBD; will require"lull" once body lands
function m.run(the) --> nil
  print("lnn.lua: not yet implemented") end

-- ## eg -------------------------------------------------------
local eg = {}
eg["--run"] = function() m.run(the); return true end

l.boot(the,help,eg,b4,"lnn")
return m
