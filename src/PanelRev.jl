"""
    PanelRev

Reverse the order of values of time series and multidimensional panels,
either by replacing the original values or by creating new variables with
prefixed names, within a subset of the observations; optionally estimate a
model on the reversed data (forecasts become backcasts), add its predictions
and reverse the outputs back to the original time order.

The Julia implementation of pypanelrev 1.1.0, corresponding to the R package
rpanelrev 1.1.0 and Stata's xtrevu; see [`panelrev`](@ref).
"""
module PanelRev

using DataFrames
import StatsAPI
import SpecialFunctions: beta_inc_inv

export PanelRevError, PanelRevResult, panelrev, as_dict

include("errors.jl")
include("reverse.jl")

end # module PanelRev
