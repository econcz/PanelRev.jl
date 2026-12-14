################################################################################
# panelrev() of the R package rpanelrev (1.1.0) and Stata's xtrevu: reverse
# the order of values of time series and multidimensional panels, optionally
# estimate a model on the reversed data (forecasts become backcasts), add its
# predictions and reverse the outputs back to the original time order
################################################################################

const _LEAD_MESSAGE_SHOWN = Ref(false)

"""
    PanelRevResult

The result of [`panelrev`](@ref): `data` (the data with the reversed
variables and predictions), `model` (the estimated model or `nothing`) and
`info` (variables, output variables, dimensions, numbers of groups and
reversed observations, predictions and restored variables).
"""
struct PanelRevResult
    data::DataFrame
    model::Any
    info::Dict{Symbol, Any}
end

function Base.show(io::IO, x::PanelRevResult)
    i = x.info
    print(io, "panelrev: ", length(i[:vars]), " variable(s) reversed along '",
          i[:dimensions][end], "' in ", i[:groups], " group(s); ",
          i[:reversed], " of ", i[:observations], " observations reversed",
          "\n  variables:   ", join(i[:vars], ", "))
    i[:output_vars] != i[:vars] &&
        print(io, "\n  stored as:   ", join(i[:output_vars], ", "))
    isempty(i[:predictions]) ||
        print(io, "\n  predictions: ",
              join(["$k -> $v" for (k, v) in i[:predictions]], ", "))
    isempty(i[:restored]) ||
        print(io, "\n  restored to the original time order: ",
              join(i[:restored], ", "))
    print(io, "\n  model:       ",
          x.model === nothing ? "none" : string(nameof(typeof(x.model))))
end

# 'predict' as type => variable name pairs: types (named after the type) or
# pairs/a Dict type => name
function _parse_predict(predict)
    predict === nothing && return Pair{String, String}[]
    predict isa AbstractString && (predict = [predict])
    pairs = predict isa AbstractDict || eltype(predict) <: Pair ?
            [String(k) => String(v) for (k, v) in predict] :
            [String(p) => String(p) for p in predict]
    types = first.(pairs); names = last.(pairs)
    (isempty(pairs) || any(t -> !(t in ("xb", "residuals", "stdp")), types) ||
     !allunique(types)) &&
        throw(PanelRevError("'predict' must name each of \"xb\", " *
                            "\"residuals\" and \"stdp\" at most once."))
    (allunique(names) && all(!isempty, names)) ||
        throw(PanelRevError("'predict' must use distinct variable names."))
    pairs
end

function _reverse_values(x::AbstractVector, ordered_groups)
    y = copy(x)
    for rows in ordered_groups
        length(rows) > 1 && (y[rows] = x[reverse(rows)])
    end
    y
end

# the left-hand side of a formula (a StatsModels FormulaTerm: lhs.sym)
function _response(formula, data::DataFrame)
    lhs = hasproperty(formula, :lhs) ? formula.lhs : nothing
    (lhs !== nothing && hasproperty(lhs, :sym)) ||
        throw(PanelRevError("'predict = \"residuals\"' requires a two-sided " *
                            "formula."))
    y = data[!, lhs.sym]
    eltype(y) <: Union{Missing, Real} ||
        throw(PanelRevError("'predict = \"residuals\"' requires a numeric " *
                            "or logical response."))
    _tofloat(y)
end

# Float64 values, missing (R's NA) where the model gives no prediction
_tofloat(v) = Union{Missing, Float64}[ismissing(x) ? missing : Float64(x)
                                      for x in v]

# the quantile of Student's t distribution with df degrees of freedom
function _tquantile(p::Real, df::Real)
    x = beta_inc_inv(df / 2, 0.5, 2 * (1 - p))[1]
    sqrt(df * (1 / x - 1))
end

# xb and stdp on the scale of the linear predictor, or nothing when the
# model's predict() already gives it (methods in package extensions: GLM)
_linear_prediction(model, data, se::Bool) = nothing

function _predictions(model, data, formula, predictions, overwrite)
    existing = filter(v -> v in names(data), last.(predictions))
    (!overwrite && !isempty(existing)) &&
        throw(PanelRevError("The following prediction variables already " *
            "exist: " * join(existing, ", ") * ". Use 'overwrite = true' " *
            "or choose other names."))
    types = first.(predictions)
    lp = _linear_prediction(model, data, "stdp" in types)
    xb, se = lp !== nothing ? lp : try
        if "stdp" in types
            # the standard error of the prediction from the half-width of a
            # 95% confidence interval and its t quantile (e.g. GLM.jl)
            p  = StatsAPI.predict(model, data; interval = :confidence,
                                  level = 0.95)
            tq = _tquantile(0.975, StatsAPI.dof_residual(model))
            _tofloat(p.prediction), _tofloat(p.upper .- p.prediction) ./ tq
        else
            _tofloat(StatsAPI.predict(model, data)), nothing
        end
    catch e
        throw(PanelRevError("'predict' failed: " * sprint(showerror, e)))
    end
    length(xb) == nrow(data) ||
        throw(PanelRevError("'predict' did not return one prediction per row."))
    data = copy(data)
    for (t, name) in predictions
        data[!, name] = t == "xb" ? xb : t == "stdp" ? se :
                        _response(formula, data) .- xb
    end
    data
end

"""
    panelrev(data, vars, dimensions; replace = false, prefix = "rev_",
             preestimation = nothing, estimate = nothing, formula = nothing,
             postestimation = nothing, rows = nothing, predict = nothing,
             overwrite = false, restore = false, kwargs...)

Reverse the order of values of the variables `vars` within every panel of a
`DataFrame` in long format; the last of `dimensions` is the time dimension,
the others define the panels. With `replace = false` (default), the reversed
values are stored as new variables named `prefix * var`.

`rows` (a `Bool` vector or a function of the data returning one) restricts
the reversal to a subset of the observations (Stata's `if` and `in`).
`preestimation(data)` transforms the data; `estimate(formula, data;
kwargs...)` estimates a model on the reversed data (e.g. `GLM.lm` with a
`@formula`); `postestimation(data, model)` returns the data alone or
`(data = data, model = model)`. `predict` adds `"xb"`, `"residuals"` and `"stdp"` (types or
`type => name` pairs); `overwrite` allows them to replace existing variables
(Stata's `force`); `restore` reverses the outputs back to the original time
order.

# Examples

Example 4 of Stata's `xtrevu`, on the first three firms of the Grunfeld data
(`test/data/grunfeld.csv` of the repository):

```julia
using PanelRev, DataFrames, DelimitedFiles, GLM
M, _ = readdlm(joinpath(pkgdir(PanelRev), "test", "data", "grunfeld.csv"), ','; header = true)
d = DataFrame(company = Int.(M[:, 1]), year = Int.(M[:, 2]),
              invest = Float64.(M[:, 3]), mvalue = Float64.(M[:, 4]))
d = d[d.company .<= 3, :]

# xtrevu invest mvalue, prefix(rev_) xb(yhat) residuals(e) stdp(se) restore:
#   regress rev_invest rev_mvalue
r = panelrev(d, ["invest", "mvalue"], ["company", "year"]; estimate = lm,
             formula = @formula(rev_invest ~ rev_mvalue),
             predict = ["xb" => "yhat", "residuals" => "e", "stdp" => "se"],
             restore = true)
coef(r.model)                    # -65.2923, 0.1597
r.data[1, [:yhat, :e, :se]]      # 426.2011, -108.6011, 26.6778
```
"""
function panelrev(data::DataFrame, vars, dimensions; replace::Bool = false,
                  prefix::AbstractString = "rev_", preestimation = nothing,
                  estimate = nothing, formula = nothing,
                  postestimation = nothing, rows = nothing, predict = nothing,
                  overwrite::Bool = false, restore::Bool = false, kwargs...)
    nrow(data) == 0 &&
        throw(PanelRevError("'data' must contain at least one observation."))
    vars = vars isa Union{AbstractString, Symbol} ? [String(vars)] :
           String.(collect(vars))
    dimensions = dimensions isa Union{AbstractString, Symbol} ?
                 [String(dimensions)] : String.(collect(dimensions))
    (isempty(vars) || !allunique(vars)) &&
        throw(PanelRevError("'vars' must be unique variable names."))
    (isempty(dimensions) || !allunique(dimensions)) &&
        throw(PanelRevError("'dimensions' must be unique variable names."))
    miss = setdiff(vars, names(data))
    isempty(miss) || throw(PanelRevError("Variables not found in 'data': " *
                                         join(miss, ", ") * "."))
    miss = setdiff(dimensions, names(data))
    isempty(miss) ||
        throw(PanelRevError("Dimension variables not found in 'data': " *
                            join(miss, ", ") * "."))
    isempty(intersect(vars, dimensions)) ||
        throw(PanelRevError("Variables in 'vars' cannot also be dimension variables."))
    any(c -> any(ismissing, data[!, c]), dimensions) &&
        throw(PanelRevError("Missing values are not permitted in dimension variables."))
    nrow(unique(data[!, dimensions])) == nrow(data) ||
        throw(PanelRevError("Each combination of dimension variables " *
            "must identify a unique observation."))
    in_subset = rows === nothing ? trues(nrow(data)) :
                rows isa Function ? rows(data) : rows
    # as in R and Python, only logical values count (missing is false);
    # integer vectors such as [1, 0, 1] are rejected
    rows_ok = in_subset isa AbstractVector &&
              all(v -> ismissing(v) || v isa Bool, in_subset) &&
              length(in_subset) == nrow(data)
    rows_ok ||
        throw(PanelRevError("'rows' must be nothing, a Bool vector with one " *
                            "element per row of 'data', or a function returning one."))
    in_subset = Bool[coalesce(v, false) for v in in_subset]
    (!replace && isempty(prefix)) &&
        throw(PanelRevError("'prefix' must be a non-empty string when 'replace = false'."))
    (estimate === nothing && formula !== nothing) &&
        throw(PanelRevError("'formula' cannot be supplied when 'estimate' is nothing."))
    (estimate !== nothing && formula === nothing) &&
        throw(PanelRevError("'formula' must be supplied when 'estimate' is used."))
    predictions = _parse_predict(predict)
    (!isempty(predictions) && estimate === nothing) &&
        throw(PanelRevError("'predict' requires 'estimate'."))
    clash = [v for v in last.(predictions) if v in dimensions]
    isempty(clash) ||
        throw(PanelRevError("Prediction variables cannot be dimension variables: " *
                            join(clash, ", ") * "."))
    output_vars = replace ? vars : prefix .* vars
    allunique(output_vars) ||
        throw(PanelRevError("The prefix produces duplicated output variable names."))
    existing = intersect(output_vars, names(data))
    (!replace && !isempty(existing)) &&
        throw(PanelRevError("The following output variables already exist: " *
            join(existing, ", ") * ". Use 'replace = true' or choose another prefix."))
    # the rows of every group in time order, within 'rows'
    tdim, gdims = dimensions[end], dimensions[1:end-1]
    idx = collect(1:nrow(data))
    groups = if isempty(gdims)
        [idx]
    else
        gdf = groupby(hcat(DataFrame(_row = idx), data[!, gdims]), gdims;
                      sort = true)
        [collect(g._row) for g in gdf]
    end
    times = data[!, tdim]
    ordered = [filter(r -> in_subset[r], g[sortperm(times[g])]) for g in groups]
    result = copy(data)
    for (v, o) in zip(vars, output_vars)
        result[!, o] = _reverse_values(data[!, v], ordered)
    end
    if preestimation !== nothing
        result = preestimation(result)
        result isa DataFrame ||
            throw(PanelRevError("'preestimation' must return a data frame."))
    end
    model = nothing
    if estimate !== nothing
        if !_LEAD_MESSAGE_SHOWN[]
            @info "panelrev: the data are reversed in time, so lags in the " *
                  "model are leads of the original series (and leads are lags)."
            _LEAD_MESSAGE_SHOWN[] = true
        end
        model = estimate(formula, result; kwargs...)
    end
    out_data, out_model = result, model
    if postestimation !== nothing
        r = postestimation(result, model)
        if r isa DataFrame
            out_data = r
        elseif r isa NamedTuple || r isa AbstractDict
            out_data = r isa NamedTuple ? r.data : r["data"]
            out_model = r isa NamedTuple ? r.model : r["model"]
            out_data isa DataFrame ||
                throw(PanelRevError("The 'data' component returned by " *
                                    "'postestimation' must be a data frame."))
        else
            throw(PanelRevError("'postestimation' must return a data frame " *
                                "or a named tuple with 'data' and 'model'."))
        end
    end
    isempty(predictions) ||
        (out_data = _predictions(out_model, out_data, formula, predictions,
                                 overwrite))
    restored = String[]
    if restore
        (nrow(out_data) == nrow(data) && all(in(names(out_data)), dimensions) &&
         isequal(out_data[!, dimensions], data[!, dimensions])) ||
            throw(PanelRevError("'restore = true' requires the returned data " *
                                "to keep the rows and the dimension variables of 'data'."))
        cand = unique(vcat(output_vars, last.(predictions),
                           setdiff(names(out_data), names(data))))
        restored = setdiff(cand, dimensions)
        out_data = copy(out_data)
        for c in restored
            out_data[!, c] = _reverse_values(out_data[!, c], ordered)
        end
    end
    info = Dict{Symbol, Any}(:vars => vars, :output_vars => output_vars,
        :dimensions => dimensions, :groups => length(groups),
        :reversed => sum(length, ordered), :observations => nrow(data),
        :predictions => predictions, :restored => restored)
    PanelRevResult(out_data, out_model, info)
end
