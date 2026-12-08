const GRADIENT_MODES = (("Gradient descent", :gd), ("Conjugate gradient", :cg), ("Compare GD and CG", :compare))
const GRADIENT_STEPS = (("Armijo backtracking", :armijo), ("Fixed learning rate", :fixed),
                        ("Exact quadratic search", :exact))
const GRADIENT_METRICS = (("Objective value", :value), ("Objective gap", :gap),
    ("Gradient norm", :gradient), ("Distance to nearest minimum", :distance), ("Step length α", :alpha))
const GRADIENT_COSTS = (("Iteration", :iteration), ("Objective evaluations", :f_count), ("Gradient evaluations", :g_count))

function gradient_metric(frame, o, metric)
    metric == :value && return frame.value
    metric == :gap && return Lab.objective_gap(o, frame.value)
    metric == :gradient && return norm(frame.gradient)
    metric == :distance && return Lab.nearest_minimum(o, frame.model)
    return frame.alpha
end

function scaled_direction(model, direction, size)
    magnitude = norm(direction)
    return magnitude > 0 && isfinite(magnitude) ?
        [arrow(model, model .+ (size / magnitude) .* direction)] : Arrow2[]
end

function gradient_status_line(run, frame, replay)
    status = replay_status(replay, run)
    if status == "Converged"
        gap = Lab.objective_gap(run.objective, frame.value)
        status = gap <= 1e-8 * max(1., abs(run.objective.minimum)) ?
            "Converged (near minimum)" : "Local convergence"
    end
    o = run.objective
    outside = !all(o.domain[d][1] <= frame.model[d] <= o.domain[d][2] for d in 1:2)
    return outside ? status * " (off plot)" : status
end

function gradient_view(layout, data, original_view, shared_objective, cache, active)
    workspace = optimizer_workspace(layout)
    (; bar, controls, center, playback, history_open, diagnostics_open) = workspace
    contour_open = toolbar_check(bar, 4, "Contour", 76)
    secondary_open = toolbar_check(bar, 5, "Surface / Data", 112)
    details = toolbar_check(bar, 6, "Details", 70; checked=false)
    focus = focus_menu(bar, 7, (("Default layout", :normal), ("Contour", :left), ("Surface / Data", :right)))
    show_contour, show_secondary = focused_pair(contour_open, secondary_open, focus.selection; fallback=history_open)

    o = Observable{Lab.Objective}(shared_objective[])
    section(controls[1, 1], "Configuration")
    label(controls[2, 1], "Objective Function")
    selection = objective_menu(controls[3, 1])
    label(controls[4, 1], "Algorithm")
    mode = menu(controls[5, 1], GRADIENT_MODES; default=3)
    uses_gd = lift(!=(:cg), mode.selection)

    more = Observable(false)
    disclosure(controls[6, 1], "Advanced Settings", more)
    rowgap!(controls, 5, Fixed(SPACE_MD))
    main, advanced = layers(controls[7, 1], (lift(!, more), more); rowgap=SPACE_XS)
    initial = shared_objective[].initial
    initial_group = configuration_section(main, 1, "Initial Model")
    x0 = field(initial_group[1, 1], "Intercept (a)", initial[1])
    y0 = field(initial_group[1, 2], "Slope (b)", initial[2])

    settings = configuration_section(main, 3, "Algorithm Settings")
    gd = panel_slot(settings[1, 1:2], uses_gd; rowgap=SPACE_XS)
    label(gd[1, 1], "Step Strategy (GD)")
    step = menu(gd[2, 1], GRADIENT_STEPS; default=3)
    fixed = lift((show, method) -> show && method == :fixed, uses_gd, step.selection)
    rate_group = panel_slot(gd[3, 1], fixed)
    rate = slider(rate_group[1, 1], "Fixed rate α", 10.0 .^ (-6:0.025:1), shared_objective[].recommended_rate;
                  format=formatted_number)
    sized_panel!(gd, 3, rate_group, fixed)
    sized_panel!(settings, 1, gd, uses_gd; fallback=68)
    tolerance = field(settings[2, 1], "Gradient tol.", 1e-8; valid=x -> x > 0)
    iterations = field(settings[2, 2], "Iteration limit", 400; valid=x -> 1 <= x <= 10_000)

    viz = configuration_section(main, 5, "Visualization")
    paths = checkbox(viz[1, 1], "Trajectories"; checked=true)
    minima = checkbox(viz[1, 2], "Minima"; checked=true)
    gradients = checkbox(viz[2, 1], "−Gradient"; checked=true)
    directions = checkbox(viz[2, 2], "Search direction"; checked=true)
    iterlabels = checkbox(viz[3, 1], "Step numbers")
    contourlabels = checkbox(viz[3, 2], "Contour labels")
    logterrain = checkbox(viz[4, 1:2], "Log objective"; checked=true)

    nonlinear = lift((chosen, obj) -> chosen != :gd && isnothing(obj.quadratic), mode.selection, o)
    armijo = lift((show, step) -> show && step == :armijo, uses_gd, step.selection)
    linesearch = lift(|, nonlinear, armijo)
    cg_settings = panel_slot(advanced[1, 1], nonlinear; rowgap=SPACE_XS)
    section(cg_settings[1, 1], "Nonlinear CG")
    beta = menu(cg_settings[2, 1], (("Polak–Ribière Plus", :prplus), ("Fletcher–Reeves", :fr)))
    sized_panel!(advanced, 1, cg_settings, nonlinear; fallback=54)

    search_settings = panel_slot(advanced[2, 1], linesearch; rowgap=SPACE_XS)
    section(search_settings[1, 1:2], "Line Search")
    c1 = field(search_settings[2, 1], "Armijo c₁", 1e-4; valid=x -> 0 < x < 0.4)
    search_start = field(search_settings[2, 2], "Initial trial α", 1.; valid=x -> 0 < x <= 1e6)
    c2_settings = panel_slot(search_settings[3, 1], nonlinear)
    c2 = field(c2_settings[1, 1], "Wolfe c₂", 0.4; valid=x -> 1e-4 < x < 1)
    shrink_settings = panel_slot(search_settings[3, 2], armijo)
    shrink = field(shrink_settings[1, 1], "Armijo shrink", 0.5; valid=x -> 0 < x < 1)
    choices = lift(|, nonlinear, armijo)
    on(v -> rowsize!(search_settings, 3, Fixed(v ? CONTROL_HEIGHT + TYPE_CONTROL + SPACE_XS : 0)), choices; update=true)
    settings_note = Observable("Strong Wolfe uses 0 < c₁ < c₂ < 1.")
    wolfe_note = panel_slot(search_settings[4, 1:2], nonlinear)
    note(wolfe_note[1, 1], settings_note)
    sized_panel!(search_settings, 4, wolfe_note, nonlinear; fallback=34)
    sized_panel!(advanced, 2, search_settings, linesearch; fallback=142)

    ellipsoid = lift(obj -> obj.key == :ellipsoid, o)
    ellipse_settings = panel_slot(advanced[3, 1], ellipsoid; rowgap=SPACE_XS)
    section(ellipse_settings[1, 1], "Rotated Ellipsoid")
    condition = slider(ellipse_settings[2, 1], "Condition no. κ", 10.0 .^ (0:0.025:3), 100.;
                       format=formatted_number)
    angle = field(ellipse_settings[3, 1], "Rotation (degrees)", 30.; valid=x -> abs(x) <= 360)
    sized_panel!(advanced, 3, ellipse_settings, ellipsoid; fallback=94)
    section(advanced[4, 1], "Mathematical Notes")
    label(advanced[5, 1], lift(obj -> LaTeXString(obj.expression), o); fontsize=TYPE_SECONDARY, tellwidth=false)
    note(advanced[6, 1], lift(obj -> obj.explanation, o))
    note(advanced[7, 1], "Dark arrows show −gradient. Colored arrows show the search direction at the same scale.")
    note(advanced[8, 1], "Direction test: pᵀp′ for exact GD and pᵀHp′ for linear CG.")
    fit_control_section!(controls, 7, main, advanced, more; fallback=396)

    main_axes = panel_slot(center[1, 1], show_contour; rowgap=SPACE_XS, alignmode=Outside())
    ax = Axis(main_axes[1, 1]; title="Objective Function", aspect=DataAspect(),
              xticklabelspace=TICK_LABEL_HEIGHT, yticklabelspace=TICK_LABEL_WIDTH,
              xrectzoom=false, yrectzoom=false)
    terrain = terrain_data(lift(obj -> cached_grid!(cache, obj), o), logterrain)
    heat = landscape!(ax, terrain; labels=contourlabels)
    landscape_colorbar(main_axes[1, 2], Makie.viewport(ax.scene), heat, lift(landscape_label, o, logterrain))
    minima_plot!(ax, o, minima)
    on(obj -> landscape_axes!(ax, obj), o; update=true)

    is_regression = lift(obj -> obj.key == :least_squares, o)
    data_visible = lift(&, is_regression, show_secondary)
    surface_visible = lift((regression, shown) -> !regression && shown, is_regression, show_secondary)
    data_layer, surface_layer = layers(center[1, 2], (data_visible, surface_visible); alignmode=Outside())
    data_axes = Axis(data_layer[1, 1]; title="Observed and Predicted Data", xlabel=L"x", ylabel=L"y",
        aspect=DataAspect(), height=matched_plot_height(ax, show_contour),
        xticklabelspace=TICK_LABEL_HEIGHT, yticklabelspace=TICK_LABEL_WIDTH)
    surface_title = lift((obj, logarithmic) -> "Objective Surface: " * landscape_label(obj, logarithmic),
                         o, logterrain)
    surface_axes = Axis3(surface_layer[1, 1]; title=surface_title, xlabel=L"x", ylabel=L"y",
                         zlabelvisible=false, aspect=(1., 1., 0.7),
                         elevation=0.66, azimuth=0.68π)
    surface!(surface_axes, terrain.x, terrain.y, terrain.values; colormap=TERRAIN, colorrange=terrain.scale)
    onany(o, terrain.scale; update=true) do obj, z
        floor = min(z[1], display_value(obj.minimum, logterrain[]))
        limits!(surface_axes, obj.domain..., (floor, z[2]))
    end

    chart_panel = panel_slot(center[2, 1:2], history_open; alignmode=Outside())
    chart = history_panel(chart_panel[1, 1], GRADIENT_METRICS, GRADIENT_COSTS; xlabel="Iteration")
    (; metric, cost) = chart
    history, loghistory = chart.axis, chart.logscale
    panel_pair!(center, show_contour, show_secondary)
    onany(show_contour, show_secondary, history_open; update=true) do a, b, h
        top = a || b
        rowsize!(center, 1, top ? Auto(false) : Fixed(0))
        rowsize!(center, 2, !h ? Fixed(0) : top ? Relative(0.31) : Auto(false))
        rowgap!(center, 1, Fixed(h && top ? SPACE_SM : 0))
    end
    stats = panel_slot(center[3, 1:2], diagnostics_open)
    diagnostics = diagnostics_table(stats[1, 1],
        ("Method", "Iter.", "Model", "Objective", "Grad. norm", "α", "β", "f evals", "g evals", "Direction test", "Status"),
        2; numeric=2:10, widths=(82, 29, 152, 78, 78, 72, 72, 46, 46, 84, nothing),
        colors=(ORANGE, BLUE))
    sized_panel!(center, 3, stats, diagnostics_open; fallback=3TABLE_ROW)
    onany(details, mode.selection, o, step.selection; update=true) do detail, mode, obj, method
        for column in (5, 6, 9)
            table_column!(diagnostics, column, detail)
        end
        table_column!(diagnostics, 7, detail && mode != :gd)
        direction_test = !isnothing(obj.quadratic) && (mode != :gd || method == :exact)
        table_column!(diagnostics, 10, detail && direction_test)
    end

    series = [Observable(empty2()) for _ in 1:2]
    trail = [Observable(empty2()) for _ in 1:2]
    current = [Observable(empty2()) for _ in 1:2]
    arrow_gradient = [Observable(Arrow2[]) for _ in 1:2]
    arrow_search = [Observable(Arrow2[]) for _ in 1:2]
    arrow_movement = [Observable(Arrow2[]) for _ in 1:2]
    steps = [Observable(String[]) for _ in 1:2]
    surface_trail = [Observable(P3[]) for _ in 1:2]
    model_lines = [Observable{Union{Nothing, Vector{Float64}}}(nothing) for _ in 1:2]
    initial_point = Observable([P2(initial...)])
    scatter!(ax, initial_point; color=:white, strokecolor=INK, strokewidth=1.5,
             markersize=13, marker=:rect, label="Initial model")
    for (i, color, name) in zip(1:2, (ORANGE, BLUE), ("Gradient descent", "Conjugate gradient"))
        lines!(ax, trail[i]; color, linewidth=PLOT_LINE, linestyle=i == 1 ? :solid : :dash, visible=paths)
        scatter!(ax, trail[i]; color, marker=i == 1 ? :circle : :diamond,
                 markersize=PLOT_MARKER-3, strokecolor=PANEL, strokewidth=0.5, visible=paths)
        vector_arrows!(ax, arrow_movement[i]; color, visible=paths)
        scatter!(ax, current[i]; color, strokecolor=:white, strokewidth=1.5,
                 markersize=12, marker=i == 1 ? :circle : :diamond)
        vector_arrows!(ax, arrow_gradient[i]; color=("#203449", 0.74), visible=gradients)
        vector_arrows!(ax, arrow_search[i]; color, visible=directions)
        text!(ax, trail[i]; text=steps[i], color=INK, strokewidth=1, strokecolor=:white,
              fontsize=TYPE_TICK, offset=(SPACE_XS, SPACE_XS), visible=iterlabels)
        lines!(surface_axes, surface_trail[i]; color, linewidth=PLOT_LINE, visible=paths, depth_shift=-0.004f0)
        scatter!(surface_axes, surface_trail[i]; color, markersize=PLOT_MARKER-3, visible=paths, depth_shift=-0.004f0)
        lines!(history, series[i]; color, linewidth=PLOT_LINE, label=name)
        scatter!(history, lift(p -> isempty(p) ? p : [last(p)], series[i]);
                 color, markersize=PLOT_MARKER-3)
    end
    regression_panel!(data_axes, data, original_view, model_lines, (ORANGE, BLUE);
                      names=["Gradient descent", "Conjugate gradient"])
    legend = axislegend(history; position=:rt, orientation=:horizontal)
    legend_entries = copy(legend.entrygroups[])
    on(mode.selection; update=true) do chosen
        selected_legend!(legend, legend_entries, chosen == :compare ? (1:2) : (chosen == :gd ? [1] : [2]))
    end

    replay = Replay(Lab.GradientRun[], () -> nothing)
    function render()
        obj = o[]
        start = (x0.value[], y0.value[])
        initial_point[] = [point2(start)]
        for j in 1:2
            which = findfirst(r -> (r.method == :gd ? 1 : 2) == j, replay.runs)
            if isnothing(which)
                trail[j][] = current[j][] = series[j][] = empty2()
                arrow_gradient[j][] = arrow_search[j][] = arrow_movement[j][] = Arrow2[]
                steps[j][] = String[]
                surface_trail[j][] = P3[]
                model_lines[j][] = nothing
                table_row!(diagnostics, j, nothing)
                continue
            end
            run = replay.runs[which]
            frame = frame_at(run, replay.cursor)
            frames = view(run.history, 1:frame.iteration+1)
            trail[j][] = [point2(f.model) for f in frames]
            steps[j][] = [string(f.iteration) for f in frames]
            current[j][] = [point2(frame.model)]
            magnitude = 0.11 * minimum(b -> b[2]-b[1], obj.domain)
            arrow_gradient[j][] = scaled_direction(frame.model, -frame.gradient, magnitude)
            arrow_search[j][] = scaled_direction(frame.model, frame.direction, magnitude)
            arrow_movement[j][] = length(frames) > 1 ? [arrow(frames[end-1].model, frame.model)] : Arrow2[]
            if is_regression[]
                model_lines[j][] = frame.model
            else
                surface_trail[j][] = [P3(f.model..., display_value(f.value, logterrain[])) for f in frames]
            end
            series[j][] = [P2(getproperty(f, cost.selection[]),
                                  log_history(gradient_metric(f, obj, metric.selection[]), loghistory[])) for f in frames]
            name = run.method == :gd ? "GD" : run.method == :linear_cg ? "Linear CG" :
                   (run.beta == :prplus ? "CG (PR+)" : "CG (FR)")
            f_count = frame === last(run.history) ? run.f_count : frame.f_count
            g_count = frame === last(run.history) ? run.g_count : frame.g_count
            relation = if length(frames) > 1 && run.method == :linear_cg
                dot(frame.used_direction, obj.quadratic.H * frame.direction)
            elseif length(frames) > 1 && run.method == :gd && run.step == :exact
                dot(frame.used_direction, frame.direction)
            else
                NaN
            end
            table_row!(diagnostics, j, (name, string(frame.iteration), model_text(frame.model),
                formatted_number(frame.value), formatted_number(norm(frame.gradient)), formatted_number(frame.alpha),
                formatted_number(frame.beta), string(f_count), string(g_count), formatted_number(relation),
                gradient_status_line(run, frame, replay)))
        end
        transport.refresh()
        history.xlabel[] = first(GRADIENT_COSTS[findfirst(p -> last(p) == cost.selection[], GRADIENT_COSTS)])
        metric_name = first(GRADIENT_METRICS[findfirst(p -> last(p) == metric.selection[], GRADIENT_METRICS)])
        history.ylabel[] = history_label(metric_name, loghistory[])
        fit_lines!(history, series)
        return
    end
    replay.redraw = render
    syncing = Ref(false)
    function reset()
        syncing[] && return
        obj = o[]
        a1, a2 = c1.value[], c2.value[]
        if a1 >= a2
            settings_note[] = "Require c₁ < c₂. Using default c₁ and c₂ until corrected."
            a1, a2 = 1e-4, 0.4
        else
            settings_note[] = "Strong Wolfe uses 0 < c₁ < c₂ < 1."
        end
        search = Lab.SearchSettings(initial=search_start.value[], shrink=shrink.value[], armijo=a1, curvature=a2)
        selected = step.selection[]
        selected == :exact && isnothing(obj.quadratic) && (selected = :armijo)
        algorithms = mode.selection[] == :compare ? (:gd, :cg) : (mode.selection[],)
        start = (x0.value[], y0.value[])
        runs = Lab.GradientRun[Lab.GradientRun(obj, start, algorithm; step=selected,
            beta=beta.selection[], rate=rate.value[], tolerance=tolerance.value[],
            iterations=iterations.value[], search) for algorithm in algorithms]
        replace_runs!(replay, runs)
    end
    function set_initial!(m)
        syncing[] = true
        try
            enter!(x0, Float64(m[1]); text=@sprintf("%.7g", m[1]))
            enter!(y0, Float64(m[2]); text=@sprintf("%.7g", m[2]))
        finally
            syncing[] = false
        end
        reset()
    end
    function select_objective!(key; recommend=false)
        obj = key == :least_squares ? shared_objective[] :
              Lab.objective(key; condition=condition.value[], angle=angle.value[])
        syncing[] = true
        try
            o[] = obj
            available = isnothing(obj.quadratic) ? GRADIENT_STEPS[1:2] : GRADIENT_STEPS
            previous = step.selection[]
            step.options[] = collect(available)
            step.i_selected[] = recommend ? length(available) == 3 ? 3 : 1 :
                                      something(findfirst(p -> last(p) == previous, available), 1)
            if recommend
                Makie.set_close_to!(rate, obj.recommended_rate)
                enter!(x0, obj.initial[1])
                enter!(y0, obj.initial[2])
            end
            label_a, label_b = key == :least_squares ? ("Intercept (a)", "Slope (b)") : ("x₀", "y₀")
            x0.caption.text[] = label_a
            y0.caption.text[] = label_b
        finally
            syncing[] = false
        end
        reset()
    end

    transport = transport_controls(playback, replay, reset; unit="Iteration", rates="steps")
    onany((args...) -> reset(), mode.selection, step.selection, rate.value, tolerance.value, iterations.value,
          beta.selection, c1.value, c2.value, shrink.value, search_start.value, x0.value, y0.value)
    on(key -> select_objective!(key; recommend=true), selection.selection)
    onany(condition.value, angle.value) do _, _
        selection.selection[] == :ellipsoid && select_objective!(:ellipsoid)
    end
    on(shared_objective) do _
        selection.selection[] == :least_squares && select_objective!(:least_squares)
    end
    onany((args...) -> render(), metric.selection, cost.selection, loghistory, logterrain)
    left_click(m -> set_initial!(m), ax, lift(&, active, show_contour))
    on(active) do shown
        if !shown && running(replay)
            replay.transport = :paused
            replay.redraw()
        end
    end
    select_objective!(:least_squares)
    return (; tick=() -> tick_replay!(replay, transport.speed[]), selection, mode, replay, reset, o, ax, set_initial!,
            step, more, condition, metric, cost, transport, diagnostics, history, surface_axes, data_axes,
            workspace, contour_open, secondary_open, focus, details, fixed, nonlinear)
end
