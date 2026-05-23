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
  --bins=10    fine bin count for cutsGrow (cutsPrune coarsens)
  --tol=0.1    cutsPrune: fuse bins within tol of parts' spread
  --leaf=8     stop recursion when #rows < leaf
  --p=2        default Minkowski exponent for dist
  --cap=2048   ftree row-sample size before build
## egs
  --Sym        symbolic col
  --Num        numeric col
  --adds       fold src into accumulator
  --head       parse header -> Cols {names,all,x,y}
  --Data       Data ctor + dxdy dist view + centroid
  --clone      Data:clone (fresh cols, keeps names)
  --distx      Minkowski dist over x cols
  --merge      Sym/Num summary +/- (merge/un-merge)
  --cutsGrow   bin rows once -> per-bin y-summaries
  --cutsPrune  fold adjacent similar bins to fixpoint
  --cutsApply  split rows by (col,v)
  --cutsBest   best (col,v) by weighted spread of y
  --tree       supervised greedy bi-tree on y
  --ftree      fastmap-symbolic bi-tree
  --poles      pick 2 far rows via fastmap
  --relevant   descend tree to leaf
  --vote       Klass-summary of rows
  --near       rows sorted by dist to query (k-NN)
  --disty      distance to ideal over y goals
  --body       iter csv rows (skip header)
  --leafStats  per-leaf fn folded into Num
  --show       print tree as if/else rules
]]
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m = {}
local floor,exp,abs = math.floor, math.exp, math.abs
local min,max,rand = math.min, math.max, math.random
local l = require"lib"
local the = l.the

-- ## Sym ------------------------------------------------------

-- ctor for Sym col
local Sym = {}

function Sym.new(s,at) --> sym
  return l.new(Sym, {at=at or 0, txt=s or "", n=0, has={}}) end

-- bump count for v with weight w
function Sym.add(i,v,    w) --> nil
  w = w or 1
  i.n, i.has[v] = i.n + w, w + (i.has[v] or 0) end

-- mode = mid
function Sym.mid(i) --> v
  return l.mode(i.has) end

-- entropy = spread
function Sym.spread(i) --> qty
  return l.ent(i.has) end

-- a+b = add counts
function Sym.__add(a,b,    s) --> sym
  s = Sym.new()
  for v,c in pairs(a.has) do s:add(v,c) end
  for v,c in pairs(b.has) do s:add(v,c) end
  return s end

-- a-b = subtract counts (drop emptied keys: entropy hates 0s)
function Sym.__sub(a,b,    s,c) --> sym
  s = Sym.new()
  for v,n in pairs(a.has) do c = n - (b.has[v] or 0)
    if c>0 then s:add(v,c) end end
  return s end

-- ## Num ------------------------------------------------------

-- ctor for Num col (goal: + max, - min)
local Num = {}

function Num.new(s,at) --> num
  return l.new(Num, {at=at or 0, txt=s or "", n=0, mu=0, m2=0,
                     goal=(s or ""):find"-$" and 0 or 1}) end

-- welford update; skip "?"
function Num.add(i,v,w) --> v
  if v=="?" then return v end
  i.n,i.mu,i.m2 = l.welford(v, i.n, i.mu, i.m2, w)
  return v end

-- mu = mid
function Num.mid(i) --> qty
  return i.mu end

-- sd = spread
function Num.spread(i) --> qty
  return l.sd(i.n, i.m2) end

-- Chan parallel merge, no rescan. sg=1 add b; sg=-1 un-merge b
-- (inverse drops out of the same formula with b's n,m2 negated).
local function chan(a,b,sg,    s,nb,d) --> num
  s,nb,d = Num.new(), sg*b.n, b.mu - a.mu
  s.n = a.n + nb
  if s.n>0 then
    s.mu = a.mu + d*nb/s.n
    s.m2 = a.m2 + sg*b.m2 + d*d*a.n*nb/s.n end
  return s end

function Num.__add(a,b) return chan(a,b, 1) end  --> num
function Num.__sub(a,b) return chan(a,b,-1) end  --> num

-- sigmoid-normalize v to 0..1; "?" passthrough
function Num.norm(i,v) --> qty
  if v=="?" then return v end
  v = (v - i.mu) / (i:spread() + 1E-32)
  return 1 / (1 + exp(-1.7 * max(-3, min(3, v)))) end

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

-- ctor: src is iterator-fn OR list-of-lists (header=[1], rows=[2..])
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
-- Bake p once; callers then use d.x(r1,r2) / d.y(r), no p.
function Data.dxdy(i,p) --> tbl
  p = p or the.p
  return {
    x = function(r1,r2) return m.distx(i.cols,r1,r2,p) end,
    y = function(r)     return m.disty(i.cols,r,p)     end } end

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

-- rows sorted asc by Minkowski distx to query (k-NN ready)
function m.near(cols,query,rows,  p) --> rows
  return l.keysort(rows, function(r)
    return m.distx(cols,query,r,p) end) end

-- ## Splits ---------------------------------------------------

-- bin: value -> grow's bin key. Sym discrete (identity); Num
-- buckets 0..bins-1 via sigmoid norm. "?" passes through.
function Sym.bin(i,v) return v end  --> v
function Num.bin(i,v) --> v|qty
  return v=="?" and v or floor(the.bins * i:norm(v)) end

-- grow: ONE pass over rows (no sort), drop each x into a bin
-- (Sym=val, Num=range via :bin); each keeps a y-summary. ->
-- bins sorted by key {key,hi,ysum}; hi=max raw x in bin.
function m.cutsGrow(c,rows,y,Sumr,    bin,arr,x,k,b) --> bins
  bin,Sumr = {}, Sumr or Sym.new
  for _,r in ipairs(rows) do x=r[c.at]
    if x~="?" then k=c:bin(x)
      b = bin[k] or {key=k,hi=x,ysum=Sumr()}; bin[k]=b
      b.ysum:add(y(r))
      if x>b.hi then b.hi=x end end end
  arr={}; for _,v in pairs(bin) do l.push(arr,v) end
  return l.sort(arr, l.lt"key") end

-- expected (n-weighted) spread of two summaries
local function expect(ls,rs) --> qty
  return (ls.n*ls:spread()+rs.n*rs:spread()) / (ls.n+rs.n) end

-- prune (Num bins only; ordered): fold an adjacent pair when
-- pooling barely raises y-spread (~same) -> natural breakpoints.
-- fused bin carries upper key/hi, so divides' x<=v still holds.
function m.cutsPrune(bins,    now,j,a,b,ab) --> bins
  now,j = {},1
  while j<=#bins do
    a,b = bins[j], bins[j+1]
    if b then ab = a.ysum + b.ysum
      if ab:spread() <= expect(a.ysum,b.ysum)*(1+the.tol) then
        a = {key=b.key, hi=b.hi, ysum=ab}
        j=j+1 end end
    l.push(now,a); j=j+1 end
  return #now==#bins and now or m.cutsPrune(now) end

-- bins2bin: sum bin summaries 1..stop into one (default = all)
local function bins2bin(bins,stop,    s) --> sum
  s = bins[1].ysum
  for j=2,stop or #bins do s = s + bins[j].ysum end
  return s end

-- split candidates {v,ls}; right side = total-ls. Num: cut after
-- bin j, left = prefix bins2bin(bins,j); v=bin.hi (test x<=v).
function Num.splits(i,bins,    u) --> tbl
  u={}
  for j=1,#bins-1 do
    u[1+#u] = {v=bins[j].hi, ls=bins2bin(bins,j)} end
  return u end

-- Sym: each bin alone, one-vs-rest (v=bin.key, x==v).
function Sym.splits(i,bins,    u) --> tbl
  u={}
  for _,b in ipairs(bins) do u[1+#u] = {v=b.key, ls=b.ysum} end
  return u end

-- best (col,v) min weighted y-spread: grow each x-col (prune if
-- Num), score its :splits (left vs total-left). No rescan/sort.
function m.cutsBest(cols,rows,y,Sumr,
                best,score,bins,tot,s) --> best|nil
  best,score,Sumr = nil, math.huge, Sumr or Sym.new
  for _,c in ipairs(cols.x) do
    bins = m.cutsGrow(c,rows,y,Sumr)
    if c.mu then bins = m.cutsPrune(bins) end   -- Num bins only
    if #bins>1 then tot = bins2bin(bins)
      for _,sp in ipairs(c:splits(bins)) do
        s = expect(sp.ls, tot - sp.ls)
        if s<score then best,score={col=c,v=sp.v},s end
      end end end
  return best end

-- materialize the winning cut: partition rows -> ls,rs + their
-- y-summaries. Num: x<=v else right; Sym: x==v else right.
function m.cutsApply(col,v,rows,y,Sumr,    ls,rs,lsum,rsum,x,ok)
  Sumr = Sumr or Sym.new
  ls,rs,lsum,rsum = {},{},Sumr(),Sumr()
  for _,r in ipairs(rows) do x=r[col.at]
    if x~="?" then
      ok = col.mu and x<=v or x==v
      if ok then ls[1+#ls]=r; lsum:add(y(r))
      else       rs[1+#rs]=r; rsum:add(y(r)) end end end
  return ls,rs,lsum,rsum end

-- ## Tree -----------------------------------------------------

-- generic greedy bi-tree. pick(rows)->y,Sumr or nil to stop.
-- cuts+divides on that y; recurse while both sides >= leaf.
function m.bitree(cols,rows,leaf,pick,
                  y,Sumr,best,ls,rs) --> tbl
  y,Sumr = pick(rows)
  if y then
    best = m.cutsBest(cols,rows,y,Sumr)
    if best then
      ls,rs = m.cutsApply(best.col,best.v,rows,y,Sumr)
      if #ls>=leaf and #rs>=leaf then
        best.rows  = rows      -- keep rows on internal nodes too
        best.left  = m.bitree(cols,ls,leaf,pick)
        best.right = m.bitree(cols,rs,leaf,pick)
        return best end end end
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

-- descend tree until leaf; return that leaf's rows
function m.relevant(node,row,    x,go) --> rows
  while not node.leaf do
    x = row[node.col.at]
    if x=="?" then return node.rows end
    go = node.col.mu and x <= node.v or x == node.v
    node = go and node.left or node.right end
  return node.rows end

-- Klass-summary of rows via klass(row); return Klass:mid()
function m.vote(rows,klass,Klass) --> v
  return m.adds(rows, Klass(), klass):mid() end

-- per-leaf fn folded into Num (default = leaf size).
function m.leafStats(node,fn,ls) --> num
  fn = fn or function(n) return #n.rows end
  ls = ls or Num.new()
  if node.leaf then ls:add(fn(node))
  else m.leafStats(node.left,fn,ls)
       m.leafStats(node.right,fn,ls) end
  return ls end

-- y-summary of rows: klass mode (classify) | mean disty (regress)
function m.ymid(cols,rows,    yk) --> v
  if cols.klass
  then yk = function(r) return r[cols.klass.at] end
       return m.adds(rows, Sym.new(), yk):mid()
  else yk = function(r) return m.disty(cols,r) end
       return m.adds(rows, Num.new(), yk):mid() end end

-- the y-column label: klass name (classify) or goal names (regress)
function m.ylabel(cols,    f) --> str
  if cols.klass then return cols.klass.txt end
  f = function(c) return c.txt end
  return table.concat(l.map(cols.y, f), " ") end

-- print tree: aligned n,y cols, then indent + rule. y-col headed
-- by its real name(s). 1st data row = whole data. indent=depth-1.
function m.show(node,cols,depth,op,    o,lab,w) --> nil
  depth = depth or 0
  lab = m.ylabel(cols); w = max(5,#lab)
  if depth==0 then
    print(("%4s %-"..w.."s %s"):format("n",lab,"tree")) end
  print(("%4d %-"..w.."s %s%s"):format(#node.rows,
        l.o(m.ymid(cols,node.rows)), ("|  "):rep(max(0,depth-1)),
        op or "."))
  if not node.leaf then
    o = node.col.mu and {"<=",">"} or {"==","~="}
    m.show(node.left,  cols, depth+1,
           node.col.txt.." "..o[1].." "..l.o(node.v))
    m.show(node.right, cols, depth+1,
           node.col.txt.." "..o[2].." "..l.o(node.v)) end end

-- ## eg -------------------------------------------------------
local eg = {}

-- build 64 random rows w/ diagonal label for tree egs
local function mock64(    n,gen) --> data
  gen = function(    a,b)
    n = (n or 0) + 1
    if n==1     then return {"X1","X2","class!"} end  -- header
    if n <= 65  then                              -- 64 data rows
      a,b = rand(),rand()
      return {a, b, a+b<1 and "lo" or "hi"} end end
  return Data.new(gen) end

-- iter csv rows after header (typed by csv coercion)
function m.body(file,    iter) --> fn
  iter = l.csv(file); iter()
  return iter end

eg["--Sym"] = function(    sym)
  sym = Sym.new()
  for _,v in ipairs{"a","a","b","a","c"} do sym:add(v) end
  return l.chk({"mid", sym:mid(), "a"},
               {"spread>0", sym:spread()>0, true},
               {"bin id", sym:bin("z"), "z"}) end

eg["--Num"] = function(    num,b)
  num = Num.new()
  for _,v in ipairs{1,2,3,4,5} do num:add(v) end
  b = num:bin(3)
  return l.chk(
    {"mid", num:mid(), 3},
    {"sd~1.58", num:spread(), 1.5811, 1E-3},
    {"? skip", num:add("?"), "?"},
    {"n=5", num.n, 5},
    {"bin range", b>=0 and b<=the.bins, true}) end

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

eg["--merge"] = function(    a,b,ab,sa,sb)
  a, b = m.adds{1,2,3,4,5}, m.adds{6,7,8,9,10}
  ab = a + b                   -- Chan == one-pass union
  sa = Sym.new(); for _,v in ipairs{"x","x","y"} do sa:add(v) end
  sb = Sym.new(); for _,v in ipairs{"y","z"}     do sb:add(v) end
  return l.chk(
    {"Num +",  ab.n,            10},
    {"Num mu", ab.mu,           5.5},
    {"Num sd", ab:spread(),     3.0277, 1E-3},
    {"Num -",  (ab-b).mu,       3},      -- recover a (1..5)
    {"Sym +",  (sa+sb).has.y,   2},
    {"Sym -",  (sa-sb).has.y,   nil}) end  -- y:1-1=0 -> dropped

eg["--cutsGrow"] = function(    data,arr,tot)
  data = Data.new{{"name"},{"a"},{"a"},{"b"},{"c"},{"c"},{"c"}}
  arr = m.cutsGrow(data.cols.x[1], data.rows,
               function(r) return r[1] end, Sym.new)
  tot = 0; for _,b in ipairs(arr) do tot=tot+b.ysum.n end
  return l.chk({"3 bins",   #arr, 3},
               {"all rows", tot,  6}) end

eg["--cutsPrune"] = function(    data,arr)
  -- constant y -> every bin spread 0 -> all fuse to one
  data = Data.new{{"X1"},{1},{2},{3},{4},{5},{6},{7},{8}}
  arr = m.cutsPrune(m.cutsGrow(data.cols.x[1], data.rows,
                       function(_) return 1 end, Num.new))
  return l.chk({"all fuse", #arr, 1}) end

eg["--cutsApply"] = function(    data,ls,rs,lsum,rsum)
  data = m.Data.new{{"X1","name"},
    {1,"a"},{2,"a"},{3,"b"},{4,"b"},{5,"c"}}
  ls,rs,lsum,rsum =
    m.cutsApply(data.cols.x[1], 2.5, data.rows,
              function(r) return r[1] end)
  return l.chk(
    {"#ls", #ls, 2},  {"#rs", #rs, 3},
    {"lsum 1", lsum.has[1], 1},
    {"lsum 2", lsum.has[2], 1},
    {"rsum 3", rsum.has[3], 1}) end

eg["--cutsBest"] = function(    data,rows,best,v,y)
  -- X1 drives class (flip~67); X2-X4 noise; cuts must find X1.
  rows = {{"X1","X2","X3","X4","class!"}}
  for _=1,1000 do
    v = floor(100*rand())
    l.push(rows, {v,rand(),rand(),rand(), v>67 and "a" or "b"})
  end
  data = m.Data.new(rows)
  y    = function(r) return r[#r] end
  best = m.cutsBest(data.cols, data.rows, y)
  return l.chk(
    {"finds X1", best.col.txt, "X1"},
    {"cut ~67",  best.v,       67, 5}) end

eg["--tree"] = function(    data,root,count,y)
  data = mock64()
  y = function(r) return r[3] end
  root = data:tree(y, Sym.new, the.leaf)
  m.show(root, data.cols)
  count = function(n) if n.leaf then return #n.rows end
                      return count(n.left) + count(n.right) end
  return l.chk({"#rows", count(root), 64}) end

eg["--relevant"] = function(    data,root,leaf,y)
  data = mock64()
  y = function(r) return r[3] end
  root = data:tree(y, Sym.new, the.leaf)
  leaf = m.relevant(root, {0.1, 0.1})
  return l.chk({"leaf range",
                #leaf>0 and #leaf<=64, true}) end

eg["--show"] = function(    data,root,y)
  data = mock64()
  y = function(r) return r[3] end
  root = data:tree(y, Sym.new, the.leaf)
  m.show(root, data.cols); return true end

eg["--poles"] = function(    data,a,b)
  data = mock64()
  a,b = m.poles(data:dxdy(), data.rows)
  return l.chk({"a~=b", a ~= b, true},
               {"a in rows", a~=nil, true},
               {"b in rows", b~=nil, true}) end

eg["--ftree"] = function(    data,root,count)
  data = mock64()
  root = data:ftree(the.leaf, the.p, #data.rows)
  count = function(n) if n.leaf then return #n.rows end
                      return count(n.left) + count(n.right) end
  return l.chk({"#rows", count(root), 64},
               {"is tree", root.col~=nil or root.leaf, true}) end

eg["--vote"] = function(    rows,sy,nu)
  rows = {{1,"a"},{2,"a"},{3,"b"},{4,"a"},{5,"c"}}
  sy = m.vote(rows, function(r) return r[2] end, Sym.new)
  nu = m.vote(rows, function(r) return r[1] end, Num.new)
  return l.chk({"Sym mode", sy, "a"},
               {"Num mean", nu, 3}) end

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
  y = function(r) return r[3] end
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

m.Sym, m.Num, m.Data, m.Cols = Sym,Num,Data,Cols
l.boot(eg,b4,"lull",help)
return m
