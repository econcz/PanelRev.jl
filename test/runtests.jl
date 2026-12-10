using PanelRev
using DataFrames
using DelimitedFiles
using GLM
using Test

# reference results of R 4.5.3 with rpanelrev 1.1.0 on three firms of the
# Grunfeld data

const DATA = joinpath(@__DIR__, "data")
function readcsv(f)
    M, h = readdlm(joinpath(DATA, f), ','; header = true)
    DataFrame([String(strip(h[j], '"')) => M[:, j] for j in 1:size(M, 2)])
end
const D = let d = readcsv("grunfeld3full.csv")
    d.company = Int.(d.company); d.year = Int.(d.year)
    for c in (:invest, :mvalue, :kstock); d[!, c] = Float64.(d[!, c]); end
    d
end

@testset "PanelRev.jl" begin

@testset "reversal within rows as R" begin
    r   = panelrev(D, "invest", ["company", "year"]; rows = d -> d.year .>= 1940)
    ref = readcsv("ref_rows.csv")
    @test r.data.rev_invest ≈ Float64.(ref.rev_invest)
    @test r.info[:reversed] == 45
end

@testset "estimation, predictions and restore as R" begin
    r = panelrev(D, ["invest", "mvalue"], ["company", "year"];
                 estimate = lm, formula = @formula(rev_invest ~ rev_mvalue),
                 predict = ["xb" => "yhat", "residuals" => "e", "stdp" => "se"],
                 restore = true)
    ref = readcsv("ref_restore.csv")
    @test coef(r.model) ≈ [-65.2923106, 0.1596535] rtol = 1e-6
    for c in ("rev_invest", "rev_mvalue", "yhat", "e", "se")
        @test r.data[!, c] ≈ Float64.(ref[!, c]) rtol = 1e-6
    end
    @test r.info[:restored] == ["rev_invest", "rev_mvalue", "yhat", "e", "se"]
end

@testset "backcasts with missing predictors as R" begin
    d0 = D[D.year .== 1935, [:company, :year, :invest]]
    d0.year .= 1934
    d1 = vcat(d0, D[!, [:company, :year, :invest]])
    d1.invest = Vector{Union{Missing, Float64}}(d1.invest)
    d1.invest[1:3] .= missing
    sort!(d1, [:company, :year])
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
    @test coef(r.model) ≈ [42.450103, 0.817221] rtol = 1e-6
    @test r.data.backcast[d1.year .== 1934] ≈
          [301.999464, 213.984758, 69.500113] rtol = 1e-6
end

@testset "replace twice is the identity; input checks" begin
    once  = panelrev(D, "invest", ["company", "year"]; replace = true).data
    twice = panelrev(once, "invest", ["company", "year"]; replace = true).data
    @test twice.invest == D.invest
    @test_throws PanelRevError panelrev(D, "nope", ["company", "year"])
    @test_throws PanelRevError panelrev(D, "invest", ["company", "year"];
                                        formula = @formula(y ~ x))
    @test_throws PanelRevError panelrev(D, "invest", ["company", "year"];
                                        predict = ["xb"])
    d2 = copy(D); d2.rev_invest = zeros(nrow(D))
    @test_throws PanelRevError panelrev(d2, "invest", ["company", "year"])
    # rows: logical values only (missing counts as false), as R and Python
    n = nrow(D)
    for bad in (repeat([1, 0], n ÷ 2), repeat([2, 0], n ÷ 2), fill(1.0, n),
                fill("a", n), trues(n - 1))
        @test_throws PanelRevError panelrev(D, "invest", ["company", "year"];
                                            rows = bad)
    end
    rm = Vector{Union{Bool, Missing}}(fill(true, n)); rm[2] = missing
    r  = panelrev(D, "invest", ["company", "year"]; rows = rm)
    @test r.data.rev_invest[2] == D.invest[2]
end

@testset "GLM xb on the link scale as R" begin
    # R: predict(glm(..., binomial)) is the linear predictor, here log(1/3)
    d = DataFrame(id = 1, t = 1:8, y = [0, 1, 0, 0, 0, 1, 0, 0])
    r = panelrev(d, "y", ["id", "t"];
                 estimate = (f, x) -> glm(f, x, Binomial()),
                 formula  = @formula(rev_y ~ 1),
                 predict  = Dict("xb" => "xb", "residuals" => "e",
                                 "stdp" => "se"))
    @test all(isapprox.(r.data.xb, log(1 / 3); rtol = 1e-7))
    @test all(isapprox.(r.data.se, sqrt(1 / (8 * 0.25 * 0.75)); rtol = 1e-5))
    @test all(isapprox.(r.data.e, r.data.rev_y .- log(1 / 3); rtol = 1e-7))
end

@testset "prediction variables cannot be dimension variables" begin
    d = DataFrame(id = repeat(1:2, inner = 4), t = repeat(1:4, 2),
                  y = [1.0, 3, 2, 5, 4, 6, 8, 7])
    @test_throws PanelRevError panelrev(d, "y", ["id", "t"]; estimate = lm,
                                        formula = @formula(rev_y ~ 1),
                                        predict = ["xb" => "t"], overwrite = true)
end

end
