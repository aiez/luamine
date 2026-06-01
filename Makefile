# vim: ts=2 sw=2 sts=2 et :
SHELL := /bin/bash
OPEN  := $(shell command -v open 2>/dev/null || command -v xdg-open 2>/dev/null || echo true)
need   = @command -v $(1) >/dev/null || { printf "missing: %s (needed for %s)\n" $(1) $(2); exit 1; }

help: ## show help
	@gawk 'BEGIN {FS = ":.*?##"; \
	         printf "\nUsage:\n  make \033[36m<target>\033[0m [VAR=val ...]\n\ntargets:\n"} \
	       /^[~a-zA-Z0-9_%\.\/ -]+:.*?##/ { \
	         printf("  \033[36m%-20s\033[0m %s\n", $$1, $$2) | "sort" }' $(MAKEFILE_LIST)
	@printf "\ndefaults:\n"
	@gawk 'match($$0, /^([A-Za-z][A-Za-z0-9]*)[ \t]*\?=[ \t]*([^#]*[^# \t])[ \t]*#[ \t]*(.+)/, a) { \
	         printf("  \033[36m%-8s\033[0m = %-30s %s\n", a[1], a[2], a[3]) | "sort" }' $(MAKEFILE_LIST)

push: ## prompt msg, commit -am, push
	@read -p "Reason? " msg; git commit -am "$$msg"; git push; git status

define BASHRC
set -o vi
__gp(){ local b=$$(git branch --show-current 2>/dev/null); [[ -z $$b ]] && return
  [[ -n $$(git status --porcelain 2>/dev/null) ]] && b="$$b*"; echo " $$b"; }
__pw(){ pwd | awk -F/ '{print $$(NF-1)"/"$$NF}'; }
PS1='\[\e[36m\]$$(__pw)\[\e[33m\]$$(__gp) \[\e[0m\][\!]\$$ '
# ls colors (BSD via LSCOLORS, GNU via --color)
export CLICOLOR=1
export LSCOLORS=ExGxBxDxCxEgEdxbxgxcxd
export LS_COLORS='di=34:ln=35:so=32:pi=33:ex=31:bd=34;46:cd=34;43'
if command ls --color=auto / >/dev/null 2>&1; then
  alias ls='ls --color=auto'
else
  alias ls='ls -G'; fi
alias grep='grep --color=auto'
export LESS='-R'
alias ll='ls -la' gs='git status -s' gd='git diff' gl='git log --oneline -20'
# catppuccin: clone once per shell, wipe on exit; vi reuses it
D=$$(mktemp -d); trap 'rm -rf "$$D"' EXIT
git clone -q --depth 1 $(Theme) "$$D/cat" 2>/dev/null
printf '%s\n' "$$VIMRC" > "$$D/vimrc"
alias vi='nvim --clean -u "$$D/vimrc" -c "set rtp^=$$D/cat" -c "colorscheme catppuccin-mocha"'
printf '%s\n' "$$TMUXCONF" > "$$D/tmux.conf"
tmux() {
  if [ $$# -eq 0 ]; then
    command tmux -L lull -f "$$D/tmux.conf" new-session -A -s main
  else
    command tmux -L lull -f "$$D/tmux.conf" "$$@"
  fi
}
endef
export BASHRC

sh: ## launch tuned bash + catppuccin (cloned once, wiped on exit)
	$(call need,nvim,sh)
	$(call need,git,sh)
	@bash --rcfile <(echo "$$BASHRC") -i

Font   ?= 5         # for ~/tmp/%.pdf
Cols   ?= 3         # for ~/tmp/%.pdf
Orient ?= landscape # for ~/tmp/%.pdf

Ignore ?= 211 212 213 311 312 421 422 431 432 611 612 613 614 631 # for check

check: ## luacheck all .lua files
	$(call need,luacheck,check)
	@luacheck --ignore $(Ignore) -- *.lua

## size functions ----------------------------------------------

hist: ## paragraph line counts + cum%% (.lua, skip -- lines)
	@cat $(wildcard *.lua) | grep -v '^--' | \
	  gawk 'BEGIN{RS="";FS="\n"} {d[NF]++; tot++} \
	        END{n=asorti(d,k,"@ind_num_asc"); all=0; \
	            for(i=1;i<=n;i++){all+=d[k[i]]; \
	              s=""; for(j=0;j<d[k[i]];j++) s=s"#"; \
	              printf "%3d %3d  %s\n", k[i], int(all*100/tot), s}}'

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

doctor: ## check required tools (✓ found, ✗ missing)
	@for e in \
	   "bash|sh target, pdf trap (process subst)" \
	   "lua|run tree.lua" \
	   "gawk|help target (self-doc)" \
	   "git|push target, sh prompt" \
	   "a2ps|pdf target (text → postscript)" \
	   "ps2pdf|pdf target (postscript → pdf, ghostscript)" \
	   "luacheck|check target (lua linter)" \
	   "nvim|vi target (tuned editor)" \
	   "tmux|tmux target (private-socket tmux conf)"; do \
	   c=$${e%%|*}; use=$${e##*|}; \
	   if command -v $$c >/dev/null; then \
	     printf "  \033[32m✓\033[0m %-10s used by: %s\n" "$$c" "$$use"; \
	   else \
	     printf "  \033[31m✗\033[0m %-10s missing — can't: %s\n" "$$c" "$$use"; fi; done
	@printf "\nmacOS: brew install lua gawk a2ps ghostscript neovim luarocks && luarocks install luacheck\n"
	@printf   "linux: apt install lua5.4 gawk a2ps ghostscript neovim luarocks && luarocks install luacheck\n"

define VIMRC
set nu rnu cursorline mouse=a termguicolors et ts=2 sw=2 sts=2 ai si
set ignorecase smartcase hlsearch incsearch scrolloff=8 signcolumn=yes
set splitbelow splitright wrap linebreak wildmenu clipboard=unnamedplus
syntax on | filetype plugin indent on
endef
export VIMRC

Theme ?= https://github.com/catppuccin/nvim # for sh, vi

F ?= $(firstword $(wildcard *.lua)) # for vi
vi: ## launch tuned nvim + catppuccin (wiped on exit)
	$(call need,nvim,vi)
	$(call need,git,vi)
	@D=$$(mktemp -d); trap "rm -rf $$D" EXIT; \
	 git clone -q --depth 1 $(Theme) $$D/cat; \
	 nvim --clean -c "$$VIMRC" \
	      -c "set rtp^=$$D/cat" -c "colorscheme catppuccin-mocha" \
	      -c "set fillchars=vert:│,eob:\\ " \
	      -c "au WinNew,WinEnter,BufWinEnter * hi! WinSeparator guifg=#7aa2f7 guibg=NONE | hi! VertSplit guifg=#7aa2f7 guibg=NONE" \
	      -c "lua vim.defer_fn(function() vim.cmd('hi! WinSeparator guifg=#7aa2f7 guibg=NONE | hi! VertSplit guifg=#7aa2f7 guibg=NONE') end, 200)" $F

tmux: ## launch tuned tmux on private socket (wiped on exit)
	$(call need,tmux,tmux)
	@D=$$(mktemp -d); trap "rm -rf $$D" EXIT; \
	 printf '%s\n' "$$TMUXCONF" > $$D/tmux.conf; \
	 tmux -L lull -f $$D/tmux.conf new-session -A -s main

define TMUXCONF
# --- core ---
set -g  default-terminal "tmux-256color"
set -ag terminal-overrides ",xterm-256color:RGB,*:RGB"
set -g  mouse on
set -g  base-index 1
setw -g pane-base-index 1
set -g  renumber-windows on
set -g  escape-time 0
set -g  history-limit 50000
set -g  focus-events on
setw -g aggressive-resize on
setw -g mode-keys vi

# --- prefix: C-Space ---
unbind C-b
set -g prefix C-Space
bind C-Space send-prefix

# --- splits keep cwd; | vertical, - horizontal ---
unbind '"'
unbind %
bind '|' split-window -h -c "#{pane_current_path}"
bind '-' split-window -v -c "#{pane_current_path}"
bind '_' split-window -v -c "#{pane_current_path}"
bind  c  new-window      -c "#{pane_current_path}"

# --- sessions: fast make/jump ---
bind  C command-prompt -p "session:" "new-session -s '%%'"
bind  S choose-tree -Zs
bind -n M-Left  switch-client -p
bind -n M-Right switch-client -n

# --- reload (sources current active config file) ---
bind  r source-file "#{config_files}" \; display "reloaded #{config_files}"

# --- copy-mode vi ---
bind -T copy-mode-vi v send -X begin-selection
bind -T copy-mode-vi y send -X copy-selection-and-cancel

# --- catppuccin-mocha status bar ---
set -g  status-position top
set -g  status-justify  centre
set -g  status-style          "bg=#1e1e2e,fg=#cdd6f4"
set -g  window-status-style   "bg=#1e1e2e,fg=#a6adc8"
set -g  window-status-current-style "bg=#cba6f7,fg=#1e1e2e,bold"
set -g  window-status-format         " #I:#W "
set -g  window-status-current-format " #I:#W "
set -g  pane-border-style        "fg=#45475a"
set -g  pane-active-border-style "fg=#89b4fa"
set -g  message-style "bg=#cba6f7,fg=#1e1e2e,bold"
set -g  status-left-length  40
set -g  status-right-length 60
set -g  status-left  "#[bg=#89b4fa,fg=#1e1e2e,bold] #S #[bg=#1e1e2e,fg=#89b4fa]"
set -g  status-right "#[fg=#a6e3a1]#[bg=#a6e3a1,fg=#1e1e2e,bold] %H:%M #[bg=#a6e3a1,fg=#fab387]#[bg=#fab387,fg=#1e1e2e,bold] %d-%b "
endef
export TMUXCONF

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

CSVS = ls $(HOME)/gits/moot/optimize/*/*.csv | sort -R | xargs -P 24 -I{} sh -c

~/tmp/lull_acq.log: ## run --acq on all moot/optimize csvs
	@mkdir -p ~/tmp
	@$(CSVS) 'cd $(CURDIR) && lua lapps.lua -t "{}" --acq' | tee $@
	@cut -d \  -f 3 $@ | sort -n | fmt -71

DATA ?= auto.csv             # for cv-syms, cv-nums
M    ?= 5                    # for cv-syms, cv-nums
N    ?= 5                    # for cv-syms, cv-nums
SEED ?= 1                    # for cv-syms, cv-nums
LU   ?= $(HOME)/gits/moot/optimize/misc # for ~/tmp/ltree_%.txt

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

~/tmp/%.pdf : %.lua Makefile ## lua -> pdf via a2ps (cols split on `-- ##`)
	$(call need,a2ps,pdf)
	$(call need,ps2pdf,pdf)
	@mkdir -p ~/tmp
	@echo "pdfing : $@ ..."
	@D=$$(mktemp -d); trap "rm -rf $$D" EXIT; \
	 mkdir -p $$D/.a2ps; echo "$$LUASSH" > $$D/.a2ps/lua.ssh; \
	 awk '/^-- @@/ {if (NR>1) printf "\f"; next} {print}' $< | \
	 HOME=$$D a2ps -Bj --$(Orient) --line-numbers=1 --highlight-level=normal \
	      --borders=no --pro=color --right-footer="" --left-footer="" \
	      --pretty-print=lua --footer="page %p." -M letter \
	      --font-size=$(Font) --columns $(Cols) \
	      -o - | ps2pdf - $@
	@$(OPEN) $@
