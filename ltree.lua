#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
local help = [[
# tree learner (nums=regress, syms=classify)
(c) 2026 Tim Menzies <timm@ieee.org> MIT license
## options
  -t  --train=~/gits/moot/optimize/misc/auto93.csv  train CSV
  -T  --test=~/gits/moot/optimize/misc/auto93.csv   test CSV
      --seed=1     RNG seed
  --bins=10    Num.bin count
  --leaf=8     stop recursion when #rows<leaf
  --p=2        Minkowski exponent
  --cap=2048   random sample size before tree build
  --mode=nums  nums=regression, syms=classification
## egs
  --run   train, predict per mode, score stats
]]
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m = {}
local l   = require"lib"
local the = l.the
local lu  = require"lull"

-- ## Mode -----------------------------------------------------

-- Mode = task strategy, 3 fields: y (target fn factory), Score
-- (scorer class w/ :add(actual,predicted)+:show), guess (leaf
-- prediction). Scoring/printing are generic over Score.
local Mode = {}
m.Mode = Mode

Mode.syms = {  -- classify: klass label, vote at leaf, confusion
  y     = function(d) return
            function(r) return r[d.cols.klass.at] end end,
  Score = l.Confuse.new,
  guess = function(root,d,r,y)
    return lu.adds(lu.relevant(root,r),
                   lu.Sym.new(), y):mid() end }

Mode.nums = {  -- regress: disty target, 1-NN at leaf, mre
  y     = function(d) return
            function(r) return lu.disty(d.cols,r,the.p) end end,
  Score = l.Mre.new,
  guess = function(root,d,r,y,    nn)
    nn = lu.near(d.cols, r, lu.relevant(root,r), the.p)
    return y(nn[1]) end }

-- ## run ------------------------------------------------------

-- train on src, score over testSrc; src yields header+rows,
-- testSrc yields data rows (no header).
function m.run(the, src, testSrc, mode,
               data,y,root,score,ls) --> nil
  mode  = mode or Mode[the.mode]
  data  = lu.Data.new(src)
  y     = mode.y(data)
  root  = data:ftree(the.leaf, the.p, the.cap)
  lu.show(root,data.cols)
  ls    = lu.leafStats(root)
  print(("# leaves=%d  leafMu=%.1f"):format(ls.n, ls:mid()))
  score = mode.Score(the.test or "")
  for r in testSrc do
    score:add(y(r), mode.guess(root,data,r,y)) end
  score:show() end

-- ## eg -------------------------------------------------------
local eg = {}

eg["--run"] = function(    f)
  f = io.open(l.path(the.train))
  if not f then print("skip: no "..the.train); return true end
  f:close()
  m.run(the, l.csv(the.train), lu.body(the.test))
  return true end

l.boot(eg,b4,"ltree",help)
return m
