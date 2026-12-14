# How PanelRev Works

## In Plain Terms

Time-series models look forward: an ARIMA or exponential smoothing model forecasts the values after the last observation. Many questions look backward instead: what were the values *before* the first observation (backcasting, e.g. to extend a short series of a new country or product to the past), or how does a series depend on its *future* values (leads). Reversing the order of the values within every series answers both with the usual tools: a model fitted to the reversed series forecasts the past, and its lags are leads of the original series.

PanelRev.jl reverses the values of selected variables within every panel of a data set in long format, keeps the original variables (new variables with a prefix) or replaces them, and can restrict the reversal to a subset of the observations. It can then estimate a model on the reversed data in the same call, add its predictions as new variables and reverse these outputs back to the original time order, so that backcasts appear next to the observations they precede.

## Notation

| Symbol | Meaning | In the package |
|---|---|---|
| i | a panel: one combination of the grouping dimensions | all `dimensions` but the last |
| t = 1, …, T_i | time, ordered within panel i | the last of `dimensions` |
| S_i | the observations of panel i selected by the subset (all by default) | `rows` |
| x_{i,t} | a variable to reverse | `vars` |
| x̃_{i,t} | the reversed variable: x̃_{i,t} = x_{i, τ(t)}, where τ reverses the order of S_i | `prefix * var`, or `var` with `replace = true` |
| ŷ, e, s | linear prediction, residual and standard error of the prediction of the model | `predict = ["xb" => …, "residuals" => …, "stdp" => …]` |

## The Algorithm

1. **Panels and time order.** The last of the dimensions is the time dimension, the others define the panels; every combination must identify one observation, and the dimensions must not be missing. Within every panel, the observations are ordered by time and restricted to the subset S_i.
2. **Reversal.** Within S_i, the k-th observation receives the value of the k-th observation from the end: for T observations, x̃_t = x_{T+1−t}. Observations outside S_i and panels with one selected observation keep their values. Reversing twice returns the original values.
3. **Storage.** The reversed values are stored as new variables named prefix + variable (prefix `rev_` by default; an error if they exist) or replace the variables.
4. **Pre-estimation.** A user function may transform the reversed data (e.g. create lags, which are leads of the original series).
5. **Estimation.** A model is estimated on the reversed data with a formula (R `lm()`, statsmodels `ols`, GLM.jl `lm`, or any Stata estimation command after the colon). A message reminds once per session that lags are leads of the original series.
6. **Post-estimation.** A user function may add variables or replace the model.
7. **Predictions.** The linear prediction ŷ = x′β̂ (*xb*), the residual e = y − ŷ (*residuals*, for a numeric or logical response, in R and Python also a factor or categorical one: 0 for the first level, 1 otherwise) and the standard error of the linear prediction s = √(x′ V̂ x) (*stdp*) are added, as Stata's `predict` does.
8. **Restore.** Optionally, the reversed variables, the predictions and every variable added by the pre- and post-estimation are reversed back within the same panels and subset. A model of the reversed series then gives fitted values and backcasts in the original time order.

## Backcasting

A forecast h periods after the end of the reversed series is a backcast h periods before the start of the original one. Two routes give it:

- **PanelRev.jl**: reverse, estimate, predict and restore in one call; the backcasts of the periods before the sample need rows for these periods (e.g. appended missing values).
- **panelauto (`reverse = TRUE` in R, `reverse=True` in Python, `reverse = true` in Julia, option `reverse` of Stata's `xtarimau` and `xtetsu`)**: every series of a panel is estimated in reverse time order and `panelauto_forecast()` (Stata: `r(forecasts)`) returns the backcasts directly, with step 1 the period before the first observation.
