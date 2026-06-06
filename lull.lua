#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
local help = [[
# AI primitives: Num, Sym, Cols, dist, tree
(c) 2026 Tim Menzies <timm@ieee.org> MIT license
## options
  -t  --train=~/gits/moot/optimize/misc/auto93.csv  train CSV
  -T  --test=~/gits/moot/optimize/misc/auto93.csv   test CSV
      --seed=1     RNG seed
  --bins=2     Num cut count (percentile-spaced)
  --leaf=3     stop recursion when #rows < leaf
  --p=2        default Minkowski exponent for dist
  --cap=2048   ftree row-sample size before build
  --budget=32  label budget for active acquire loop
  --k=1        Bayes Laplace/Lidstone smoothing
  --m=2        Bayes m-estimate prior weight
  --F=0.5      DE extrapolate scale
  --cr=0.9     DE crossover rate (per dim)
## egs
  --Sym        symbolic col
  --Num        numeric col
  --adds       fold src into accumulator
  --head       parse header -> Cols {names,all,x,y}
  --Data       Data ctor + dxdy dist view + centroid
  --clone      Data:clone (fresh cols, keeps names)
  --distx      Minkowski dist over x cols
  --Cut        cut emitter + apply (Sym/Num)
  --bestCut    pick best cut across x cols
  --tree       supervised greedy bi-tree on y
  --ftree      fastmap-symbolic bi-tree
  --poles      pick 2 far rows via fastmap
  --relevant   descend tree to leaf
  --near       rows sorted by dist to query (k-NN)
  --disty      distance to ideal over y goals
  --body       iter csv rows (skip header)
  --leafStats  per-leaf fn folded into Num
  --show       print tree as if/else rules
  --like       Bayes likelihood (Sym m-est / Num gauss)
  --likes      log-sum-likes over x cols
  --pick       sample new col value
  --picks      mutate n random x-cols of a row
  --extrapolate  DE blend a + F*(b-c)
]]
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m = {}
local floor,exp,abs,log,sqrt,pi,huge =
        math.floor, math.exp, math.abs,
        math.log,   math.sqrt, math.pi, math.huge
local min,max,rand = math.min, math.max, math.random
local l = require"lib"
local the = l.the

-- Forward-decl Cut + ops so Sym.cuts/Num.cuts compile
local Cut = {}
local function eq(a,b) return a==b end
local function le(a,b) return a<=b end

-- @@ summaries -----------------------------------------------
-- ## Sym ------------------------------------------------------

-- ctor for Sym col
local Sym = {}

function Sym.new(s,at) --> sym
  return l.new(Sym, {at=at or 0, txt=s or "", n=0, has={}}) end

-- bump count for v with weight w; skip "?" and nil.
function Sym.add(i,v,    w) --> nil
  if v=="?" or v==nil then return end
  w = w or 1
  i.n, i.has[v] = i.n + w, w + (i.has[v] or 0) end

-- mode = mid
function Sym.mid(i) --> v
  return l.mode(i.has) end

-- entropy = spread
function Sym.spread(i) --> qty
  return l.ent(i.has) end

-- one cut per unique value seen, one-vs-rest (x==v)
function Sym.cuts(i,rows,    seen,cuts,x) --> tbl
  seen,cuts = {},{}
  for _,r in ipairs(rows) do x = r[i.at]
    if x~="?" then seen[x] = true end end
  for v in pairs(seen) do
    l.push(cuts, l.new(Cut, {at=i.at, op=eq, val=v,
       yes="==", no="~=", mid=i:mid(), txt=i.txt})) end
  return cuts end

-- ## Num ------------------------------------------------------

-- ctor for Num col (goal: + max, - min)
local Num = {}

function Num.new(s,at) --> num
  return l.new(Num, {at=at or 0, txt=s or "", n=0, mu=0, m2=0,
                     goal=(s or ""):find"-$" and 0 or 1}) end

-- welford update; skip "?" and nil
function Num.add(i,v,w) --> v
  if v=="?" or v==nil then return v end
  i.n,i.mu,i.m2 = l.welford(v, i.n, i.mu, i.m2, w)
  return v end

-- mu = mid
function Num.mid(i) --> qty
  return i.mu end

-- sd = spread
function Num.spread(i) --> qty
  return l.sd(i.n, i.m2) end

-- mu +- k spreads -> lo,hi (legal range for mutants).
function Num.lohi(i,k) --> lo,hi
  return i.mu - k*i:spread(), i.mu + k*i:spread() end

-- sigmoid-normalize v to 0..1; "?" passthrough
function Num.norm(i,v) --> qty
  if v=="?" then return v end
  v = (v - i.mu) / (i:spread() + 1E-32)
  return 1 / (1 + exp(-1.7 * max(-3, min(3, v)))) end

-- sort row values, emit bins-1 percentile cuts (x<=v).
-- Dedup: skip if same val as previous cut.
function Num.cuts(i,rows,    vs,n,cuts,v,prev) --> tbl
  vs = {}
  for _,r in ipairs(rows) do
    if r[i.at]~="?" then l.push(vs, r[i.at]) end end
  if #vs < 2 then return {} end
  l.sort(vs); n,cuts = #vs, {}
  for j = 1, the.bins-1 do
    v = vs[max(1, floor(j * n / the.bins + 0.5))]
    if v ~= prev then
      l.push(cuts, l.new(Cut, {at=i.at, op=le, val=v,
         yes="<=", no=">", mid=i:mid(), txt=i.txt}))
      prev = v end end
  return cuts end

-- ## adds -----------------------------------------------------

-- fold src (list OR iterator-fn) into accumulator; fn maps item.
function m.adds(src,it,fn) --> it
  it = it or Num.new()
  if   type(src)=="function"
  then for x in src do
         it:add(fn and fn(x) or x) end
  else for _,x in ipairs(src or {}) do
         it:add(fn and fn(x) or x) end end
  return it end

-- @@ shape ---------------------------------------------------
-- ## Cols -----------------------------------------------------

-- parse header names -> Cols{names,all,x,y,klass}. Caps=Num else
-- Sym. Suffix: X=skip, -=goal min, +=goal max, !=klass.
local Cols = {}

function Cols.new(names,    i,col) --> cols
  i = l.new(Cols, {names=names, all={}, x={}, y={},
                   klass=nil, mids=nil})
  for at,s in ipairs(names) do
    col = (s:match"^[A-Z]" and Num or Sym).new(s,at)
    l.push(i.all, col)
    if not s:find"X$" then
      l.push(s:find"[-+!]$" and i.y or i.x, col)
      if s:find"!$" then i.klass = col end end end
  return i end

-- update each col with row; invalidate centroid
function Cols.add(i,row) --> row
  i.mids = nil
  for _,c in ipairs(i.all) do c:add(row[c.at]) end
  return row end

-- centroid row = mid of each col (cached; wiped on add)
function Cols.mid(i) --> row
  i.mids = i.mids or l.map(i.all,function(c) return c:mid() end)
  return i.mids end

-- ## Data -----------------------------------------------------

-- ctor: src = iter-fn OR list-of-lists ([1]=hdr, [2..]=rows)
local Data = {}

function Data.new(src) --> data
  return m.adds(src, l.new(Data, {cols=nil, rows={}})) end

-- first row sets cols; later rows update cols + append.
function Data.add(i,row) --> row
  if not i.cols then i.cols = Cols.new(row)
  else i.cols:add(row); l.push(i.rows, row) end
  return row end

-- empty clone w/ same header (fresh cols); rows optional seed.
function Data.clone(i,rows) --> data
  return m.adds(rows or {}, Data.new{i.cols.names}) end

-- convenience dist views bound to this Data's cols + a fixed p.
-- Bake p once; callers use d.x / d.y / d.win, no p.
-- win = int(100 * (1 - (y(r)-lo)/(mid-lo))): 100=best, 0=median.
-- lo/mid computed lazily on first win() call (needs Num y cols).
function Data.dxdy(i,p,    y,lo,mid,sd,prep) --> tbl
  p = p or the.p
  y = function(r) return m.disty(i.cols,r,p) end
  prep = function(    t,n,ten)
    if lo then return end
    t   = l.sort(l.map(i.rows, y))
    n   = #t; ten = floor(n/10)
    lo, mid = t[1], t[max(1, floor(n/2))]
    sd  = ten>0
          and (t[max(1,9*ten)] - t[max(1,ten)])/2.56 or 0 end
  return {
    x   = function(r1,r2) return m.distx(i.cols,r1,r2,p) end,
    y   = y,
    win = function(r,    x,rng)
      prep()
      x = y(r)
      if x < lo + 0.35*sd then x = lo end   -- clamp near-best
      rng = mid - lo
      if rng == 0 then return 100 end
      return max(-100, floor(100*(1-(x-lo)/rng))) end } end

-- @@ split ---------------------------------------------------
-- ## dist -----------------------------------------------------

-- Minkowski dist over x cols
function m.distx(cols,r1,r2,  p,    d,n,v1,v2) --> qty
  d,n,p = 0,0,p or the.p
  for _,c in ipairs(cols.x) do
    n = n+1
    v1, v2 = r1[c.at], r2[c.at]
    if v1=="?" and v2=="?" then d=d+1
    elseif c.mu then
      v1, v2 = c:norm(v1), c:norm(v2)
      if v1=="?" then v1 = v2 > 0.5 and 0 or 1 end
      if v2=="?" then v2 = v1 > 0.5 and 0 or 1 end
      d = d + abs(v1-v2)^p
    else
      d = d + (v1==v2 and 0 or 1)^p end end
  return (d/n)^(1/p) end

-- distance-to-optimum over y goal cols (0=best, 1=worst)
function m.disty(cols,row,  p,    d,n) --> qty
  d,n,p = 0,0,p or the.p
  for _,c in ipairs(cols.y) do
    n,d = n+1, d + abs(c:norm(row[c.at]) - c.goal)^p end
  return (d/n)^(1/p) end

-- Zitzler continuous domination: true iff a "betters" b over y-goals.
-- Per goal, x = closeness to ideal (1=best). Smooth, total order.
function m.better(data,row1,row2,     s1,s2,n,w,a,b)
  s1, s2, n = 0, 0, #data.cols.y
  for _,col in pairs(data.cols.y) do
    a, b = row1[col.at], row2[col.at]
    a, b = col:norm(a), col:norm(b)
    w    = col.goal==1 and 1 or -1
    s1   = s1 - exp(w * (a - b) / n)
    s2   = s2 - exp(w * (b - a) / n) end
  return s1/n < s2/n end

-- rows sorted asc by Minkowski distx to query (k-NN ready).
-- Self-as-query (same table ref) parked at end (d=2 > max 1).
function m.near(cols,query,rows,  p) --> rows
  return l.keysort(rows, function(r)
    return r==query and 2 or m.distx(cols,query,r,p) end) end

-- ## bayes ----------------------------------------------------

-- naive Bayes likelihood for one col.
-- Sym: m-estimate w/ k smoothing. Num: gaussian pdf.
function m.like(col,v,prior,    sd,z) --> qty
  if not col.mu then              -- Sym
    return ((col.has[v] or 0) + the.k*prior)
           / (col.n + the.k) end
  sd = col:spread() + 1E-32; z = 2 * sd * sd
  return exp(-(v-col.mu)^2 / z) / sqrt(pi * z) end

-- log-sum likelihood of row given a "class data" (data with rows
-- representing one klass). nRows = #rows across all klasses.
function m.likes(data,row,nRows,nKlasses,  prior,out,v) --> qty
  prior = (#data.rows + the.m) / (nRows + the.m * nKlasses)
  out = log(prior)
  for _,c in ipairs(data.cols.x) do
    v = row[c.at]
    if v ~= "?" and v ~= nil then
      v = m.like(c,v,prior)
      if v > 0 then out = out + log(v) end end end
  return out end

-- ## pick / mutate --------------------------------------------

-- sample new col value. Sym: weighted by freq.
-- Num: gauss-around-v ± sd, CLAMPED to mu±3sd (gauss).
function m.pick(col,v,   tmp,lo,hi,new) --> v
  if not col.mu then return l.pickDict(col.has) end
  tmp = (v and v ~= "?") and v or col.mu
  lo, hi = col:lohi(3)
  new = tmp + col:spread() * l.irwinHall()
  return max(lo, min(hi, new)) end

-- copy row; mutate n random x-cols via pick.
function m.picks(data,row,n,    out,xs,col) --> row
  out, xs = {}, {}
  for k,v in ipairs(row) do out[k] = v end
  for _,col in ipairs(data.cols.x) do xs[1+#xs] = col end
  l.shuffle(xs)
  for j = 1, min(n, #xs) do
    col = xs[j]; out[col.at] = m.pick(col, out[col.at]) end
  return out end

-- DE blend over cols. Per dim: skip (keep a) w/ prob 1-CR.
-- Num: new = a + F*(b-c), WRAPPED to mu±4sd (not gauss).
-- Sym: prob-F pick b else a. "?": take a.
function m.extrapolate(cols,a,b,c,F,CR,
                       out,va,vb,vc,v,lo,hi,span,keep)
  F  = F  or the.F
  CR = CR or the.cr
  out = {}
  for i,v in ipairs(a) do out[i] = v end
  keep = cols[rand(#cols)]                  -- >=1 parent col kept
  for _,col in ipairs(cols) do
    if col ~= keep and rand() < CR then     -- else keep a's val
      va,vb,vc = a[col.at], b[col.at], c[col.at]
      if va == "?" then                     -- missing parent -> ?
        out[col.at] = "?"
      elseif not col.mu then                -- Sym: prob-F b else a
        out[col.at] = (rand() < F) and vb or va
      elseif vb=="?" or vc=="?" then        -- Num, donor gap -> a
        out[col.at] = va
      else                                  -- Num: a+F(b-c), wrap
        v = va + F*(vb-vc)
        lo, hi = col:lohi(4)
        span = hi - lo + 1E-32
        out[col.at] = lo + (v - lo) % span end end end
  return out end

-- @@ cut -----------------------------------------------
-- ## Cut ------------------------------------------------------

-- single split test on col `at`: op(row[at], val) -> bool.
-- Carries col mid (impute "?") + txt + display labels yes/no.
-- (Cut decl hoisted to top so Sym.cuts/Num.cuts can use it.)

-- partition rows on cut; "?" imputed via cut.mid. Side rows +
-- y-summaries for both halves. Sumr defaults to Sym.new.
function Cut.apply(i,rows,y,Sumr,    ls,rs,lsum,rsum,x) --> 4
  Sumr = Sumr or Sym.new
  ls,rs,lsum,rsum = {},{},Sumr(),Sumr()
  for _,r in ipairs(rows) do x = r[i.at]
    if x=="?" then x = i.mid end
    if i.op(x, i.val)
    then ls[1+#ls]=r; lsum:add(y(r))
    else rs[1+#rs]=r; rsum:add(y(r)) end end
  return ls,rs,lsum,rsum end

-- expected (n-weighted) y-spread after applying cut
function Cut.score(i,rows,y,Sumr,    ls,rs,lsum,rsum) --> qty
  ls,rs,lsum,rsum = i:apply(rows,y,Sumr)
  if #ls==0 or #rs==0 then return huge end
  return (lsum.n*lsum:spread() + rsum.n*rsum:spread())
       / (lsum.n + rsum.n) end

-- best cut across all x cols
function m.bestCut(cols,rows,y,Sumr,    best,score,s) --> cut|nil
  best,score = nil, huge
  for _,c in ipairs(cols.x) do
    for _,cut in ipairs(c:cuts(rows)) do
      s = cut:score(rows,y,Sumr)
      if s<score then best,score = cut,s end end end
  return best end

-- ## Tree (build) ---------------------------------------------

-- generic greedy bi-tree. pick(rows)->y,Sumr or nil to stop.
-- best cut divides rows; recurse while both sides >= leaf.
function m.bitree(cols,rows,leaf,pick,
                  y,Sumr,cut,ls,rs) --> tbl
  y,Sumr = pick(rows)
  if y then
    cut = m.bestCut(cols,rows,y,Sumr)
    if cut then
      ls,rs = cut:apply(rows,y,Sumr)
      if #ls>=leaf and #rs>=leaf then
        cut.rows  = rows      -- keep rows on internal nodes too
        cut.left  = m.bitree(cols,ls,leaf,pick)
        cut.right = m.bitree(cols,rs,leaf,pick)
        return cut end end end
  return {rows=rows, leaf=true} end  

-- supervised greedy bi-tree on fixed y; stop when #rows<leaf.
-- default y = disty (regression); default Sumr = Num.
function Data.tree(i,y,Sumr,leaf,  p) --> tbl
  leaf, Sumr = leaf or the.leaf, Sumr or Num.new
  y = y or i:dxdy(p).y
  return m.bitree(i.cols, i.rows, leaf, function(rs)
    if #rs>=leaf then return y,Sumr end end) end 

-- pick 2 far poles (fastmap): rand -> far(rand) -> far(prev).
-- d = a dxdy view (carries its own p).
function m.poles(d,rows,    far,a,b) --> a,b
  far = function(piv) return l.keysort(rows, function(r)
          return d.x(piv,r) end)[1 + floor(0.9 * #rows)] end
  a = far(rows[rand(#rows)])
  b = far(a)
  return a, b end

-- fastmap-symbolic bi-tree. each node: 2 poles, project y =
-- d(r,a)-d(r,b). d (dxdy) made once, shared. cap-sampled rows.
function Data.ftree(i,leaf,p,cap,    d) --> tbl
  cap, leaf, p = cap or the.cap, leaf or the.leaf, p or the.p
  d = i:dxdy(p)
  return m.bitree(i.cols, l.anys(i.rows,cap), leaf,
    function(rs,    a,b,y)
      if #rs < 2*leaf then return end
      a,b = m.poles(d,rs)
      y = function(r) return d.x(r,a) - d.x(r,b) end
      return y, Num.new end) end

-- @@ tree use ------------------------------------------------
-- ## Tree (use) -----------------------------------------------

-- descend tree until leaf; "?" imputed via cut.mid
function m.relevant(node,row,    x) --> rows
  while not node.leaf do
    x = row[node.at]
    if x=="?" then x = node.mid end
    node = node.op(x, node.val)
           and node.left or node.right end
  return node.rows end

-- per-leaf fn folded into Num (default = leaf size).
function m.leafStats(node,fn,ls) --> num
  fn = fn or function(n) return #n.rows end
  ls = ls or Num.new()
  if node.leaf then ls:add(fn(node))
  else m.leafStats(node.left,fn,ls)
       m.leafStats(node.right,fn,ls) end
  return ls end

-- y-col header as list: klass txt (classify) | y-cols + "disty"
function m.ylabel(cols,    out) --> tbl
  if cols.klass then return {cols.klass.txt} end
  out = l.map(cols.y, function(c) return c.txt end)
  out[1+#out] = "disty"
  return out end

-- y-stats as list: klass mode (classify) | y-means + disty mean
function m.ystats(cols,rows,    midOf,out) --> tbl
  midOf = function(K,get)
    return l.o(m.adds(rows, K(), get):mid()) end
  if cols.klass then
    return {midOf(Sym.new,
                  function(r) return r[cols.klass.at] end)} end
  out = l.map(cols.y, function(c)
    return midOf(Num.new, function(r) return r[c.at] end) end)
  out[1+#out] = midOf(Num.new,
                      function(r) return m.disty(cols,r) end)
  return out end

-- mean disty (for sorting siblings); 0 for classify (no order)
function m.mu_disty(cols,rows,  p) --> qty
  if cols.klass then return 0 end
  return m.adds(rows, Num.new(),
    function(r) return m.disty(cols,r,p) end):mid() end 

-- collect tree rows into out{rows,just}; recurse on sorted kids.
-- best/worst leaf (by disty) flagged "+"/"-".
local function showRows(node,cols,depth,op,out,    row,a,b,kids,mark)
  mark = (node==out.best and "+") or (node==out.worst and "-") or ""
  row = {mark, tostring(#node.rows)}              -- "+"/"-" flag in left column
  for _,v in ipairs(m.ystats(cols, node.rows)) do
    l.push(row, v) end
  l.push(row, ("|  "):rep(max(0,depth-1))..(op or "."))
  l.push(out.rows, row)
  if not node.leaf then
    a = {node.left,  node.yes, m.mu_disty(cols, node.left.rows)}
    b = {node.right, node.no,  m.mu_disty(cols, node.right.rows)}
    kids = a[3] <= b[3] and {a,b} or {b,a}
    for _,k in ipairs(kids) do
      showRows(k[1], cols, depth+1,
        node.txt.." "..k[2].." "..l.o(node.val), out)
    end end end

-- tree as aligned table; right-align nums, left tree col.
-- best/worst leaf by mu_disty get "+"/"-" tags.
function m.show(node,cols,    out,hdr,labs,scan) --> nil
  out  = {rows={}, just={"<",">"}}               -- mark col (left), n col (right)
  scan = function(n,    d)                        -- find best (min) / worst (max) leaf
    if n.leaf then d = m.mu_disty(cols, n.rows)
      if not out.best  or d < out.bd then out.best,  out.bd = n, d end
      if not out.worst or d > out.wd then out.worst, out.wd = n, d end
    else scan(n.left); scan(n.right) end end
  scan(node)
  hdr  = {"", "n"}
  labs = m.ylabel(cols)
  for _,v in ipairs(labs) do
    l.push(hdr, v); l.push(out.just, ">") end
  l.push(hdr, "tree"); l.push(out.just, "<")
  l.push(out.rows, hdr)
  showRows(node, cols, 0, nil, out)
  l.tabulate(out.rows, out.just, "  ") end

-- ## eg -------------------------------------------------------
local eg = {}

-- N random rows w/ nx X-cols + ylabel y-col.
-- ylabel "class!" -> "lo"/"hi" by sum<nx/2; else rand() num.
local function mock64(rows,nx,ylabel,    n,gen) --> data
  rows, nx, ylabel = rows or 64, nx or 2, ylabel or "class!"
  gen = function(    t,s)
    n = (n or 0) + 1
    if n == 1 then
      t = {}
      for i=1,nx do t[i] = "X"..i end
      t[nx+1] = ylabel
      return t end
    if n <= rows+1 then
      t,s = {},0
      for i=1,nx do t[i] = rand(); s = s + t[i] end
      t[nx+1] = ylabel=="class!"
                  and (s<nx/2 and "lo" or "hi") or rand()
      return t end end
  return Data.new(gen) end

-- iter csv rows after header (typed by csv coercion)
function m.body(file,    iter) --> fn
  iter = l.csv(file); iter()
  return iter end

eg["--Sym"] = function(    sym)
  sym = Sym.new()
  for _,v in ipairs{"a","a","b","a","c"} do sym:add(v) end
  return l.chk({"mid", sym:mid(), "a"},
               {"spread>0", sym:spread()>0, true}) end

eg["--Num"] = function(    num)
  num = Num.new()
  for _,v in ipairs{1,2,3,4,5} do num:add(v) end
  return l.chk(
    {"mid", num:mid(), 3},
    {"sd~1.58", num:spread(), 1.5811, 1E-3},
    {"? skip", num:add("?"), "?"},
    {"n=5", num.n, 5}) end

eg["--adds"] = function(    n,s)
  n = m.adds({1,2,3,4,5})
  s = m.adds({{1,"a"},{2,"a"},{3,"b"}}, Sym.new(),
             function(r) return r[2] end)
  return l.chk(
    {"Num mid", n:mid(), 3},
    {"Sym mode", s:mid(), "a"}) end

eg["--head"] = function(    cols)
  cols = Cols.new{"Age","name","Mpg+","Wt-","statusX"}
  return l.chk(
    {"#all", #cols.all, 5},
    {"#x",   #cols.x,   2},
    {"#y",   #cols.y,   2},
    {"Mpg+", cols.all[3].goal, 1},
    {"Wt-",  cols.all[4].goal, 0},
    {"X",    cols.all[5].goal, nil}) end

eg["--Data"] = function(    data,d,r1,r2,d1,d2)
  data = Data.new{{"X1","X2"},{1,1},{2,2},{3,3},{4,4},{5,5}}
  d = data:dxdy()
  r1, r2 = data.rows[1], data.rows[5]
  d1 = d.x(r1,r2)
  d2 = d.x(r2,r1)  -- symmetric
  return l.chk(
    {"#rows",        #data.rows,                  5},
    {"col txt",      data.cols.all[1].txt,        "X1"},
    {"dist symmetric", d1==d2,                    true},
    {"centroid",     data.cols:mid()[1],          3}) end

eg["--clone"] = function(    a,b)
  a = Data.new{{"X1","X2"},{1,1},{2,2},{3,3}}
  b = a:clone()
  return l.chk(
    {"empty rows",  #b.rows,                      0},
    {"same hdr",    b.cols.all[1].txt,            "X1"},
    {"names kept",  b.cols.names[2],              "X2"}) end

eg["--distx"] = function(    data,d1,d2)
  data = Data.new{{"X1","X2"},{1,1},{2,2},{3,3},{4,4},{5,5}}
  d1 = m.distx(data.cols,{1,1},{2,2},the.p)
  d2 = m.distx(data.cols,{1,1},{5,5},the.p)
  return l.chk(
    {"self=0", m.distx(data.cols,{1,1},{1,1},the.p), 0},
    {"d2>d1",  d2>d1, true}) end

eg["--tri"] = function(    n,gen,data,rows,ok,a,b,c,dab,dbc,dac)
  n = 0
  gen = function(    t)
    n = n + 1
    if n == 1 then
      t = {}; for i=1,64 do t[i] = "X"..i end; return t end
    if n <= 513 then
      t = {}; for i=1,64 do t[i] = rand() end; return t end end
  data = Data.new(gen)
  rows = data.rows
  ok = 0
  for _=1,128 do
    a = rows[rand(#rows)]
    b = rows[rand(#rows)]
    c = rows[rand(#rows)]
    dab = m.distx(data.cols,a,b,the.p)
    dbc = m.distx(data.cols,b,c,the.p)
    dac = m.distx(data.cols,a,c,the.p)
    if dac <= dab + dbc + 1e-9 then ok = ok + 1 end end
  return l.chk({"#rows", #rows, 512},
               {"triangle 128/128", ok, 128}) end

eg["--Cut"] = function(    data,c,cuts,ls,rs,was)
  was, the.bins = the.bins, 2
  data = m.Data.new{{"X1","name"},
    {1,"a"},{2,"a"},{3,"b"},{4,"b"},{5,"c"}}
  c = data.cols.x[1]
  cuts = c:cuts(data.rows)
  ls,rs = cuts[1]:apply(data.rows, function(r) return r[1] end)
  the.bins = was
  return l.chk(
    {"some cuts", #cuts > 0,   true},
    {"cut val",   cuts[1].val, 3},
    {"split",     #ls + #rs,   5}) end

eg["--bestCut"] = function(    data,rows,best,v,y,was)
  was, the.bins = the.bins, 10
  -- X1 drives class (flip~67); X2-X4 noise; best cut on X1.
  rows = {{"X1","X2","X3","X4","class!"}}
  for _=1,1000 do
    v = floor(100*rand())
    l.push(rows, {v,rand(),rand(),rand(), v>67 and "a" or "b"})
  end
  data = m.Data.new(rows)
  y    = function(r) return r[#r] end
  best = m.bestCut(data.cols, data.rows, y)
  the.bins = was
  return l.chk(
    {"finds X1", best.txt, "X1"},
    {"cut ~67",  best.val, 67, 8}) end

-- eg data: --train CSV if the file exists, else the 64-row mock.
local function egData(    f)
  f = io.open(l.path(the.train))
  if not f then return mock64() end
  f:close()
  return Data.new(l.csv(the.train)) end

eg["--tree"] = function(    data,root,count,y)
  data = egData()
  data = data:clone(l.slice(l.shuffle(l.copy(data.rows)), 1, the.budget))  -- restrict to budget rows
  y = function(r) return r[#r] end
  root = data:tree(y, Sym.new, the.leaf)
  m.show(root, data.cols)
  count = function(n) if n.leaf then return #n.rows end
                      return count(n.left) + count(n.right) end
  return l.chk({"#rows", count(root), #data.rows}) end

eg["--relevant"] = function(    data,root,leaf,y)
  data = mock64()
  y = function(r) return r[#r] end
  root = data:tree(y, Sym.new, the.leaf)
  leaf = m.relevant(root, {0.1, 0.1})
  return l.chk({"leaf range",
                #leaf>0 and #leaf<=64, true}) end

eg["--show"] = function(    data,root,y)
  data = egData()
  y = function(r) return r[#r] end
  root = data:tree(y, Sym.new, the.leaf)
  m.show(root, data.cols); return true end

eg["--poles"] = function(    data,a,b)
  data = mock64()
  a,b = m.poles(data:dxdy(), data.rows)
  print(l.o(a), l.o(b))
  return l.chk({"a~=b", a ~= b, true},
               {"a in rows", a~=nil, true},
               {"b in rows", b~=nil, true}) end

eg["--ftree"] = function(    data,root,count)
  data = egData()
  root = data:ftree(the.leaf, the.p, #data.rows)
  count = function(n) if n.leaf then return #n.rows end
                      return count(n.left) + count(n.right) end
  return l.chk({"#rows", count(root), #data.rows},
               {"is tree", root.at~=nil or root.leaf, true}) end

eg["--near"] = function(    data,sorted)
  data = m.Data.new{{"X1","X2"},{1,1},{5,5},{9,9}}
  sorted = m.near(data.cols, {4,4}, data.rows, the.p)
  return l.chk({"1-NN", sorted[1][1], 5},
               {"2-NN", sorted[2][1], 1}) end

eg["--body"] = function(    tmp,f,n)
  tmp = os.tmpname()
  f = io.open(tmp,"w")
  f:write("a,b\n1,2\n3,4\n5,6\n"); f:close()
  n = 0; for _ in m.body(tmp) do n=n+1 end; os.remove(tmp)
  return l.chk({"body rows", n, 3}) end

eg["--leafStats"] = function(    data,root,y,ls,depths)
  data = mock64()
  y = function(r) return r[#r] end
  root = data:tree(y, Sym.new, the.leaf)
  ls = m.leafStats(root)
  depths = m.leafStats(root, function(_) return 1 end)
  return l.chk({"leaves>0", ls.n>0, true},
               {"depths same n", depths.n, ls.n}) end

eg["--disty"] = function(    data,d1,d2)
  data = m.Data.new{{"X1","Mpg+","Wt-"},
    {1,40,1500},{2,30,2000},{3,20,2500},{4,10,3000}}
  d1 = m.disty(data.cols, {1,40,1500}, the.p)
  d2 = m.disty(data.cols, {4,10,3000}, the.p)
  return l.chk({"dBest<dWorst", d1<d2, true}) end

eg["--like"] = function(    s,n,lSym,lNum)
  s = Sym.new("k")
  for _,v in ipairs{"a","a","b"} do s:add(v) end
  n = Num.new("Y")
  for _,v in ipairs{1,2,3,4,5}   do n:add(v) end
  lSym = m.like(s,"a",0.5)
  lNum = m.like(n,3,0.5)
  return l.chk({"sym a > 0", lSym > 0, true},
               {"num at mu > 0", lNum > 0, true}) end

eg["--likes"] = function(    data,a,b)
  data = m.Data.new{{"X1","X2","class!"},
    {1,1,"lo"},{1,2,"lo"},{2,1,"lo"},
    {9,9,"hi"},{9,8,"hi"},{8,9,"hi"}}
  a = m.likes(data, {1,1,"?"}, 6, 2)
  b = m.likes(data, {9,9,"?"}, 6, 2)
  return l.chk({"finite a", a==a and a > -huge, true},
               {"finite b", b==b and b > -huge, true}) end

eg["--pick"] = function(    s,n,vs,inRange,kk)
  s = Sym.new("k")
  for _,v in ipairs{"a","a","a","b"} do s:add(v) end
  n = Num.new("Y")
  for _,v in ipairs{1,2,3,4,5}       do n:add(v) end
  vs = {a=0,b=0}
  for _=1,200 do kk = m.pick(s); vs[kk] = vs[kk]+1 end
  inRange = true
  for _=1,100 do
    local x = m.pick(n,3)
    if x < n.mu - 4*n:spread() or x > n.mu + 4*n:spread() then
      inRange = false end end
  return l.chk({"sym a > b",   vs.a > vs.b,  true},
               {"num in range", inRange,     true}) end

eg["--picks"] = function(    data,row,out)
  data = m.Data.new{{"X1","X2","Y-"},
    {1,1,10},{2,2,20},{3,3,30},{4,4,40},{5,5,50}}
  row = {3,3,30}
  out = m.picks(data, row, 2)
  return l.chk({"same len",   #out,        #row},
               {"y unchanged", out[3],     row[3]}) end

eg["--extrapolate"] = function(    data,a,b,c,out)
  data = m.Data.new{{"X1","X2","Y-"},
    {1,1,10},{2,2,20},{3,3,30},{4,4,40},{5,5,50}}
  a,b,c = data.rows[1], data.rows[3], data.rows[5]
  out = m.extrapolate(data.cols.x, a,b,c, the.F)
  return l.chk({"len ok",   #out,             #a},
               {"X1 moved", out[1] ~= a[1],   true}) end

-- ## Start ---------------------------------------------------
m.Sym, m.Num, m.Data, m.Cols = Sym,Num,Data,Cols
l.boot(eg,b4,"lull",help)
return m
