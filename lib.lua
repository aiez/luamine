#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-prompt-md-reading-guide-for-code
local b4={}; for k,_ in pairs(_ENV) do b4[k]=k end
local m,the,help = {},{},[[
NAME
      lib.lua - generic helpers (list, stats, csv, cli, o)

  SYNOPSIS
      lib.lua [-s N] [--ACTION]

  OPTIONS
      -s  seed=1    RNG seed

  ACTIONS
      --the         print defaults
      --all         run all egs
      --sort        sort asc/desc
      --welford     online n,mu,m2
      --mode        mode of dict
      --sd          stdev from n,m2
      --ent         shannon entropy
      --thing       str→bool/num/str
      --o           pretty-print
      --csv         stream csv rows
      --gauss       1k sum-of-3 rand
]]
local log,floor,rand,seed =
        math.log, math.floor, math.random, math.randomseed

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

-- decorate, sort by fn, undecorate
function m.keysort(t,fn,    d) --> t
  d = function(x) return {fn(x),x} end
  return m.map(m.sort(m.map(t,d), m.lt(1)), m.nth(2)) end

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

-- ## io -------------------------------------------------------

-- coerce str → bool/num/str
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
function m.main(the,eg,b4,env,    a,hit) --> nil
  a = _G.arg
  for n,txt in pairs(a) do
    if eg[txt] then eg[txt]()
    elseif txt:sub(1,1)=="-" then
      hit=false
      for k in pairs(the) do
        if txt=="-"..k:sub(1,1) then
          the[k] = m.thing(a[n+1] or ""); hit=true; break end end
      assert(hit, "bad flag: "..txt) end end
  for k in pairs(env) do
    if not b4[k] then print("rogue?",k) end end end

-- ## eg -------------------------------------------------------
local eg = {}

eg["--the"] = function() print(m.o(the)) end

eg["--sort"] = function(    t)
  t = m.sort({3,1,2})
  assert(t[1]==1 and t[3]==3, "sort asc")
  t = m.sort({1,2,3}, function(a,b) return a>b end)
  assert(t[1]==3 and t[3]==1, "sort desc") end

eg["--welford"] = function(    n,mu,m2)
  n,mu,m2 = 0,0,0
  for _,v in ipairs{1,2,3,4,5} do
    n,mu,m2 = m.welford(v,n,mu,m2) end
  assert(n==5, "n")
  assert(mu==3, "mu")
  assert(math.abs(m.sd(n,m2) - 1.5811) < 1E-3, "sd") end

eg["--mode"] = function()
  assert(m.mode{a=1,b=5,c=2}=="b", "mode pick max") end

eg["--sd"] = function()
  assert(m.sd(1,99)==0, "n<2 → 0")
  assert(math.abs(m.sd(5,10) - (10/4)^.5) < 1E-9, "sd") end

eg["--ent"] = function(    e)
  e = m.ent{a=1,b=1,c=1,d=1}
  assert(math.abs(e - 2) < 1E-9, "uniform 4 → 2 bits")
  assert(m.ent{a=1}==0, "single class → 0") end

eg["--thing"] = function()
  assert(m.thing"true"==true,  "true")
  assert(m.thing"false"==false,"false")
  assert(m.thing"42"==42,      "int")
  assert(m.thing"1.5"==1.5,    "float")
  assert(m.thing"hi"=="hi",    "str")
  assert(m.thing""=="",        "empty") end

eg["--o"] = function()
  assert(m.o(1)==1,                "int")
  assert(m.o(1.5)=="1.50",         "float")
  assert(m.o"hi"=="hi",            "str")
  assert(m.o{1,2,3}=="{1, 2, 3}",  "list")
  assert(m.o{a=1,b=2}=="{a=1, b=2}", "dict sorted") end

eg["--csv"] = function(    tmp,f,rows)
  tmp = os.tmpname()
  f = io.open(tmp,"w"); f:write("a,b,c\n1,2,3\n"); f:close()
  rows = {}
  for r in m.csv(tmp) do rows[1+#rows]=r end
  os.remove(tmp)
  assert(#rows==2, "2 rows")
  assert(rows[1][1]=="a" and rows[1][3]=="c", "header")
  assert(rows[2][1]==1 and rows[2][3]==3, "coerced ints") end

eg["--gauss"] = function(    n,mu,m2,v)
  n,mu,m2 = 0,0,0
  for _=1,1000 do
    v = 2*(rand()+rand()+rand()) - 3
    n,mu,m2 = m.welford(v,n,mu,m2) end
  assert(math.abs(mu) < 0.1, "mu ~ 0")
  assert(math.abs(m.sd(n,m2) - 1) < 0.1, "sd ~ 1") end

eg["--all"] = function()
  for k,fn in pairs(eg) do
    if k~="--all" then print("--",k); fn() end end
  print("all pass") end

the = m.settings(help)
seed(the.seed)
if (arg[0] or ""):find"lib%.lua$" then m.main(the,eg,b4,_ENV) end
return m
