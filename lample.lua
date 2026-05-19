#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m,the,help = {},{},[[
NAME
      lample.lua - pick/synth subset of rows

  SYNOPSIS
      lample.lua [-t train.csv] [-n N] [-k N] [-p N]
                  [--method M] [-s N] [--ACTION]

  OPTIONS
      -t  train=~/gits/moot/optimize/misc/auto93.csv  CSV
      -n  n=20            sample size
      -k  k=5             knn for smote/centralize
      -p  p=2             Minkowski exponent
      -s  seed=1          RNG seed
      --method=random     random|diverse|centralize|smote

  ACTIONS
      --the         print defaults
      --all         run all egs
      --run         print sampled rows
]]
-- METHODS:
--   random(rows,n)         shuffle + slice. baseline.
--   diverse(cols,rows,n,p) FFT: first rand; next=row maxing
--                          near(cols,row,picked,p)[1] dist.
--   centralize(cols,rows,k,p)
--                          cluster (lmeans), 1 row/cluster (centroid).
--                          Compresses N rows -> k rows.
--   smote(cols,rows,n,k,p) synth: interpolate row with rand pick
--                          from slice(near(...), 2, k+1).
-- TESTS (Makefile-driven): sample -> lnn/rtree, compare acc/RMSE.
--   smote should beat random on imbalanced.
--   diverse should beat random on small budget.
-- DEPENDS: lull.near, lull.distx, lmeans.lua (for centralize)

local l = require"lib"

-- TBD; will require"lull" once body lands
function m.run(the) --> nil
  print("lample.lua: not yet implemented") end

-- ## eg -------------------------------------------------------
local eg = {}
eg["--run"] = function() m.run(the); return true end

l.boot(the,help,eg,b4,"lample")
return m
