# Style

## Rules
- COI: compose, not inherit
- SSOT: config from one help str
- BOB: funcs ≤5 lines
- BAIL: one-line guards
- KISS: one func one job
- ZIP: max logic/screen, min whitespace
- HINT: names act as types
- Indent 2, width ≤90, `local` all standalone funcs
- Comment: blank line, one-line desc, then func

## Casing
- `SHOUT` = class (`NUM`, `DATA`)
- `Pascal` = ctor (`Num()`, `Data()`)
- `camel` = instance (`num`, `data`)

## Names
- `i`=self (never int) | `n`=int/count/idx | `s`/`v`=str/scalar | `fn`/`ok`=cb/bool
- `num`/`sym`/`data`/`node`/`col`/`cut` = instances
- `at`=idx | `err`=residual/delta | `lo`/`hi`=bounds | `mu`/`sd`=mean/stdev
- plural (`ss`,`vs`,`cols`,`rows`,`xs`=features,`ys`=goals) = list

## Density
```lua
-- GAP: 4 spaces args→locals, no space between locals
function mink(vs,     err,n)
-- Lonely End: join if possible
function Tree(score) return new(TREE, {score=score}) end
-- pack with ; and and/or
if v~="?" then i:add(v,w or 1) end; return v
```

## OO
Group by lifecycle, not class. Stack same-name methods (polymorphism).
1. Struct (ctor) 2. Update (`add`,`sub`) 3. Query (`mid`,`spread`)
Tag: `-- ## update ---`
