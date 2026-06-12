package = "lull"
version = "0.1-1"
source = {
  -- gist git url; tiny.cc/lull redirects to the gist page
  url = "git+https://gist.github.com/timm/d2f6e74750271fc68a215d1967d34c29.git"
}
description = {
  summary = "LULL = Lots of Useful Learners (in Lua)",
  detailed = [[
Three small files, no dependencies beyond Lua 5.3+: generic
helpers (lib), AI primitives (Num, Sym, distance, trees, Bayes),
and apps (clustering, classification, active learning, GA/DE/SA/LS
optimizers, synthetic data, anomaly detection). Includes tut.md,
a ten-lecture REPL tutorial. Run `lua lapps.lua --all` to test.]],
  homepage = "http://tiny.cc/lull",
  license = "MIT",
  labels = { "ai", "machine-learning", "optimization", "teaching" },
  maintainer = "Tim Menzies <timm@ieee.org>"
}
dependencies = {
  "lua >= 5.3"
}
build = {
  type = "builtin",
  modules = {
    lib   = "lib.lua",
    lull  = "lull.lua",
    lapps = "lapps.lua"
  },
  -- ship the tutorial (tut.md only; tut.html is a build artifact)
  install = {
    conf = { "tut.md" }
  }
}
