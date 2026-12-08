struct SearchSettings
    initial::Float64
    shrink::Float64
    armijo::Float64
    curvature::Float64
    attempts::Int
end

function SearchSettings(; initial=1.0, shrink=0.5, armijo=1e-4, curvature=0.4, attempts=40)
    isfinite(initial) && initial > 0 && 0 < shrink < 1 &&
        0 < armijo < curvature < 1 && attempts >= 1 ||
        throw(ArgumentError("Invalid line-search parameters."))
    return SearchSettings(initial, shrink, armijo, curvature, attempts)
end

function armijo_search(value, model, f0, direction, slope, settings)
    isfinite(slope) && slope < 0 || return nothing
    alpha = settings.initial
    for _ in 1:settings.attempts
        trial = model + alpha * direction
        f = value(trial)
        if isfinite(f) && f <= f0 + settings.armijo * alpha * slope && trial != model
            return (alpha=alpha, model=trial, value=f)
        end
        alpha *= settings.shrink
    end
    return nothing
end

function wolfe_zoom(value, gradient, model, f0, direction, slope, lo, hi, f_lo, settings)
    for _ in 1:settings.attempts
        alpha = lo + (hi - lo) / 2
        (alpha == lo || alpha == hi) && break
        trial = model + alpha * direction
        f = value(trial)
        if !isfinite(f) || f > f0 + settings.armijo * alpha * slope || f >= f_lo
            hi = alpha
            continue
        end
        g = gradient(trial)
        derivative = dot(g, direction)
        if isfinite(derivative) && abs(derivative) <= -settings.curvature * slope && trial != model
            return (alpha=alpha, model=trial, value=f, gradient=g)
        end
        if !isfinite(derivative)
            hi = alpha
            continue
        end
        if derivative * (hi - lo) >= 0
            hi = lo
        end
        lo, f_lo = alpha, f
    end
    return nothing
end

function strong_wolfe(value, gradient, model, f0, direction, slope, settings)
    isfinite(slope) && slope < 0 || return nothing
    previous, f_previous = 0., f0
    alpha = settings.initial
    for attempt in 1:settings.attempts
        trial = model + alpha * direction
        f = value(trial)
        if !isfinite(f) || f > f0 + settings.armijo * alpha * slope || (attempt > 1 && f >= f_previous)
            return wolfe_zoom(value, gradient, model, f0, direction, slope,
                              previous, alpha, f_previous, settings)
        end
        g = gradient(trial)
        derivative = dot(g, direction)
        if !isfinite(derivative)
            return wolfe_zoom(value, gradient, model, f0, direction, slope,
                              previous, alpha, f_previous, settings)
        elseif abs(derivative) <= -settings.curvature * slope && trial != model
            return (alpha=alpha, model=trial, value=f, gradient=g)
        elseif derivative >= 0
            return wolfe_zoom(value, gradient, model, f0, direction, slope,
                              alpha, previous, f, settings)
        end
        previous, f_previous = alpha, f
        alpha *= 2
        isfinite(alpha) || break
    end
    return nothing
end
