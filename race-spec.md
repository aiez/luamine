# spec: optimizer rig + race report

goal: most functionality, least LOC. code <= 65 chars wide.

run list of optimizers (ga sa ls), merge their improvement
traces into ONE table sorted by #evals. extra column = name
of optimizer that found each new global-best. separate
inference (search) from reporting (format).

## layers

1. inference -- steppers. every opt = factory -> stepper.
   step() yields (gen, rows, ref). gen=number for ga, ""
   for 1+1 family.
   - m.oneplus1 BECOMES a stepper: move `while h<budget`
     body into the returned closure. internal s,e +
     acceptance + restart stay in closure (that is search).
     yields ("", candidates, nil) per step. no longer
     counts lob itself.
   - m.sa, m.ls unchanged (~3 lines): supply mutate+accept
     to oneplus1.
   - m.ga already a stepper.

2. bookkeeping -- m.track(name, step, better).
   folds ANY stepper -> lob of records
   {who=name, eval, gen, row}. counts evals (h++ per row).
   record when row betters opt's own bob. prints "." per
   step via l.say. returns bob, lob.

3. rig -- m.race(data, opts, better).
   opts = {name=stepper, ...}. run each via track. pool all
   records, compute disty per record (snap to nearest real
   row), sort by eval, sweep keeping only records that beat
   global-best disty. return merged lob; each record carries
   who, eval, gen, disty, row.

4. report -- m.report(data, lob). PURE format. records
   already carry disty + snapped y-goals -> just tabulate.
   zero inference.

5. l.say(s) in lib.lua:
   `io.stderr:write(s); io.stderr:flush()`
   replaces inline stderr calls in track.

## output

```
stage   who  eval gen disty Lbs- Acc+ Mpg+
average  -    -    -   0.42  2800 15.5 23.5
better   ga   51   1   0.31  2100 16.0 30.0
better   sa   140  ""  0.28  1900 17.2 32.0
better   ga   255  5   0.19  1500 18.5 38.0
```
one row per global-best improvement. who=winning opt, gen
blank when N/A.

## eg

eg["--race"]: run ga+sa+ls on one data, print merged table,
assert disty improved (d[#d] < d[1]).

## note

race sweeps recorded improvement events (each opt's own
local-best events), not every eval -- an opt's lob holds
its bests by its own oracle, not by disty. honest
approximation.
