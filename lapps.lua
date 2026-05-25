#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
local help = [[
# Apps on top of lull primitives: cluster, classify, acquire, ga, de
(c) 2026 Tim Menzies <timm@ieee.org> MIT license
## options
  -t  --train=~/gits/moot/optimize/misc/auto93.csv  train CSV
      --seed=1     RNG seed
  --k_cluster=10   #clusters for kmeans/kpp
  --iter=10        kmeans iterations
  --few=256        kpp candidate sample
  --start=10       acquire warm-start labels
  --wait=10        classify warm-up before scoring
  --np=30          GA/DE population
  --gens=30        GA generations
  --tour=5         GA tournament size
  --cx=0.5         GA crossover prob (uses extrapolate)
  --mut=0.2        GA mutation rate (frac of x-cols)
  --de_iter=30     DE iterations
## egs
  --kmeans     kmeans cluster
  --kpp        kmeans++ centroid pick
  --classify   incremental NB test-then-train
  --acquire    active learning (Bayes scorer)
  --ga         genetic algorithm
  --de         differential evolution
]]
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m   = {}
local l   = require"lib"
local lull = require"lull"
local the = l.the
local floor, min, max, rand = math.floor, math.min, math.max, math.random

local Sym, Num, Data = lull.Sym, lull.Num, lull.Data

-- ## helpers --------------------------------------------------

-- load CSV if file exists; else nil.
local function loadCsv(file,    f) --> data|nil
  f = io.open(l.path(file))
  if not f then return nil end
  f:close()
  return Data.new(l.csv(file)) end

-- gen mock regression Data (n rows, nx X, 1 Y-).
local function mock(n,nx,    k,gen) --> data
  k = 0
  gen = function(    t)
    k = k + 1
    if k == 1 then
      t={}; for i=1,nx do t[i]="X"..i end; t[nx+1]="Y-"; return t end
    if k <= n+1 then
      t={}; for i=1,nx do t[i]=rand() end; t[nx+1]=rand(); return t end end
  return Data.new(gen) end

-- pick a data: --train CSV if exists, else mock.
local function pickData(nRow,nx) --> data
  return loadCsv(the.train) or mock(nRow or 200, nx or 6) end

-- ## cluster: kmeans / kpp ------------------------------------

-- group rows around centroids; return list of Data clusters.
function m.kmeans(data,k,iter,cents,    rows,out,j,best,bd,dist)
  rows = data.rows
  k    = k    or the.k_cluster
  iter = iter or the.iter
  cents = cents or l.anys(rows, k)
  for _=1,iter do
    out = {}; for i=1,#cents do out[i] = data:clone() end
    for _,r in ipairs(rows) do
      best, bd = 1, math.huge
      for j=1,#cents do
        dist = lull.distx(data.cols, cents[j], r, the.p)
        if dist < bd then best, bd = j, dist end end
      out[best]:add(r) end
    cents = {}
    for _,kid in ipairs(out) do
      if #kid.rows > 0 then cents[1+#cents] = kid.cols:mid() end end end
  return out end

-- kmeans++ seeding: pick centroids by squared-dist weight.
function m.kpp(data,k,few,    rows,out,t,ws,j,d,mn)
  rows = data.rows
  k    = k    or the.k_cluster
  few  = few  or the.few
  out  = { rows[rand(#rows)] }
  while #out < k do
    t = l.anys(rows, min(few, #rows))
    ws = {}
    for j=1,#t do
      mn = math.huge
      for _,c in ipairs(out) do
        d = lull.distx(data.cols, t[j], c, the.p)
        if d*d < mn then mn = d*d end end
      ws[j] = mn end
    out[1+#out] = t[l.pickDict(ws)] end
  return out end

-- ## classify: incremental NB ---------------------------------

-- test-then-train. Returns confusion {want={got=n}}.
function m.classify(data,wait,    h,cf,n,want,got,nRows,nKlasses,score,best,bs,k)
  wait = wait or the.wait
  h,cf = {},{}
  n = 0
  for _,row in ipairs(data.rows) do
    n = n + 1
    want = row[data.cols.klass.at]
    nRows = #data.rows; nKlasses = 0
    for _ in pairs(h) do nKlasses = nKlasses + 1 end
    if n >= wait and nKlasses > 0 then
      best, bs = nil, -math.huge
      for klass,d in pairs(h) do
        score = lull.likes(d, row, nRows, nKlasses)
        if score > bs then bs, best = score, klass end end
      cf[want] = cf[want] or {}
      cf[want][best] = (cf[want][best] or 0) + 1 end
    h[want] = h[want] or data:clone()
    h[want]:add(row) end
  return cf end

-- ## acquire: active learning ---------------------------------

-- Bayes acquisition: like(best) - like(rest). Bigger = pickier.
function m.acquireBayes(best,rest,row,    n)
  n = #best.rows + #rest.rows
  return lull.likes(best,row,n,2) - lull.likes(rest,row,n,2) end

-- centroid acquisition: dist(rest mid) - dist(best mid).
function m.acquireCentroid(data,best,rest,row)
  return lull.distx(data.cols,row,rest.cols:mid(),the.p)
       - lull.distx(data.cols,row,best.cols:mid(),the.p) end

-- main loop: warm-start via shuffle + label first --start, split
-- by disty into best (sqrt) vs rest; pick best-scoring unlabeled,
-- label, add to best (cap at sqrt(|lab|)); return labeled Data.
function m.acquire(data,score,budget,start,    rows,lab,best,rest,
                                              unlab,sorted,cap,r)
  score  = score  or m.acquireBayes
  budget = budget or the.budget
  start  = start  or the.start
  rows   = l.shuffle(l.slice(data.rows))
  lab    = data:clone(l.slice(rows, 1, start))
  unlab  = l.slice(rows, start+1)
  sorted = l.keysort(lab.rows,
                     function(r) return lull.disty(lab.cols,r,the.p) end)
  cap    = floor(math.sqrt(#lab.rows))
  best   = data:clone(l.slice(sorted, 1, cap))
  rest   = data:clone(l.slice(sorted, cap+1))
  for _=1,budget do
    if #unlab == 0 then break end
    sorted = l.keysort(unlab,
                       function(r) return -score(data,best,rest,r) end)
    r = sorted[1]
    lab:add(r); best:add(r)
    -- shift unlab to drop r
    local rest2 = {}
    for _,r2 in ipairs(unlab) do if r2 ~= r then rest2[1+#rest2]=r2 end end
    unlab = rest2
    if #best.rows > floor(math.sqrt(#lab.rows)) then
      best.rows = l.keysort(best.rows,
                            function(rr) return lull.disty(lab.cols,rr,the.p) end)
      rest:add(table.remove(best.rows)) end end
  return lab end

-- ## GA / DE --------------------------------------------------

-- tournament select: k random, return best by fn (lower=better).
local function tourney(pop,fn,k,    best,bv,r,v)
  k = k or the.tour
  best = pop[rand(#pop)]; bv = fn(best)
  for _=2,k do
    r = pop[rand(#pop)]; v = fn(r)
    if v < bv then best, bv = r, v end end
  return best end

-- GA: init pop from data.rows. Each gen: tournament + crossover
-- (extrapolate) + mutate (picks). Returns bob, lob.
-- bob = best row found. lob = {{eval#, disty, row}, ...}
function m.ga(data,gens,np,F,    pop,bob,bd,lob,h,fn,parent,child,
                                  rivals,a,b,c,d)
  gens = gens or the.gens
  np   = np   or the.np
  F    = F    or the.F
  fn = function(r) return lull.disty(data.cols, r, the.p) end
  pop = l.slice(l.shuffle(l.slice(data.rows)), 1, np)
  pop = l.map(pop, function(r) local x={}; for i,v in ipairs(r) do x[i]=v end; return x end)
  h, bob, bd, lob = #pop, nil, math.huge, {}
  for _,r in ipairs(pop) do
    if fn(r) < bd then bd, bob = fn(r), r; lob[1+#lob]={h,bd,r} end end
  for _=1,gens do
    local nxt = {}
    for _=1,np do
      parent = tourney(pop, fn)
      rivals = l.anys(pop, 2)
      child = m.extrapolate_or_copy(data, parent, rivals[1], rivals[2], F)
      child = lull.picks(data, child, max(1, floor(the.mut * #data.cols.x)))
      h = h + 1
      d = fn(child)
      if d < bd then bd, bob = d, child; lob[1+#lob]={h,bd,child} end
      nxt[1+#nxt] = child end
    pop = nxt end
  return bob, lob end

-- helper: maybe crossover via extrapolate with prob cx, else copy.
function m.extrapolate_or_copy(data,a,b,c,F,    out)
  if rand() < the.cx then
    return lull.extrapolate(data.cols.x, a, b, c, F) end
  out = {}
  for i,v in ipairs(a) do out[i] = v end
  return out end

-- DE/rand/1: pop from rows. trial = extrapolate(a,b,c). keep if
-- better. Returns bob, lob.
function m.de(data,iter,np,F,    pop,es,fn,bob,bd,lob,h,
                                  trial,et,a,b,c,idxs,picked)
  iter = iter or the.de_iter
  np   = np   or the.np
  F    = F    or the.F
  fn = function(r) return lull.disty(data.cols, r, the.p) end
  pop = l.slice(l.shuffle(l.slice(data.rows)), 1, np)
  pop = l.map(pop, function(r) local x={}; for i,v in ipairs(r) do x[i]=v end; return x end)
  es  = l.map(pop, fn)
  h, bob, bd, lob = #pop, nil, math.huge, {}
  for j=1,#pop do
    if es[j] < bd then bd, bob = es[j], pop[j]; lob[1+#lob]={h,bd,pop[j]} end end
  for _=1,iter do
    for i=1,#pop do
      -- pick 3 distinct from pop excluding i
      idxs = {}
      while #idxs < 3 do
        local r = rand(#pop)
        if r ~= i then
          local seen = false
          for _,x in ipairs(idxs) do if x==r then seen=true end end
          if not seen then idxs[1+#idxs] = r end end end
      a,b,c = pop[idxs[1]], pop[idxs[2]], pop[idxs[3]]
      trial = lull.extrapolate(data.cols.x, a, b, c, F)
      et = fn(trial); h = h + 1
      if et < es[i] then
        pop[i], es[i] = trial, et
        if et < bd then bd, bob = et, trial; lob[1+#lob]={h,bd,trial} end end end end
  return bob, lob end

-- ## egs ------------------------------------------------------
local eg = {}

eg["--kmeans"] = function(    data,clusters)
  data = pickData(200,4)
  clusters = m.kmeans(data, 5, 5)
  return l.chk({"k clusters",  #clusters,                5},
               {"all rows kept",
                 (function()
                   local n=0; for _,c in ipairs(clusters) do n=n+#c.rows end
                   return n end)(), #data.rows}) end

eg["--kpp"] = function(    data,cents)
  data = pickData(200,4)
  cents = m.kpp(data, 5, 64)
  return l.chk({"k cents", #cents, 5}) end

eg["--classify"] = function(    data,cf,n)
  data = m.Data.new{{"X1","X2","klass!"},
    {1,1,"a"},{1,2,"a"},{2,1,"a"},{2,2,"a"},
    {9,9,"b"},{9,8,"b"},{8,9,"b"},{8,8,"b"},
    {1,2,"a"},{9,9,"b"},{2,1,"a"},{8,8,"b"}}
  cf = m.classify(data, 4)
  n = 0; for _,gs in pairs(cf) do for _,c in pairs(gs) do n = n + c end end
  return l.chk({"cf nonempty", n > 0, true}) end

eg["--acquire"] = function(    data,lab,was)
  data = pickData(200,4)
  was, the.start = the.start, 10
  the.budget = 20
  lab = m.acquire(data, m.acquireBayes)
  the.start = was
  return l.chk({"labeled grew", #lab.rows > 10, true}) end

eg["--ga"] = function(    data,bob,lob,d)
  data = pickData(200,4)
  the.gens = 5; the.np = 10
  bob, lob = m.ga(data)
  d = lull.disty(data.cols, bob, the.p)
  return l.chk({"bob is row",     bob ~= nil,    true},
               {"lob nonempty",   #lob > 0,      true},
               {"disty finite",   d == d,        true}) end

eg["--de"] = function(    data,bob,lob,d)
  data = pickData(200,4)
  the.de_iter = 5; the.np = 10
  bob, lob = m.de(data)
  d = lull.disty(data.cols, bob, the.p)
  return l.chk({"bob is row",     bob ~= nil,    true},
               {"lob nonempty",   #lob > 0,      true},
               {"disty finite",   d == d,        true}) end

m.Data = Data
l.boot(eg,b4,"lapps",help)
return m
