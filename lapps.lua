#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
local help = [[
# Apps: cluster, classify, acquire, bob, ga, de, sa, ls
(c) 2026 Tim Menzies <timm@ieee.org> MIT license
## options
  -t  --train=~/gits/moot/optimize/misc/auto93.csv  train CSV
      --seed=1     RNG seed
  --k_cluster=20   #clusters for kmeans/kpp
  --iter=10        kmeans iterations
  --few=128        active-pool cap (kpp + bob)
  --start=10       acquire warm-start labels
  --wait=10        classify warm-up before scoring
  --np=30          GA/DE population
  --gens=30        GA generations
  --tour=5         GA tournament size
  --cx=0.5         GA crossover prob (uses extrapolate)
  --mut=0.2        GA mutation rate (frac of x-cols)
  --de_iter=30     DE iterations
  --budget1=1000   oneplus1/sa/ls eval budget
  --check=4        post-acquire top-N to evaluate
## egs
  --kmeans     kmeans cluster
  --kpp        kmeans++ centroid pick
  --classify   incremental NB test-then-train
  --acquire    active learning (Bayes scorer)
  --ga         genetic algorithm
  --de         differential evolution
  --sa         simulated annealing (1+1)
  --ls         local search (1+1)
  --bob        split + acquire + tree + check -> best row
  --acq        batch CLI: 1 csv -> "win disty file"
  --sample     gen N synth rows via ftree + DE per leaf
  --anomaly    ftree + 1-NN-in-leaf distance
]]
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m   = {}
local l   = require"lib"
local lull = require"lull"
local the = l.the
local floor, min, max, rand, huge, sqrt, exp =
        math.floor, math.min, math.max,
        math.random, math.huge, math.sqrt, math.exp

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
      t={}; for i=1,nx do t[i]="X"..i end
      t[nx+1]="Y-"; return t end
    if k <= n+1 then
      t={}; for i=1,nx do t[i]=rand() end
      t[nx+1]=rand(); return t end end
  return Data.new(gen) end

-- pick a data: --train CSV if exists, else mock.
local function pickData(nRow,nx) --> data
  return loadCsv(the.train) or mock(nRow or 200, nx or 6) end

-- ## cluster: kmeans / kpp ------------------------------------

-- group rows around centroids. Returns clusters, errs (mean
-- intra-cluster distx per iter; should decrease).
function m.kmeans(data,k,iter,cents,  out,errs,err) --> out,errs
  k,iter = k or the.k_cluster, iter or the.iter
  cents  = cents or l.anys(data.rows, k)
  errs   = {}
  for _=1,iter do
    out = l.map(cents, function() return data:clone() end)
    for _,r in ipairs(data.rows) do
      out[l.argmin(cents, function(c)
        return lull.distx(data.cols,c,r,the.p) end)]:add(r) end
    err = 0
    for j,kid in ipairs(out) do
      for _,r in ipairs(kid.rows) do
        err = err + lull.distx(data.cols, cents[j], r, the.p) end
    end
    errs[1+#errs] = err / #data.rows
    cents = {}
    for _,kid in ipairs(out) do
      if #kid.rows>0 then
        cents[1+#cents] = kid.cols:mid() end end end
  return out, errs end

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
      mn = huge
      for _,c in ipairs(out) do
        d = lull.distx(data.cols, t[j], c, the.p)
        if d*d < mn then mn = d*d end end
      ws[j] = mn end
    out[1+#out] = t[l.pickDict(ws)] end
  return out end

-- ## classify: incremental NB ----------------------------------

-- test-then-train. Returns Confuse instance (call :show()).
function m.classify(data,wait,    h,cf,nKl,want,best,bs,s) --> cf
  wait = wait or the.wait
  h, cf, nKl = {}, l.Confuse.new(), 0
  for i,row in ipairs(data.rows) do
    want = row[data.cols.klass.at]
    if i >= wait and nKl > 0 then
      best, bs = nil, -huge
      for klass,d in pairs(h) do
        s = lull.likes(d, row, #data.rows, nKl)
        if s > bs then bs, best = s, klass end end
      cf:add(want, best) end
    if not h[want] then h[want] = data:clone(); nKl = nKl + 1 end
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

-- sort rows asc by disty (best first).
local function byDisty(data,rs)
  return l.keysort(rs,
    function(r) return lull.disty(data.cols,r,the.p) end) end

-- warm-start: label first `start` shuffled rows; split into
-- best (sqrt-sized) / rest. Returns lab,best,rest,unlab.
local function warmStart(data,rows,start,    lab,sorted,cap)
  lab    = data:clone(l.slice(rows, 1, start))
  sorted = byDisty(lab, lab.rows)
  cap    = floor(sqrt(#lab.rows))
  return lab,
         data:clone(l.slice(sorted, 1,     cap)),
         data:clone(l.slice(sorted, cap+1)),
         l.slice(rows, start+1) end

-- evict best's worst row into rest when |best| > sqrt(|lab|).
local function capBest(best,rest,lab)
  if #best.rows > floor(sqrt(#lab.rows)) then
    best.rows = byDisty(lab, best.rows)
    rest:add(table.remove(best.rows)) end end

-- pick best-scoring unlabeled, label it, recap. Returns lab.
function m.acquire(data,score,budget,start,    
                   rows,lab,best,rest,unlab,top)
  score  = score  or m.acquireBayes
  budget = budget or the.budget
  start  = start  or the.start
  rows   = l.shuffle(l.slice(data.rows))
  lab, best, rest, unlab = warmStart(data, rows, start)
  for _=1,budget do
    if #unlab == 0 then break end
    top = l.keysort(unlab,
      function(r) return score(data,best,rest,r) end, l.gt)
    lab:add(top[1]); best:add(top[1])
    unlab = l.slice(top, 2)
    capBest(best, rest, lab) end
  return lab end

-- ## sample / anomaly (ftree-based) ---------------------------

-- collect leaf nodes via recursive walk.
local function leaves(node,out)
  out = out or {}
  if node.leaf then out[1+#out] = node
  else leaves(node.left, out); leaves(node.right, out) end
  return out end

-- gen N synth rows. Build ftree, pick leaf, DE-extrapolate 3
-- leaf rows. Repeats till N rows generated.
function m.sample(data,N,    tree,leafs,out,leaf,rs) --> rows
  N      = N or 100
  tree   = data:ftree()
  leafs  = leaves(tree)
  out    = {}
  while #out < N do
    leaf = leafs[rand(#leafs)]
    if #leaf.rows >= 3 then
      rs = l.anys(leaf.rows, 3)
      out[1+#out] = lull.extrapolate(
        data.cols.x, rs[1], rs[2], rs[3], the.F) end end
  return out end

-- anomaly detector. Returns closure: row -> dist-to-1NN-in-leaf.
-- Caller compares to threshold. Tree built once.
function m.anomalyDetector(data,    tree) --> fn(row)->qty
  tree = data:ftree()
  return function(row,    leaf,nn)
    leaf = lull.relevant(tree, row)
    nn   = lull.near(data.cols, row, leaf, the.p)[1]
    if not nn then return huge end
    return lull.distx(data.cols, row, nn, the.p) end end

-- ## bob: active-tree-check pipeline ---------------------------

-- Shuffle. Split half (train,test). Cap train to the.few.
-- Active-learn (acquire) on capped train -> labeled set.
-- Tree on labeled. Sort test by leaf mean disty. Label top
-- the.check, return best by true disty + dxdy view.
function m.bob(data,score,
               d,rows,h,trH,teH,lab,tree,sorted,best)
  score = score or m.acquireBayes
  d     = data:dxdy()
  rows  = l.shuffle(l.copy(data.rows))
  h     = floor(#rows/2)
  trH   = l.slice(l.slice(rows, 1, h), 1, the.few)
  teH   = l.slice(rows, h+1)
  lab   = m.acquire(data:clone(trH), score)
  tree  = lab:tree()
  sorted = l.keysort(teH, function(r)
    return lull.mu_disty(
      lab.cols, lull.relevant(tree,r), the.p) end)
  best = l.keysort(l.slice(sorted, 1, the.check), d.y)[1]
  return best, d end

-- ## evolve (GA + DE share skeleton) --------------------------

-- default oracle: disty over y goals.
local function defaultOracle(data)
  return function(r)
    return lull.disty(data.cols, r, the.p) end end

-- seed best-so-far from initial pop scores.
-- Returns h (=#pop), bob (best row), bd (best score), lob.
local function seedBest(pop,es,    h,bob,bd,lob)
  h, bob, bd, lob = #pop, nil, huge, {}
  for j=1,#pop do
    if es[j] < bd then
      bd, bob = es[j], pop[j]
      lob[1+#lob] = {h,bd,pop[j]} end end
  return h, bob, bd, lob end

-- pop-based evolve.  nextGen(pop,oracle,data,i) -> row.
-- generational=true: build new pop each iter.
-- generational=false: in-place steady-state (DE-style).
-- oracle(row) -> score (lower=better). Default = disty.
-- Returns bob (best row), lob ({{h,score,row},...}).
function m.evolve(data,nextGen,generational,iter,np,oracle,
                  pop,es,h,bob,bd,lob) --> bob,lob
  np     = np     or the.np
  oracle = oracle or defaultOracle(data)
  pop = l.shuffle(l.copy(data.rows))
  pop = l.map(l.slice(pop, 1, np), l.copy)
  es  = l.map(pop, oracle)
  h, bob, bd, lob = seedBest(pop, es)
  for _=1,iter do
    local nxtP, nxtE = generational and {} or pop,
                       generational and {} or es
    for i=1,#pop do
      local child = nextGen(pop, oracle, data, i)
      local d = oracle(child); h = h + 1
      if generational then
        nxtP[1+#nxtP], nxtE[1+#nxtE] = child, d
      elseif d < es[i] then
        pop[i], es[i] = child, d end
      if d < bd then
        bd, bob = d, child; lob[1+#lob] = {h,bd,child} end end
    if generational then pop, es = nxtP, nxtE end end
  return bob, lob end

-- GA: tournament + cross + mutate; generational.
function m.ga(data,oracle,gens,np,
              tourney,nextGen) --> bob,lob
  tourney = function(pop,fn,k,    best,bv,r,v)
    k = k or the.tour
    best = pop[rand(#pop)]; bv = fn(best)
    for _=2,k do
      r = pop[rand(#pop)]; v = fn(r)
      if v < bv then best, bv = r, v end end
    return best end
  nextGen = function(pop,fn,d,    parent,r,child)
    parent = tourney(pop, fn)
    r      = l.anys(pop, 2)
    child  = (rand() < the.cx)
       and lull.extrapolate(d.cols.x, parent, r[1], r[2], the.F)
       or  l.copy(parent)
    return lull.picks(d, child,
                      max(1, floor(the.mut * #d.cols.x))) end
  return m.evolve(data, nextGen, true,
                  gens or the.gens, np, oracle) end

-- DE/rand/1: extrapolate 3 distinct pop members; steady-state.
function m.de(data,oracle,iter,np,    nextGen) --> bob,lob
  nextGen = function(pop,fn,d,i,    idxs,seen,r)
    idxs, seen = {}, {[i]=true}
    while #idxs < 3 do
      r = rand(#pop)
      if not seen[r] then seen[r]=true; idxs[1+#idxs]=r end end
    return lull.extrapolate(d.cols.x,
             pop[idxs[1]], pop[idxs[2]], pop[idxs[3]], the.F) end
  return m.evolve(data, nextGen, false,
                  iter or the.de_iter, np, oracle) end

-- ## (1+1) search --------------------------------------------

-- mutate(s) -> list of candidates. accept(e,en,h,b) -> bool.
-- oracle(s) -> score. Returns bob, lob.
function m.oneplus1(data,mutate,accept,oracle,budget,restart,
                    s,e,h,imp,bob,bd,lob) --> bob,lob
  budget  = budget  or 1000
  restart = restart or 0
  s, e    = l.copy(data.rows[rand(#data.rows)]), huge
  h, imp  = 0, 0
  bob, bd, lob = nil, huge, {}
  while h < budget do
    for _,sn in ipairs(mutate(s)) do
      h = h + 1
      local en = oracle(sn)
      if accept(e, en, h, budget) then s, e = sn, en end
      if en < bd then
        bob, bd, imp = l.copy(sn), en, h
        lob[1+#lob] = {h, bd, bob} end
      if restart > 0 and h - imp > restart then
        s, e, imp = l.copy(data.rows[rand(#data.rows)]), huge, h
        break end
      if h >= budget then break end end end
  return bob, lob end

-- simulated annealing.
function m.sa(data,oracle,budget,restart,    n) --> bob,lob
  n = max(1, floor(the.mut * #data.cols.x))
  return m.oneplus1(data,
    function(s) return { lull.picks(data, s, n) } end,
    function(e,en,h,b)
      return en < e
          or rand() < exp((e-en) / (1 - h/b + 1E-32)) end,
    oracle or defaultOracle(data), budget, restart or 0) end

-- local search.
function m.ls(data,oracle,budget,restart,    p,tries) --> bob,lob
  p, tries = 0.5, 20
  return m.oneplus1(data,
    function(s,    out,c,sn,reps)
      out, c = {}, data.cols.x[rand(#data.cols.x)]
      reps = (rand() < p) and tries or 1
      for _=1,reps do
        sn = l.copy(s); sn[c.at] = lull.pick(c, sn[c.at])
        out[1+#out] = sn end
      return out end,
    function(e,en) return en < e end,
    oracle or defaultOracle(data), budget, restart or 100) end

-- ## egs ------------------------------------------------------
local eg = {}

eg["--kmeans"] = function(    data,clusters,errs,n)
  data = pickData()
  clusters, errs = m.kmeans(data, 5, 8)
  n = 0; for _,c in ipairs(clusters) do n = n + #c.rows end
  for i,e in ipairs(errs) do
    print(("iter %d  err=%.4f"):format(i,e)) end
  return l.chk({"k clusters",   #clusters,         5},
               {"all rows kept", n,                #data.rows},
               {"err shrinks",   errs[#errs] <= errs[1],
                                                  true}) end

eg["--kpp"] = function(    data,cents)
  data = pickData()
  cents = m.kpp(data, 5, 64)
  return l.chk({"k cents", #cents, 5}) end

eg["--classify"] = function(    data,cf,n)
  data = loadCsv(the.train)
  if not (data and data.cols.klass) then        -- need a klass! col
    data = Data.new{{"X1","X2","klass!"},
      {1,1,"a"},{1,2,"a"},{2,1,"a"},{2,2,"a"},
      {9,9,"b"},{9,8,"b"},{8,9,"b"},{8,8,"b"},
      {1,2,"a"},{9,9,"b"},{2,1,"a"},{8,8,"b"}} end
  cf = m.classify(data)
  cf:show()
  n = 0
  for _,gs in pairs(cf.t) do
    for _,c in pairs(gs) do n = n + c end end
  return l.chk({"cf nonempty", n > 0, true}) end

eg["--acquire"] = function(    data,lab,was)
  data = pickData()
  was, the.start = the.start, 10
  the.budget = 20
  lab = m.acquire(data, m.acquireBayes)
  the.start = was
  return l.chk({"labeled grew", #lab.rows > 10, true}) end

eg["--sample"] = function(    data,synth)
  data = pickData()
  synth = m.sample(data, 50)
  return l.chk({"n synth", #synth, 50},
               {"row len", #synth[1], #data.cols.all}) end

eg["--anomaly"] = function(    data,det,d,outlier,known)
  data = pickData()
  det = m.anomalyDetector(data)
  known = data.rows[1]
  d = det(known)
  outlier = {}; for i,c in ipairs(data.cols.all) do
    outlier[i] = c.mu and 1E6 or known[i] end
  return l.chk({"known close", d < 0.5, true},
               {"outlier far", det(outlier) > d, true}) end

eg["--bob"] = function(    data,best,d)
  data = pickData()
  the.budget = 20
  the.start = 10
  best, d = m.bob(data)
  return l.chk({"bob is row", best ~= nil, true},
               {"win number", type(d.win(best)), "number"}) end

-- batch CLI: 1 CSV -> 1 line "win disty file" (moot sweep).
eg["--acq"] = function(    data,best,d,dy,ok,err)
  ok, err = pcall(function()
    data = loadCsv(the.train)
    if not data then error("missing file") end
    best, d = m.bob(data)
    dy = lull.disty(data.cols, best, the.p)
    print(string.format("%4.0f  %.4f  %s",
                        d.win(best), dy, the.train)) end)
  if not ok then print(string.format("ERR   ---     %s  # %s",
                                     the.train, err)) end
  return true end

eg["--ga"] = function(    data,bob,lob,d)
  data = pickData()
  the.gens = 5; the.np = 10
  bob, lob = m.ga(data)
  d = lull.disty(data.cols, bob, the.p)
  return l.chk({"bob is row",     bob ~= nil,    true},
               {"lob nonempty",   #lob > 0,      true},
               {"disty finite",   d == d,        true}) end

eg["--sa"] = function(    data,bob,lob,d)
  data = pickData()
  bob, lob = m.sa(data, nil, 100, 0)
  d = lull.disty(data.cols, bob, the.p)
  return l.chk({"bob is row",   bob ~= nil, true},
               {"lob nonempty", #lob > 0,   true},
               {"d finite",     d == d,     true}) end

eg["--ls"] = function(    data,bob,lob,d)
  data = pickData()
  bob, lob = m.ls(data, nil, 100, 50)
  d = lull.disty(data.cols, bob, the.p)
  return l.chk({"bob is row",   bob ~= nil, true},
               {"lob nonempty", #lob > 0,   true},
               {"d finite",     d == d,     true}) end

eg["--de"] = function(    data,bob,lob,d)
  data = pickData()
  the.de_iter = 5; the.np = 10
  bob, lob = m.de(data)
  d = lull.disty(data.cols, bob, the.p)
  return l.chk({"bob is row",     bob ~= nil,    true},
               {"lob nonempty",   #lob > 0,      true},
               {"disty finite",   d == d,        true}) end

m.Data = Data
l.boot(eg,b4,"lapps",help)
return m
