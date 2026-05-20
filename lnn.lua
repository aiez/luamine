#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
-- help options:
--   tiny.cc/lull#file-about-lua
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m = {}
-- API SKETCH:
--   m.classify(cols,train,query,k,p) --> v
--     -- vote over slice(near(cols,query,train,p), 2, k+1)
--   m.regress(cols,train,query,k,p)  --> qty
--     -- mean y over slice(near(cols,query,train,p), 2, k+1)
-- Self at near()[1] (dist 0); skip -> start at 2.
-- DEPENDS: lull.near, lull.distx, lull.Sym, lull.Num

local l = require"lib"
local the = l.the

-- TBD; will require"lull" once body lands
function m.run(the) --> nil
  print("lnn.lua: not yet implemented") end

-- ## eg -------------------------------------------------------
local eg = {}
eg["--run"] = function() m.run(the); return true end

l.boot(eg,b4,"lnn")
return m
