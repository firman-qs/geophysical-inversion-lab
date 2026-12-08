function residual_polygons(d, model, positive)
    return Makie.Polygon{2, Float32}[Makie.Polygon(point2.(collect(Lab.residual_square(x, fitted, y)))) for (x, y) in zip(d.x, d.y)
            for fitted in (Lab.predict(model, x),) if positive ? y > fitted : y < fitted]
end

function least_squares_view(layout, data, original_view, objective, cache, active)
    model = Observable((0., 0.))
    bar = layout[1, 1] = GridLayout(; default_colgap=SPACE_SM, halign=:left, tellwidth=false)
    data_open = toolbar_check(bar, 1, "Data Plot", 80)
    objective_open = toolbar_check(bar, 2, "Objective Plot", 109)
    controls_open = toolbar_check(bar, 3, "Lower Controls", 113)
    focus = focus_menu(bar, 4, (("Default layout", :normal), ("Regression plot", :left), ("Objective plot", :right)))
    show_data, show_objective = focused_pair(data_open, objective_open, focus.selection)

    plots = layout[2, 1] = GridLayout(; default_colgap=SPACE_LG, tellheight=false)
    data_panel = panel_slot(plots[1, 1], show_data; alignmode=Outside())
    param_group = panel_slot(plots[1, 2], show_objective; rowgap=SPACE_XS, alignmode=Outside())
    parameter = Axis(param_group[1, 1]; title="Objective Function", aspect=DataAspect(),
                     xticklabelspace=TICK_LABEL_HEIGHT, yticklabelspace=TICK_LABEL_WIDTH,
                     xrectzoom=false, yrectzoom=false)
    data_ax = Axis(data_panel[1, 1]; title="Observed and Predicted Data", xlabel=L"x", ylabel=L"y",
                   height=matched_plot_height(parameter, lift(&, show_data, show_objective)),
                   aspect=DataAspect(), xticklabelspace=TICK_LABEL_HEIGHT, yticklabelspace=TICK_LABEL_WIDTH)
    panel_pair!(plots, show_data, show_objective)
    Box(layout[3, 1]; color=RULE, height=1, strokewidth=0)
    rowsize!(layout, 1, Fixed(CONTROL_HEIGHT))
    rowsize!(layout, 2, Auto(false))

    controls = panel_slot(layout[4, 1], controls_open; rowgap=SPACE_XS)
    sized_panel!(layout, 4, controls, controls_open; fallback=92)
    parameters = controls[1, 1] = GridLayout(; default_colgap=SPACE_XS, default_rowgap=SPACE_XS,
                                              valign=:top, tellwidth=false)
    section(parameters[1, 1:3], "Model Parameters")
    a = slider_row(parameters, 2, "Intercept (a)", range(-4, 4; length=1601), 0.;
                   format=x -> @sprintf("%.4f", x), readout=lift(first, model))
    b = slider_row(parameters, 3, "Slope (b)", range(-3, 3; length=1201), 0.;
                   format=x -> @sprintf("%.4f", x), readout=lift(last, model))

    visualization = controls[1, 2] = GridLayout(; default_colgap=SPACE_MD, default_rowgap=SPACE_XS,
                                                 valign=:top)
    section(visualization[1, 1:2], "Visualization")
    show_residuals = checkbox(visualization[2, 1], "Residuals"; checked=true)
    show_squares = checkbox(visualization[2, 2], "Squared residuals"; checked=true)
    show_prediction = checkbox(visualization[3, 1], "Predictions"; checked=true)
    show_fit = checkbox(visualization[3, 2], "Optimal model")
    show_minimum = checkbox(visualization[4, 1], "Mark optimum")
    logview = checkbox(visualization[4, 2], "Log objective")
    colsize!(visualization, 1, Fixed(116))
    colsize!(visualization, 2, Fixed(124))

    dataset_group = controls[1, 3] = GridLayout(; default_colgap=SPACE_SM, default_rowgap=SPACE_XS, valign=:top)
    colsize!(dataset_group, 1, Auto(false))
    dataset_open = Observable(true)
    dataset = configuration_section(dataset_group, 1, "Data Settings"; opened=dataset_open)
    noise = slider(dataset[1, 1:3], "Noise amplitude", 0.:0.02:2., 0.44)
    count = field(dataset[2, 1], "Sample count", 12; valid=x -> 2 <= x <= 80)
    seed = field(dataset[2, 2], "Seed", 31; valid=x -> x >= 0)
    colsize!(dataset, 1, Fixed(88))
    colsize!(dataset, 2, Fixed(72))
    colsize!(controls, 1, Fixed(444))
    colsize!(controls, 2, Fixed(252))
    on(dataset_open; update=true) do shown
        colsize!(controls, 3, Fixed(shown ? 316 : 131))
    end

    viewport_bar = panel_slot(bar[1, 6], show_data; rowgap=0)
    on(show_data; update=true) do shown
        colsize!(bar, 6, Fixed(shown ? 332 : 0))
    end
    viewport = viewport_controls(viewport_bar, data_ax, data, original_view, model, show_squares, show_fit)
    colsize!(viewport_bar, 1, Fixed(84))

    show_math = Observable(false)
    math_panel, = layers(layout[5, 1], (show_math,); rowgap=SPACE_XS)
    label(math_panel[1, 1],
        L"\mathbf d=\mathbf G\mathbf m,\quad \mathbf m=(a,b)^T,\quad G_{i,:}=(1,x_i),\qquad \Phi=\|\mathbf G\mathbf m-\mathbf d\|_2^2";
        fontsize=TYPE_PLOT)
    label(math_panel[2, 1],
        L"\nabla\Phi=2\mathbf G^T(\mathbf G\mathbf m-\mathbf d),\qquad \nabla^2\Phi=2\mathbf G^T\mathbf G";
        fontsize=TYPE_PLOT)
    label(math_panel[3, 1], "Positive residual squares are blue. Negative residual squares are red. Their total area is the SSE.";
          fontsize=TYPE_SECONDARY, color=MUTED)
    label(math_panel[4, 1], "Find Optimal Model uses the direct least-squares solve G \\ d.";
          fontsize=TYPE_SECONDARY, color=MUTED)
    colsize!(math_panel, 1, Auto(false))

    footer = layout[6, 1] = GridLayout(; default_colgap=SPACE_SM, halign=:left, tellwidth=false)
    sse_text, rmse_text, n_text = Observable(""), Observable(""), Observable("")
    for (i, (caption, value, width)) in enumerate((("SSE", sse_text, 104), ("RMSE", rmse_text, 96),
                                                   ("Observations", n_text, 34)))
        col = 2i+2
        label(footer[1, col], caption)
        label(footer[1, col+1], value; font=:mono, fontsize=TYPE_NUMBER, halign=:right, tellwidth=false)
        colsize!(footer, col+1, Fixed(width))
    end
    math_button = button(footer[1, 3], "Show Mathematics") do
        show_math[] = !show_math[]
    end
    on(show_math; update=true) do show
        math_button.label[] = show ? "Hide Mathematics" : "Show Mathematics"
        rowsize!(layout, 5, Fixed(show ? 4TABLE_ROW : 0))
        rowgap!(layout, 4, Fixed(show ? SPACE_SM : 0))
    end

    syncing = Ref(false)
    transition = Ref{Union{Nothing, Tuple{Float64, Lab.ModelPoint, Lab.ModelPoint}}}(nothing)
    synthetic = Ref(Lab.regression_data(count.value[], seed.value[]))
    edits = Ref(zeros(count.value[]))
    dragging = Ref(0)
    function setmodel!(m)
        syncing[] = true
        try
            Makie.set_close_to!(a, m[1])
            Makie.set_close_to!(b, m[2])
        finally
            syncing[] = false
        end
        model[] = (Float64(m[1]), Float64(m[2]))
    end
    function update_data!()
        transition[] = nothing
        generated = synthetic[]
        data[] = Lab.Regression(generated.x, Lab.observations(generated, noise.value[], edits[]))
    end
    function rebuild_data()
        synthetic[] = Lab.regression_data(count.value[], seed.value[])
        edits[] = zeros(count.value[])
        update_data!()
        original_view[] = observation_limits(data[])
    end
    on(_ -> rebuild_data(), count.value)
    on(_ -> rebuild_data(), seed.value)
    on(_ -> update_data!(), noise.value)
    button(dataset[2, 3], "Regenerate") do
        enter!(seed, seed.value[] == typemax(Int) ? 0 : seed.value[] + 1)
    end
    on(a.value) do v
        syncing[] && return
        transition[] = nothing
        model[] = (Float64(v), model[][2])
    end
    on(b.value) do v
        syncing[] && return
        transition[] = nothing
        model[] = (model[][1], Float64(v))
    end
    button(footer[1, 1], "Reset") do
        transition[] = nothing
        setmodel!((0., 0.))
    end
    direct = button(footer[1, 2], "Find Optimal Model") do
        transition[] = (time(), model[], Tuple(Lab.direct_solution(data[])))
    end

    grid = lift(o -> cached_grid!(cache, o), objective)
    heat = landscape!(parameter, terrain_data(grid, logview))
    landscape_colorbar(param_group[1, 2], Makie.viewport(parameter.scene), heat,
                       lift(landscape_label, objective, logview))
    minima_plot!(parameter, objective, show_minimum)
    scatter!(parameter, lift(m -> [point2(m)], model); marker=:circle, markersize=15,
             color=BLUE, strokecolor=:white, strokewidth=POINT_OUTLINE)
    on(objective; update=true) do o
        landscape_axes!(parameter, o)
        if dragging[] == 0
            syncing[] = true
            try
                a.range[] = range(o.domain[1]...; length=1601)
                b.range[] = range(o.domain[2]...; length=1601)
            finally
                syncing[] = false
            end
            setmodel!(model[])
        end
    end
    left_click(parameter, active) do m
        transition[] = nothing
        o = objective[]
        setmodel!((clamp(m[1], o.domain[1]...), clamp(m[2], o.domain[2]...)))
    end

    positive = lift((d, m) -> residual_polygons(d, m, true), data, model)
    negative = lift((d, m) -> residual_polygons(d, m, false), data, model)
    for (polygons, color) in ((positive, BLUE), (negative, RED))
        poly!(data_ax, polygons; color=(color, 0.15), strokecolor=(color, 0.8),
              strokewidth=POINT_OUTLINE, visible=show_squares)
    end
    predicted = lift((d, m) -> P2.(d.x, Lab.predict.(Ref(m), d.x)), data, model)
    observed = lift(d -> P2.(d.x, d.y), data)
    segments = lift(observed, predicted) do obs, pred
        [p for (a, b) in zip(obs, pred) for p in (a, b)]
    end
    linesegments!(data_ax, segments; color=(RED, 0.75), linewidth=POINT_OUTLINE, visible=show_residuals)
    function end_points(d, m)
        return [P2(x, Lab.predict(m, x)) for x in extrema(d.x)]
    end
    lines!(data_ax, lift(end_points, data, model); color=BLUE, linewidth=PLOT_LINE, label="Predicted")
    lines!(data_ax, lift(d -> end_points(d, d.optimum), data); color=GREEN, linestyle=:dash,
           linewidth=PLOT_LINE, visible=show_fit)
    scatter!(data_ax, predicted; color=:white, strokecolor=BLUE, strokewidth=POINT_OUTLINE, markersize=PLOT_MARKER,
             visible=show_prediction)
    obsplot = scatter!(data_ax, observed; color=INK, strokecolor=:white, strokewidth=POINT_OUTLINE,
                       markersize=PLOT_MARKER+2, depth_shift=-0.001f0, label="Observed")
    axislegend(data_ax; position=:lt, orientation=:horizontal)

    onany(data, model; update=true) do d, m
        error = Lab.sse(d, m)
        sse_text[] = formatted_number(error)
        rmse_text[] = formatted_number(sqrt(error / length(d.x)))
        n_text[] = string(length(d.x))
    end
    on(events(data_ax).mousebutton; priority=4) do e
        active[] && show_data[] || return Consume(false)
        e.button == Mouse.left || return Consume(false)
        if e.action == Mouse.release && dragging[] > 0
            dragging[] = 0
            o = objective[]
            a.range[] = range(o.domain[1]...; length=1601)
            b.range[] = range(o.domain[2]...; length=1601)
            setmodel!(model[])
            return Consume(true)
        elseif e.action == Mouse.press && Makie.is_mouseinside(data_ax.scene)
            cursor = Makie.mouseposition_px(data_ax.scene)
            points = observed[]
            distance_to_marker(i) = norm(Makie.project(data_ax.scene, points[i]) - cursor)
            nearest = argmin(distance_to_marker, eachindex(points))
            if distance_to_marker(nearest) <= 10
                transition[] = nothing
                dragging[] = nearest
                return Consume(true)
            end
        end
        return Consume(false)
    end
    on(events(data_ax).mouseposition; priority=4) do _
        i = dragging[]
        if active[] && show_data[] && i > 0
            y = Makie.mouseposition(data_ax.scene)[2]
            if isfinite(y)
                s = synthetic[]
                edits[][i] = y - (s.clean[i] + noise.value[] * s.noise[i])
                update_data!()
            end
            return Consume(true)
        end
        return Consume(false)
    end

    on(active) do show
        if !show
            transition[] = nothing
            dragging[] = 0
        end
    end
    on(show_data) do shown
        shown || (dragging[] = 0)
    end
    function tick()
        isnothing(transition[]) && return
        start, from, to = transition[]
        t = clamp((time() - start) / 0.42, 0., 1.)
        w = t*t*(3-2t)
        setmodel!((muladd(w, to[1]-from[1], from[1]), muladd(w, to[2]-from[2], from[2])))
        t == 1 && (transition[] = nothing)
        return
    end
    return (; tick, model, count, seed, noise, show_math, parameter, data_ax, obsplot, direct, a, b, viewport, focus, data_open, objective_open,
            controls_open, dataset_open, show_residuals, show_squares, show_prediction, show_fit)
end
