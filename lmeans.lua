#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m,the,help = {},{},[[
NAME
      lmeans.lua - kmeans clustering (kmeans++ seed)

  SYNOPSIS
      lmeans.lua [-t train.csv] [-k N] [-p N] [-s N] [--ACTION]

  OPTIONS
      -t  train=~/gits/moot/optimize/misc/auto93.csv  train CSV
      -k  k=8             num clusters
      -p  p=2             Minkowski exponent
      -s  seed=1          RNG seed

  ACTIONS
      --the         print defaults
      --all         run all egs
      --run         cluster rows; show centroids
]]
-- API SKETCH:
--   m.seed(cols,rows,k,p)    --> centroids (kmeans++ D^2 trick)
--     -- first random; next weighted by dist^2 to nearest centroid
--     -- = lull.near(cols, row, centroids, p)[1] dist squared
--   m.assign(cols,rows,cents,p) --> tbl of clusters
--     -- each row -> lull.near(cols, row, centroids, p)[1]
--   m.update(cols,cluster)   --> centroid row (col-wise mid)
--   m.run loops seed/assign/update until stable
-- DEPENDS: lull.near, lull.distx, lull.Num.mid, lull.Sym.mid

local l = require"lib"

-- TBD; will require"lull" once body lands
function m.run(the) --> nil
  print("lmeans.lua: not yet implemented") end

-- ## eg -------------------------------------------------------
local eg = {}
eg["--run"] = function() m.run(the); return true end

l.boot(the,help,eg,b4,"lmeans")
return m
