# PanelRev.jl — Reverse the Order of Values of Time Series and Panels

[![CI](https://github.com/econcz/PanelRev.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/econcz/PanelRev.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Coverage](https://codecov.io/gh/econcz/PanelRev.jl/branch/main/graph/badge.svg)](https://codecov.io/gh/econcz/PanelRev.jl)
[![Docs](https://img.shields.io/badge/docs-dev-blue.svg)](https://econcz.github.io/PanelRev.jl/dev/)

**PanelRev.jl** reverses selected variables within each panel, keeping rows in their original time order. Fit a model to the reversed values to estimate observations before the start of the sample (backcasting).

## Installation

In Julia 1.10 or later:

```julia
using Pkg
Pkg.add("PanelRev")
Pkg.add(["DataFrames", "DelimitedFiles"])  # for the example
```

Alternatively, run `conda install -c ilyabolotov julia-panelrev`, start Julia from that environment and add the source to your project:

```julia
using Pkg
p = joinpath(ENV["CONDA_PREFIX"], "share", "julia", "panelrev")
Pkg.develop([PackageSpec(path = joinpath(p, x)) for x in ["PanelRev"]])
```

## Example

Reverse investment within each of three firms in the Grunfeld data:

```julia
using PanelRev, DataFrames, DelimitedFiles

file = joinpath(pkgdir(PanelRev), "test", "data", "grunfeld3full.csv")
M, _ = readdlm(file, ','; header = true)
d = DataFrame(company = Int.(M[:, 1]), year = Int.(M[:, 2]), invest = Float64.(M[:, 3]))
r = panelrev(d, "invest", ["company", "year"])
first(r.data, 3)  # compare invest with rev_invest
```

## Documentation

[Manual](https://econcz.github.io/PanelRev.jl/dev/) · [Examples](https://econcz.github.io/PanelRev.jl/dev/examples/) · [User reference](https://econcz.github.io/PanelRev.jl/dev/reference/) · [API](https://econcz.github.io/PanelRev.jl/dev/api/) · [Citation and license](https://econcz.github.io/PanelRev.jl/dev/citing/)

## Other Languages

PanelRev.jl is a port of the R package [rpanelrev](https://github.com/econcz/rpanelrev). The same procedure is available in Python ([pypanelrev](https://github.com/econcz/pypanelrev)) and Stata ([`xtrevu`](https://github.com/econcz/stata-xtrevu)).

## Citing

Bolotov, I. (2026). *PanelRev.jl: Reverse the Order of Values of Time Series and Multidimensional Panels*. Julia package. <https://github.com/econcz/PanelRev.jl>

Please also name the version you used (`pkgversion(PanelRev)`). The references to the methods are on the page [Citation and license](https://econcz.github.io/PanelRev.jl/dev/citing/).

## License

MIT © Ilya Bolotov. See [LICENSE](LICENSE).
