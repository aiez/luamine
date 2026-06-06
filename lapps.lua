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
  --np=20           GA/DE population
  --gens=100        GA generations
  --tour=5         GA tournament size
  --mut=0.8        GA mutation rate (frac of x-cols)
  --de_iter=30     DE iterations
  --budget=512     label/eval budget (acquire; ga ref = rows np+1..budget-np)
  --budget1=1000   oneplus1/sa/ls eval budget
  --check=4        post-acquire top-N to evaluate
  -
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

-- ## evolve (steady-state core; GA + DE share it) -------------

-- surrogate oracle: score(row) -> distance-to-ideal of nearest LABELED row.
-- synthetic rows (mutate/extrapolate perturb x only) carry a stale parent y,
-- so raw disty(row) is meaningless. Predict y via nearest real row in x-space.
local function defaultOracle(data,    ref)
  ref = data.rows
  return function(r)
    return lull.disty(data.cols, lull.near(data.cols, r, ref, the.p)[1], the.p) end end

-- Pareto predicate: a "better" than b? (arity-3 for a common signature;
-- this default ignores `ref` and compares the two rows directly.)
function m.betters(data)
  return function(a,b,_) return lull.better(data,a,b) end end

-- kNN surrogate predicate: synthetic rows carry a stale parent y, so snap each
-- to its nearest LABELED row in `ref` (x-space), then Pareto-compare those.
function m.knn(data)
  return function(a,b,ref)
    return lull.better(data, lull.near(data.cols,a,ref,the.p)[1],
                             lull.near(data.cols,b,ref,the.p)[1]) end end

-- steady-state search. kid(pop,i) -> child. Best tracked by disty.
-- Returns bob (best row), lob ({{evals,score,row},...}).
local function evolve(data,kid,iter,    pop,y,es,bob,bd,lob,h,c,d)
  pop = l.slice(l.shuffle(l.copy(data.rows)), 1, the.np)
  y   = defaultOracle(data)
  es,bob,bd,lob,h = l.map(pop,y), nil, huge, {}, #pop
  for i,e in ipairs(es) do
    if e < bd then bd,bob = e,pop[i]; lob[1+#lob] = {h,bd,pop[i]} end end
  for _=1, iter or the.gens do
    for i=1,#pop do
      c = kid(pop,i); d = y(c); h = h+1
      if d < es[i] then pop[i],es[i] = c,d end
      if d < bd    then bd,bob = d,c; lob[1+#lob] = {h,bd,c} end end end
  return bob,lob end

-- GA generator: returns a stepper fn. Each call evolves ONE generation and
-- returns (gen, pop, ref); nil when `the.gens` are exhausted. Only one pop
-- lives at a time, so 1000 gens cost the memory of one. All reporting/best-
-- tracking is external (see m.track) -- selection here uses `better` only.
-- better(a,b,ref)->bool: is a better than b? defaults to direct Pareto
-- (ignores ref). Pass m.knn(data) to score synthetic rows via nearest
-- labeled neighbor in `ref` (= rows past the population).
-- Usable in a generic for:  for gen,pop,ref in m.ga(data,better) do ... end
function m.ga(data, better,
              mutate,selects,good,crossOver,pop,ref,gen) --> stepper
  better= better or m.betters(data)
  mutate= function(row)
    return lull.picks(data, row, max(1, floor(the.mut*(#data.cols.x)))) end
  selects= function(t,      u)
    u={}; for _=1,#t do u[1+#u]=good(t) end; return u end
  good= function(t,    a,b)
    a = t[rand(#t)]
    for _ = 2,the.tour do
      b = t[rand(#t)]
      if better(b,a,ref) then a=b end end        -- keep b if b betters a
    return a end
  crossOver= function(n,parents,     u,mum,dad,cut)
    u={}
    while #u < n do
      mum, dad = parents[rand(#parents)], parents[rand(#parents)]
      u[1+#u] = l.copy(mum)
      if rand() < the.cr then                  -- crossover w/ prob cr, else clone mum
        cut = rand((#data.cols.x) - 1)
        for j,c in ipairs(data.cols.x) do
          u[#u][c.at]= (j <= cut and mum or dad)[c.at] end end end
    return u end
  -- ---------------
  l.shuffle(data.rows)
  pop = l.slice(data.rows, 1, the.np)
  ref = l.slice(data.rows, the.np+1, the.budget - the.np)  -- surrogate ref (used by m.knn)
  return function()                              -- one step = one generation
    gen = (gen or 0) + 1
    if gen <= the.gens then                       -- else falls through -> nil (done)
      pop = crossOver(#pop, selects(l.map(pop,mutate)))
      return gen, pop, ref end end end           -- yields gens 1..the.gens

-- fold ANY stepper -> bob (best snapped row) + lob of this
-- optimizer's improvements {who,eval,gen,disty,nbr}. Each
-- yielded synthetic row is snapped to its nearest real row
-- (true y); disty is taken on that. Streams one step at a time.
-- Prints "." per step via l.say.
function m.track(name, step, cols, rows,
                 bob,bd,lob,h,nbr,d) --> bob,lob
  bob, bd, lob, h = nil, huge, {}, 0
  for gen,kids in step do
    l.say(".")
    for _,r in ipairs(kids) do
      h   = h + 1
      nbr = lull.near(cols, r, rows, the.p)[1]
      d   = lull.disty(cols, nbr, the.p)
      if d < bd then
        bd, bob = d, nbr
        lob[1+#lob] = {who=name, eval=h, gen=gen,
                       disty=d, nbr=nbr} end end end
  l.say("\n")
  return bob, lob end

-- run a list of optimizers, merge their traces into one
-- global-best timeline. opts = {{name,stepper},...}. Each record
-- carries who/eval/gen/disty/nbr. Sort by eval, then keep only
-- rows that beat the best disty seen across ALL optimizers.
function m.race(data, opts,    all, lob, bd) --> lob
  all = {}
  for _,o in ipairs(opts) do
    local _, lb = m.track(o[1], o[2], data.cols, data.rows)
    for _,e in ipairs(lb) do all[1+#all] = e end end
  l.keysort(all, function(e) return e.eval end)
  lob, bd = {}, huge
  for _,e in ipairs(all) do
    if e.disty < bd then bd = e.disty; lob[1+#lob] = e end end
  return lob end

-- print y-goal table for a search: header, row0 = data averages (means),
-- then each improvement in `lob` (new disty minima). Synthetic rows snapped
-- to their nearest real row so the y-goals shown are real. Returns disty list.
function m.report(data,lob,    ys,rows,row,nbr,d,dists)
  ys   = data.cols.y
  rows = {{"stage","eval","disty"}}                -- header row of cells
  for _,c in ipairs(ys) do rows[1][1+#rows[1]] = c.txt end
  row = {"average","-","-"}                         -- row0 = mean of each goal
  for _,c in ipairs(ys) do row[1+#row] = l.o(c.mu) end
  rows[1+#rows] = row
  dists = {}
  for _,e in ipairs(lob) do                         -- e = {gen,eval,row}
    nbr = lull.near(data.cols, e[3], data.rows, the.p)[1]
    d   = lull.disty(data.cols, nbr, the.p);  dists[1+#dists] = d
    row = {"gen "..e[1], e[2], l.o(d)}
    for _,c in ipairs(ys) do row[1+#row] = l.o(nbr[c.at]) end
    rows[1+#rows] = row end
  l.tabulate(rows, {"<"}, "  ")                      -- col 1 left, rest right; 2-space gap
  return dists end

-- DE/rand/1: extrapolate 3 distinct members; steady-state.
function m.de(data) --> bob,lob
  return evolve(data, function(p,_,    a)
    repeat a = l.anys(p,3)
    until a[1]~=a[2] and a[1]~=a[3] and a[2]~=a[3]
    return lull.extrapolate(data.cols.x, a[1],a[2],a[3], the.F) end,
    the.de_iter) end

-- ## (1+1) search --------------------------------------------

-- (1+1) stepper. mutate(s)->candidates. accept(e,en,h,b)->bool.
-- oracle(s)->disty. One step = one mutate batch, yields
-- ("", kids, nil). Internal s,e + restart live here (search).
-- Returns nil after `budget` evals. Best-tracking is external
-- (see m.track).
function m.oneplus1(data,mutate,accept,oracle,budget,restart,
                    s,e,h,imp,bd) --> stepper
  budget  = budget  or the.budget1
  restart = restart or 0
  oracle  = oracle  or defaultOracle(data)
  s, e    = l.copy(data.rows[rand(#data.rows)]), huge
  h, imp, bd = 0, 0, huge
  return function(    kids,en)
    if h >= budget then return end
    kids = mutate(s)
    for _,sn in ipairs(kids) do
      h  = h + 1
      en = oracle(sn)
      if accept(e, en, h, budget) then s, e = sn, en end
      if en < bd then bd, imp = en, h end
      if restart > 0 and h - imp > restart then
        s, e, imp =
          l.copy(data.rows[rand(#data.rows)]), huge, h end
      if h >= budget then break end end
    return "", kids end end

-- simulated annealing (1+1). Returns a stepper.
function m.sa(data,oracle,budget,restart,    n) --> stepper
  n = max(1, floor(the.mut * #data.cols.x))
  return m.oneplus1(data,
    function(s) return { lull.picks(data, s, n) } end,
    function(e,en,h,b)
      return en < e
          or rand() < exp((e-en) / (1 - h/b + 1E-32)) end,
    oracle, budget, restart) end

-- local search (1+1). Returns a stepper.
function m.ls(data,oracle,budget,restart,    p,tries) --> stepper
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
    oracle, budget, restart or 100) end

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

eg["--ga"] = function(    data,better,bob,lob,d)
  data    = pickData()
  the.np, the.cr, the.gens = 50, 0.25, 50        -- demo defaults
  better  = m.knn(data)
  bob, lob = m.track(m.ga(data, better), better) -- search + bookkeeping
  d = m.report(data, lob)                         -- print table; d = disty/improvement
  return l.chk({"bob is row",  bob ~= nil,        true},
               {"improved",    d[#d] < d[1],      true}) end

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
