#!/usr/bin/env lua
-- conventions:
--   tiny.cc/lull#file-style-md
local help = [[
# library of useful lua functions
(c) 2026 Tim Menzies <timm@ieee.org> MIT license
## options
  -t  --train=~/gits/moot/optimize/misc/auto93.csv  train CSV
  -T  --test=~/gits/moot/optimize/misc/auto93.csv   test CSV
      --seed=1         RNG seed
      --cliffs=0.195   Cliff's delta threshold
      --eps=0.35       Cohen's threshold (x sd)
      --ksconf=1.36    KS test threshold
## egs
  --sort      sort asc/desc
  --list      dict values -> list
  --tabulate  rows as aligned table
  --welford   online n,mu,m2
  --mode      mode of dict
  --sd        stdev from n,m2
  --ent       shannon entropy
  --bisect    sorted rank lookup
  --cliffs    Cliff's delta
  --ks        Kolmogorov-Smirnov
  --pooledSd  pooled sd of two samples
  --same      eps+cliffs+ks combo
  --topTier   dict best-tier by mu
  --confuse   Confuse class: add+show
  --thing     str->bool/num/str
  --o         pretty-print
  --csv       stream csv rows
  --gauss     1k sum-of-3 rand
  --slice     t[lo..hi] (neg = from end)
  --copy      shallow list copy
  --shuffle   Fisher-Yates in place
  --pickDict  weighted choice from dict
  --irwinHall  Irwin-Hall(3) ~normal sample
  --argmin    index of min-by-fn item
]]
local b4={}; for k,_ in pairs(_G) do b4[k]=k end
local m,the = {},{}
m.the = the              -- ONE shared config
local abs,floor,log,max,rand,seed =
        math.abs, math.floor, math.log,
        math.max, math.random, math.randomseed

-- ## list -----------------------------------------------------

-- return samme
function m.identity(x) return x end

-- bind metatable; return decorated table
function m.new(mt,t) --> t
  mt.__index=mt; return setmetatable(t,mt) end

-- sort in place; return same table
function m.sort(t,fn) --> t
  table.sort(t,fn); return t end

-- append x; return x
function m.push(t,x) --> x
  t[1+#t]=x; return x end

-- map fn over list -> new list
function m.map(t,fn,    u) --> u
  u={}; for _,v in ipairs(t) do u[1+#u]=fn(v) end; return u end

-- key+val map over dict -> new list
function m.kap(t,fn,    u) --> u
  u={}; for k,v in pairs(t) do u[1+#u]=fn(k,v) end; return u end

-- dict values as list
function m.list(t,    u) --> u
  u={}; for _,v in pairs(t) do u[1+#u]=v end; return u end

-- print rows[i]={cell,...} with per-col max widths. gap = inter-col
-- separator (default " "). just[c]="<" left-pad else right-pad.
function m.tabulate(rows,just,gap,    w,line,s) --> nil
  gap = gap or " "
  w = {}
  for _,row in ipairs(rows) do
    for c,cell in ipairs(row) do
      w[c] = math.max(w[c] or 0, #tostring(cell)) end end
  for _,row in ipairs(rows) do line={}
    for c,cell in ipairs(row) do s = tostring(cell)
      if just[c]=="<"
      then line[c] = s..(" "):rep(w[c]-#s)
      else line[c] = (" "):rep(w[c]-#s)..s end end
    print(table.concat(line,gap)) end end

-- col values at index `at`, skipping "?" -> new list
function m.values(rows,at) --> u
  return m.kap(rows, function(_,r)
    if r[at]~="?" then return r[at] end end) end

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
  return m.map(m.sort(m.map(t,d),(cmp or m.lt)(1)),m.nth(2)) end

-- one random item from list
function m.any(t) --> x
  return t[rand(#t)] end

-- n random items (with replacement)
function m.anys(t,n,    u) --> u
  u={}; for _=1,n do u[1+#u]=m.any(t) end
  return u end

-- shallow copy of list part of t.
function m.copy(t,    u) --> u
  u={}; for i,v in ipairs(t) do u[i]=v end; return u end

-- slice t[lo..hi] (inclusive); negatives count from end.
function m.slice(t,lo,hi,    u,n) --> u
  n  = #t
  lo = lo or 1;  if lo < 0 then lo = n + 1 + lo end
  hi = hi or n;  if hi < 0 then hi = n + 1 + hi end
  if hi > n then hi = n end                      -- clamp: never run past end of t
  u={}; for i=lo,hi do u[1+#u]=t[i] end
  return u end

-- Fisher-Yates shuffle (in place); returns t.
function m.shuffle(t,    j) --> t
  for i=#t,2,-1 do
    j = rand(i); t[i],t[j] = t[j],t[i] end
  return t end

-- weighted choice from dict {k=weight}; returns key.
function m.pickDict(dct,    s,r) --> k
  s = 0; for _,v in pairs(dct) do s = s + v end
  r = s * rand()
  for k,v in pairs(dct) do
    r = r - v; if r <= 0 then return k end end end

-- Irwin-Hall(3) approx-normal in [-3,3], mean 0, var 1.
function m.irwinHall() --> qty
  return 2 * (rand() + rand() + rand() - 1.5) end

-- index of min-by-fn item in t (cmp=m.gt picks max).
function m.argmin(t,fn,cmp,    best,bv,v) --> i
  cmp  = cmp or function(a,b) return a < b end
  best, bv = 1, fn(t[1])
  for i=2,#t do
    v = fn(t[i])
    if cmp(v,bv) then best, bv = i, v end end
  return best end

-- ## stats ----------------------------------------------------

-- online n,mu,m2 update for stdev (w defaults to 1)
function m.welford(v,n,mu,m2,w,    d) --> n,mu,m2
  w = w or 1
  n=n+w; d=v-mu; mu=mu+w*d/n; return n,mu, m2+w*d*(v-mu) end

-- mu,sd of xs via welford
function m.welfords(xs,    n,mu,m2) --> mu,sd
  n,mu,m2=0,0,0
  for _,v in ipairs(xs) do n,mu,m2=m.welford(v,n,mu,m2) end
  return mu, m.sd(n,m2) end

-- stdev from welford state
function m.sd(n,m2) --> qty
  return n<2 and 0 or (m2/(n-1))^0.5 end

-- highest-count key in dict
function m.mode(t,    out,N) --> out
  N=-1; for k,n in pairs(t) do if n>N then out,N=k,n end end
  return out end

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

-- pooled sd of two raw samples
function m.pooledSd(xs,ys,    nx,sx,ny,sy) --> qty
  nx,sx = #xs, (select(2, m.welfords(xs)))
  ny,sy = #ys, (select(2, m.welfords(ys)))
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
                    function(k) return (m.welfords(dict[k])) end,
                    cmp)
  best = dict[names[1]]
  out[names[1]] = (m.welfords(best))
  for i=2,#names do
    cand = dict[names[i]]
    th = (eps or 0) * m.pooledSd(best, cand)
    if not m.same(best, cand, th, cliffs, ksconf) then break end
    out[names[i]] = (m.welfords(cand)) end
  return out end

-- ## scorers (Confuse=classify, Mre=regress) -----------------

-- Mre: regression scorer = mean relative error |yt-yp|/yt.
-- Num-side twin of Confuse: same :add(actual,predicted)+:show.
local Mre = {}

function Mre.new(file) --> mre
  return m.new(Mre, {file=file or "", errs={}}) end

function Mre.add(i,yt,yp) --> nil
  i.errs[1+#i.errs] = abs(yt-yp)/(yt+1E-32) end

function Mre.show(i,    mu,sd) --> nil
  mu,sd = m.welfords(i.errs)
  print(("y-mre\tmu=%.3f\tsd=%.3f\tn=%d\tfile=%s"):format(
        mu, sd, #i.errs, i.file)) end

-- confusion matrix builder; tracks t[want][got]=count, klass set
local Confuse = {}

function Confuse.new(file) --> confuse
  return m.new(Confuse,
    {t={}, klasses={}, file=file or ""}) end

-- bump count for (want,got); auto-init nested table + klass set
function Confuse.add(i,want,got) --> nil
  i.t[want]       = i.t[want] or {}
  i.t[want][got]  = (i.t[want][got] or 0) + 1
  i.klasses[want] = true
  i.klasses[got]  = true end

-- per-klass stats list {klass,tn,fn,fp,tp,n,acc,pred,pf,pd,file}
function Confuse.scores(i,    out,tn,fn,fp,tp,n) --> tbl
  out = {}
  for klass in pairs(i.klasses) do
    tn,fn,fp,tp = 0,0,0,0
    for want,gots in pairs(i.t) do
      for got,cnt in pairs(gots) do
        if     want==klass and got==klass then tp=tp+cnt
        elseif want==klass                then fn=fn+cnt
        elseif got==klass                 then fp=fp+cnt
        else   tn=tn+cnt end end end
    n = tn+fn+fp+tp
    out[1+#out] = {klass=klass, tn=tn, fn=fn, fp=fp, tp=tp,
      n=n, file=i.file,
      acc =100*(tp+tn)/(n+1e-32),
      pred=100*tp/(tp+fp+1e-32),
      pf  =100*fp/(fp+tn+1e-32),
      pd  =100*tp/(tp+fn+1e-32)} end
  return out end

-- print confusion stats as formatted table
function Confuse.show(i,    hdr,row) --> nil
  hdr = "%5s %5s %5s %5s %5s %5s %5s %5s %5s %-8s %s"
  row = "%5d %5d %5d %5d %5.0f %5.0f %5.0f %5.0f %5d %-8s %s"
  print(hdr:format("tn","fn","fp","tp",
                   "acc","pred","pf","pd",
                   "n","file","filename"))
  for _,r in ipairs(i:scores()) do
    print(row:format(r.tn, r.fn, r.fp, r.tp,
      r.acc, r.pred, r.pf, r.pd, r.n, r.klass, r.file)) end end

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

-- write s to stderr now (progress); no newline, no return.
function m.say(s) io.stderr:write(s); io.stderr:flush() end

-- varargs of {tag,got,want}; print each; return ok,fail-tag
-- cases {tag,got,want[,tol]}: tol present = |got-want|<=tol (~).
function m.chk(...) --> bool,str
  for _,c in ipairs{...} do
    m.o2(c[1], c[2])
    if not (c[4] and abs(c[2]-c[3])<=c[4] or c[2]==c[3]) then
      return false, c[1] end end
  return true end

-- expand leading ~ to $HOME
function m.path(s) --> str
  return (s:gsub("^~",os.getenv("HOME") or "~")) end

-- strip leading/trailing whitespace
function m.trim(s) --> str
  return s:match"^%s*(.-)%s*$" end

-- iter csv rows; coerce cells via thing
function m.csv(filename,    f) --> fn
  filename = m.path(filename)
  f = io.open(filename); assert(f, "cannot open: "..filename)
  return function(    s,u)
    s = f:read()
    if s then
      u={}; for x in s:gmatch"[^,]+" do
              u[1+#u] = m.thing(m.trim(x)) end
      return u
    else f:close() end end end

-- ## cli ------------------------------------------------------

-- body of "## name" section in text, up to next "## " or EOF
function m.section(text,name,    pat) --> str
  pat = "\n##%s+"..name:gsub("%W","%%%1").."%s-\n(.-)\n##%s"
  return (("\n"..text.."\n## "):match(pat)) or "" end

-- indented flag/action lines of a section (skips title + blanks)
function m.flags(text,name) --> nil
  for line in (m.section(text,name).."\n"):gmatch"(.-)\n" do
    if line:match"^%s*%-" then print("  "..line) end end end

-- print "name.lua: title", (c) line, OPTIONS, ACTIONS from help
function m.help(name,help,    title,cr) --> nil
  title = ("\n"..help):match"\n# ([^\n]+)" or ""
  cr    = ("\n"..help):match"\n(%(c%)[^\n]+)" or ""
  print(name..".lua: "..title)
  if cr~="" then print(cr) end
  print("\nOPTIONS"); m.flags(help,"options")
  print("\nACTIONS"); m.flags(help,"egs") end

-- run one eg with seed reset + pcall; return err-msg or nil
function m.run1(eg,the,    ok,flag,msg) --> str|nil
  seed(the.seed)
  ok, flag, msg = pcall(eg)
  if not ok       then return "ERR "..tostring(flag) end
  if flag==false  then return tostring(msg) end
  return nil end

-- run every eg; print "--name" header + failures + summary
function m.runAll(eg,the,    ks,fails,err) --> nil
  ks,fails={},{}
  m.o2("the", the); m.o2("date", os.date()); print()
  for k in pairs(eg) do ks[1+#ks]=k end
  for _,k in ipairs(m.sort(ks)) do
    print("--",k)
    err = m.run1(eg[k], the)
    if err then fails[1+#fails] = k..": "..err end end
  for _,f in ipairs(fails) do print("FAIL", f) end
  print(#fails==0 and "all pass" or (#fails.." failed")) end

-- canonical short flags (-h handled inline by main)
local SHORTS = {t="train", T="test"}

-- mirror train->test unless test was explicitly set (sticky -T)
local function syncTest(key,tSet) --> bool
  if key=="test"  then return true end
  if key=="train" and not tSet then the.test = the.train end
  return tSet end

-- parse argv: --key/-t/-T val updates the, --name runs eg.
-- long-only except canonical -t/-T/-h; reject unknown flags.
function m.main(eg,b4,name,help,    a,n,txt,key,err,tSet) --> nil
  a,n,tSet = _G.arg, 1, false
  while n <= #a do txt = a[n]
    if     txt=="-h" or txt=="--help"
    then   m.help(name,help); return
    elseif txt=="--the" then m.o2("the",the); n=n+1
    elseif txt=="--all" then m.runAll(eg,the); n=n+1
    elseif eg[txt] then
      err = m.run1(eg[txt], the)
      if err then print("FAIL "..txt..": "..err) end
      n=n+1
    elseif txt:sub(1,2)=="--" then
      key = txt:sub(3); assert(the[key]~=nil, "bad flag: "..txt)
      the[key] = m.thing(a[n+1] or "")
      tSet = syncTest(key,tSet); n=n+2
    elseif txt:sub(1,1)=="-" then
      key = SHORTS[txt:sub(2)]
      assert(key and #txt==2, "bad flag: "..txt)
      the[key] = m.thing(a[n+1] or "")
      tSet = syncTest(key,tSet); n=n+2
    else n=n+1 end end
  for k in pairs(_G) do
    if not b4[k] then print("rogue?",k) end end end

-- script tail: seed `the` from help's ## options, seed RNG,
-- dispatch if running as main.
function m.boot(eg,b4,name,help) --> nil
  for k,v in m.section(help,"options"):gmatch"%-%-(%w+)=(%S+)" do
    the[k]=m.thing(v) end
  seed(the.seed)
  if (arg[0] or ""):find(name.."%.lua$") then
    m.main(eg,b4,name,help) end end

-- ## eg -------------------------------------------------------
local eg = {}

eg["--sort"] = function(    a,d)
  a = m.sort({3,1,2})
  d = m.sort({1,2,3}, function(x,y) return x>y end)
  return m.chk({"asc",  a[1], 1},
               {"desc", d[1], 3}) end

eg["--list"] = function(    u)
  u = m.sort(m.list{a=1,b=2,c=3})
  return m.chk({"#",  #u,   3},
               {"min", u[1], 1},
               {"max", u[3], 3}) end

eg["--slice"] = function(    t,a,b,c,d)
  t = {10,20,30,40,50}
  a = m.slice(t,2,4)         -- {20,30,40}
  b = m.slice(t,3)           -- {30,40,50}
  c = m.slice(t,1,-2)        -- {10,20,30,40}
  d = m.slice(t,-2)          -- {40,50}
  return m.chk({"mid",     a[1]..","..a[3], "20,40"},
               {"to end",  #b, 3},
               {"neg hi",  c[#c], 40},
               {"neg lo",  d[1], 40}) end

eg["--shuffle"] = function(    t,u,same)
  t = {1,2,3,4,5,6,7,8,9,10}
  u = {}; for i,v in ipairs(t) do u[i]=v end
  m.shuffle(u)
  same = 0
  for i=1,#t do if t[i]==u[i] then same=same+1 end end
  m.sort(u)
  return m.chk({"perm len",   #u, #t},
               {"sort eq orig", u[1]..","..u[#u], "1,10"},
               {"some moved", same < #t, true}) end

eg["--pickDict"] = function(    d,counts,k)
  d = {a=1,b=10,c=100}
  counts = {a=0,b=0,c=0}
  for _=1,1000 do
    k = m.pickDict(d); counts[k] = counts[k]+1 end
  return m.chk({"c > b", counts.c > counts.b, true},
               {"b > a", counts.b > counts.a, true}) end

eg["--irwinHall"] = function(    n,mu,m2,v,sd)
  n,mu,m2 = 0,0,0
  for _=1,2000 do
    v = m.irwinHall()
    n,mu,m2 = m.welford(v,n,mu,m2) end
  sd = m.sd(n,m2)
  return m.chk({"mu~0",  mu,  0,    0.1},
               {"sd~1",  sd,  1,    0.1}) end

eg["--argmin"] = function(    t,id,gt)
  t  = {30,10,50,20,40}
  id = function(x) return x end
  gt = function(a,b) return a > b end
  return m.chk({"min idx", m.argmin(t, id),     2},
               {"max idx", m.argmin(t, id, gt), 3}) end

eg["--tabulate"] = function()
  m.tabulate({{"name","age","note"},
              {"Alice","30","short"},
              {"Bob","9","longer note here"}},
             {"<",">","<"})
  return true end

eg["--welford"] = function(    n,mu,m2)
  n,mu,m2 = 0,0,0
  for _,v in ipairs{1,2,3,4,5} do
    n,mu,m2 = m.welford(v,n,mu,m2) end
  return m.chk({"n", n, 5}, {"mu", mu, 3},
               {"sd", m.sd(n,m2), 1.5811, 1E-3}) end

eg["--mode"] = function()
  return m.chk({"mode", m.mode{a=1,b=5,c=2}, "b"}) end

eg["--sd"] = function(    sd)
  sd = select(2, m.welfords{1,3,5})
  return m.chk(
    {"n<2 -> 0",      m.sd(1,99), 0},
    {"sd of {1,3,5}", sd,         2}) end

eg["--ent"] = function()
  return m.chk(
    {"uniform4=2bits", m.ent{a=1,b=1,c=1,d=1}, 2,      1E-9},
    {"single=0",       m.ent{a=1},             0},
    {"aaaabbc~1.379",  m.ent{a=4,b=2,c=1},     1.3788, 1E-3}) end

eg["--bisect"] = function(    t)
  t = {1,2,2,3,5,8}
  return m.chk({"rank 2", m.bisect(t,2), 3},
               {"below",  m.bisect(t,0),  0},
               {"above",  m.bisect(t,99), #t}) end

eg["--cliffs"] = function()
  return m.chk(
    {"self",     m.cliffsDelta({1,2,3,4,5},{1,2,3,4,5}), 0},
    {"disjoint", m.cliffsDelta({1,2,3},{10,11,12}),      1}) end

eg["--ks"] = function()
  return m.chk(
    {"self",     m.ks({1,2,3,4,5},{1,2,3,4,5}), 0},
    {"disjoint", m.ks({1,2,3},{10,11,12}),      1}) end

eg["--pooledSd"] = function(    s)
  s = {1,2,3,4,5}
  return m.chk(
    {"equal~sd", m.pooledSd(s,s),             1.5811, 1E-3},
    {"zero",     m.pooledSd({1,1,1},{9,9,9}), 0}) end

eg["--same"] = function(    a,b,c,mk,th)
  mk = function(    u) u={}
    for _=1,50 do u[1+#u]=rand() end; return u end
  a,b = mk(),mk()
  c = {}; for i=1,50 do c[i]=rand()+5 end
  th = the.eps * m.pooledSd(a,b)
  return m.chk(
    {"a~a", m.same(a,a,th,the.cliffs,the.ksconf), true},
    {"a~b", m.same(a,b,th,the.cliffs,the.ksconf), true},
    {"a~c", m.same(a,c,the.eps*m.pooledSd(a,c),
                   the.cliffs,the.ksconf), false},
    {"defaults", m.same(a,b), true}) end

eg["--topTier"] = function(    dict,mn,mx,mk)
  mk = function(off,    u) u={}
    for _=1,50 do u[1+#u]=rand()+off end; return u end
  dict = {a=mk(0), b=mk(0), c=mk(5)}
  mn = m.topTier(dict, nil, the.eps, the.cliffs, the.ksconf)
  mx = m.topTier(dict, m.gt, the.eps, the.cliffs, the.ksconf)
  return m.chk(
    {"min has a", mn.a~=nil, true},
    {"min has b", mn.b~=nil, true},
    {"min no c",  mn.c, nil},
    {"max has c", mx.c~=nil, true},
    {"max no a",  mx.a, nil},
    {"max no b",  mx.b, nil}) end

eg["--confuse"] = function(    cf)
  cf = m.Confuse.new("data.csv")
  for _=1,50 do cf:add("yes","yes") end
  for _=1, 5 do cf:add("yes","no")  end
  for _=1, 3 do cf:add("no","yes")  end
  for _=1,40 do cf:add("no","no")   end
  cf:show(); return true end

eg["--thing"] = function()
  return m.chk(
    {"int",   m.thing"42",    42},
    {"true",  m.thing"true",  true},
    {"false", m.thing"false", false},
    {"float", m.thing"1.5",   1.5},
    {"str",   m.thing"hi",    "hi"},
    {"empty", m.thing"",      ""}) end

eg["--o"] = function()
  return m.chk(
    {"dict",  m.o{a=1,b=2}, "{a=1, b=2}"},
    {"int",   m.o(1),       1},
    {"float", m.o(1.5),     "1.50"},
    {"str",   m.o"hi",      "hi"},
    {"list",  m.o{1,2,3},   "{1, 2, 3}"}) end

eg["--csv"] = function(    tmp,f,rows)
  tmp = os.tmpname()
  f = io.open(tmp,"w"); f:write("a,b,c\n1,2,3\n"); f:close()
  rows = {}
  for r in m.csv(tmp) do rows[1+#rows]=r end
  os.remove(tmp)
  return m.chk(
    {"#rows",  #rows,         2},
    {"head a", rows[1][1],   "a"},
    {"head c", rows[1][3],   "c"},
    {"row 1",  rows[2][1],    1},
    {"row 3",  rows[2][3],    3}) end

eg["--gauss"] = function(    n,mu,m2,v)
  n,mu,m2 = 0,0,0
  for _=1,1000 do
    v = 2*(rand()+rand()+rand()) - 3
    n,mu,m2 = m.welford(v,n,mu,m2) end
  return m.chk(
    {"mu~0", mu,          0, 0.1},
    {"sd~1", m.sd(n,m2),  1, 0.1}) end

m.Mre, m.Confuse = Mre,Confuse
m.boot(eg,b4,"lib",help)
return m
