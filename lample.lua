#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
-- help options:
--   tiny.cc/lull#file-about-lua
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

l.boot(eg,b4,"lample")
return m
