@testset "Differential Evolution invariants and replay" begin
    for seed in (1, 12), key in (:sphere, :rosenbrock, :himmelblau, :rastrigin)
        o = Lab.objective(key)
        parent = Lab.initial_population(o.bounds, 28, seed)
        runs = [Lab.DERun(o, parent, s, seed; generations=100) for s in Lab.DE_STRATEGIES]
        @test all(r -> r.history[1].population == parent, runs)
        @test all(r -> r.history[1].evaluations == 28, runs)
        for run in runs
            repeated = Lab.DERun(o, parent, run.strategy, seed; generations=100)
            while Lab.advance!(run)
                previous, current = run.history[end-1:end]
                @test current.evaluations == 28 * (current.generation + 1)
                @test all(current.values .<= previous.values)
                @test minimum(current.values) <= minimum(previous.values)
                @test Lab.advance!(repeated)
                if current.generation == 1
                    i = 1
                    trace = Lab.inspect_trial(current, i)
                    @test length(unique(trace.donors)) == length(trace.donors)
                    @test i ∉ trace.donors
                    if run.strategy != :rand
                        @test previous.best ∉ trace.donors
                    end
                    donors = [previous.population[:, j] for j in trace.donors]
                    target = previous.population[:, i]
                    best = previous.population[:, previous.best]
                    expected = if run.strategy == :rand
                        donors[1] + 0.8 * (donors[2] - donors[3])
                    elseif run.strategy == :best
                        best + 0.8 * (donors[1] - donors[2])
                    else
                        target + 0.8 * (best - target) + 0.8 * (donors[1] - donors[2])
                    end
                    @test collect(trace.raw) ≈ expected
                    @test trace.mask[trace.forced]
                    @test any(trace.mask)
                    @test trace.trial_value ≈ o.value(collect(trace.trial))
                    @test trace.accepted == (trace.trial_value <= previous.values[i])
                    @test all(o.bounds[d][1] <= trace.trial[d] <= o.bounds[d][2] for d in 1:2)
                end
                @test current.population == repeated.history[end].population
            end
            @test run.history[end].generation == 100
            # Multimodal runs must make substantial progress, even when the finite
            # evaluation budget stops them before they refine the global basin.
            best_initial = minimum(first(run.history).values)
            best_final = minimum(last(run.history).values)
            @test best_final < (key == :rastrigin ? 0.01 * best_initial : 1e-7)
            @test Lab.diversity(run.history[end], o.bounds; normalized=true) >= 0
        end
    end
    @test Lab.reflect(3.5, 0.0, 1.0) ≈ 0.5
    @test Lab.reflect(-0.25, 0.0, 1.0) ≈ 0.25
    o = Lab.objective(:sphere)
    @test_throws ArgumentError Lab.initial_population(o.bounds, 3, 1)
    parent = Lab.initial_population(o.bounds, 4, 42)
    run = Lab.DERun(o, parent, :rand, 42; evaluations=9, CR=0.0)
    @test Lab.advance!(run)
    @test count(Lab.inspect_trial(run.history[end], 1).mask) == 1
    @test !Lab.advance!(run)
    @test run.history[end].evaluations == 8
    @test run.status == :max_evaluations
end
