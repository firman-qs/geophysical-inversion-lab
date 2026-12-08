const INSPECTION_STAGES = ("Donor selection", "Mutation", "Crossover", "Evaluation", "Selection")

function mutation_inspector(layout)
    top = layout[1, 1] = GridLayout(; default_colgap=SPACE_XS, default_rowgap=SPACE_XS, tellwidth=false)
    section(top[1, 1:3], "Mutation Inspection")
    strategy = menu(top[2, 1:2], zip(Lab.DE_NAMES, Lab.DE_STRATEGIES))
    individual = field(top[2, 3], "Individual", 1; valid=x -> 1 <= x <= 120)
    stages = top[3, 1:3] = GridLayout(; default_colgap=SPACE_XS, tellwidth=false)
    stage = menu(stages[1, 2], zip(INSPECTION_STAGES, 1:5))
    button(stages[1, 1], "Previous") do
        stage.i_selected[] = max(1, stage.i_selected[] - 1)
    end
    button(stages[1, 3], "Next") do
        stage.i_selected[] = min(5, stage.i_selected[] + 1)
    end
    colsize!(top, 3, Fixed(NUMERIC_WIDTH))
    ax = Axis(layout[2, 1]; autolimitaspect=1.0,
              xticklabelspace=TICK_LABEL_HEIGHT, yticklabelspace=TICK_LABEL_WIDTH)
    rowsize!(layout, 2, Auto(false))
    message = Observable("Advance one generation to inspect its stored parent-to-offspring calculations.")
    note(layout[3, 1], message)
    points = [Observable(empty2()) for _ in 1:7]
    colors = (INK, GREEN, PURPLE, ORANGE, "#63778E", BLUE, ACCENT)
    symbols = (:circle, :diamond, :rect, :utriangle, :dtriangle, :cross, :star5)
    labels = ("Target", "Base / best", "Donors", "Raw mutant", "Reflected mutant", "Trial", "Selected")
    for j in eachindex(points)
        scatter!(ax, points[j]; color=colors[j], marker=symbols[j], markersize=j == 7 ? 18 : 11,
                 strokecolor=:white, strokewidth=1, label=labels[j])
    end
    arrow_parts = [Observable(Arrow2[]) for _ in 1:4]
    for (part, color) in zip(arrow_parts, (PURPLE, ORANGE, GREEN, "#63778E"))
        vector_arrows!(ax, part; color)
    end
    legend_entries = [MarkerElement(color=colors[j], marker=symbols[j], markersize=10) for j in eachindex(points)]
    Legend(layout[4, 1], legend_entries, collect(labels); orientation=:horizontal,
        nbanks=3, framevisible=false, patchsize=(SPACE_MD, SPACE_MD), padding=(0, 0, 0, 0),
        tellwidth=false, halign=:left)

    function render(run, cursor)
        for group in points
            group[] = empty2()
        end
        for part in arrow_parts
            part[] = Arrow2[]
        end
        if isnothing(run) || cursor == 1
            message[] = "Advance one generation to inspect its recorded donors and trial."
            return
        end
        frame = frame_at(run, cursor)
        parent = frame_at(run, cursor-1)
        o = run.objective
        ax.xlabel[] = o.key == :least_squares ? L"a" : L"x"
        ax.ylabel[] = o.key == :least_squares ? L"b" : L"y"
        count = length(parent.values)
        index = min(individual.value[], count)
        if individual.value[] != index
            enter!(individual, index)
            return
        end
        t = Lab.inspect_trial(frame, index)
        which = stage.selection[]
        donor_points = [Lab.individual(parent, i) for i in t.donors]
        donor_pos, donor_neg = donor_points[end-1:end]
        points[1][] = [point2(t.target)]
        points[2][] = [point2(run.strategy == :current_to_best ? t.best : t.base)]
        points[3][] = point2.(run.strategy == :rand ? donor_points[2:end] : donor_points)
        donor_list = join(t.donors, ", ")
        message[] = if which == 1
            "Target $index. Donor indices from generation $(parent.generation) are $donor_list."
        elseif which == 2
            reflected = t.raw != t.repaired ? " Reflected into the search bounds." : ""
            "Purple shows donor subtraction. Orange shows its F-scaled copy." *
                (run.strategy == :current_to_best ? " Green shows attraction to the best." : "") * reflected
        elseif which == 3
            kept = join(findall(collect(t.mask)), ", ")
            "The trial takes mutant coordinates $kept and keeps the remaining target coordinates. Forced coordinate $(t.forced)."
        elseif which == 4
            "Target f = $(formatted_number(t.parent_value)). Trial f = $(formatted_number(t.trial_value))."
        else
            t.accepted ? "Trial accepted. Its objective is no greater than the target’s." :
                         "Target retained. The trial did not improve its objective."
        end
        if which >= 2
            points[4][] = [point2(t.raw)]
            shifted = ntuple(d -> t.base[d] + t.attraction[d], 2)
            arrow_parts[1][] = [arrow(donor_neg, donor_pos)]
            arrow_parts[2][] = [arrow(shifted, t.raw)]
            if run.strategy == :current_to_best
                arrow_parts[3][] = [arrow(t.base, shifted)]
            end
            if t.raw != t.repaired
                points[5][] = [point2(t.repaired)]
                arrow_parts[4][] = [arrow(t.raw, t.repaired)]
            end
        end
        which >= 3 && (points[6][] = [point2(t.trial)])
        which == 5 && (points[7][] = [point2(t.accepted ? t.trial : t.target)])
        coordinates = reduce(vcat, (g[] for g in points))
        xlo, xhi = extrema(p -> p[1], coordinates)
        ylo, yhi = extrema(p -> p[2], coordinates)
        pad = max(0.06 * minimum(b -> b[2] - b[1], o.bounds), 0.13 * max(xhi - xlo, yhi - ylo))
        limits!(ax, xlo-pad, xhi+pad, ylo-pad, yhi+pad)
        return
    end
    return (; render, strategy, individual, stage)
end
