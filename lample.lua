#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
local help = [[
# pick/synth a subset of rows
(c) 2026 Tim Menzies <timm@ieee.org> MIT license
## options
  -t  --train=~/gits/moot/optimize/misc/auto93.csv  train CSV
  -T  --test=~/gits/moot/optimize/misc/auto93.csv   test CSV
      --seed=1          RNG seed
  --n=20            sample size
  --k=5             knn for smote/centralize
  --p=2             Minkowski exponent
  --method=random   random|diverse|centralize|smote
## egs
  --run   print sampled rows
]]
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m = {}
-- METHODS:
--   random(rows,n)         shuffle + slice. baseline.
--   diverse(cols,rows,n,p) FFT: first rand; next=row maxing
--                          near(cols,row,picked,p)[1] dist.
--   centralize(cols,rows,k,p)
--                          cluster (lmeans), 1 row/cluster (centroid).
--                          Compresses N rows -> k rows.
--   smote(cols,rows,n,k,p) synth: interpolate row with rand pick
--                          from slice(near(...), 2, k+1).
-- TESTS (Makefile-driven): sample -> lnn/ltree, compare acc/RMSE.
--   smote should beat random on imbalanced.
--   diverse should beat random on small budget.
-- DEPENDS: lull.near, lull.distx, lmeans.lua (for centralize)

local l = require"lib"
local the = l.the

-- TBD; will require"lull" once body lands
function m.run(the) --> nil
  print("lample.lua: not yet implemented") end

-- ## eg -------------------------------------------------------
local eg = {}
eg["--run"] = function() m.run(the); return true end

l.boot(eg,b4,"lample",help)
return m
