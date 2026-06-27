# vim: ts=2 sw=2 sts=2 et :
# knobs only; generic targets (help doctor check push hist sh vi mux pdf)
# live in $(KONFIG)/Makefile
KONFIG ?= ../konfig

APP     := luamine
MAIN    := luamine.lua
EXT     := lua
LANG    := lua
COMMENT := --
Ignore  ?= 211 212 213 311 312 421 422 431 432 611 612 613 614 631 # for check
LINT     = luacheck --ignore $(Ignore) -- *.lua
TOOLS   := lua:run luacheck:check
PKG     := lua gawk luacheck a2ps ghostscript neovim tmux

# loud failure if konfig not cloned (include resolves at parse time)
$(KONFIG)/Makefile:
	@test -f $@ || { echo "missing konfig: git clone https://github.com/aiez/konfig $(KONFIG)"; exit 1; }
include $(KONFIG)/Makefile

## luamine-specific ----------------------------------------------

check-headers: ## per-file: ## options/## egs vs code uses/defs
	@gawk '\
	  FNR==1 { hsec=""; inh=0; file=FILENAME; sub(/.*\//,"",file) } \
	  /^local help[ \t]*=[ \t]*\[\[/ { inh=1; next } \
	  inh && /^\]\]/                 { inh=0; hsec=""; next } \
	  inh { if (match($$0,/^##[ \t]+(options|egs)[ \t]*$$/,h)) \
	          hsec = (h[1]=="options" ? "opt" : "eg"); \
	        if (hsec=="opt" && match($$0,/--([A-Za-z_][A-Za-z0-9_]*)=/,a)) \
	          declKey[file,a[1]]=1; \
	        if (hsec=="eg"  && match($$0,/--([A-Za-z0-9]+)/,b)) \
	          declEg[file,b[1]]=1; \
	        next } \
	  { s=$$0; while (match(s,/the\.([A-Za-z_][A-Za-z0-9_]*)/,a)) { \
	      useKey[file,a[1]]=1; s=substr(s,RSTART+RLENGTH) } } \
	  { s=$$0; while (match(s,/eg\["--([A-Za-z0-9]+)"\]/,c)) { \
	      defEg[file,c[1]]=1; s=substr(s,RSTART+RLENGTH) } } \
	  END { \
	    bad=0; \
	    for(fk in defEg) { split(fk,p,SUBSEP); f=p[1]; e=p[2]; \
	      if(!declEg[f,e]) {print "FAIL "f": eg --"e" not in ## egs"; bad=1} } \
	    for(fk in declEg) { split(fk,p,SUBSEP); f=p[1]; e=p[2]; \
	      if(!defEg[f,e])  {print "warn "f": ## egs --"e" has no eg[\"--"e"\"]"} } \
	    print (bad ? "check-headers: FAIL" : "check-headers: OK"); exit bad }' \
	  $(wildcard *.lua)

## cross-validation -------------------------------------------

DATA ?= auto.csv             # for cv-syms, cv-nums
M    ?= 5                    # for cv-syms, cv-nums
N    ?= 5                    # for cv-syms, cv-nums
SEED ?= 1                    # for cv-syms, cv-nums
MOOT ?= $(HOME)/gits/moot    # data repo root; env MOOT overrides
LU   ?= $(MOOT)/optimize/misc # for ~/tmp/ltree_%.txt

define XVAL_AWK
NR==1 { header=$$0; next }
{ rows[++rn]=$$0 }
END {
  srand(seed)
  for(i=rn;i>1;i--){j=int(rand()*i)+1;t=rows[i];rows[i]=rows[j];rows[j]=t}
  per = int(rn/n)
  for(f=1;f<=n;f++){
    lo = (f-1)*per + 1
    hi = (f==n ? rn : f*per)
    tr = dir "/r" rep "_f" f "_train.csv"
    te = dir "/r" rep "_f" f "_test.csv"
    print header > tr; print header > te
    for(i=1;i<=rn;i++) print rows[i] > (i>=lo && i<=hi ? te : tr)
    close(tr); close(te)
  }
}
endef
export XVAL_AWK

# cross-validate via ltree.lua: syms=classification, nums=regression.
# Shuffles DATA, splits into N folds, repeats M times in parallel.
# Defaults: DATA=auto.csv M=20 N=5 SEED=1
# Example: make cv-syms DATA=mydata.csv M=10 N=5
cv-syms cv-nums: cv-%: $(DATA) ## MxN cv: syms=class nums=regress
	@D=$$(mktemp -d /tmp/xv.XXXXXX); trap "rm -rf $$D" EXIT; \
	 for r in $$(seq 1 $(M)); do \
	   awk -v seed=$$(($(SEED)+r)) -v n=$(N) -v rep=$$r \
	       -v dir=$$D "$$XVAL_AWK" $<; \
	 done; \
	 NCPU=$$(getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.ncpu); \
	 ls $$D/*_train.csv | sed 's/_train.csv$$//' | \
	   xargs -P $$NCPU -I% \
	     lua ltree.lua -m $* -t %_train.csv -T %_test.csv --run

$(HOME)/tmp/ltree_%.txt: $(strip $(LU))/%.csv ## cv-nums on LU/%.csv -> ~/tmp
	@mkdir -p $(HOME)/tmp
	@$(MAKE) -s cv-nums DATA=$< > $@ 2>&1
	@echo "wrote $@"

CSVS = ls $(MOOT)/optimize/*/*.csv | sort -R | xargs -P 24 -I{} sh -c

~/tmp/luamine_acq.log: ## run --acq on all moot/optimize csvs
	@mkdir -p ~/tmp
	@$(CSVS) 'cd $(CURDIR) && lua lapps.lua -t "{}" --acq' | tee $@
	@gawk '{print $$1}' $@ | sort -n | fmt -71

~/tmp/luamine_race.log: ## race all moot/optimize csvs
	@mkdir -p ~/tmp
	@$(CSVS) 'cd $(CURDIR) && lua lapps.lua -t "{}" --race' | tee $@
	@sort -n $@ | gawk '{print $$1}' | fmt | sort -n

~/tmp/luamineacq.txt: ## acq all moot csvs -> tee + win-col summary
	@mkdir -p ~/tmp
	@$(CSVS) 'cd $(CURDIR) && lua lapps.lua -t "{}" --acq' | tee $@
	@gawk '{print $$1}' $@ | sort -n | fmt
	@echo "n = $$(wc -l < $@)  ($$(gawk '{print $$1}' $@ | sort -n | fmt | wc -w) shown)"

## pdf — reuse konfig's rule, feed it lua style + `-- @@` page splits via knobs

# pdf knobs (consumed by konfig's ~/tmp/%.pdf rule)
HL    := normal
BREAK := ^-- @@
SSH   := LUASSH

define LUASSH
style Lua is
alphabets are "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_0"
case sensitive
keywords in Keyword are
  and,false,ipairs,nil,not,or,pairs,rawequal,rawget,rawlen,rawset,
  select,tonumber,tostring,true,type
end keywords
keywords in Keyword_strong are
  assert,break,collectgarbage,do,dofile,else,elseif,"end",error,for,
  function,getmetatable,goto,if,"in",local,load,loadfile,next,pcall,
  print,repeat,require,return,setmetatable,then,until,while,xpcall,
  _G,_VERSION
end keywords
keywords in Label_strong are "^" function end keywords
keywords in Comment are self end keywords
sequences are "[[" Comment "]]","--" Comment,C-string end sequences
end style
endef
export LUASSH

# embedded style: readable column, boxed vignettes, zebra tables
define HTMLCSS
<style>
body{max-width:50em;margin:auto;padding:0 1em;color:#222;
  font:17px/1.6 -apple-system,BlinkMacSystemFont,Segoe UI,sans-serif}
code,pre,kbd{font-family:ui-monospace,SFMono-Regular,Menlo,monospace}
pre{background:#f6f8fa;padding:1em;overflow-x:auto;border-radius:6px}
code{background:#f6f8fa;padding:.1em .3em;border-radius:4px;font-size:90%}
pre code{background:none;padding:0}
h1,h2{border-bottom:1px solid #eee;padding-bottom:.3em}
blockquote{border-left:4px solid #7b68ee;margin-left:0;
  padding:.1em 1em;background:#f8f7ff;border-radius:0 6px 6px 0}
table{border-collapse:collapse;margin:1em 0}
td,th{border:1px solid #ddd;padding:.3em .6em;text-align:left}
tr:nth-child(even){background:#f6f8fa}
#TOC{background:#f6f8fa;padding:1em 2em;border-radius:6px}
#TOC ul{list-style:none;padding-left:1em}
a{color:#1d4ed8;text-decoration:none} a:hover{text-decoration:underline}
hr{border:none;border-top:2px solid #eee;margin:2em 0}
</style>
endef
export HTMLCSS

%.html: %.md Makefile ## md -> styled html (re-renders on css edit)
	@echo "$$HTMLCSS" > /tmp/$*-css.html
	pandoc $< -f gfm -s --toc --toc-depth=2 \
	  --metadata title="$*" \
	  --metadata date="rendered $$(date +%Y-%m-%d)" \
	  -H /tmp/$*-css.html -o $@
