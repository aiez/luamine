#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
-- help options:
--   tiny.cc/lull#file-about-lua
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m = {}
-- API SKETCH:
--   m.score(cols,row,rows,k,p) --> qty
--     -- distx(cols, row, near(cols,row,rows,p)[k+1], p)
--     -- (k+1 to skip self at [1])
--   m.flag(cols,rows,k,p,q)    --> tbl of (row,score)
--     -- score all; keep where score > quantile(scores, q)
-- TEST: inject N synth outliers; check recall@N.
-- DEPENDS: lull.near, lull.distx

local l = require"lib"
local the = l.the

-- TBD; will require"lull" once body lands
function m.run(the) --> nil
  print("lnomaly.lua: not yet implemented") end

-- ## eg -------------------------------------------------------
local eg = {}
eg["--run"] = function() m.run(the); return true end

l.boot(eg,b4,"lnomaly")
return m
