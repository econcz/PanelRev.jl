# PanelRev.jl — Reverse the Order of Values of Time Series and Panels

**PanelRev.jl** reverses the order of values of selected variables within every time series of a panel (a `DataFrame` in long format), either by replacing them or by creating new variables with a prefix, optionally within a subset of the observations. A model estimated on the reversed data turns forecasts into **backcasts**: its lags are leads of the original series. The package can estimate such a model in one call (e.g. with GLM.jl), add its predictions (the linear prediction, the residuals and the standard error of the prediction, as Stata's `predict`), and reverse the outputs back to the original time order.

Version 1.1.0 is the Julia implementation of [pypanelrev](https://github.com/econcz/pypanelrev) 1.1.0 and corresponds to the R package [rpanelrev](https://github.com/econcz/rpanelrev) 1.1.0 and to Stata's [`xtrevu`](https://github.com/econcz/stata-xtrevu) 1.2.0; it complements [PanelAuto.jl](https://github.com/econcz/PanelAuto.jl) (Stata: [`xtarimau`](https://github.com/econcz/stata-xtarimau) and [`xtetsu`](https://github.com/econcz/stata-xtetsu)), whose `reverse = true` estimates every series of a panel in reverse time order. Changes between versions are listed in [CHANGELOG.md](https://github.com/econcz/PanelRev.jl/blob/main/CHANGELOG.md).

## Installation

```julia
using Pkg
Pkg.add("PanelRev")
Pkg.add(["DataFrames", "DelimitedFiles", "GLM"])  # for the examples
```

The package requires Julia ≥ 1.10 and depends on DataFrames.jl, StatsAPI.jl and SpecialFunctions.jl. Any estimator called as `estimate(formula, data; kwargs...)` can be used, e.g. `GLM.lm`.

## Quick Start

Reverse investment within each of three firms in the Grunfeld data:

```julia
using PanelRev, DataFrames, DelimitedFiles

file = joinpath(pkgdir(PanelRev), "test", "data", "grunfeld3full.csv")
M, _ = readdlm(file, ','; header = true)
d = DataFrame(company = Int.(M[:, 1]), year = Int.(M[:, 2]), invest = Float64.(M[:, 3]))
r = panelrev(d, "invest", ["company", "year"])
first(r.data, 3)  # compare invest with rev_invest
```

See the [worked examples](examples.md), [user reference](reference.md) and [API](api.md).
