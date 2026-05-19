#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m,the,help = {},{},[[
NAME
      lull.lua - Num, Sym, head, cells, dist, tree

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
      --head        parse header → cols {all,x,y}
      --cells       load row into cols
      --dist        Minkowski dist over x cols
      --cut         Sym/Num candidate split values
      --divides     split rows by (col,v)
      --cuts        best (col,v) by weighted spread of y
      --tree        supervised greedy bi-tree on y
      --relevant    descend tree to leaf
      --walk        visit each leaf
      --vote        Klass-summary of rows
      --nn          nearest neighbor (k=1)
      --read        load csv → cols,rows
      --show        print tree as if/else rules
]]
local floor,exp,abs = math.floor, math.exp, math.abs
local min,max,rand,seed =
        math.min, math.max, math.random, math.randomseed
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

-- ## Data -----------------------------------------------------

-- parse header names → {all,x,y,klass}. Caps=Num else Sym.
-- Suffix: X=skip, -=goal min, +=goal max, !=klass.
function m.head(names,    col,all,x,y,klass) --> tbl
  all,x,y = {},{},{}
  for at,s in ipairs(names) do
    col = l.push(all, (s:match"^[A-Z]" and Num or Sym).new(s,at))
    if not s:find"X$" then
      l.push(s:find"[-+!]$" and y or x, col)
      if s:find"!$" then klass = col end end end
  return {all=all, x=x, y=y, klass=klass} end

-- add row to all cols; return row
function m.cells(cols,row) --> row
  for _,c in ipairs(cols.all) do c:add(row[c.at]) end
  return row end

-- Minkowski dist over x cols
function m.dist(cols,r1,r2,p,    d,n,v1,v2) --> qty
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

-- ## Splits ---------------------------------------------------

-- partition rows by (col,v); summary ctor Sumr (default Sym.new)
function m.divides(col,v,rows,y,Sumr,    --> ls,rs,lsum,rsum,op1,op2,v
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

-- best (col,v) by weighted spread of y; Sumr = Sym (class) or Num (regress)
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

-- supervised greedy bi-tree on y; recurse until #rows<leaf or no split
function m.tree(cols,rows,leaf,bins,y,Sumr,    best,ls,rs) --> tbl
  if #rows >= leaf then
    best = m.cuts(cols,rows,y,bins,Sumr)
    if best then
      ls,rs = m.divides(best.col,best.v,rows,y,Sumr)
      if #ls>=leaf and #rs>=leaf then
        best.left  = m.tree(cols,ls,leaf,bins,y,Sumr)
        best.right = m.tree(cols,rs,leaf,bins,y,Sumr)
        return best end end end
  return {rows=rows, leaf=true} end

-- descend tree until leaf; return that leaf's rows
function m.relevant(node,row,    x,go) --> rows
  while not node.leaf do
    x = row[node.col.at]
    if x=="?" then return node.rows end
    go = node.col.mu and x <= node.v or x == node.v
    node = go and node.left or node.right end
  return node.rows end

-- depth-first visit each leaf; call fn(leaf)
function m.walk(node,fn) --> nil
  if node.leaf then fn(node)
  else m.walk(node.left,fn); m.walk(node.right,fn) end end

-- Klass-summary of rows via klass(row); return Klass:mid()
function m.vote(rows,klass,Klass,    k) --> v
  k = Klass()
  for _,r in ipairs(rows) do k:add(klass(r)) end
  return k:mid() end

-- k=1 nearest neighbor: row in rows closest to query by Minkowski p
function m.nn(cols,query,rows,p,    best,dbest,d) --> row
  dbest = math.huge
  for _,r in ipairs(rows) do
    d = m.dist(cols, query, r, p)
    if d < dbest then dbest,best = d,r end end
  return best end

-- ## CSV ------------------------------------------------------

-- load csv → (cols, rows)
function m.read(file,    cols,rows,head) --> cols,rows
  rows = {}
  for r in l.csv(file) do
    if head then rows[1+#rows] = m.cells(cols,r)
    else head=r; cols = m.head(r) end end
  return cols,rows end

-- print tree as if/else rules
function m.show(node,pre) --> nil
  pre = pre or ""
  if node.leaf then print(pre.."#"..#node.rows); return end
  print(pre..node.col.txt.." "..node.op1.." "..l.o(node.v))
  m.show(node.left, pre.."| ")
  print(pre..node.col.txt.." "..node.op2.." "..l.o(node.v))
  m.show(node.right, pre.."| ") end

-- ## eg -------------------------------------------------------
local eg = {}

eg["--the"] = function() l.o2("the", the) end

eg["--Sym"] = function(    sym)
  sym = Sym.new()
  for _,v in ipairs{"a","a","b","a","c"} do sym:add(v) end
  assert(l.o2("mid", sym:mid()) == "a", "mode a")
  assert(sym:spread() > 0,   "entropy > 0")
  assert(sym:bin("z")=="z",  "bin identity") end

eg["--Num"] = function(    num,b)
  num = Num.new()
  for _,v in ipairs{1,2,3,4,5} do num:add(v) end
  assert(l.o2("mid", num:mid()) == 3, "mu")
  assert(abs(num:spread() - 1.5811) < 1E-3, "sd")
  assert(num:add("?")=="?", "skip ?")
  assert(num.n==5, "? not counted")
  b = num:bin(3, the.bins)
  assert(b>=0 and b<=the.bins, "bin range") end

eg["--head"] = function(    cols)
  cols = m.head{"Age","name","Mpg+","Wt-","statusX"}
  assert(l.o2("#all", #cols.all) == 5, "5 cols")
  assert(#cols.x==2,             "Age,name = x")
  assert(#cols.y==2,             "Mpg+,Wt- = y")
  assert(cols.all[3].goal==1,    "Mpg+ maximize")
  assert(cols.all[4].goal==0,    "Wt- minimize")
  assert(cols.all[5].goal==nil,  "statusX ignored") end

eg["--cells"] = function(    cols)
  cols = m.head{"X1","X2"}
  for _,r in ipairs{{1,1},{2,2},{3,3}} do m.cells(cols,r) end
  assert(l.o2("n", cols.all[1].n) == 3, "Num.n incremented") end

eg["--dist"] = function(    cols,d1,d2)
  cols = m.head{"X1","X2"}
  for _,r in ipairs{{1,1},{2,2},{3,3},{4,4},{5,5}} do
    m.cells(cols,r) end
  assert(l.o2("self", m.dist(cols,{1,1},{1,1},the.p)) == 0,
         "self 0")
  d1 = m.dist(cols,{1,1},{2,2},the.p)
  d2 = m.dist(cols,{1,1},{5,5},the.p)
  assert(d2 > d1, "monotone w/ separation") end

eg["--cut"] = function(    cols,rows,us)
  cols = m.head{"X1","name"}; rows = {}
  for _,r in ipairs{{1,"a"},{2,"a"},{3,"b"},{4,"b"},{5,"c"}} do
    rows[1+#rows] = m.cells(cols,r) end
  us = cols.x[1]:cut(rows, the.bins)
  l.o2("Num cuts", us)
  assert(#us == the.bins - 1, "Num cut = bins-1 boundaries")
  us = cols.x[2]:cut(rows)
  table.sort(us)
  assert(#us==3 and us[1]=="a" and us[3]=="c", "Sym cut") end

eg["--divides"] = function(   cols,rows,ls,rs,lsum,rsum,op1,op2)
  cols = m.head{"X1","name"}; rows = {}
  for _,r in ipairs{{1,"a"},{2,"a"},{3,"b"},{4,"b"},{5,"c"}} do
    rows[1+#rows] = m.cells(cols,r) end
  ls,rs,lsum,rsum,op1,op2 =
    m.divides(cols.x[1], 2.5, rows, function(r) return r[1] end)
  l.o2("split", {nl=#ls, nr=#rs, op1=op1, op2=op2})
  assert(#ls==2 and #rs==3, "Num split at 2.5")
  assert(op1=="<=" and op2==">", "Num ops")
  assert(lsum.has[1]==1 and lsum.has[2]==1, "left 1,2")
  assert(rsum.has[3]==1, "right 3") end

eg["--cuts"] = function(    cols,rows,best,y)
  seed(the.seed)
  cols = m.head{"X1","X2","class!"}; rows = {}
  for _=1,40 do rows[1+#rows] = m.cells(cols,
    {rand(), rand(), rand() < 0.5 and "a" or "b"}) end
  y = function(r) return r[3] end
  best = m.cuts(cols, rows, y, the.bins)
  l.o2("best", {col=best.col.txt, v=best.v})
  assert(best and best.col and best.v,
         "cuts returns {col,v}") end

eg["--tree"] = function(    cols,rows,root,count,y,r1,r2)
  seed(the.seed)
  cols = m.head{"X1","X2","class!"}; rows = {}
  for i=1,64 do r1,r2 = rand(),rand()
    rows[i] = m.cells(cols, {r1, r2, r1+r2<1 and "a" or "b"}) end
  y = function(r) return r[3] end
  root = m.tree(cols, rows, the.leaf, the.bins, y, Sym.new)
  count = function(n) if n.leaf then return #n.rows end
                      return count(n.left) + count(n.right) end
  assert(l.o2("#rows", count(root)) == 64, "all preserved") end

eg["--relevant"] = function(    cols,rows,root,leaf,y,r1,r2)
  seed(the.seed)
  cols = m.head{"X1","X2","class!"}; rows = {}
  for i=1,64 do r1,r2 = rand(),rand()
    rows[i] = m.cells(cols, {r1, r2, r1+r2<1 and "a" or "b"}) end
  y = function(r) return r[3] end
  root = m.tree(cols, rows, the.leaf, the.bins, y, Sym.new)
  leaf = m.relevant(root, {0.1, 0.1})
  assert(l.o2("#leaf", #leaf) > 0
         and #leaf <= 64, "leaf in range") end

eg["--show"] = function(    cols,rows,root,y,r1,r2)
  seed(the.seed)
  cols = m.head{"X1","X2","class!"}; rows = {}
  for i=1,64 do r1,r2 = rand(),rand()
    rows[i] = m.cells(cols, {r1, r2, r1+r2<1 and "a" or "b"}) end
  y = function(r) return r[3] end
  root = m.tree(cols, rows, the.leaf, the.bins, y, Sym.new)
  m.show(root) end

eg["--walk"] = function(    cols,rows,root,y,r1,r2,sizes)
  seed(the.seed)
  cols = m.head{"X1","X2","class!"}; rows = {}
  for i=1,64 do r1,r2 = rand(),rand()
    rows[i] = m.cells(cols, {r1, r2, r1+r2<1 and "a" or "b"}) end
  y = function(r) return r[3] end
  root = m.tree(cols, rows, the.leaf, the.bins, y, Sym.new)
  sizes = Num.new()
  m.walk(root, function(leaf) sizes:add(#leaf.rows) end)
  assert(l.o2("leafN", sizes.n) > 0, "walk hit leaves")
  assert(sizes.mu * sizes.n == 64, "all rows accounted") end

eg["--vote"] = function(    rows,v)
  rows = {{1,"a"},{2,"a"},{3,"b"},{4,"a"},{5,"c"}}
  v = m.vote(rows, function(r) return r[2] end, Sym.new)
  assert(l.o2("majority", v) == "a", "Sym vote = mode")
  v = m.vote(rows, function(r) return r[1] end, Num.new)
  assert(l.o2("mean", v) == 3, "Num vote = mu") end

eg["--nn"] = function(    cols,rows,near)
  cols = m.head{"X1","X2"}; rows = {}
  for _,r in ipairs{{1,1},{5,5},{9,9}} do
    rows[1+#rows] = m.cells(cols,r) end
  near = m.nn(cols, {4,4}, rows, the.p)
  assert(l.o2("near", near)[1] == 5, "nearest to (4,4) is (5,5)") end

eg["--read"] = function(    tmp,f,cols,rows)
  tmp = os.tmpname()
  f = io.open(tmp,"w")
  f:write("X1,X2,class!\n1,2,a\n3,4,b\n"); f:close()
  cols,rows = m.read(tmp); os.remove(tmp)
  assert(l.o2("#rows", #rows) == 2, "2 rows")
  assert(cols.klass.txt == "class!", "klass col") end

eg["--all"] = function(    ks)
  ks={}; for k in pairs(eg) do
    if k~="--all" then ks[1+#ks]=k end end
  for _,k in ipairs(l.sort(ks)) do
    seed(the.seed); print("--",k); eg[k]() end
  print("all pass") end

the = l.settings(help)
seed(the.seed)
if (arg[0] or ""):find"lull%.lua$" then
  l.main(the,eg,b4) end
return m
