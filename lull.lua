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
      --head        parse header -> cols {all,x,y}
      --cells       load row into cols
      --distx       Minkowski dist over x cols
      --cut         Sym/Num candidate split values
      --divides     split rows by (col,v)
      --cuts        best (col,v) by weighted spread of y
      --tree        supervised greedy bi-tree on y
      --relevant    descend tree to leaf
      --vote        Klass-summary of rows
      --near        rows sorted by dist to query (k-NN)
      --disty       distance to ideal over y goals
      --read        load csv -> cols,rows
      --body        iter csv rows (skip header)
      --cols2tree   train tree on (cols,rows)
      --leafStats   Num of leaf sizes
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
  return {all=all, x=x, y=y, klass=klass} end

-- add row to all cols; return row
function m.cells(cols,row) --> row
  for _,c in ipairs(cols.all) do c:add(row[c.at]) end
  return row end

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

-- descend tree until leaf; return that leaf's rows
function m.relevant(node,row,    x,go) --> rows
  while not node.leaf do
    x = row[node.col.at]
    if x=="?" then return node.rows end
    go = node.col.mu and x <= node.v or x == node.v
    node = go and node.left or node.right end
  return node.rows end

-- Klass-summary of rows via klass(row); return Klass:mid()
function m.vote(rows,klass,Klass,    k) --> v
  k = Klass()
  for _,r in ipairs(rows) do k:add(klass(r)) end
  return k:mid() end

-- rows sorted asc by Minkowski distx to query (k-NN ready)
function m.near(cols,query,rows,p) --> rows
  return l.keysort(rows, function(r)
    return m.distx(cols,query,r,p) end) end

-- distance-to-optimum over y goal cols (0=best, 1=worst)
function m.disty(cols,row,p,    d,n) --> qty
  d,n = 0,0
  for _,c in ipairs(cols.y) do
    n,d = n+1, d + abs(c:norm(row[c.at]) - c.goal)^p end
  return (d/n)^(1/p) end

-- ## CSV ------------------------------------------------------

-- iter csv rows after header (typed by csv coercion)
function m.body(file,    iter) --> fn
  iter = l.csv(file); iter()
  return iter end

-- load csv -> (cols, rows); cols built from header
function m.read(file,    cols,rows,iter,h) --> cols,rows
  iter = l.csv(file); h = iter(); cols = m.head(h); rows = {}
  for r in iter do rows[1+#rows] = m.cells(cols,r) end
  return cols,rows end

-- ## App ------------------------------------------------------

-- build tree on (cols,rows); target(cols,the) -> y_fn
-- returns: root, y
function m.cols2tree(the,cols,rows,target,Klass,    y,root)
  y    = target(cols, the)
  root = m.tree(cols, rows, the.leaf, the.bins, y, Klass)
  return root, y end

-- Num of leaf sizes across tree (depth-first recurse)
function m.leafStats(node,ls) --> num
  ls = ls or Num.new()
  if node.leaf then ls:add(#node.rows)
  else m.leafStats(node.left,ls); m.leafStats(node.right,ls) end
  return ls end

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

-- build 64 random rows w/ diagonal label for tree egs
local function mock64(    cols,rows,a,b) --> cols,rows
  cols = m.head{"X1","X2","class!"}; rows = {}
  for i=1,64 do a,b = rand(),rand()
    rows[i] = m.cells(cols, {a,b, a+b<1 and "lo" or "hi"}) end
  return cols, rows end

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

eg["--head"] = function(    cols)
  cols = m.head{"Age","name","Mpg+","Wt-","statusX"}
  return l.chk(
    {"#all", #cols.all, 5},
    {"#x",   #cols.x,   2},
    {"#y",   #cols.y,   2},
    {"Mpg+", cols.all[3].goal, 1},
    {"Wt-",  cols.all[4].goal, 0},
    {"X",    cols.all[5].goal, nil}) end

eg["--cells"] = function(    cols)
  cols = m.head{"X1","X2"}
  for _,r in ipairs{{1,1},{2,2},{3,3}} do m.cells(cols,r) end
  return l.chk({"n", cols.all[1].n, 3}) end

eg["--distx"] = function(    cols,d1,d2)
  cols = m.head{"X1","X2"}
  for _,r in ipairs{{1,1},{2,2},{3,3},{4,4},{5,5}} do
    m.cells(cols,r) end
  d1 = m.distx(cols,{1,1},{2,2},the.p)
  d2 = m.distx(cols,{1,1},{5,5},the.p)
  return l.chk(
    {"self=0", m.distx(cols,{1,1},{1,1},the.p), 0},
    {"d2>d1",  d2>d1, true}) end

eg["--cut"] = function(    cols,rows,nums,syms)
  cols = m.head{"X1","name"}; rows = {}
  for _,r in ipairs{{1,"a"},{2,"a"},{3,"b"},{4,"b"},{5,"c"}} do
    rows[1+#rows] = m.cells(cols,r) end
  nums = cols.x[1]:cut(rows, the.bins)
  syms = cols.x[2]:cut(rows); table.sort(syms)
  return l.chk(
    {"Num #cuts", #nums, the.bins-1},
    {"Sym cuts", l.o(syms), "{a, b, c}"}) end

eg["--divides"] = function(    cols,rows,ls,rs,lsum,rsum,op1,op2)
  cols = m.head{"X1","name"}; rows = {}
  for _,r in ipairs{{1,"a"},{2,"a"},{3,"b"},{4,"b"},{5,"c"}} do
    rows[1+#rows] = m.cells(cols,r) end
  ls,rs,lsum,rsum,op1,op2 =
    m.divides(cols.x[1], 2.5, rows, function(r) return r[1] end)
  return l.chk(
    {"#ls", #ls, 2},  {"#rs", #rs, 3},
    {"op1", op1, "<="}, {"op2", op2, ">"},
    {"lsum 1", lsum.has[1], 1},
    {"lsum 2", lsum.has[2], 1},
    {"rsum 3", rsum.has[3], 1}) end

eg["--cuts"] = function(    cols,rows,best,y)
  cols = m.head{"X1","X2","class!"}; rows = {}
  for _=1,40 do rows[1+#rows] = m.cells(cols,
    {rand(), rand(), rand() < 0.5 and "a" or "b"}) end
  y = function(r) return r[3] end
  best = m.cuts(cols, rows, y, the.bins)
  return l.chk(
    {"col txt", type(best.col.txt), "string"},
    {"has v",   best.v~=nil, true}) end

eg["--tree"] = function(    cols,rows,root,count,y)
  cols,rows = mock64()
  y = function(r) return r[3] end
  root = m.tree(cols, rows, the.leaf, the.bins, y, Sym.new)
  count = function(n) if n.leaf then return #n.rows end
                      return count(n.left) + count(n.right) end
  return l.chk({"#rows", count(root), 64}) end

eg["--relevant"] = function(    cols,rows,root,leaf,y)
  cols,rows = mock64()
  y = function(r) return r[3] end
  root = m.tree(cols, rows, the.leaf, the.bins, y, Sym.new)
  leaf = m.relevant(root, {0.1, 0.1})
  return l.chk({"leaf range",
                #leaf>0 and #leaf<=64, true}) end

eg["--show"] = function(    cols,rows,root,y)
  cols,rows = mock64()
  y = function(r) return r[3] end
  root = m.tree(cols, rows, the.leaf, the.bins, y, Sym.new)
  m.show(root); return true end

eg["--vote"] = function(    rows,sy,nu)
  rows = {{1,"a"},{2,"a"},{3,"b"},{4,"a"},{5,"c"}}
  sy = m.vote(rows, function(r) return r[2] end, Sym.new)
  nu = m.vote(rows, function(r) return r[1] end, Num.new)
  return l.chk({"Sym mode", sy, "a"},
               {"Num mean", nu, 3}) end

eg["--near"] = function(    cols,rows,sorted)
  cols = m.head{"X1","X2"}; rows = {}
  for _,r in ipairs{{1,1},{5,5},{9,9}} do
    rows[1+#rows] = m.cells(cols,r) end
  sorted = m.near(cols, {4,4}, rows, the.p)
  return l.chk({"1-NN", sorted[1][1], 5},
               {"2-NN", sorted[2][1], 1}) end

eg["--read"] = function(    tmp,f,cols,rows)
  tmp = os.tmpname()
  f = io.open(tmp,"w")
  f:write("X1,X2,class!\n1,2,a\n3,4,b\n"); f:close()
  cols,rows = m.read(tmp); os.remove(tmp)
  return l.chk({"#rows", #rows, 2},
               {"klass", cols.klass.txt, "class!"}) end

eg["--body"] = function(    tmp,f,n)
  tmp = os.tmpname()
  f = io.open(tmp,"w")
  f:write("a,b\n1,2\n3,4\n5,6\n"); f:close()
  n = 0; for _ in m.body(tmp) do n=n+1 end; os.remove(tmp)
  return l.chk({"body rows", n, 3}) end

eg["--cols2tree"] = function(    cols,rows,root,y)
  cols,rows = mock64()
  root,y = m.cols2tree(the, cols, rows,
    function(c) return function(r) return r[c.klass.at] end end,
    Sym.new)
  return l.chk({"y fn", type(y), "function"},
               {"built",
                not root.leaf or #root.rows>0, true}) end

eg["--leafStats"] = function(    cols,rows,root,_,ls)
  cols,rows = mock64()
  root,_ = m.cols2tree(the, cols, rows,
    function(c) return function(r) return r[c.klass.at] end end,
    Sym.new)
  ls = m.leafStats(root)
  return l.chk({"leaves>0", ls.n>0, true}) end

eg["--disty"] = function(    cols,d1,d2)
  cols = m.head{"X1","Mpg+","Wt-"}
  for _,r in ipairs{{1,40,1500},{2,30,2000},
                    {3,20,2500},{4,10,3000}} do
    m.cells(cols,r) end
  d1 = m.disty(cols, {1,40,1500}, the.p)
  d2 = m.disty(cols, {4,10,3000}, the.p)
  return l.chk({"dBest<dWorst", d1<d2, true}) end

l.boot(the,help,eg,b4,"lull")
return m
