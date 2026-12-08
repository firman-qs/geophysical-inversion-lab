# The data camera has its own state. Only a newly generated dataset replaces
# the original frame. Noise, manual observations and all models share that frame.
function observation_limits(data)
    xlo, xhi = extrema(data.x)
    ylo, yhi = extrema(data.y)
    xmid, ymid = (xlo + xhi) / 2, (ylo + yhi) / 2
    half_width = max(0.5, 0.6 * (xhi - xlo))
    half_height = max(0.5, 0.6 * (yhi - ylo))
    # Match the initial parameter landscape's shape while keeping equal data units.
    half_width = max(half_width, (4 / 3) * half_height)
    half_height = max(half_height, (3 / 4) * half_width)
    return (xmid - half_width, xmid + half_width, ymid - half_height, ymid + half_height)
end

function all_regression_limits(data, model; squares, optimal)
    predicted = Lab.predict.(Ref(model), data.x)
    endpoints = extrema(data.x)
    xlo, xhi = endpoints
    ylo, yhi = extrema(Iterators.flatten((data.y, predicted)))
    if squares
        xhi = maximum(data.x .+ abs.(data.y .- predicted))
    end
    if optimal
        left, right = Lab.predict.(Ref(data.optimum), endpoints)
        ylo, yhi = min(ylo, left, right), max(yhi, left, right)
    end
    padx, pady = max(0.4, 0.08*(xhi-xlo)), max(0.4, 0.08*(yhi-ylo))
    return (xlo-padx, xhi+padx, ylo-pady, yhi+pady)
end

function regression_viewport!(axis, original)
    reset_view() = limits!(axis, original[]...)
    on(_ -> reset_view(), original; update=true)
    return reset_view
end

function viewport_controls(grid, axis, data, original, model, show_squares, show_fit)
    locked = checkbox(grid[1, 1], "Lock View"; checked=true)
    on(locked; update=true) do lock
        toggle! = lock ? Makie.deactivate_interaction! : Makie.activate_interaction!
        for interaction in (:rectanglezoom, :limitreset, :scrollzoom, :dragpan)
            toggle!(axis, interaction)
        end
    end
    fit_data() = limits!(axis, observation_limits(data[])...)
    fit_all() = limits!(axis, all_regression_limits(data[], model[];
        squares=show_squares[], optimal=show_fit[])...)
    reset_view = regression_viewport!(axis, original)
    fit_data_button = button(fit_data, grid[1, 2], "Fit Data")
    fit_all_button = button(fit_all, grid[1, 3], "Fit All")
    reset_view_button = button(reset_view, grid[1, 4], "Reset View")
    return (; locked, fit_data, fit_all, reset_view, fit_data_button, fit_all_button, reset_view_button)
end
