#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-prompt-md-reading-guide-for-code
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m,the,help = {},{},[[
NAME
      lib.lua - generic helpers (list, stats, csv, cli, o)

  SYNOPSIS
      lib.lua [-c N] [-e N] [-k N] [-s N] [--ACTION]

  OPTIONS
      -c  cliffs=0.195  Cliff's delta threshold
      -e  eps=0.35      Cohen's threshold (× sd)
      -k  ksconf=1.36   KS test threshold
      -s  seed=1        RNG seed

  ACTIONS
      --the         print defaults
      --all         run all egs
      --sort        sort asc/desc
      --welford     online n,mu,m2
      --mode        mode of dict
      --sd          stdev from n,m2
      --ent         shannon entropy
      --bisect      sorted rank lookup
      --cliffs      Cliff's delta
      --ks          Kolmogorov-Smirnov
      --pooledSd    pooled sd of two samples
      --same        eps+cliffs+ks combo
      --topTier     dict best-tier by mu
      --abcd        print confusion-matrix line
      --thing       str→bool/num/str
      --o           pretty-print
      --csv         stream csv rows
      --gauss       1k sum-of-3 rand
]]
local abs,floor,log,max,rand,seed =
        math.abs, math.floor, math.log,
        math.max, math.random, math.randomseed

-- ## list -----------------------------------------------------

-- bind metatable; return decorated table
function m.new(mt,t) --> t
  mt.__index=mt; return setmetatable(t,mt) end

-- sort in place; return same table
function m.sort(t,fn) --> t
  table.sort(t,fn); return t end

-- append x; return x
function m.push(t,x) --> x
  t[1+#t]=x; return x end

-- map fn over list → new list
function m.map(t,fn,    u) --> u
  u={}; for _,v in ipairs(t) do u[1+#u]=fn(v) end; return u end

-- key+val map over dict → new list
function m.kap(t,fn,    u) --> u
  u={}; for k,v in pairs(t) do u[1+#u]=fn(k,v) end; return u end

-- col values at index `at`, skipping "?" → new list
function m.values(rows,at,    u) --> u
  u={}; for _,r in pairs(rows) do
          if r[at]~="?" then u[1+#u]=r[at] end end
  return u end

-- n-1 quantile slice boundaries (caller must pre-sort)
function m.slices(t,n,    u,step) --> u
  u,step = {}, #t / n
  for k=1,n-1 do u[k]=t[floor(k*step)] end
  return u end

-- closure: nth field of row
function m.nth(n) --> fn
  return function(t) return t[n] end end

-- closure: less-than on field n
function m.lt(n) --> fn
  return function(a,b) return a[n] < b[n] end end

-- closure: greater-than on field n
function m.gt(n) --> fn
  return function(a,b) return a[n] > b[n] end end

-- decorate, sort by fn (asc by default; cmp=m.gt for desc)
function m.keysort(t,fn,cmp,    d) --> t
  d = function(x) return {fn(x),x} end
  return m.map(m.sort(m.map(t,d), (cmp or m.lt)(1)), m.nth(2)) end

-- ## stats ----------------------------------------------------

-- online n,mu,m2 update for stdev (w defaults to 1)
function m.welford(v,n,mu,m2,w,    d) --> n,mu,m2
  w = w or 1
  n=n+w; d=v-mu; mu=mu+w*d/n; return n,mu, m2+w*d*(v-mu) end

-- highest-count key in dict
function m.mode(t,    out,N) --> out
  N=-1; for k,n in pairs(t) do if n>N then out,N=k,n end end
  return out end

-- stdev from welford state
function m.sd(n,m2) --> qty
  return n<2 and 0 or (m2/(n-1))^0.5 end

-- shannon entropy in bits
function m.ent(t,    e,N) --> qty
  e,N=0,0
  for _,n in pairs(t) do N=N+n end
  for _,n in pairs(t) do e=e - n/N * log(n/N,2) end
  return e end

-- count of t[i]<=x (or t[i]<x if strict) in sorted t
function m.bisect(t,x,strict,    lo,hi,mid,go) --> qty
  lo,hi = 1,#t
  while lo<=hi do mid=(lo+hi)//2
    go = strict and t[mid]<x or (not strict) and t[mid]<=x
    if go then lo=mid+1 else hi=mid-1 end end
  return lo-1 end

-- mu,sd of xs via welford
function m.summary(xs,    n,mu,m2) --> mu,sd
  n,mu,m2=0,0,0
  for _,v in ipairs(xs) do n,mu,m2=m.welford(v,n,mu,m2) end
  return mu, m.sd(n,m2) end

-- pooled sd of two raw samples
function m.pooledSd(xs,ys,    nx,sx,ny,sy) --> qty
  nx,sx = #xs, (select(2, m.summary(xs)))
  ny,sy = #ys, (select(2, m.summary(ys)))
  return (((nx-1)*sx*sx + (ny-1)*sy*sy)/(nx+ny-2))^0.5 end

-- Cliff's delta effect size; ys must be pre-sorted
function m.cliffsDelta(xs,ys,    n,p,ngt,nlt) --> qty
  n,p,ngt,nlt = #xs,#ys,0,0
  for _,v in ipairs(xs) do
    ngt = ngt + m.bisect(ys,v,true)
    nlt = nlt + (p - m.bisect(ys,v)) end
  return abs(ngt-nlt)/(n*p) end

-- Kolmogorov-Smirnov max CDF gap; both pre-sorted
function m.ks(xs,ys,    n,p,d,gap) --> qty
  n,p,d = #xs,#ys,0
  gap=function(v)
    return abs(m.bisect(xs,v)/n - m.bisect(ys,v)/p) end
  for _,v in ipairs(xs) do d=max(d,gap(v)) end
  for _,v in ipairs(ys) do d=max(d,gap(v)) end
  return d end

-- bool: xs,ys "same" via mid-gap, Cliff's delta, KS;
-- eps = absolute mid-gap threshold (caller pre-scales)
function m.same(xs,ys,eps,cliffs,ksconf,    n,p,a,b) --> bool
  eps    = eps    or 0
  cliffs = cliffs or 0.195
  ksconf = ksconf or 1.36
  a,b = m.sort({table.unpack(xs)}), m.sort({table.unpack(ys)})
  n,p = #a,#b
  if abs(a[n//2+1]-b[p//2+1])<=eps then return true end
  if m.cliffsDelta(a,b)>cliffs then return false end
  return m.ks(a,b) <= ksconf*((n+p)/(n*p))^0.5 end

-- dict[name->list] -> dict[name->mu] of names stat-same as best;
-- cmp=m.lt (default) picks min-mu; cmp=m.gt picks max-mu
function m.topTier(dict,cmp,eps,cliffs,ksconf,
                   out,names,best,cand,th) --> tbl
  out={}
  names = m.keysort(m.kap(dict,function(k,_) return k end),
                    function(k) return (m.summary(dict[k])) end,
                    cmp)
  best = dict[names[1]]
  out[names[1]] = (m.summary(best))
  for i=2,#names do
    cand = dict[names[i]]
    th = (eps or 0) * m.pooledSd(best, cand)
    if not m.same(best, cand, th, cliffs, ksconf) then break end
    out[names[i]] = (m.summary(cand)) end
  return out end

-- ## stats (discrete) ------------------------------------------
m.abcdHfmt= "%5s %5s %5s %5s %5s %5s %5s %5s %5s %-8s %s"
m.abcdRfmt= "%5d %5d %5d %5d %5.2f %5.2f %5.2f %5.2f %5d %-8s %s"

-- one-vs-rest "tn fn fp tp acc pred pf pd n file filename"
-- per klass, from confusion-matrix t[want][got]=count
function m.abcd(t,filename,
                klasses,tn,fn,fp,tp,n,acc,pred,pf,pd) --> nil
  print(m.abcdHfmt:format("tn","fn","fp","tp",
                          "acc","pred","pf","pd",
                          "n","file","filename"))
  klasses = {}
  for want,gots in pairs(t) do
    klasses[want]=true
    for got in pairs(gots) do klasses[got]=true end end
  for klass in pairs(klasses) do
    tn,fn,fp,tp = 0,0,0,0
    for want,gots in pairs(t) do
      for got,cnt in pairs(gots) do
        if     want==klass and got==klass then tp=tp+cnt
        elseif want==klass                then fn=fn+cnt
        elseif got==klass                 then fp=fp+cnt
        else   tn=tn+cnt end end end
    n    = tn+fn+fp+tp
    acc  = (tp+tn)/(n+1e-32)
    pred = tp/(tp+fp+1e-32)
    pf   = fp/(fp+tn+1e-32)
    pd   = tp/(tp+fn+1e-32)
    print(m.abcdRfmt:format(
      tn,fn,fp,tp,acc,pred,pf,pd,n,klass,filename)) end end

-- ## io -------------------------------------------------------

-- coerce str -> bool/num/str
function m.thing(s) --> v
  return s=="true" or (s~="false" and (tonumber(s) or s)) end

-- pretty-print any value
function m.o(x,    u,kv) --> str
  if type(x)=="number" then
    return floor(x)==x and floor(x) or ("%.2f"):format(x) end
  if type(x)~="table" then return tostring(x) end
  kv = function(k,v) return k.."="..m.o(v) end
  u = #x>0 and m.map(x,m.o) or m.sort(m.kap(x,kv))
  return "{"..table.concat(u,", ").."}" end

-- print "tag = pretty(x)"; return x (chainable in asserts)
function m.o2(s,x) --> x
  print(s.." =", m.o(x)); return x end

-- iter csv rows; coerce cells via thing
function m.csv(filename,    f) --> fn
  f = io.open(filename)
  return function(    s,u)
    s = f:read()
    if s then
      u={}; for x in s:gmatch"[^,]+" do
              u[1+#u] = m.thing(x:match"^%s*(.-)%s*$") end
      return u
    else f:close() end end end

-- ## cli ------------------------------------------------------

-- parse `key=default` from help; return settings table
function m.settings(s,    u) --> u
  u={}
  for k,v in s:gmatch"[-]%S+%s+(%w+)=(%S+)" do
    u[k] = m.thing(v) end
  return u end

-- parse argv: -k val updates the, --name runs eg; rogue-check
function m.main(the,eg,b4,    a,n,txt,hit) --> nil
  n, a = 1, _G.arg
  while n <= #a do
    txt = a[n]
    if eg[txt] then eg[txt](); n=n+1
    elseif txt:sub(1,1)=="-" then
      hit=false
      for k in pairs(the) do
        if txt=="-"..k:sub(1,1) then
          the[k] = m.thing(a[n+1] or ""); hit=true; break end end
      assert(hit, "bad flag: "..txt)
      n = n+2
    else n=n+1 end end
  for k in pairs(_G) do
    if not b4[k] then print("rogue?",k) end end end

-- ## eg -------------------------------------------------------
local eg = {}

eg["--the"] = function() m.o2("the", the) end

eg["--sort"] = function(    t)
  t = m.sort({3,1,2})
  assert(m.o2("asc", t)[1] == 1, "sort asc")
  t = m.sort({1,2,3}, function(a,b) return a>b end)
  assert(m.o2("desc", t)[1] == 3, "sort desc") end

eg["--welford"] = function(    n,mu,m2)
  n,mu,m2 = 0,0,0
  for _,v in ipairs{1,2,3,4,5} do
    n,mu,m2 = m.welford(v,n,mu,m2) end
  m.o2("welford", {n=n, mu=mu, m2=m2})
  assert(n==5 and mu==3, "n,mu")
  assert(abs(m.sd(n,m2) - 1.5811) < 1E-3, "sd") end

eg["--mode"] = function()
  assert(m.o2("mode", m.mode{a=1,b=5,c=2}) == "b", "max") end

eg["--sd"] = function()
  assert(m.o2("sd(1,99)", m.sd(1,99)) == 0, "n<2 → 0")
  assert(abs(m.sd(5,10) - (10/4)^.5) < 1E-9, "sd") end

eg["--ent"] = function(    e)
  e = m.o2("uniform", m.ent{a=1,b=1,c=1,d=1})
  assert(abs(e - 2) < 1E-9, "uniform 4 → 2 bits")
  assert(m.ent{a=1}==0, "single class → 0") end

eg["--bisect"] = function(    t)
  t = {1,2,2,3,5,8}
  assert(m.o2("rank 2", m.bisect(t,2)) == 3, "≤2 count")
  assert(m.bisect(t,0)==0, "below min")
  assert(m.bisect(t,99)==#t, "above max") end

eg["--cliffs"] = function(    d)
  d = m.cliffsDelta({1,2,3,4,5},{1,2,3,4,5})
  assert(m.o2("self", d) == 0, "self → 0")
  assert(m.cliffsDelta({1,2,3},{10,11,12}) == 1, "disjoint → 1") end

eg["--ks"] = function(    d)
  d = m.ks({1,2,3,4,5},{1,2,3,4,5})
  assert(m.o2("self", d) == 0, "self → 0")
  assert(m.ks({1,2,3},{10,11,12}) == 1, "disjoint → 1") end

eg["--pooledSd"] = function(    s)
  s = m.pooledSd({1,2,3,4,5},{1,2,3,4,5})
  assert(abs(m.o2("equal", s) - 1.5811) < 1E-3,
         "pooled of equal samples == sd")
  assert(m.pooledSd({1,1,1},{9,9,9}) == 0, "zero spread → 0") end

eg["--same"] = function(    a,b,c,mk,th)
  mk = function(    u) u={}
    for _=1,50 do u[1+#u]=rand() end; return u end
  a,b = mk(),mk()
  c = {}; for i=1,50 do c[i]=rand()+5 end
  th = the.eps * m.pooledSd(a,b)
  assert(m.o2("a~b", m.same(a,b,th,the.cliffs,the.ksconf))
                     == true, "same dist")
  th = the.eps * m.pooledSd(a,c)
  assert(m.same(a,c,th,the.cliffs,the.ksconf)
         == false, "shifted dist")
  assert(m.same(a,b) == true, "defaults work") end

eg["--topTier"] = function(    dict,out,mk)
  mk = function(off,    u) u={}
    for _=1,50 do u[1+#u]=rand()+off end; return u end
  dict = {a=mk(0), b=mk(0), c=mk(5)}
  out = m.topTier(dict, nil, the.eps, the.cliffs, the.ksconf)
  m.o2("min", out)
  assert(out.a and out.b, "min: a,b in top tier")
  assert(out.c == nil,   "min: c (high) drops")
  out = m.topTier(dict, m.gt, the.eps, the.cliffs, the.ksconf)
  m.o2("max", out)
  assert(out.c, "max: c (high) in top tier")
  assert(out.a == nil and out.b == nil, "max: a,b drop") end

eg["--abcd"] = function(    t)
  t = {yes={yes=50, no=5}, no={yes=3, no=40}}
  m.abcd(t, "data.csv") end

eg["--thing"] = function()
  assert(m.o2("42", m.thing"42") == 42, "int")
  assert(m.thing"true"  == true,  "true")
  assert(m.thing"false" == false, "false")
  assert(m.thing"1.5"   == 1.5,   "float")
  assert(m.thing"hi"    == "hi",  "str")
  assert(m.thing""      == "",    "empty") end

eg["--o"] = function()
  assert(m.o2("dict", m.o{a=1,b=2}) == "{a=1, b=2}", "sorted")
  assert(m.o(1)         == 1,           "int")
  assert(m.o(1.5)       == "1.50",      "float")
  assert(m.o"hi"        == "hi",        "str")
  assert(m.o{1,2,3}     == "{1, 2, 3}", "list") end

eg["--csv"] = function(    tmp,f,rows)
  tmp = os.tmpname()
  f = io.open(tmp,"w"); f:write("a,b,c\n1,2,3\n"); f:close()
  rows = {}
  for r in m.csv(tmp) do rows[1+#rows]=r end
  os.remove(tmp)
  m.o2("rows", rows)
  assert(#rows==2, "2 rows")
  assert(rows[1][1]=="a" and rows[1][3]=="c", "header")
  assert(rows[2][1]==1 and rows[2][3]==3, "coerced") end

eg["--gauss"] = function(    n,mu,m2,v)
  n,mu,m2 = 0,0,0
  for _=1,1000 do
    v = 2*(rand()+rand()+rand()) - 3
    n,mu,m2 = m.welford(v,n,mu,m2) end
  m.o2("gauss", {mu=mu, sd=m.sd(n,m2)})
  assert(abs(mu) < 0.1, "mu ~ 0")
  assert(abs(m.sd(n,m2) - 1) < 0.1, "sd ~ 1") end

eg["--all"] = function(    ks)
  ks={}; for k in pairs(eg) do
    if k~="--all" then ks[1+#ks]=k end end
  for _,k in ipairs(m.sort(ks)) do
    seed(the.seed); print("--",k); eg[k]() end
  print("all pass") end

the = m.settings(help)
seed(the.seed)
if (arg[0] or ""):find"lib%.lua$" then m.main(the,eg,b4) end
return m
