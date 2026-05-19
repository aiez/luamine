# precious.md — primitives under all apps

Claim: classify, regress, cluster, anomaly, sample/synth all reduce
to a small set of primitives. Apps are thin wrappers.

## Primitives (in `lull.lua`)

| primitive | sig | purpose |
|---|---|---|
| `m.distx`     | `cols,r1,r2,p` --> qty   | row-to-row Minkowski (x cols) |
| `m.near`      | `cols,query,rows,p` --> rows | rows sorted asc by distx |
| `m.disty`     | `cols,row,p` --> qty     | row-to-ideal (y cols, multi-obj) |
| `m.cuts`      | `cols,rows,y,bins,Sumr` --> best | best split (col,v) by spread |
| `m.divides`   | `col,v,rows,y,Sumr` --> ls,rs,... | partition rows by (col,v) |
| `m.tree`      | `cols,rows,leaf,bins,y,Sumr` --> tbl | greedy bi-tree on y |
| `m.relevant`  | `node,row` --> rows      | descend to leaf |
| `m.vote`      | `rows,klass,Klass` --> v | klass-summary mid |
| `Num.add`,`Sym.add` (counts) | per-col tallies | mu/sd/mode/freq |
| `Num.cut`,`Sym.cut`          | per-col candidates | split points |

Self at `near()[1]` (dist 0). Skip self -> start at 2.

## Apps reduce to primitives

| app | reduction |
|---|---|
| **ctree** (exists) | tree + relevant + vote(Sym) |
| **rtree** (exists) | tree + relevant + near[1] at leaf |
| **lnn** classify   | slice(near, 2, k+1) -> vote(Sym) |
| **lnn** regress    | slice(near, 2, k+1) -> mean(Num) |
| **lmeans** seed    | kmeans++: next centroid weighted by near(cents)[1] dist^2 |
| **lmeans** assign  | each row -> near(centroids)[1] |
| **lnomaly**       | distx(row, near(rows)[k+1]) > quantile |
| **lample** smote  | interpolate row with rand pick from slice(near,2,k+1) |
| **lample** diverse | greedy FFT: next = row maxing near(picked)[1] dist |
| **lample** centralize | lmeans, then 1 row per cluster |
| **lample** random | shuffle + slice |
| **fastmap** (anchors) | `far` twice = pick rand, far from it, far from that.<br/>`far = near(rows)[floor(.9*#rows)]` |
| **layes**         | per-class Num/Sym counts; argmax P(k)*like |
| **prototype reduce** | keep row only if knn share its label |

## Files

| file | role |
|---|---|
| `lib.lua`   | generic helpers (list, stats, csv, cli, o) |
| `lull.lua`  | AI primitives (Num, Sym, head, dist, tree) |
| `ctree.lua` | classification tree |
| `rtree.lua` | regression tree |
| `lnn.lua`   | k-nearest classify/regress (stub) |
| `lmeans.lua`| kmeans cluster (stub) |
| `layes.lua`| naive bayes (stub) |
| `lample.lua`| smote/diverse/centralize/random (stub) |
| `lnomaly.lua`| outlier flag (stub) |

## Test strategy

Apps chain via Makefile:
- sample -> lnn/rtree, compare acc/RMSE
- proto-reduce -> lnn, compare acc with fewer rows
- anomaly -> labeled set, recall@k
- lnn vs layes vs ctree -> same data, compare via `l.topTier`
