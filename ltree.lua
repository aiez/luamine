#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lu#file-style-md
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m,the,help = {},{},[[
NAME
      ltree.lua - tree train/test (nums=regress | syms=classify)

  SYNOPSIS
      ltree.lua [-t train] [-T test] [-b N] [-l N] [-p N]
                [-s N] [-m nums|syms] [--ACTION]

  OPTIONS
      -t  train=~/gits/moot/optimize/misc/auto93.csv  train CSV
      -T  Test=~/gits/moot/optimize/misc/auto93.csv   test CSV
      -b  bins=10        Num.bin count
      -l  leaf=8         stop recursion when #rows<leaf
      -p  p=2            Minkowski exponent
      -s  seed=1         RNG seed
      -c  cap=2048       random sample size before tree build
      -m  mode=nums      nums=regression, syms=classification

  ACTIONS
      --the         print defaults
      --all         run all egs
      --run         train, predict per mode, score stats
]]
local l    = require"lib"
local lu = require"lull"
local abs  = math.abs

-- ## Mode -----------------------------------------------------

-- Mode = strategy bundle for one task type.
-- Fields: Sumr (split summary ctor), y (target fn factory),
-- new (scorer ctor), add (per-row scoring), show (rollup).
local Mode = {}
m.Mode = Mode

-- syms: classification; y = klass label; vote majority via Sym
Mode.syms = {
  Sumr = lu.Sym.new,
  y    = function(data) return
           function(r) return r[data.cols.klass.at] end end,
  new  = function(file) return l.Confuse.new(file) end,
  add  = function(s, r, root, data, y)
           s:add(y(r),
             lu.vote(lu.relevant(root,r), y, lu.Sym.new)) end,
  show = function(s) s:show() end,
}

-- nums: regression; y = disty; predict via 1-NN at leaf
Mode.nums = {
  Sumr = lu.Num.new,
  y    = function(data, the) return function(r) 
	      return lu.disty(data.cols,r,the.p) end end,
  new  = function(file) return {file=file, errs={}} end,
  add  = function(s, r, root, data, y, the,    knn,yt,yp)
           knn = lu.near(data.cols, r, lu.relevant(root,r), the.p)
           yt, yp = y(r), y(knn[1])
           s.errs[1+#s.errs] = abs(yt - yp) / (yt + 1E-32) end,
  show =
    function(s,    mu,sd)
      mu, sd = l.welfords(s.errs)
      print(("y-mre\tmu=%.3f\tsd=%.3f\tn=%d\tfile=%s"):format(
             mu, sd, #s.errs, s.file)) end,
}

-- ## run ------------------------------------------------------

-- train on src, score over testSrc; src yields header+rows,
-- testSrc yields data rows (no header).
function m.run(the, src, testSrc, mode,
               data,root,y,score,ls) --> nil
  mode  = mode or Mode[the.mode]
  data  = lu.Data.new(src)
  y     = mode.y(data, the)
  root  = data:ftree(the.leaf, the.bins, the.p, the.cap)
  ls    = lu.leafStats(root)
  print(("# leaves=%d  leafMu=%.1f"):format(ls.n, ls:mid()))
  score = mode.new(the.Test or "")
  for r in testSrc do mode.add(score, r, root, data, y, the) end
  mode.show(score) end

-- ## eg -------------------------------------------------------
local eg = {}

eg["--run"] = function(    f)
  f = io.open(l.path(the.train))
  if not f then print("skip: no "..the.train); return true end
  f:close()
  m.run(the, l.csv(the.train), lu.body(the.Test))
  return true end

l.boot(the,help,eg,b4,"ltree")
return m
