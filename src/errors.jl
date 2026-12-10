"""
    PanelRevError(message = "An error occurred in PanelRev"; code = nothing)

Exception type of PanelRev errors (pypanelrev: `PanelRevError`).

Represents failures of the reversal of time series and panels and of the
optional estimation. `code` is an optional error code or identifier for
downstream handling.

# Examples
```julia
throw(PanelRevError("the prefix produces duplicated names"; code = 198))
```
"""
struct PanelRevError <: Exception
    message::String
    code::Union{Nothing, Int, String}
end
PanelRevError(message::AbstractString = "An error occurred in PanelRev";
               code = nothing) = PanelRevError(String(message), code)

function Base.showerror(io::IO, e::PanelRevError)
    print(io, "PanelRevError: ", e.message)
    e.code === nothing || print(io, " [Code: ", e.code, "]")
end

"""
    as_dict(e::PanelRevError)

Return the error as a dictionary with the keys `"error"` and `"code"`.
"""
as_dict(e::PanelRevError) = Dict{String, Any}("error" => e.message,
                                               "code"  => e.code)
