# PanelRev.jl — Reverse the Order of Values of Time Series and Panels

**PanelRev.jl** reverses the order of values of selected variables within every time series of a panel (a `DataFrame` in long format), either by replacing them or by creating new variables with a prefix, optionally within a subset of the observations. A model estimated on the reversed data turns forecasts into **backcasts**: its lags are leads of the original series. The package can estimate such a model in one call (e.g. with GLM.jl), add its predictions (the linear prediction, the residuals and the standard error of the prediction, as Stata's `predict`), and reverse the outputs back to the original time order.

Version 1.0.0 is the Julia implementation of [pypanelrev](https://github.com/econcz/pypanelrev) 1.0.0 and corresponds to the R package [rpanelrev](https://github.com/econcz/rpanelrev) 1.1.0 and to Stata's [`xtrevu`](https://github.com/econcz/stata-xtrevu) 1.2.0; it complements [PanelAuto.jl](https://github.com/econcz/PanelAuto.jl) (Stata: [`xtarimau`](https://github.com/econcz/stata-xtarimau) and [`xtetsu`](https://github.com/econcz/stata-xtetsu)), whose `reverse = true` estimates every series of a panel in reverse time order. Changes between versions are listed in [CHANGELOG.md](https://github.com/econcz/PanelRev.jl/blob/main/CHANGELOG.md).

## Contents

- [Installation](#installation)
- [How PanelRev Works](#how-panelrev-works): [In Plain Terms](#in-plain-terms), [Notation](#notation), [The Algorithm](#the-algorithm), [Backcasting](#backcasting)
- [Examples](#examples):
  [1. Quick Example](#1-quick-example),
  [2. A Subset of the Observations](#2-a-subset-of-the-observations-rows),
  [3. Estimation, Predictions and Restore](#3-estimation-predictions-and-restore),
  [4. Replacing the Variables](#4-replacing-the-variables-replace--true),
  [5. Pre- and Post-Estimation](#5-pre--and-post-estimation),
  [6. Backcasting](#6-backcasting-a-period-before-the-sample)
- [User Reference](#user-reference)
- [Warnings and Troubleshooting](#warnings-and-troubleshooting)
- [Correspondence with R, Python, Julia and Stata](#correspondence-with-r-python-julia-and-stata)
- [Limitations](#limitations)
- [What's New in 1.0.0](#whats-new-in-100)
- [Citing](#citing) · [Acknowledgements](#acknowledgements) · [License](#license)

## Installation

```julia
using Pkg
Pkg.add(url = "https://github.com/econcz/PanelRev.jl")
```

The package requires Julia ≥ 1.10 and depends on DataFrames.jl, StatsAPI.jl and SpecialFunctions.jl. Any estimator called as `estimate(formula, data; kwargs...)` can be used, e.g. `GLM.lm`.

## How PanelRev Works

### In Plain Terms

Time-series models look forward: an ARIMA or exponential smoothing model forecasts the values after the last observation. Many questions look backward instead: what were the values *before* the first observation (backcasting, e.g. to extend a short series of a new country or product to the past), or how does a series depend on its *future* values (leads). Reversing the order of the values within every series answers both with the usual tools: a model fitted to the reversed series forecasts the past, and its lags are leads of the original series.

PanelRev.jl reverses the values of selected variables within every panel of a data set in long format, keeps the original variables (new variables with a prefix) or replaces them, and can restrict the reversal to a subset of the observations. It can then estimate a model on the reversed data in the same call, add its predictions as new variables and reverse these outputs back to the original time order, so that backcasts appear next to the observations they precede.

### Notation

| Symbol | Meaning | In the package |
|---|---|---|
| i | a panel: one combination of the grouping dimensions | all `dimensions` but the last |
| t = 1, …, T_i | time, ordered within panel i | the last of `dimensions` |
| S_i | the observations of panel i selected by the subset (all by default) | `rows` |
| x_{i,t} | a variable to reverse | `vars` |
| x̃_{i,t} | the reversed variable: x̃_{i,t} = x_{i, τ(t)}, where τ reverses the order of S_i | `prefix * var`, or `var` with `replace = true` |
| ŷ, e, s | linear prediction, residual and standard error of the prediction of the model | `predict = ["xb" => …, "residuals" => …, "stdp" => …]` |

### The Algorithm

1. **Panels and time order.** The last of the dimensions is the time dimension, the others define the panels; every combination must identify one observation, and the dimensions must not be missing. Within every panel, the observations are ordered by time and restricted to the subset S_i.
2. **Reversal.** Within S_i, the k-th observation receives the value of the k-th observation from the end: for T observations, x̃_t = x_{T+1−t}. Observations outside S_i and panels with one selected observation keep their values. Reversing twice returns the original values.
3. **Storage.** The reversed values are stored as new variables named prefix + variable (prefix `rev_` by default; an error if they exist) or replace the variables.
4. **Pre-estimation.** A user function may transform the reversed data (e.g. create lags, which are leads of the original series).
5. **Estimation.** A model is estimated on the reversed data with a formula (R `lm()`, statsmodels `ols`, GLM.jl `lm`, or any Stata estimation command after the colon). A message reminds once per session that lags are leads of the original series.
6. **Post-estimation.** A user function may add variables or replace the model.
7. **Predictions.** The linear prediction ŷ = x′β̂ (*xb*), the residual e = y − ŷ (*residuals*, for a numeric or logical response, in R and Python also a factor or categorical one: 0 for the first level, 1 otherwise) and the standard error of the linear prediction s = √(x′ V̂ x) (*stdp*) are added, as Stata's `predict` does.
8. **Restore.** Optionally, the reversed variables, the predictions and every variable added by the pre- and post-estimation are reversed back within the same panels and subset. A model of the reversed series then gives fitted values and backcasts in the original time order.

### Backcasting

A forecast h periods after the end of the reversed series is a backcast h periods before the start of the original one. Two routes give it:

- **PanelRev.jl**: reverse, estimate, predict and restore in one call; the backcasts of the periods before the sample need rows for these periods (e.g. appended missing values).
- **panelauto (`reverse = TRUE` in R, `reverse=True` in Python, `reverse = true` in Julia, option `reverse` of Stata's `xtarimau` and `xtetsu`)**: every series of a panel is estimated in reverse time order and `panelauto_forecast()` (Stata: `r(forecasts)`) returns the backcasts directly, with step 1 the period before the first observation.

## Examples

The examples use three firms of the Grunfeld investment data in `test/data/grunfeld3full.csv` (all ten firms are in `test/data/grunfeld.csv`, Stata's `webuse grunfeld`). Examples 3 and 6 reproduce Examples 4 and 5 of the help file of Stata's [`xtrevu`](https://github.com/econcz/stata-xtrevu) (the same coefficients, predictions and backcasts); Examples 1, 2 and 4 correspond to its Example 1 (`prefix()`, `if` and `in`, `replace`), and Example 5 to its Example 3 (pre- and post-estimation).

### 1. Quick Example

```julia
using PanelRev, DataFrames, DelimitedFiles

M, h = readdlm("test/data/grunfeld3full.csv", ','; header = true)
d = DataFrame(company = Int.(M[:, 1]), year = Int.(M[:, 2]),
              invest = Float64.(M[:, 3]), mvalue = Float64.(M[:, 4]))
r = panelrev(d, "invest", ["company", "year"])
r.data[19:21, [:company, :year, :invest, :rev_invest]]
```

```text
panelrev: 1 variable(s) reversed along 'year' in 3 group(s); 60 of 60 observations reversed
  variables:   invest
  stored as:   rev_invest
  model:       none

 Row │ company  year   invest   rev_invest
─────┼──────────────────────────────────────
   1 │       1   1953   1304.4      391.8
   2 │       1   1954   1486.7      317.6
   3 │       2   1935    209.9      459.3
```

### 2. A Subset of the Observations: `rows`

```julia
panelrev(d, "invest", ["company", "year"]; rows = x -> x.year .>= 1940)
```

```text
panelrev: 1 variable(s) reversed along 'year' in 3 group(s); 45 of 60 observations reversed
```

`rows` is a `Bool` vector or a function of the data returning one (Stata's `if` and `in`).

### 3. Estimation, Predictions and Restore

```julia
using GLM

r = panelrev(d, ["invest", "mvalue"], ["company", "year"];
             estimate = lm, formula = @formula(rev_invest ~ rev_mvalue),
             predict = ["xb" => "yhat", "residuals" => "e", "stdp" => "se"],
             restore = true)
coef(r.model)                 # [-65.2923106, 0.1596535]
first(r.data[!, [:yhat, :e, :se]], 3)
```

```text
 Row │ yhat     e          se
─────┼───────────────────────────
   1 │ 426.201  -108.601   26.6778
   2 │ 678.965  -287.165   46.8208
   3 │ 794.777  -384.177   59.7407
```

The same as `rpanelrev::panelrev(..., estimate = lm, predict = c(xb = "yhat", residuals = "e", stdp = "se"), restore = TRUE)` in R, `pr.panelrev(..., estimate=smf.ols, ...)` in Python and `xtrevu invest mvalue, prefix(rev_) xb(yhat) residuals(e) stdp(se) restore: regress rev_invest rev_mvalue` in Stata.

### 4. Replacing the Variables: `replace = true`

```julia
once  = panelrev(d, "invest", ["company", "year"]; replace = true).data
twice = panelrev(once, "invest", ["company", "year"]; replace = true).data
twice.invest == d.invest      # true: reversing twice is the identity
```

### 5. Pre- and Post-Estimation

```julia
r = panelrev(d, "invest", ["company", "year"];
             preestimation  = x -> transform(x, :rev_invest => ByRow(log) => :log_rev),
             postestimation = (x, m) -> transform(x, :year => ByRow(>(1950)) => :flag),
             restore = true)
r.info[:restored]
```

```text
3-element Vector{String}:
 "rev_invest"
 "log_rev"
 "flag"
```

`preestimation(data)` returns the transformed data; `postestimation(data, model)` returns the data alone or a named tuple `(data = …, model = …)`. With `restore = true`, the variables they add are reversed back as well.

### 6. Backcasting a Period Before the Sample

```julia
d1 = DataFrame(company = Int.(M[:, 1]), year = Int.(M[:, 2]),
               invest = Vector{Union{Missing, Float64}}(Float64.(M[:, 3])))
d0 = d1[d1.year .== 1935, :]; d0.year .= 1934; d0.invest .= missing
d1 = sort(vcat(d0, d1), [:company, :year])            # rows for 1934
function lag1(x)
    x = copy(x)
    x.lag_rev = Vector{Union{Missing, Float64}}(missing, nrow(x))
    for g in groupby(x, :company; sort = false)
        g.lag_rev[2:end] .= g.rev_invest[1:end-1]
    end
    x
end
r = panelrev(d1, "invest", ["company", "year"]; preestimation = lag1,
             estimate = lm, formula = @formula(rev_invest ~ lag_rev),
             predict = ["xb" => "backcast"], restore = true)
coef(r.model)
r.data[in.(r.data.year, Ref([1934, 1935])), [:company, :year, :invest, :backcast]]
```

```text
[42.450103, 0.817221]
 Row │ company  year   invest     backcast
─────┼─────────────────────────────────────
   1 │       1   1934  missing    301.999
   2 │       1   1935      317.6  362.637
   3 │       2   1934  missing    213.985
   4 │       2   1935      209.9  332.809
   5 │       3   1934  missing     69.5001
   6 │       3   1935       33.1   79.225
```

After the reversal, the empty 1934 rows are the last periods of the reversed series; the lag of the reversed series (a lead of the original one) predicts them, and `restore = true` moves the predictions back to 1934. Rows without a prediction (the first lag) get `missing`, as R gives `NA`. The same backcasts in R, Python and Stata.

## User Reference

The docstring of `panelrev` (`?panelrev` in the REPL) describes its arguments and result; this section summarizes them.

### Reversal and Estimation: `panelrev`

```julia
panelrev(data, vars, dimensions; replace = false, prefix = "rev_",
         preestimation = nothing, estimate = nothing, formula = nothing,
         postestimation = nothing, rows = nothing, predict = nothing,
         overwrite = false, restore = false, kwargs...) -> PanelRevResult
```

**Arguments:**
`data` : *DataFrame*<br>
the data in long format (at least one row).

`vars` : *String*, *Symbol* or a vector of them<br>
the variables to reverse (unique, not dimensions).

`dimensions` : *String*, *Symbol* or a vector of them<br>
the grouping dimensions followed by the time dimension; their combinations must be unique and not missing.

`replace` : *Bool*, default = *false*<br>
replace the variables instead of creating new ones.

`prefix` : *String*, default = *"rev_"*<br>
prefix of the new variables; they must not exist (with `replace = false`).

`preestimation` : *Function* or *nothing*<br>
a function of the data returning a `DataFrame`.

`estimate` : *Function* or *nothing*<br>
an estimator called as `estimate(formula, data; kwargs...)`, e.g. `GLM.lm`.

`formula` : *FormulaTerm* or *nothing*<br>
the formula of `estimate` (`@formula`); required with `estimate` and not allowed without it.

`postestimation` : *Function* or *nothing*<br>
a function `(data, model)` returning the data alone, `(data = ..., model = ...)` or a `Dict` with `"data"` and `"model"`.

`rows` : *AbstractVector{Bool}*, *Function* or *nothing*<br>
the observations to reverse: a `Bool` vector with one element per row (`missing` = `false`) or a function of the data returning one, e.g. `x -> x.year .>= 1940`.

`predict` : vector of types or `type => name` pairs, a `Dict`, or *nothing*<br>
predictions to add: `"xb"`, `"residuals"` and `"stdp"`, each at most once; requires `estimate`. `"stdp"` requires a model whose `predict` supports `interval = :confidence` (the 95% half-width divided by the t quantile with `dof_residual` degrees of freedom).

`overwrite` : *Bool*, default = *false*<br>
allow the predictions to replace existing variables (Stata's `force`).

`restore` : *Bool*, default = *false*<br>
reverse the reversed variables, the predictions and the variables added by pre- and post-estimation back to the original time order; requires the returned data to keep the rows and dimensions.

`kwargs...`<br>
further keyword arguments of `estimate`.

**Returns:**
*PanelRevResult* with the fields `data`, `model` (or `nothing`) and `info` (`:vars`, `:output_vars`, `:dimensions`, `:groups`, `:reversed`, `:observations`, `:predictions`, `:restored`). `show` prints a summary as R's `print.panelrev()`.

## Warnings and Troubleshooting

| Message | Cause and remedy |
|---|---|
| *panelrev: the data are reversed in time, so lags in the model are leads of the original series (and leads are lags).* | logged once per session when a model is estimated. |
| *Variables not found in 'data': …*, *Dimension variables not found in 'data': …* | misspelled names. |
| *Each combination of dimension variables must identify a unique observation.* | duplicate keys; add a dimension. |
| *The following output variables already exist: …* | use `replace = true` or another `prefix`. |
| *'formula' must be supplied when 'estimate' is used.*, *'predict' requires 'estimate'.* | incomplete estimation arguments. |
| *The following prediction variables already exist: …* | use `overwrite = true` or other names. |
| *'predict' failed: …* | the model does not support `predict` on the data (for `"stdp"`, `interval = :confidence`). |
| *'restore = true' requires the returned data to keep the rows and the dimension variables of 'data'.* | a pre- or post-estimation function dropped or reordered rows. |

## Correspondence with R, Python, Julia and Stata

| Feature | R (rpanelrev 1.1.0) | Python (pypanelrev 1.0.0) | Julia (PanelRev.jl 1.0.0) | Stata (xtrevu 1.2.0) |
|---|---|---|---|---|
| reverse within panels | `panelrev(data, vars, dimensions)` | `panelrev(data, vars, dimensions)` | `panelrev(data, vars, dimensions)` | `xtrevu varlist` (after `xtset`) |
| new variables / in place | `prefix`, `replace` | `prefix`, `replace` | `prefix`, `replace` | `prefix()`, `replace` |
| subset | `rows` (logical or expression) | `rows` (boolean or `DataFrame.eval()` string) | `rows` (`Bool` vector or function) | `if`, `in` |
| dimensions from the data | pdata.frame, tsibble, keyed data.table | named MultiIndex | — | `xtset` / `tsset` |
| pre-/post-estimation | functions | functions | functions | `preestimation()`, `postestimation()` |
| estimation | `estimate`, `formula`, `...` | `estimate`, `formula`, `**kwargs` | `estimate`, `formula`, `kwargs...` | `: stata_cmd` |
| predictions | `predict = c(xb =, residuals =, stdp =)` | `predict={"xb": …}` | `predict = ["xb" => …]` | `xb()`, `residuals()`, `stdp()`, `type()` |
| replace predictions | `overwrite` | `overwrite` | `overwrite` | `force` |
| restore | `restore` | `restore` | `restore` | `restore` |

On three firms of the Grunfeld data, the reversed variables, the coefficients of `rev_invest ~ rev_mvalue` (−65.2923106, 0.1596535), *xb*, the residuals and *stdp* (426.2011, −108.6011, 26.67777 in the first row) agree in all four languages to every printed digit; the test suites assert agreement with R to 10⁻⁶.

## Limitations

- `stdp` requires a model whose `predict` supports `interval = :confidence` and `dof_residual` (e.g. GLM.jl's linear models); other estimators provide `xb` and `residuals` only.
- The residuals need a two-sided StatsModels formula with a column on the left-hand side.
- Unlike R, the dimensions are not read from a panel type and must be given.

## What's New in 1.0.0

The first release, the Julia implementation of pypanelrev 1.0.0 (`panelrev()` of the R package rpanelrev 1.1.0 and Stata's `xtrevu`). See [CHANGELOG.md](https://github.com/econcz/PanelRev.jl/blob/main/CHANGELOG.md).

## Citing

Bolotov, I. (2026). *PanelRev.jl: Reverse the Order of Values of Time Series and Multidimensional Panels*. Julia package version 1.0.0. <https://github.com/econcz/PanelRev.jl>

## Acknowledgements

The port of rpanelrev — code, tests and documentation — was prepared with the assistance of Claude (Anthropic), an AI assistant.

## License

MIT © Ilya Bolotov. See [LICENSE](LICENSE).
