# TODO

## Cache cut.lsum/rsum mids for sort speedup (supervised tree)

`Cut.apply` already computes `lsum, rsum` (y-summaries per side)
during its row pass. For supervised `Data.tree` where y = disty,
`lsum:mid()` == mean disty for the left child. Currently `m.show`
recomputes via `mu_disty(cols, child.rows)` -- one row pass per
sort decision.

**Potential**: in `m.bitree`, cache `cut.left_mid = lsum:mid()` +
`cut.right_mid = rsum:mid()`. `mu_disty` reads cache when present.

**Scope**: only helps supervised tree (y == disty). For ftree
(y == fastmap projection), lsum.mu = mean projection -- not useful
for disty sort. Would still need recompute.

**Cost**: 2 extra lines in bitree, ~3 in mu_disty. Coupling: cut
node gains a "view-hint" field.

**Status**: not convinced it's worth it. Revisit if show becomes
hot path or sort dominates profile.
