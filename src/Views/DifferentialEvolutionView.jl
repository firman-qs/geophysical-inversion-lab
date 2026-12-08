const DE_MODES = ((Lab.DE_NAMES[1], :rand), (Lab.DE_NAMES[2], :best),
                  (Lab.DE_NAMES[3], :current_to_best), ("Compare all strategies", :compare))
const DE_METRICS = (("Best objective value", :best), ("Best objective gap", :gap),
                    ("Mean population fitness", :mean), ("Population diversity", :diversity),
                    ("Acceptance ratio", :acceptance))
const DE_COSTS = (("Generation", :generation), ("Objective evaluations", :evaluations))

function evolution_metric(frame, o, metric, normalized)
    metric == :best && return frame.values[frame.best]
    metric == :gap && return Lab.objective_gap(o, frame.values[frame.best])
    metric == :mean && return mean(frame.values)
    metric == :diversity && return Lab.diversity(frame, o.bounds; normalized)
    return frame.generation == 0 ? NaN : frame.accepted / length(frame.values)
end

function evolution_status(replay, run, frame, normalized_diversity)
    o = run.objective
    status = replay_status(replay, run)
    if Lab.objective_gap(o, frame.values[frame.best]) <= 1e-8 * max(1., abs(o.minimum))
        return status * " (near minimum)"
    elseif normalized_diversity < 1e-5
        return status * " (collapsed)"
    end
    return status
end

population_points(frame) = [point2(Lab.individual(frame, i)) for i in eachindex(frame.values)]

function evolution_view(layout, data, original_view, shared_objective, cache, active)
    workspace = optimizer_workspace(layout)
    (; bar, controls, center, playback, history_open, diagnostics_open) = workspace
    inspecting = toolbar_check(bar, 4, "Mutation Inspection", 149; checked=false)
    o = Observable{Lab.Objective}(Lab.objective(:himmelblau))
    section(controls[1, 1], "Configuration")
    label(controls[2, 1], "Objective Function")
    selection = objective_menu(controls[3, 1]; default=5)
    label(controls[4, 1], "Strategy")
    mode = menu(controls[5, 1], DE_MODES; default=4)
    focus_relevant = lift((mode, inspecting) -> mode == :compare && !inspecting, mode.selection, inspecting)
    focus_controls = panel_slot(bar[1, 5], focus_relevant; rowgap=0)
    focus = focus_menu(focus_controls, 1, [("Default layout", :normal); collect(zip(Lab.DE_NAMES, Lab.DE_STRATEGIES))])
    on(relevant -> colsize!(bar, 5, Fixed(relevant ? 256 : 0)), focus_relevant; update=true)
    more = Observable(false)
    disclosure(controls[6, 1], "Advanced Settings", more)
    rowgap!(controls, 5, Fixed(SPACE_MD))
    main, settings = layers(controls[7, 1], (lift(!, more), more); rowgap=SPACE_XS)
    population_group = configuration_section(main, 1, "Population Settings")
    popsize = field(population_group[1, 1], "Population size", 30; valid=x -> 4 <= x <= 120)
    seed = field(population_group[1, 2], "Seed", 42; valid=x -> x >= 0)
    weight = field(population_group[2, 1], "Weight F", 0.8; valid=x -> 0 < x <= 2)
    crossover = field(population_group[2, 2], "Crossover rate", 0.9; valid=x -> 0 <= x <= 1)
    button(population_group[3, 1:2], "Regenerate Population") do
        enter!(seed, seed.value[] == typemax(Int) ? 0 : seed.value[] + 1)
    end
    optimization = configuration_section(main, 3, "Optimization Settings")
    generations = field(optimization[1, 1], "Generation limit", 200; valid=x -> 1 <= x <= 2_000)
    evaluations = field(optimization[1, 2], "Evaluation limit", 100_000; valid=x -> 4 <= x <= 500_000)
    viz = configuration_section(main, 5, "Visualization")
    previous = checkbox(viz[1, 1], "Previous gen.")
    centroid = checkbox(viz[1, 2], "Centroid")
    rejected = checkbox(viz[2, 1], "Rejected trials")
    minima = checkbox(viz[2, 2], "Minima"; checked=true)
    normalized = checkbox(viz[3, 1:2], "Normalize diversity")
    logterrain = checkbox(viz[4, 1:2], "Log objective"; checked=true)

    section(settings[1, 1:2], "Rotated Ellipsoid")
    condition = slider(settings[2, 1:2], "Condition no. κ", 10.0 .^ (0:0.025:3), 100.;
                       format=formatted_number)
    angle = field(settings[3, 1:2], "Rotation (degrees)", 30.; valid=x -> abs(x) <= 360)
    section(settings[4, 1:2], "Search Bounds")
    bounds_text = Observable("")
    label(settings[5, 1:2], bounds_text; font=:mono, tellwidth=false)
    note(settings[6, 1:2], "Mutant coordinates outside the bounds are reflected before crossover.")
    section(settings[7, 1:2], "Mathematical Notes")
    label(settings[8, 1:2], lift(obj -> LaTeXString(obj.expression), o);
          fontsize=TYPE_SECONDARY, tellwidth=false)
    note(settings[9, 1:2], lift(obj -> obj.explanation, o))
    note(settings[10, 1:2], "Stars mark the best individuals. Rings mark accepted offspring.")
    fit_control_section!(controls, 7, main, settings, more; fallback=304)
    validation = Observable("")
    label(controls[8, 1], validation; fontsize=TYPE_SECONDARY, color=RED, word_wrap=true, tellwidth=false)

    land = center[1, 1] = GridLayout(; default_colgap=SPACE_XS, alignmode=Outside())
    axes = [Axis(land[1, j]; title=Lab.DE_NAMES[j], aspect=DataAspect(),
                xpanlock=true, ypanlock=true, xzoomlock=true, yzoomlock=true, xrectzoom=false, yrectzoom=false)
            for j in 1:3]
    displayed = Observable(:compare)
    terrain = terrain_data(lift(obj -> cached_grid!(cache, obj), o), logterrain)
    maps = [landscape!(ax, terrain) for ax in axes]
    colorbar_area = lift(displayed, map(ax -> Makie.viewport(ax.scene), axes)...) do chosen, areas...
        index = chosen == :compare ? length(axes) : findfirst(==(chosen), Lab.DE_STRATEGIES)
        return areas[index]
    end
    landscape_colorbar(land[1, 4], colorbar_area, maps[1], lift(landscape_label, o, logterrain))
    foreach(ax -> minima_plot!(ax, o, minima), axes)
    on(o; update=true) do obj
        foreach(ax -> landscape_axes!(ax, obj), axes)
        bounds_text[] = join(["$(obj.key == :least_squares ? ("a", "b")[j] : ("x", "y")[j])  [$(formatted_number(bounds[1])), $(formatted_number(bounds[2]))]"
                              for (j, bounds) in enumerate(obj.bounds)], "\n")
    end

    history_anchor = Box(center[2, 1:2]; color=:transparent, strokewidth=0)
    chart_panel = slot_layout(Makie.get_topscene(center[2, 1:2]), history_anchor.layoutobservables.computedbbox,
                             history_open; alignmode=Outside())
    chart = history_panel(chart_panel[1, 1], DE_METRICS, DE_COSTS; xlabel="Generation")
    (; metric, cost) = chart
    history, loghistory = chart.axis, chart.logscale
    stats = panel_slot(center[3, 1:2], diagnostics_open)
    diagnostics = diagnostics_table(stats[1, 1],
        ("Strategy", "Gen.", "Evals", "Best f", "Mean f", "Best model", "Diversity", "Accepted", "Status"),
        3; numeric=2:8, widths=(166, 42, 65, 78, 78, 148, 77, 104, nothing), colors=DE_COLORS)
    sized_panel!(center, 3, stats, diagnostics_open; fallback=4TABLE_ROW)

    show_data = lift((obj, strategy, inspect) -> obj.key == :least_squares && strategy != :compare && !inspect,
                     o, mode.selection, inspecting)
    data_layer, inspection_layer = layers(center[1, 2], (show_data, inspecting); rowgap=SPACE_XS, alignmode=Outside())
    regression = Axis(data_layer[1, 1]; title="Best Fit", xlabel=L"x", ylabel=L"y", aspect=DataAspect())
    best_model = Observable{Union{Nothing, Lab.ModelPoint}}(nothing)
    best_color = Observable(PURPLE)
    regression_panel!(regression, data, original_view, (best_model,), (best_color,))
    inspector = mutation_inspector(inspection_layer)
    chart_on_right = Ref(false)
    onany(mode.selection, show_data, inspecting, history_open; update=true) do chosen, dd, ii, hh
        side_history = hh && chosen != :compare && !dd && !ii
        if side_history != chart_on_right[]
            if side_history
                center[1, 2] = history_anchor
            else
                center[2, 1:2] = history_anchor
            end
            chart_on_right[] = side_history
        end
        has_secondary = dd || ii || side_history
        colsize!(center, 1, Auto(false))
        colsize!(center, 2, has_secondary ? Relative(ii ? 0.47 : 0.45) : Fixed(0))
        colgap!(center, 1, Fixed(has_secondary ? SPACE_XL : 0))
        rowsize!(center, 1, Auto(false))
        rowsize!(center, 2, !hh || side_history ? Fixed(0) : Relative(ii ? 0.25 : 0.31))
        rowgap!(center, 1, Fixed(hh && !side_history ? SPACE_SM : 0))
    end

    population = [Observable(empty2()) for _ in 1:3]
    old_population = [Observable(empty2()) for _ in 1:3]
    best = [Observable(empty2()) for _ in 1:3]
    best_trail = [Observable(empty2()) for _ in 1:3]
    centroids = [Observable(empty2()) for _ in 1:3]
    accepted = [Observable(empty2()) for _ in 1:3]
    rejected_positions = [Observable(empty2()) for _ in 1:3]
    selected = [Observable(empty2()) for _ in 1:3]
    series = [Observable(empty2()) for _ in 1:3]
    scatter_handles = Scatter[]
    for (j, ax, color) in zip(1:3, axes, DE_COLORS)
        scatter!(ax, old_population[j]; color=(color, 0.27), markersize=6, visible=previous)
        lines!(ax, best_trail[j]; color=(color, 0.75), linewidth=PLOT_LINE)
        push!(scatter_handles, scatter!(ax, population[j]; color=(color, 0.94), markersize=PLOT_MARKER,
                                       strokecolor=PANEL, strokewidth=POINT_OUTLINE))
        scatter!(ax, centroids[j]; color=INK, marker=:cross, markersize=15, visible=centroid)
        scatter!(ax, accepted[j]; color=(color, 0.), strokecolor=color, strokewidth=1.2,
                 marker=:circle, markersize=12)
        scatter!(ax, rejected_positions[j]; color=("#38465C", 0.55), marker=:xcross,
                 markersize=PLOT_MARKER, visible=rejected)
        scatter!(ax, best[j]; color=color, strokecolor=:white, strokewidth=1.2, marker=:star5, markersize=19)
        scatter!(ax, selected[j]; color=:transparent, strokecolor=INK, strokewidth=1.8,
                 marker=:circle, markersize=16)
        lines!(history, series[j]; color, linewidth=PLOT_LINE, label=Lab.DE_NAMES[j])
        scatter!(history, lift(p -> isempty(p) ? p : [last(p)], series[j]);
                 color, markersize=PLOT_MARKER-3)
    end
    legend = axislegend(history; position=:rt, orientation=:horizontal)
    legend_entries = copy(legend.entrygroups[])
    on(mode.selection; update=true) do chosen
        indices = chosen == :compare ? (1:3) : [findfirst(==(chosen), Lab.DE_STRATEGIES)]
        selected_legend!(legend, legend_entries, indices)
    end

    function position_strategies!(chosen, inspect, selected_strategy, focused)
        active_strategy = if chosen != :compare
            chosen
        elseif inspect
            selected_strategy
        else
            focused == :normal ? :compare : focused
        end
        displayed[] = active_strategy
        for (j, strategy) in enumerate(Lab.DE_STRATEGIES)
            showing = active_strategy == :compare || active_strategy == strategy
            showing ? Makie.unhide!(axes[j]) : Makie.hide!(axes[j])
            colsize!(land, j, showing ? Auto(false) : Fixed(0))
        end
    end
    onany(position_strategies!, mode.selection, inspecting, inspector.strategy.selection, focus.selection; update=true)
    replay = Replay(Lab.DERun[], () -> nothing)
    function render()
        obj = o[]
        chosen = mode.selection[]
        inspected = chosen == :compare ? inspector.strategy.selection[] : chosen
        chosen_run = nothing
        for (j, strategy) in enumerate(Lab.DE_STRATEGIES)
            which = findfirst(r -> r.strategy == strategy, replay.runs)
            if isnothing(which)
                population[j][] = old_population[j][] = best[j][] = best_trail[j][] =
                    centroids[j][] = accepted[j][] = rejected_positions[j][] = selected[j][] =
                    series[j][] = empty2()
                table_row!(diagnostics, j, nothing)
                continue
            end
            run = replay.runs[which]
            frame = frame_at(run, replay.cursor)
            frames = view(run.history, 1:frame.generation+1)
            parent = frame_at(run, max(1, replay.cursor-1))
            population[j][] = population_points(frame)
            old_population[j][] = frame.generation == 0 ? empty2() : population_points(parent)
            best[j][] = [point2(Lab.individual(frame, frame.best))]
            best_trail[j][] = [point2(Lab.individual(f, f.best)) for f in frames]
            centroids[j][] = [point2(Lab.centroid(frame))]
            accepted[j][] = [point2(t.trial) for t in frame.traces if t.accepted]
            rejected_positions[j][] = [point2(t.trial) for t in frame.traces if !t.accepted]
            if inspecting[] && strategy == inspected
                chosen_run = run
                index = min(inspector.individual.value[], length(parent.values))
                selected[j][] = [point2(Lab.individual(parent, index))]
            else
                selected[j][] = empty2()
            end
            if chosen == strategy
                best_model[] = Lab.individual(frame, frame.best)
                best_color[] = DE_COLORS[j]
            end
            series[j][] = [P2(getproperty(f, cost.selection[]),
                log_history(evolution_metric(f, obj, metric.selection[], normalized[]), loghistory[])) for f in frames]
            d = Lab.diversity(frame, obj.bounds; normalized=normalized[])
            normalized_d = normalized[] ? d : Lab.diversity(frame, obj.bounds; normalized=true)
            model = model_text(Lab.individual(frame, frame.best))
            accepted_text = frame.generation == 0 ? "-" :
                @sprintf("%d (%.0f%%)", frame.accepted, 100frame.accepted/length(frame.values))
            table_row!(diagnostics, j, (Lab.DE_NAMES[j], string(frame.generation), string(frame.evaluations),
                formatted_number(frame.values[frame.best]), formatted_number(mean(frame.values)), model,
                formatted_number(d), accepted_text, evolution_status(replay, run, frame, normalized_d)))
        end
        diagnostics.titles[7].text[] = normalized[] ? "Norm. div." : "Diversity"
        transport.refresh()
        if inspecting[]
            if chosen != :compare && inspector.strategy.selection[] != chosen
                inspector.strategy.i_selected[] = findfirst(==(chosen), Lab.DE_STRATEGIES)
            end
            inspector.render(chosen_run, replay.cursor)
        end
        history.xlabel[] = first(DE_COSTS[findfirst(p -> last(p) == cost.selection[], DE_COSTS)])
        metric_name = first(DE_METRICS[findfirst(p -> last(p) == metric.selection[], DE_METRICS)])
        metric.selection[] == :diversity && normalized[] && (metric_name = "Normalized diversity")
        history.ylabel[] = history_label(metric_name, loghistory[])
        fit_lines!(history, series)
        return
    end
    replay.redraw = render

    function reset()
        obj = o[]
        if evaluations.value[] < popsize.value[]
            validation[] = "The evaluation limit must cover all $(popsize.value[]) initial candidates."
            replace_runs!(replay, Lab.DERun[])
            return
        end
        validation[] = ""
        strategies = mode.selection[] == :compare ? Lab.DE_STRATEGIES : (mode.selection[],)
        seeded_population = Lab.initial_population(obj.bounds, popsize.value[], seed.value[])
        runs = Lab.DERun[Lab.DERun(obj, seeded_population, strategy, seed.value[];
            F=weight.value[], CR=crossover.value[], generations=generations.value[],
            evaluations=evaluations.value[]) for strategy in strategies]
        replace_runs!(replay, runs)
    end
    function select_objective!(key)
        o[] = key == :least_squares ? shared_objective[] :
              Lab.objective(key; condition=condition.value[], angle=angle.value[])
        reset()
    end
    transport = transport_controls(playback, replay, reset; unit="Generation", rates="gen.")
    onany((args...) -> reset(), mode.selection, popsize.value, generations.value, weight.value,
          crossover.value, seed.value, evaluations.value)
    on(select_objective!, selection.selection)
    onany(condition.value, angle.value) do _, _
        selection.selection[] == :ellipsoid && select_objective!(:ellipsoid)
    end
    on(shared_objective) do _
        selection.selection[] == :least_squares && select_objective!(:least_squares)
    end
    onany((args...) -> render(), metric.selection, cost.selection, normalized, loghistory, inspecting,
          inspector.strategy.selection, inspector.stage.selection, inspector.individual.value)

    for (j, ax) in enumerate(axes)
        on(events(ax).mousebutton; priority=3) do e
            if active[] && inspecting[] && e.button == Mouse.left && e.action == Mouse.press &&
                    Makie.is_mouseinside(ax.scene)
                handle, index = pick(ax)
                if handle === scatter_handles[j] && 1 <= index <= popsize.value[]
                    inspector.strategy.i_selected[] = j
                    enter!(inspector.individual, index)
                    return Consume(true)
                end
            end
            return Consume(false)
        end
    end
    on(active) do shown
        if shown
            position_strategies!(mode.selection[], inspecting[], inspector.strategy.selection[], focus.selection[])
        elseif running(replay)
            replay.transport = :paused
            replay.redraw()
        end
    end
    reset()
    return (; tick=() -> tick_replay!(replay, transport.speed[]), replay, selection, mode, reset, o, inspecting, inspector,
            popsize, evaluations, metric, cost, transport, diagnostics, axes, history, chart_on_right, workspace, focus, regression, displayed)
end
