#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
-- help options:
--   tiny.cc/lull#file-about-lua
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m = {}
local l    = require"lib"
local the = l.the
local lu = require"lull"
local abs  = math.abs

-- ## Mode -----------------------------------------------------

-- Mre: regression scorer = mean relative error |yt-yp|/yt.
-- Same :add(actual,predicted)+:show protocol as l.Confuse.
local Mre = {}
function Mre.new(file) return l.new(Mre, {file=file, errs={}}) end
function Mre.add(i,yt,yp)
  i.errs[1+#i.errs] = abs(yt-yp)/(yt+1E-32) end
function Mre.show(i,    mu,sd) --> nil
  mu,sd = l.welfords(i.errs)
  print(("y-mre\tmu=%.3f\tsd=%.3f\tn=%d\tfile=%s"):format(
        mu, sd, #i.errs, i.file)) end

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
            return lu.vote(lu.relevant(root,r), y, lu.Sym.new) end }

Mode.nums = {  -- regress: disty target, 1-NN at leaf, mre
  y     = function(d) return
            function(r) return lu.disty(d.cols,r,the.p) end end,
  Score = Mre.new,
  guess = function(root,d,r,y) return
            y(lu.near(d.cols,r,lu.relevant(root,r),the.p)[1]) end }

-- ## run ------------------------------------------------------

-- train on src, score over testSrc; src yields header+rows,
-- testSrc yields data rows (no header).
function m.run(the, src, testSrc, mode,
               data,y,root,score,ls) --> nil
  mode  = mode or Mode[the.mode]
  data  = lu.Data.new(src)
  y     = mode.y(data)
  root  = data:ftree(the.leaf, the.p, the.cap)
  ls    = lu.leafStats(root)
  print(("# leaves=%d  leafMu=%.1f"):format(ls.n, ls:mid()))
  score = mode.Score(the.test or "")
  for r in testSrc do score:add(y(r), mode.guess(root,data,r,y)) end
  score:show() end

-- ## eg -------------------------------------------------------
local eg = {}

eg["--run"] = function(    f)
  f = io.open(l.path(the.train))
  if not f then print("skip: no "..the.train); return true end
  f:close()
  m.run(the, l.csv(the.train), lu.body(the.test))
  return true end

l.boot(eg,b4,"ltree")
return m
