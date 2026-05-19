#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m,the,help = {},{},[[
NAME
      lnomaly.lua - anomaly / outlier detection

  SYNOPSIS
      lnomaly.lua [-t train.csv] [-k N] [-p N] [-q F]
                   [-s N] [--ACTION]

  OPTIONS
      -t  train=~/gits/moot/optimize/misc/auto93.csv  CSV
      -k  k=5             kth-neighbor dist as score
      -p  p=2             Minkowski exponent
      -q  q=0.95          quantile cutoff for outlier
      -s  seed=1          RNG seed

  ACTIONS
      --the         print defaults
      --all         run all egs
      --run         score rows, flag those > q-quantile
]]
-- API SKETCH:
--   m.score(cols,row,rows,k,p) --> qty
--     -- distx(cols, row, near(cols,row,rows,p)[k+1], p)
--     -- (k+1 to skip self at [1])
--   m.flag(cols,rows,k,p,q)    --> tbl of (row,score)
--     -- score all; keep where score > quantile(scores, q)
-- TEST: inject N synth outliers; check recall@N.
-- DEPENDS: lull.near, lull.distx

local l = require"lib"

-- TBD; will require"lull" once body lands
function m.run(the) --> nil
  print("lnomaly.lua: not yet implemented") end

-- ## eg -------------------------------------------------------
local eg = {}
eg["--run"] = function() m.run(the); return true end

l.boot(the,help,eg,b4,"lnomaly")
return m
