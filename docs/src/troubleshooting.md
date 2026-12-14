# Warnings and Troubleshooting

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


## Limitations

- `stdp` requires a model whose `predict` supports `interval = :confidence` and `dof_residual` (e.g. GLM.jl's linear models); other estimators provide `xb` and `residuals` only.
- The residuals need a two-sided StatsModels formula with a column on the left-hand side.
- Unlike R, the dimensions are not read from a panel type and must be given.
