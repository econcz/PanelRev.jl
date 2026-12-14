# Examples

Run the examples in order after the [installation steps](index.md). The CSV paths use the installed package directory, so the working directory does not matter.

The examples use three firms of the Grunfeld investment data in `test/data/grunfeld3full.csv` (all ten firms are in `test/data/grunfeld.csv`, Stata's `webuse grunfeld`). Examples 3 and 6 reproduce Examples 4 and 5 of the help file of Stata's [`xtrevu`](https://github.com/econcz/stata-xtrevu) (the same coefficients, predictions and backcasts); Examples 1, 2 and 4 correspond to its Example 1 (`prefix()`, `if` and `in`, `replace`), and Example 5 to its Example 3 (pre- and post-estimation).

## 1. Quick Example

```julia
using PanelRev, DataFrames, DelimitedFiles

M, h = readdlm(joinpath(pkgdir(PanelRev), "test", "data", "grunfeld3full.csv"), ','; header = true)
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

## 2. A Subset of the Observations: `rows`

```julia
panelrev(d, "invest", ["company", "year"]; rows = x -> x.year .>= 1940)
```

```text
panelrev: 1 variable(s) reversed along 'year' in 3 group(s); 45 of 60 observations reversed
```

`rows` is a `Bool` vector or a function of the data returning one (Stata's `if` and `in`).

## 3. Estimation, Predictions and Restore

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

## 4. Replacing the Variables: `replace = true`

```julia
once  = panelrev(d, "invest", ["company", "year"]; replace = true).data
twice = panelrev(once, "invest", ["company", "year"]; replace = true).data
twice.invest == d.invest      # true: reversing twice is the identity
```

## 5. Pre- and Post-Estimation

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

## 6. Backcasting a Period Before the Sample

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
