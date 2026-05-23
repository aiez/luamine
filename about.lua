-- help options:
--   tiny.cc/lull#file-about-lua
-- about.lua - single source of all help text for the lull suite.
-- Sections: "## name" (a file's title `# ...` + options),
--   "## name eg" (eg docs), "## all"/"## all eg" (shared),
--   "## copyright" (banner). l.boot/l.help/l.settings parse it.
-- Option line: [ -x ]  --longkey[=default]   description
--   short -x only on the canonical train/test lines.
--   lines with =default seed `the`; action lines (no =) do not.
return [[
## copyright
(c) 2026 Tim Menzies <timm@ieee.org> MIT license

## all
-t  --train=~/gits/moot/optimize/misc/auto93.csv  train CSV
-T  --test=~/gits/moot/optimize/misc/auto93.csv    test CSV (defaults to train)
    --seed=1     RNG seed
    --the        print config and exit
    --all        run all egs
-h  --help       show help and exit

## all eg
--all   run every eg, report pass/fail
--the   dump the config table

## lib
# library of useful lua functions
--cliffs=0.195   Cliff's delta threshold
--eps=0.35       Cohen's threshold (x sd)
--ksconf=1.36    KS test threshold

## lib eg
--sort      sort asc/desc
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

## lull
# AI primitives: Num, Sym, Cols, dist, tree
--bins=10    fine bin count for cutsGrow (cutsPrune coarsens)
--tol=0.1    cutsPrune: fuse bins within tol of parts' spread
--leaf=8     stop recursion when #rows < leaf
--p=2        default Minkowski exponent for dist
--cap=2048   ftree row-sample size before build

## lull eg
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

## ltree
# tree learner (nums=regress, syms=classify)
--bins=10    Num.bin count
--leaf=8     stop recursion when #rows<leaf
--p=2        Minkowski exponent
--cap=2048   random sample size before tree build
--mode=nums  nums=regression, syms=classification

## ltree eg
--run   train, predict per mode, score stats

## lnn
# k-nearest-neighbors (classify/regress)
--k=5   num neighbors (skip self at [1])
--p=2   Minkowski exponent

## lnn eg
--run   train, predict via majority vote, abcd

## lmeans
# kmeans clustering (kmeans++ seed)
--k=8   num clusters
--p=2   Minkowski exponent

## lmeans eg
--run   cluster rows; show centroids

## layes
# naive bayes classify

## layes eg
--run   train per-class, predict argmax, abcd

## lample
# pick/synth a subset of rows
--n=20            sample size
--k=5             knn for smote/centralize
--p=2             Minkowski exponent
--method=random   random|diverse|centralize|smote

## lample eg
--run   print sampled rows

## lnomaly
# anomaly / outlier detection
--k=5     kth-neighbor dist as score
--p=2     Minkowski exponent
--q=0.95  quantile cutoff for outlier

## lnomaly eg
--run   score rows, flag those > q-quantile
]]
