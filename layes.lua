#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
-- help options:
--   tiny.cc/lull#file-about-lua
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m = {}
-- API SKETCH:
--   m.fit(cols,rows) --> tbl of per-class Data (counts via :add)
--   m.like(klass,row) --> qty (prod of P(col=v|klass))
--   m.classify(klasses,row) --> v (argmax P(k)*like)
--     -- Num cols: gaussian PDF(mu,sd); Sym cols: smoothed freq
-- DEPENDS: lull.Num, lull.Sym, lull.Cols, lull.cells

local l = require"lib"
local the = l.the

-- TBD; will require"lull" once body lands
function m.run(the) --> nil
  print("layes.lua: not yet implemented") end

-- ## eg -------------------------------------------------------
local eg = {}
eg["--run"] = function() m.run(the); return true end

l.boot(eg,b4,"layes")
return m
