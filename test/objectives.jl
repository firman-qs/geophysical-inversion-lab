@testset "Regression and residual geometry" begin
    data = Lab.regression_data(12, 31)
    quiet = Lab.observations(data, 0.0)
    @test Lab.observations(data, 0.6) - quiet ≈ 2 .* (Lab.observations(data, 0.3) - quiet)
    @test Lab.regression_data(12, 31).noise == data.noise
    @test Lab.regression_data(12, 32).noise != data.noise

    x = [-2.0, -1.0, 0.0, 2.0]
    y = [-1.0, 2.0, 4.0, 2.0]
    obs = Lab.Regression(x, y)
    model = [0.8, 1.5]
    residuals = y - (model[1] .+ model[2] .* x)
    areas = map(eachindex(x)) do i
        polygon = Lab.residual_square(x[i], y[i] - residuals[i], y[i])
        @test norm(collect(polygon[1]) - collect(polygon[2])) ≈ abs(residuals[i])
        @test norm(collect(polygon[2]) - collect(polygon[3])) ≈ abs(residuals[i])
        @test polygon[1][1] == polygon[2][1] == x[i]
        abs(sum(polygon[j][1] * polygon[mod1(j+1, 4)][2] -
            polygon[mod1(j+1, 4)][1] * polygon[j][2] for j in 1:4)) / 2
    end
    objective = Lab.objective(:least_squares, obs)
    @test areas ≈ residuals .^ 2
    @test sum(areas) ≈ Lab.sse(obs, model) ≈ objective.value(model)
    @test Lab.direct_solution(obs) ≈ hcat(ones(4), x) \ y
    @test norm(objective.gradient(Lab.direct_solution(obs))) < 1e-12
    @test Lab.GradientRun(objective, model, :gd).history[1].value ≈ sum(areas)
    run = Lab.DERun(objective, hcat(model, [0., 0.], [-1., 1.], [2., 0.]), :rand, 1)
    @test run.history[1].values[1] ≈ sum(areas)

    rankdef = Lab.Regression(fill(2.0, 3), [1.0, 3.0, 5.0])
    @test Lab.sse(rankdef, Lab.direct_solution(rankdef)) ≈ 8.0
    flat = Lab.objective(:least_squares, rankdef)
    @test isnothing(flat.quadratic)
    @test Lab.nearest_minimum(flat, [1., 1.]) ≈ 0 atol=1e-14
    @test Lab.nearest_minimum(flat, [2., 1.]) ≈ 1 / sqrt(5)
    @test_throws ArgumentError Lab.Regression([1.0], [5.0])
end

@testset "Analytics against finite differences" begin
    regression = Lab.Regression([-2., 0., 2.], [-1., 1., 4.])
    h = 1e-5
    for key in Lab.OBJECTIVE_KEYS
        o = Lab.objective(key, regression)
        for m in ([0.23, -0.72], [1.4, 0.2])
            e = ([h, 0.], [0., h])
            g = [(o.value(m + d) - o.value(m - d)) / (2h) for d in e]
            H = hcat([(o.gradient(m + d) - o.gradient(m - d)) / (2h) for d in e]...)
            @test o.gradient(m) ≈ g rtol=1e-6
            @test o.hessian(m) ≈ H rtol=1e-6
        end
        for optimum in o.minimizers
            @test o.value(collect(optimum)) ≈ o.minimum atol=1e-9
            @test norm(o.gradient(collect(optimum))) < 1e-5
        end
        if !isnothing(o.quadratic)
            @test isposdef(Symmetric(o.quadratic.H))
            @test o.quadratic.H ≈ o.hessian([1.0, 2.0])
            @test o.gradient([1.0, 2.0]) ≈ o.quadratic.H * [1.0, 2.0] - o.quadratic.q
        end
    end
    @test length(Lab.objective(:himmelblau).minimizers) == 4
    @test Lab.nearest_minimum(Lab.objective(:himmelblau), [-3.779310, -3.283186]) < 1e-6
    @test Lab.objective(:ellipsoid; condition=100).hessian([0., 0.]) |> cond ≈ 100
end
