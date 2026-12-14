# User Reference

The docstring of `panelrev` (`?panelrev` in the REPL) describes its arguments and result; this section summarizes them.

## Reversal and Estimation: `panelrev`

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
