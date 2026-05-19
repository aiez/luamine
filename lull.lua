#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m,the,help = {},{},[[
NAME
      lull.lua - Num, Sym, Data, dist, tree

  SYNOPSIS
      lull.lua [-b N] [-l N] [-p N] [-s N] [--ACTION]

  OPTIONS
      -b  bins=10   bin count for Num:bin
      -l  leaf=8    stop recursion when #rows < leaf
      -p  p=2       default Minkowski exponent for dist
      -s  seed=1    RNG seed

  ACTIONS
      --the         print defaults
      --all         run all egs
      --Sym         symbolic col
      --Num         numeric col
      --adds        fold src into accumulator
      --head        parse header -> cols {all,x,y}
      --Data        Data ctor + cached d.x/d.y
      --clone       Data:clone (fresh cols + cache)
      --distx       Minkowski dist over x cols
      --cut         Sym/Num candidate split values
      --divides     split rows by (col,v)
      --cuts        best (col,v) by weighted spread of y
      --tree        supervised greedy bi-tree on y
      --ftree       fastmap-symbolic bi-tree (sample cap 2048)
      --poles       pick 2 far rows via fastmap
      --relevant    descend tree to leaf
      --vote        Klass-summary of rows
      --near        rows sorted by dist to query (k-NN)
      --disty       distance to ideal over y goals
      --body        iter csv rows (skip header)
      --leafStats   per-leaf fn folded into Num
      --show        print tree as if/else rules
]]
local floor,exp,abs = math.floor, math.exp, math.abs
local min,max,rand = math.min, math.max, math.random
local l = require"lib"

-- ## Sym ------------------------------------------------------

-- ctor for Sym col
local Sym = {}
m.Sym = Sym

function Sym.new(s,at) --> sym
  return l.new(Sym, {at=at or 0, txt=s or "", has={}}) end

-- bump count for v with weight w
function Sym.add(i,v,    w) --> nil
  i.has[v] = (w or 1) + (i.has[v] or 0) end

-- identity bin (Sym vals already discrete)
function Sym.bin(i,v) --> v
  return v end

-- mode = mid
function Sym.mid(i) --> v
  return l.mode(i.has) end

-- entropy = spread
function Sym.spread(i) --> qty
  return l.ent(i.has) end

-- unique vals as cut points
function Sym.cut(i,rows,    u) --> u
  u={}; for _,v in pairs(l.values(rows,i.at)) do u[v]=v end
  return l.kap(u, function(k) return k end) end

-- ## Num ------------------------------------------------------

-- ctor for Num col (goal: + max, - min)
local Num = {}
m.Num = Num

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

-- sigmoid-normalize v to 0..1
function Num.norm(i,v) --> qty
  v = (v - i.mu) / (i:spread() + 1E-32)
  return 1 / (1 + exp(-1.7 * max(-3, min(3, v)))) end

-- bin index 0..bins-1 (or "?" passthrough)
function Num.bin(i,v,bins) --> v|qty
  return v=="?" and v or floor(bins * i:norm(v)) end

-- cut points = quantile boundaries (sorts values first)
function Num.cut(i,rows,bins) --> tbl
  return l.slices(l.sort(l.values(rows,i.at)), bins) end

-- ## adds -----------------------------------------------------

-- fold list src into accumulator; fn maps each item.
function m.adds(src,it,fn) --> it
  it = it or Num.new()
  for _,x in ipairs(src) do it:add(fn and fn(x) or x) end
  return it end

-- ## Data -----------------------------------------------------

-- parse header names -> {all,x,y,klass}. Caps=Num else Sym.
-- Suffix: X=skip, -=goal min, +=goal max, !=klass.
function m.head(names,    col,all,x,y,klass) --> tbl
  all,x,y = {},{},{}
  for at,s in ipairs(names) do
    col = l.push(all, (s:match"^[A-Z]" and Num or Sym).new(s,at))
    if not s:find"X$" then
      l.push(s:find"[-+!]$" and y or x, col)
      if s:find"!$" then klass = col end end end
  return {all=all, x=x, y=y, klass=klass, _cache={}} end

-- coerce table-of-rows to iterator (header=t[1], rows=t[2..])
local function asIter(src,    n) --> fn
  if type(src)~="table" then return src end
  n=0; return function() n=n+1; return src[n] end end

-- attach d.x (pair dist) and d.y (row->ideal) closures.
-- Caches live on i.cols._cache; wiped on every i:add.
local function attachD(i) --> nil
  i.d = {}
  i.d.x = function(r1,r2,p,    c,d)
    c = i.cols._cache
    c.x = c.x or {}
    c.x[r1] = c.x[r1] or {}
    if c.x[r1][r2] ~= nil then return c.x[r1][r2] end
    d = m.distx(i.cols,r1,r2,p)
    c.x[r1][r2] = d
    c.x[r2] = c.x[r2] or {}; c.x[r2][r1] = d
    return d end
  i.d.y = function(r,p,    c,d)
    c = i.cols._cache
    c.y = c.y or {}
    if c.y[r] ~= nil then return c.y[r] end
    d = m.disty(i.cols,r,p)
    c.y[r] = d
    return d end end

-- ctor: src is iter yielding header then rows, OR list-of-lists.
local Data = {}
m.Data = Data

function Data.new(src,    i,h) --> data
  i = l.new(Data, {cols=nil, rows={}})
  attachD(i)
  src = src and asIter(src)
  if src then
    h = src(); i.cols = m.head(h)
    for r in src do i:add(r) end end
  return i end

-- wipe cache; update each col; append row.
function Data.add(i,row) --> row
  i.cols._cache = {}
  for _,c in ipairs(i.cols.all) do c:add(row[c.at]) end
  i.rows[1+#i.rows] = row
  return row end

-- empty clone w/ same header structure (fresh cols + cache);
-- rows is optional list of data rows (no header) to seed.
function Data.clone(i,rows,    j,names) --> data
  names = l.map(i.cols.all, function(c) return c.txt end)
  j = l.new(Data, {cols=m.head(names), rows={}})
  attachD(j)
  for _,r in ipairs(rows or {}) do j:add(r) end
  return j end

-- supervised tree; default = regression (disty + Num).
function Data.tree(i,y,Sumr,leaf,bins,p) --> tbl
  p, leaf, bins = p or 2, leaf or 8, bins or 10
  y = y or function(r) return m.disty(i.cols,r,p) end
  return m.tree(i.cols,i.rows,leaf,bins,y,Sumr or Num.new) end

-- ## dist -----------------------------------------------------

-- Minkowski dist over x cols
function m.distx(cols,r1,r2,p,    d,n,v1,v2) --> qty
  d,n = 0,0
  for _,c in ipairs(cols.x) do
    n = n+1
    v1, v2 = r1[c.at], r2[c.at]
    if v1=="?" and v2=="?" then d=d+1
    elseif c.mu then
      v1 = v1=="?" and (v2 > c.mu and 0 or 1) or c:norm(v1)
      v2 = v2=="?" and (v1 > 0.5  and 0 or 1) or c:norm(v2)
      d = d + abs(v1-v2)^p
    else
      d = d + (v1==v2 and 0 or 1)^p end end
  return (d/n)^(1/p) end

-- distance-to-optimum over y goal cols (0=best, 1=worst)
function m.disty(cols,row,p,    d,n) --> qty
  d,n = 0,0
  for _,c in ipairs(cols.y) do
    n,d = n+1, d + abs(c:norm(row[c.at]) - c.goal)^p end
  return (d/n)^(1/p) end

-- rows sorted asc by Minkowski distx to query (k-NN ready)
function m.near(cols,query,rows,p) --> rows
  return l.keysort(rows, function(r)
    return m.distx(cols,query,r,p) end) end

-- ## Splits ---------------------------------------------------

-- partition rows by (col,v); Sumr ctor (default Sym.new)
-- returns: ls,rs,lsum,rsum,op1,op2,v
function m.divides(col,v,rows,y,Sumr,
                   ls,rs,lsum,rsum,x,match)
  Sumr  = Sumr or Sym.new
  match = col.mu and function(x) return x <= v end
                  or function(x) return x == v end
  ls,rs,lsum,rsum = {},{},Sumr(),Sumr()
  for _,r in ipairs(rows) do x=r[col.at]
    if x~="?" then
      if match(x) then ls[1+#ls]=r; lsum:add(y(r))
      else             rs[1+#rs]=r; rsum:add(y(r)) end end end
  return ls,rs,lsum,rsum,
         col.mu and "<=" or "==",
         col.mu and ">"  or "~=", v end

-- best (col,v) by spread of y; Sumr=Sym (class) or Num (regress)
function m.cuts(cols,rows,y,bins,Sumr,    --> best
                best,score,ls,rs,lsum,rsum,op1,op2,s,nl,nr)
  best,score = nil, math.huge
  for _,c in pairs(cols.x) do
    for _,v in pairs(c.mu and c:cut(rows,bins) or c:cut(rows)) do
      ls,rs,lsum,rsum,op1,op2 = m.divides(c,v,rows,y,Sumr)
      nl,nr = #ls,#rs
      if nl>0 and nr>0 then
        s = (nl*lsum:spread() + nr*rsum:spread()) / (nl+nr)
        if s<score then
          score = s
          best = {col=c, v=v, op1=op1, op2=op2} end end end end
  return best end

-- ## Tree -----------------------------------------------------

-- supervised greedy bi-tree on y; stop when #rows<leaf
function m.tree(cols,rows,leaf,bins,y,Sumr,   best,ls,rs) --> tbl
  if #rows >= leaf then
    best = m.cuts(cols,rows,y,bins,Sumr)
    if best then
      ls,rs = m.divides(best.col,best.v,rows,y,Sumr)
      if #ls>=leaf and #rs>=leaf then
        best.left  = m.tree(cols,ls,leaf,bins,y,Sumr)
        best.right = m.tree(cols,rs,leaf,bins,y,Sumr)
        return best end end end
  return {rows=rows, leaf=true} end

-- pick 2 far poles (fastmap): rand -> far(rand) -> far(prev).
function m.poles(data,rows,p,    far,a,b) --> a,b
  far = function(piv) return l.keysort(rows,
    function(r) return data.d.x(piv,r,p) end)
    [1 + floor(0.9 * #rows)] end
  a = far(rows[rand(#rows)])
  b = far(a)
  return a, b end

-- fastmap-symbolic bi-tree. At each node: pick 2 poles, project
-- rows onto pole-difference axis (y = d(r,a)-d(r,b)), then ask
-- m.cuts for symbolic split minimizing spread of y. Recurse.
function m.ftree(data,rows,leaf,bins,p,
                 a,b,y,best,ls,rs) --> tbl
  if #rows >= 2*leaf then
    a,b = m.poles(data,rows,p)
    y = function(r) return data.d.x(r,a,p) - data.d.x(r,b,p) end
    best = m.cuts(data.cols, rows, y, bins, Num.new)
    if best then
      ls,rs = m.divides(best.col, best.v, rows, y, Num.new)
      if #ls>=leaf and #rs>=leaf then
        best.left  = m.ftree(data, ls, leaf, bins, p)
        best.right = m.ftree(data, rs, leaf, bins, p)
        return best end end end
  return {rows=rows, leaf=true} end

-- random sample of cap rows (no replacement); whole if smaller.
function m.sampleCap(rows,cap,    u,j) --> rows
  if #rows <= cap then return rows end
  u = {table.unpack(rows)}
  for i=1,cap do
    j = i + floor(rand() * (#u - i + 1))
    u[i], u[j] = u[j], u[i] end
  local v={}; for i=1,cap do v[i]=u[i] end
  return v end

-- Data:ftree entry. Sample to cap (default 2048) first.
function Data.ftree(i,leaf,bins,p,cap) --> tbl
  cap, leaf, bins, p = cap or 2048, leaf or 8, bins or 10, p or 2
  return m.ftree(i, m.sampleCap(i.rows,cap), leaf, bins, p) end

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

-- print tree as if/else rules
function m.show(node,pre) --> nil
  pre = pre or ""
  if node.leaf then print(pre.."#"..#node.rows); return end
  print(pre..node.col.txt.." "..node.op1.." "..l.o(node.v))
  m.show(node.left, pre.."| ")
  print(pre..node.col.txt.." "..node.op2.." "..l.o(node.v))
  m.show(node.right, pre.."| ") end

-- ## CSV ------------------------------------------------------

-- iter csv rows after header (typed by csv coercion)
function m.body(file,    iter) --> fn
  iter = l.csv(file); iter()
  return iter end

-- ## eg -------------------------------------------------------
local eg = {}

-- build 64 random rows w/ diagonal label for tree egs
local function mock64(    n,gen) --> data
  n = 0
  gen = function(    a,b)
    n = n + 1
    if n==1     then return {"X1","X2","class!"} end
    if n > 65   then return nil end
    a,b = rand(),rand()
    return {a, b, a+b<1 and "lo" or "hi"} end
  return m.Data.new(gen) end

eg["--Sym"] = function(    sym)
  sym = Sym.new()
  for _,v in ipairs{"a","a","b","a","c"} do sym:add(v) end
  return l.chk({"mid", sym:mid(), "a"},
               {"spread>0", sym:spread()>0, true},
               {"bin id", sym:bin("z"), "z"}) end

eg["--Num"] = function(    num,b)
  num = Num.new()
  for _,v in ipairs{1,2,3,4,5} do num:add(v) end
  b = num:bin(3, the.bins)
  return l.chk(
    {"mid", num:mid(), 3},
    {"sd~1.58", abs(num:spread()-1.5811)<1E-3, true},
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
  cols = m.head{"Age","name","Mpg+","Wt-","statusX"}
  return l.chk(
    {"#all", #cols.all, 5},
    {"#x",   #cols.x,   2},
    {"#y",   #cols.y,   2},
    {"Mpg+", cols.all[3].goal, 1},
    {"Wt-",  cols.all[4].goal, 0},
    {"X",    cols.all[5].goal, nil}) end

eg["--Data"] = function(    data,r1,r2,d1,d2)
  data = m.Data.new{{"X1","X2"},{1,1},{2,2},{3,3},{4,4},{5,5}}
  r1, r2 = data.rows[1], data.rows[5]
  d1 = data.d.x(r1,r2,the.p)
  d2 = data.d.x(r1,r2,the.p)  -- cache hit
  return l.chk(
    {"#rows",        #data.rows,                  5},
    {"col txt",      data.cols.all[1].txt,        "X1"},
    {"cache match",  d1==d2,                      true},
    {"cache stored", data.cols._cache.x ~= nil,   true}) end

eg["--clone"] = function(    a,b)
  a = m.Data.new{{"X1","X2"},{1,1},{2,2},{3,3}}
  b = a:clone()
  return l.chk(
    {"empty rows",  #b.rows,                      0},
    {"same hdr",    b.cols.all[1].txt,            "X1"},
    {"fresh cache", b.cols._cache.x == nil,       true}) end

eg["--distx"] = function(    data,d1,d2)
  data = m.Data.new{{"X1","X2"},{1,1},{2,2},{3,3},{4,4},{5,5}}
  d1 = m.distx(data.cols,{1,1},{2,2},the.p)
  d2 = m.distx(data.cols,{1,1},{5,5},the.p)
  return l.chk(
    {"self=0", m.distx(data.cols,{1,1},{1,1},the.p), 0},
    {"d2>d1",  d2>d1, true}) end

eg["--cut"] = function(    data,nums,syms)
  data = m.Data.new{{"X1","name"},
    {1,"a"},{2,"a"},{3,"b"},{4,"b"},{5,"c"}}
  nums = data.cols.x[1]:cut(data.rows, the.bins)
  syms = data.cols.x[2]:cut(data.rows); table.sort(syms)
  return l.chk(
    {"Num #cuts", #nums, the.bins-1},
    {"Sym cuts", l.o(syms), "{a, b, c}"}) end

eg["--divides"] = function(    data,ls,rs,lsum,rsum,op1,op2)
  data = m.Data.new{{"X1","name"},
    {1,"a"},{2,"a"},{3,"b"},{4,"b"},{5,"c"}}
  ls,rs,lsum,rsum,op1,op2 =
    m.divides(data.cols.x[1], 2.5, data.rows,
              function(r) return r[1] end)
  return l.chk(
    {"#ls", #ls, 2},  {"#rs", #rs, 3},
    {"op1", op1, "<="}, {"op2", op2, ">"},
    {"lsum 1", lsum.has[1], 1},
    {"lsum 2", lsum.has[2], 1},
    {"rsum 3", rsum.has[3], 1}) end

eg["--cuts"] = function(    data,rows,best,y)
  rows = {{"X1","X2","class!"}}
  for _=1,40 do rows[1+#rows] =
    {rand(), rand(), rand() < 0.5 and "a" or "b"} end
  data = m.Data.new(rows)
  y = function(r) return r[3] end
  best = m.cuts(data.cols, data.rows, y, the.bins)
  return l.chk(
    {"col txt", type(best.col.txt), "string"},
    {"has v",   best.v~=nil, true}) end

eg["--tree"] = function(    data,root,count,y)
  data = mock64()
  y = function(r) return r[3] end
  root = data:tree(y, Sym.new, the.leaf, the.bins)
  count = function(n) if n.leaf then return #n.rows end
                      return count(n.left) + count(n.right) end
  return l.chk({"#rows", count(root), 64}) end

eg["--relevant"] = function(    data,root,leaf,y)
  data = mock64()
  y = function(r) return r[3] end
  root = data:tree(y, Sym.new, the.leaf, the.bins)
  leaf = m.relevant(root, {0.1, 0.1})
  return l.chk({"leaf range",
                #leaf>0 and #leaf<=64, true}) end

eg["--show"] = function(    data,root,y)
  data = mock64()
  y = function(r) return r[3] end
  root = data:tree(y, Sym.new, the.leaf, the.bins)
  m.show(root); return true end

eg["--poles"] = function(    data,a,b)
  data = mock64()
  a,b = m.poles(data, data.rows, the.p)
  return l.chk({"a~=b", a ~= b, true},
               {"a in rows", a~=nil, true},
               {"b in rows", b~=nil, true}) end

eg["--ftree"] = function(    data,root,count)
  data = mock64()
  root = data:ftree(the.leaf, the.bins, the.p)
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
  root = data:tree(y, Sym.new, the.leaf, the.bins)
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

l.boot(the,help,eg,b4,"lull")
return m
