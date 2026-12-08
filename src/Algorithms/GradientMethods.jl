struct GradientFrame
    iteration::Int
    model::Vector{Float64}
    value::Float64
    gradient::Vector{Float64}
    direction::Vector{Float64}
    used_direction::Vector{Float64}
    alpha::Float64
    beta::Float64
    f_count::Int
    g_count::Int
end

mutable struct GradientRun{O <: Objective}
    objective::O
    method::Symbol
    step::Symbol
    beta::Symbol
    rate::Float64
    tolerance::Float64
    max_iterations::Int
    search::SearchSettings
    history::Vector{GradientFrame}
    status::Symbol
    f_count::Int
    g_count::Int
end

function GradientRun(o::Objective, initial, algorithm::Symbol; step=:armijo,
                     beta=:prplus, rate=o.recommended_rate, tolerance=1e-8,
                     iterations=400, search=SearchSettings())
    length(initial) == 2 || throw(ArgumentError("A two-parameter initial model is required."))
    algorithm in (:gd, :cg) || throw(ArgumentError("Unknown gradient algorithm."))
    beta in (:fr, :prplus) || throw(ArgumentError("Unknown nonlinear CG β rule."))
    step in (:fixed, :exact, :armijo) || throw(ArgumentError("Unknown gradient descent step rule."))
    algorithm == :gd && step == :exact && isnothing(o.quadratic) &&
        throw(ArgumentError("Analytical line search requires a positive-definite quadratic."))
    isfinite(rate) && rate > 0 && isfinite(tolerance) && tolerance > 0 && iterations >= 1 ||
        throw(ArgumentError("Use positive finite rate and tolerance and a positive iteration limit."))
    linear = algorithm == :cg && !isnothing(o.quadratic)
    method = algorithm == :gd ? :gd : linear ? :linear_cg : :nonlinear_cg
    m = collect(Float64, initial)
    if !all(isfinite, m)
        frame = GradientFrame(0, m, NaN, fill(NaN, 2), zeros(2), zeros(2), NaN, NaN, 0, 0)
        return GradientRun(o, method, step, beta, rate, tolerance, iterations, search,
                           [frame], :numerical_failure, 0, 0)
    end
    f = o.value(m)
    g = linear ? o.quadratic.H * m - o.quadratic.q : o.gradient(m)
    frame = GradientFrame(0, m, f, g, -g, zeros(2), NaN, NaN, 1, 1)
    status = if !isfinite(f) || !all(isfinite, g)
        :numerical_failure
    elseif norm(g) <= tolerance
        :converged
    else
        :ready
    end
    return GradientRun(o, method, step, beta, rate, tolerance, iterations, search, [frame], status, 1, 1)
end

function evaluate_value!(run::GradientRun, model)
    run.f_count += 1
    return run.objective.value(model)
end

function evaluate_gradient!(run::GradientRun, model)
    run.g_count += 1
    return run.objective.gradient(model)
end

function linear_cg_step!(run, frame)
    H = run.objective.quadratic.H
    p, residual = frame.direction, -frame.gradient
    Hp = H * p
    denominator = dot(p, Hp)
    numerator = dot(residual, residual)
    isfinite(denominator) && denominator > 0 && isfinite(numerator) && numerator > 0 || return nothing
    alpha = numerator / denominator
    m = frame.model + alpha * p
    updated_residual = residual - alpha * Hp
    beta = dot(updated_residual, updated_residual) / numerator
    return (model=m, value=evaluate_value!(run, m), gradient=-updated_residual,
            direction=updated_residual + beta * p, used_direction=p, alpha=alpha, beta=beta)
end

function descent_step!(run, frame)
    p = -frame.gradient
    if run.step == :armijo
        result = armijo_search(m -> evaluate_value!(run, m), frame.model, frame.value,
                               p, dot(frame.gradient, p), run.search)
        isnothing(result) && return nothing
        alpha, m, f = result.alpha, result.model, result.value
    else
        alpha = run.rate
        if run.step == :exact
            denominator = dot(p, run.objective.quadratic.H * p)
            isfinite(denominator) && denominator > 0 || return nothing
            alpha = dot(p, p) / denominator
        end
        m = frame.model + alpha * p
        all(isfinite, m) || return nothing
        f = evaluate_value!(run, m)
    end
    g = evaluate_gradient!(run, m)
    return (model=m, value=f, gradient=g, direction=-g, used_direction=p, alpha=alpha, beta=NaN)
end

function nonlinear_cg_step!(run, frame)
    g, p = frame.gradient, frame.direction
    downhill = -g
    dot(g, p) < 0 || (p = downhill)
    value(m) = evaluate_value!(run, m)
    gradient(m) = evaluate_gradient!(run, m)
    result = strong_wolfe(value, gradient, frame.model, frame.value, p, dot(g, p), run.search)
    if isnothing(result) && p != downhill
        p = downhill
        result = strong_wolfe(value, gradient, frame.model, frame.value, p, dot(g, p), run.search)
    end
    isnothing(result) && return nothing
    new_g = result.gradient
    denominator = dot(g, g)
    beta = if !isfinite(denominator) || denominator <= floatmin(Float64)
        0.
    elseif run.beta == :fr
        dot(new_g, new_g) / denominator
    else
        max(0., dot(new_g, new_g - g) / denominator)
    end
    direction = -new_g + beta * p
    if !all(isfinite, direction) || dot(new_g, direction) >= 0
        direction, beta = -new_g, 0.
    end
    return merge(result, (direction=direction, used_direction=p, beta=beta))
end

function advance!(run::GradientRun)
    run.status == :ready || return false
    previous = last(run.history)
    result = if run.method == :linear_cg
        linear_cg_step!(run, previous)
    elseif run.method == :nonlinear_cg
        nonlinear_cg_step!(run, previous)
    else
        descent_step!(run, previous)
    end
    if isnothing(result)
        uses_search = run.method == :nonlinear_cg || (run.method == :gd && run.step == :armijo)
        run.status = uses_search ? :line_search_failure : :numerical_failure
        return false
    elseif !(all(isfinite, result.model) && all(isfinite, result.gradient) &&
            all(isfinite, result.direction) && isfinite(result.value) && isfinite(result.alpha) &&
            isfinite(norm(result.gradient)))
        run.status = :numerical_failure
        return false
    end
    iteration = previous.iteration + 1
    push!(run.history, GradientFrame(iteration, result.model, result.value, result.gradient,
        result.direction, result.used_direction, result.alpha, result.beta, run.f_count, run.g_count))
    initial = first(run.history)
    if norm(result.gradient) <= run.tolerance
        run.status = :converged
    elseif run.method == :gd && run.step == :fixed &&
            (abs(result.value) > 1e8 * max(1., abs(initial.value)) ||
             norm(result.model) > 1e6 * max(1., norm(initial.model)))
        run.status = :diverged
    elseif iteration >= run.max_iterations
        run.status = :max_iterations
    elseif result.model == previous.model
        run.status = :numerical_failure
    end
    return true
end
