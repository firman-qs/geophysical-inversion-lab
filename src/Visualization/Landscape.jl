struct LandscapeGrid
    x::Vector{Float64}
    y::Vector{Float64}
    values::Matrix{Float64}
end

function landscape_grid(o; resolution=91)
    x, y = map(o.domain) do (lo, hi)
        collect(range(lo, hi; length=resolution))
    end
    return LandscapeGrid(x, y, [o.value((a, b)) for a in x, b in y])
end

display_value(f, logview) = logview ? log1p(max(0., f)) / log(10) : f
f_label(o) = o.key == :least_squares ? "Φ (SSE)" : "f"
function landscape_label(o, logview)
    f = o.key == :least_squares ? "Φ" : "f"
    return logview ? "log₁₀(1 + $f)" : f_label(o)
end

function landscape_axes!(ax, o)
    ax.xlabel[] = o.key == :least_squares ? L"\mathrm{Intercept}\ a" : L"x"
    ax.ylabel[] = o.key == :least_squares ? L"\mathrm{Slope}\ b" : L"y"
    limits!(ax, o.domain[1]..., o.domain[2]...)
end

function matched_plot_height(axis, paired)
    height = Observable{Union{Fixed, Auto}}(Auto(false))
    onany(Makie.viewport(axis.scene), paired; update=true) do rect, together
        pixels = Makie.height(rect)
        height[] = together && pixels > 1 ? Fixed(pixels) : Auto(false)
    end
    return height
end

function landscape_colorbar(pos, viewport, source, caption)
    # Reserve the tick and label column but start the colorbar at the actual
    # plot edge. DataAspect can leave slack inside a wider grid column.
    Box(pos; width=80, color=:transparent, strokewidth=0)
    area = lift(viewport) do rect
        x = Makie.origin(rect)[1] + Makie.width(rect) + SPACE_SM
        y = Makie.origin(rect)[2]
        Rect2f(x, y, SPACE_MD, max(1, Makie.height(rect)))
    end
    return Colorbar(Makie.get_topscene(pos), source; bbox=area, label=caption, tellheight=false)
end

function terrain_data(grid, logview)
    values = lift((g, logarithmic) -> display_value.(g.values, logarithmic), grid, logview)
    x = lift(g -> g.x, grid)
    y = lift(g -> g.y, grid)
    scale = lift(values) do z
        lo, hi = extrema(z)
        (lo, hi > lo ? hi : lo + 1)
    end
    levels = lift(scale, logview) do (lo, hi), logarithmic
        spacing = range(0, 1; length=10)[2:end-1]
        fractions = logarithmic ? spacing : spacing .^ 1.4
        return lo .+ (hi - lo) .* fractions
    end
    return (; x, y, values, scale, levels)
end

function landscape!(axis, terrain; labels=Observable(false))
    (; x, y, values, scale, levels) = terrain
    heat = heatmap!(axis, x, y, values; colormap=TERRAIN, colorrange=scale, interpolate=true)
    contour!(axis, x, y, values; levels, color=(INK, 0.52), linewidth=POINT_OUTLINE,
             labels, labelsize=TYPE_TICK)
    return heat
end

const P2 = Point2f
point2(x) = P2(x[1], x[2])
empty2() = P2[]

function minima_plot!(axis, objective, shown)
    points = lift(o -> point2.(o.minimizers), objective)
    return scatter!(axis, points; color=GREEN, marker=:diamond, markersize=14,
                    strokecolor=:white, strokewidth=1, visible=shown)
end

function regression_panel!(axis, data, original_view, models, colors; names=String[])
    scatter!(axis, lift(d -> P2.(d.x, d.y), data);
             color=INK, markersize=PLOT_MARKER+1, strokecolor=:white, strokewidth=POINT_OUTLINE, label="Observed")
    for (i, model) in enumerate(models)
        points = lift(data, model) do d, m
            isnothing(m) && return empty2()
            [P2(x, Lab.predict(m, x)) for x in extrema(d.x)]
        end
        lines!(axis, points; color=colors[i], linewidth=PLOT_LINE, label=i <= length(names) ? names[i] : "Best fit")
    end
    regression_viewport!(axis, original_view)
    axislegend(axis; position=:lt)
end

function formatted_number(x)
    return isfinite(x) ? @sprintf("%.4g", x) : "-"
end

function cached_grid!(cache, objective)
    previous = get(cache, objective.key, nothing)
    if previous !== nothing && previous[1] === objective
        return previous[2]
    end
    grid = landscape_grid(objective)
    cache[objective.key] = (objective, grid)
    return grid
end

const P3 = Point3f
const Arrow2 = Tuple{P2, Vec2f}
arrow(from, to) = (point2(from), Vec2f(to[1] - from[1], to[2] - from[2]))

function vector_arrows!(axis, arrows; color, visible=Observable(true))
    # Keep Makie's arrow mesh recipe supplied with a concrete mesh even when
    # there is no drawable direction. The placeholder is hidden.
    drawable = lift(v -> filter(a -> all(isfinite, a[2]) && !iszero(a[2]), v), arrows)
    starts = lift(v -> isempty(v) ? [P2(0, 0)] : P2[first(a) for a in v], drawable)
    deltas = lift(v -> isempty(v) ? [Vec2f(1, 0)] : Vec2f[last(a) for a in v], drawable)
    shown = lift((v, enabled) -> enabled && !isempty(v), drawable, visible)
    return arrows2d!(axis, starts, deltas; color, visible=shown,
                     tipwidth=9, tiplength=10, shaftwidth=1.8)
end

function model_text(model)
    return @sprintf("(%.4g, %.4g)", model[1], model[2])
end

log_history(value, logarithmic) =
    logarithmic && isfinite(value) ? log10(max(1e-14, value)) : value

history_label(name, logarithmic) = logarithmic ? "log₁₀($name)" : name

function objective_menu(pos; default=1)
    return menu(pos, zip(Lab.OBJECTIVE_NAMES, Lab.OBJECTIVE_KEYS); default)
end
