# Correspondence with R, Python, Julia and Stata

| Feature | R (rpanelrev 1.1.0) | Python (pypanelrev 1.1.0) | Julia (PanelRev.jl 1.1.0) | Stata (xtrevu 1.2.0) |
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

## What's New in 1.1.0

The first release, the Julia implementation of pypanelrev 1.1.0 (`panelrev()` of the R package rpanelrev 1.1.0 and Stata's `xtrevu`). See [CHANGELOG.md](https://github.com/econcz/PanelRev.jl/blob/main/CHANGELOG.md).
