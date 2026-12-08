@testset "Gradient descent and conjugate gradient" begin
    sphere = Lab.objective(:sphere)
    fixed = Lab.GradientRun(sphere, [2., -3.], :gd; step=:fixed, rate=0.2)
    while Lab.advance!(fixed); end
    @test fixed.status == :converged
    @test fixed.history[end].value < 1e-14
    @test fixed.history[end].f_count == fixed.history[end].g_count == length(fixed.history)

    ellipsoid = Lab.objective(:ellipsoid; condition=35)
    descent = Lab.GradientRun(ellipsoid, [-3., 4.], :gd; step=:exact)
    for i in 1:4
        Lab.advance!(descent)
        @test descent.history[end].value < descent.history[end-1].value
        @test abs(dot(descent.history[i].direction, descent.history[i+1].direction)) <
            1e-10 * norm(descent.history[i].direction) * norm(descent.history[i+1].direction)
    end
    for o in (ellipsoid, Lab.objective(:least_squares, Lab.Regression([-2., 0., 1.], [1., 3., 2.])))
        cg = Lab.GradientRun(o, [-3., 4.], :cg)
        @test cg.method == :linear_cg
        while Lab.advance!(cg); end
        @test length(cg.history) == 3
        @test cg.history[end].model ≈ collect(first(o.minimizers)) atol=1e-10
        @test abs(dot(cg.history[1].direction, o.quadratic.H * cg.history[2].direction)) <
            1e-12 * norm(cg.history[1].direction) * norm(o.quadratic.H * cg.history[2].direction)
        @test cg.history[end].g_count == 1
    end
    rosen = Lab.objective(:rosenbrock)
    @test_throws ArgumentError Lab.GradientRun(rosen, [-1.2, 1.0], :gd; step=:exact)
    for (method, step, beta) in ((:gd, :armijo, :prplus), (:cg, :wolfe, :prplus), (:cg, :wolfe, :fr))
        run = Lab.GradientRun(rosen, [-1.2, 1.0], method; step=:armijo, beta)
        @test (run.method == :nonlinear_cg) == (method == :cg)
        for i in 1:8
            @test Lab.advance!(run)
            a, b = run.history[end-1:end]
            @test b.value <= a.value + 1e-4 * b.alpha * dot(a.gradient, b.used_direction)
            if step == :wolfe
                @test abs(dot(b.gradient, b.used_direction)) <= 0.4 * abs(dot(a.gradient, b.used_direction))
                @test b.g_count > a.g_count
            end
            @test b.f_count > a.f_count
        end
        @test run.history[end].f_count > length(run.history)
    end
    divergent = Lab.GradientRun(sphere, [1., 1.], :gd; step=:fixed, rate=10.0)
    while Lab.advance!(divergent); end
    @test divergent.status == :diverged
    @test Lab.GradientRun(sphere, [Inf, 0.], :gd).status == :numerical_failure
    @test Lab.GradientRun(sphere, [0., 0.], :gd; step=:exact).status == :converged
    limited = Lab.GradientRun(sphere, [1., 1.], :gd; step=:fixed, rate=1e308)
    @test !Lab.advance!(limited)
    @test limited.status == :numerical_failure

    search = Lab.SearchSettings(initial=10.0, attempts=1)
    failure = Lab.GradientRun(sphere, [1., 1.], :gd; step=:armijo, search)
    @test !Lab.advance!(failure)
    @test failure.status == :line_search_failure
    @test failure.f_count == 2 && failure.g_count == 1
    @test length(failure.history) == 1
end
