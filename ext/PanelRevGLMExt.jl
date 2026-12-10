# the linear predictor and its standard error of a GLM.jl model (R's
# predict.glm default and se.fit = TRUE, Stata's xb and stdp): GLM.jl's own
# predict() returns the mean response and intervals on that scale

module PanelRevGLMExt

using PanelRev, GLM
using GLM: StatsModels
using GLM.StatsModels: Tables, TableRegressionModel, modelcols, termvars
using PanelRev.DataFrames: disallowmissing

function PanelRev._linear_prediction(m::TableRegressionModel{<:GLM.AbstractGLM},
                                     data, se::Bool)
    # the rows with all predictors present (all rows for an intercept)
    rhs  = m.mf.f.rhs
    vars = unique(Symbol.(termvars(rhs)))
    n    = size(data, 1)
    ok   = [all(v -> !ismissing(data[i, v]), vars) for i in 1:n]
    sub  = data[ok, isempty(vars) ? [1] : vars]
    X    = modelcols(rhs, Tables.columntable(disallowmissing(sub;
                                                            error = false)))
    X    = reshape(X, size(X, 1), :)
    nonmissings = ok
    xb = Vector{Union{Missing, Float64}}(missing, n)
    xb[nonmissings] = X * GLM.coef(m)
    s  = nothing
    if se
        s = Vector{Union{Missing, Float64}}(missing, n)
        s[nonmissings] = sqrt.(vec(sum((X * GLM.vcov(m)) .* X; dims = 2)))
    end
    xb, s
end

end
