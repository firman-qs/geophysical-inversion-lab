label(pos, text; halign=:left, kwargs...) = Label(pos, text; halign, justification=:left, kwargs...)
section(pos, text) = label(pos, text; fontsize=TYPE_SECTION, font=:bold)
note(pos, text) = label(pos, text; fontsize=TYPE_SECONDARY, color=MUTED, word_wrap=true, tellwidth=false)

function button(action, pos, text; enabled=Observable(true), kwargs...)
    b = Button(pos; label=text, halign=:left, kwargs...)
    on(b.clicks) do _
        enabled[] && action()
    end
    on(enabled) do active
        b.labelcolor[] = b.labelcolor_hover[] = b.labelcolor_active[] = active ? INK : DISABLED
        b.buttoncolor[] = active ? CONTROL : CHROME
        b.buttoncolor_hover[] = active ? HOVER : CHROME
        b.buttoncolor_active[] = active ? PRESSED : CHROME
    end
    return b
end

function menu(pos, choices; default=1, kwargs...)
    selector = Menu(pos; options=collect(choices), default=default, tellwidth=false, kwargs...)
    on(Makie.get_topscene(pos).visible) do shown
        shown || (selector.is_open[] = false)
    end
    return selector
end

function checkbox(pos, text; checked=false)
    grid = pos[] = GridLayout(; default_colgap=SPACE_XS, tellwidth=false)
    c = Checkbox(grid[1, 1]; checked)
    label(grid[1, 2], text; tellwidth=false)
    return c.checked
end

function field(pos, text, initial::T; valid=(_ -> true)) where {T}
    grid = pos[] = GridLayout(; default_rowgap=0, tellwidth=false)
    caption = label(grid[1, 1], text; tellwidth=false)
    value = Observable(initial; ignore_equal_values=true)
    allowed(s) = (x = tryparse(T, s); x !== nothing && isfinite(x) && valid(x))
    box = Textbox(grid[2, 1]; width=Relative(1), tellwidth=false, validator=allowed)
    Makie.set!(box, string(initial))
    on(Makie.get_topscene(pos).visible) do shown
        if !shown && box.focused[]
            Makie.defocus!(box)
        end
    end
    on(box.stored_string) do s
        if s !== nothing && allowed(s)
            value[] = parse(T, s)
        end
    end
    return (; value, box, caption)
end

function enter!(control, value; text=string(value))
    # Update the visible field without triggering its submit callback twice.
    control.box.stored_string.val = text
    control.box.displayed_string[] = text
    control.value[] = value
end

function slider_row(grid, row, text, values, initial; format=x -> @sprintf("%.2f", x), readout=nothing)
    label(grid[row, 1], text)
    s = Slider(grid[row, 2]; range=values, startvalue=initial, tellwidth=false, height=CONTROL_HEIGHT)
    observable = isnothing(readout) ? s.value : readout
    label(grid[row, 3], lift(format, observable); font=:mono, fontsize=TYPE_NUMBER, halign=:right,
          tellwidth=false)
    colsize!(grid, 1, Fixed(CAPTION_WIDTH))
    colsize!(grid, 3, Fixed(NUMERIC_WIDTH))
    return s
end

function slider(pos, text, values, initial; kwargs...)
    grid = pos[] = GridLayout(; default_colgap=SPACE_XS, tellwidth=false)
    return slider_row(grid, 1, text, values, initial; kwargs...)
end

function history_panel(pos, metrics, costs; xlabel)
    grid = pos[] = GridLayout(; default_rowgap=SPACE_XS, default_colgap=SPACE_SM, tellheight=false)
    controls = grid[1, 1] = GridLayout(; default_colgap=SPACE_SM, tellwidth=false)
    metric = menu(controls[1, 1], metrics)
    cost = menu(controls[1, 2], costs)
    logscale = checkbox(controls[1, 3], "Log y"; checked=true)
    colsize!(controls, 3, Fixed(60))
    axis = Axis(grid[2, 1]; title="Convergence History", xlabel,
                xticklabelspace=TICK_LABEL_HEIGHT, yticklabelspace=64.0,
                xtickformat=values -> formatted_number.(values),
                ytickformat=values -> formatted_number.(values))
    rowsize!(grid, 2, Auto(false))
    return (; grid, metric, cost, logscale, axis)
end

function diagnostics_table(pos, headers, rows; numeric=(), widths=(), colors=())
    grid = pos[] = GridLayout(; default_colgap=SPACE_SM, default_rowgap=0, tellwidth=false)
    titles = [label(grid[1, column], header; fontsize=TYPE_SECONDARY, font=:bold, tellwidth=false,
                    halign=column in numeric ? :right : :left) for (column, header) in enumerate(headers)]
    Box(grid[2, 1:length(headers)]; height=1, color=RULE, strokewidth=0)
    cells = [Label[] for _ in 1:rows]
    for row in 1:rows
        for column in eachindex(headers)
            number = column in numeric
            color = column == 1 && row <= length(colors) ? colors[row] : INK
            block = label(grid[row+2, column], ""; fontsize=number ? TYPE_NUMBER : TYPE_SECONDARY,
                font=number ? :mono : :regular, color, tellwidth=false, tellheight=false,
                halign=number ? :right : :left, visible=false)
            push!(cells[row], block)
        end
        rowsize!(grid, row+2, Fixed(0))
    end
    for (column, width) in enumerate(widths)
        isnothing(width) || colsize!(grid, column, Fixed(width))
    end
    rowsize!(grid, 1, Fixed(TABLE_ROW))
    return (; grid, cells, titles, widths, shown=falses(rows), columns=trues(length(headers)))
end

function table_row!(table, row, values)
    show = !isnothing(values)
    if show
        for (cell, value) in zip(table.cells[row], values)
            cell.text[] = value
        end
    end
    if show != table.shown[row]
        for (column, cell) in enumerate(table.cells[row])
            cell.visible[] = show && table.columns[column]
        end
        table.shown[row] = show
        rowsize!(table.grid, row+2, Fixed(show ? TABLE_ROW : 0))
    end
end

function table_column!(table, column, shown)
    shown == table.columns[column] && return
    table.columns[column] = shown
    table.titles[column].visible[] = shown
    for (row, cells) in enumerate(table.cells)
        cells[column].visible[] = shown && table.shown[row]
    end
    colsize!(table.grid, column, Fixed(shown ? table.widths[column] : 0))
end

function selected_legend!(legend, entries, selected)
    legend.entrygroups[] = [(title, group[selected]) for (title, group) in entries]
end

function slot_layout(parent, bbox, shown; rowgap=SPACE_SM, alignmode=Inside())
    effective = lift(&, parent.visible, shown)
    scene = Scene(parent; camera=Makie.campixel!, visible=effective)
    area = lift(bbox, effective) do r, visible
        visible ? r : Rect2f(-20_000, -20_000, Makie.width(r), Makie.height(r))
    end
    layout = GridLayout(; bbox=area, default_rowgap=rowgap, default_colgap=SPACE_MD,
                        alignmode, width=Relative(1), halign=:left)
    colsize!(layout, 1, Auto(false))
    layout.parent = scene
    return layout
end

function layers(pos, states; rowgap=SPACE_SM, alignmode=Inside())
    anchor = Box(pos; color=:transparent, strokewidth=0)
    bbox = anchor.layoutobservables.computedbbox
    return map(visible -> slot_layout(Makie.get_topscene(pos),
                                      bbox, visible; rowgap, alignmode), states)
end

function fit_control_section!(parent, row, first_panel, second_panel, more; fallback)
    allocated = Ref(-1.)
    onany(more, first_panel.layoutobservables.autosize, second_panel.layoutobservables.autosize;
          update=true) do advanced, first_size, second_size
        natural = (advanced ? second_size : first_size)[2]
        height = isnothing(natural) ? fallback : ceil(natural) + SPACE_XS
        if height != allocated[]
            allocated[] = height
            rowsize!(parent, row, Fixed(height))
        end
    end
end

function left_click(action, axis, active)
    on(events(axis).mousebutton; priority=3) do event
        if active[] && event.button == Mouse.left && event.action == Mouse.press &&
                Makie.is_mouseinside(axis.scene) && !ispressed(axis, Keyboard.left_control)
            action(Makie.mouseposition(axis.scene))
            return Consume(true)
        end
        return Consume(false)
    end
end

function fit_lines!(axis, series)
    xs, ys = Float64[], Float64[]
    for line in series, p in line[]
        if all(isfinite, p)
            push!(xs, p[1])
            push!(ys, p[2])
        end
    end
    isempty(xs) && return limits!(axis, 0, 1, 0, 1)
    xlo, xhi = extrema(xs)
    ylo, yhi = extrema(ys)
    ypad = max(0.07 * (yhi - ylo), yhi == ylo ? max(0.3, 0.04abs(ylo)) : 0.)
    limits!(axis, 0, max(1, xhi) * 1.03, ylo - ypad, yhi + ypad)
end

const STATUS_LABEL = Dict(
    :ready => "Paused", :converged => "Converged", :max_iterations => "Iteration limit",
    :diverged => "Diverged", :line_search_failure => "Line-search failure",
    :numerical_failure => "Numerical failure", :max_generations => "Generation limit",
    :max_evaluations => "Evaluation limit",
)

mutable struct Replay{R}
    runs::Vector{R}
    cursor::Int
    transport::Symbol
    last_tick::Float64
    redraw::Function
end

Replay(runs::Vector{R}, redraw) where {R} = Replay(runs, 1, :paused, 0., redraw)

last_cursor(replay) = maximum(r -> length(r.history), replay.runs; init=1)
frame_at(run, cursor) = run.history[min(cursor, length(run.history))]
running(replay) = replay.transport != :paused

function replay_status(replay, run)
    if replay.cursor < length(run.history) || run.status == :ready
        return running(replay) ? "Running" : "Paused"
    end
    return STATUS_LABEL[run.status]
end

function replace_runs!(replay, runs)
    replay.runs = runs
    replay.transport = :paused
    replay.cursor = 1
    replay.redraw()
end

function step_replay!(replay)
    if replay.cursor < last_cursor(replay)
        replay.cursor += 1
        return true
    end
    advanced = false
    for run in replay.runs
        advanced = Lab.advance!(run) | advanced
    end
    advanced && (replay.cursor += 1)
    return advanced
end

function tick_replay!(replay, speed)
    running(replay) || return
    now = time()
    fast = replay.transport == :complete
    now - replay.last_tick < (fast ? 1 / 30 : 1 / speed) && return
    replay.last_tick = now
    for _ in 1:(fast ? 16 : 1)
        if !step_replay!(replay) || (replay.cursor >= last_cursor(replay) &&
                all(run -> run.status != :ready, replay.runs))
            replay.transport = :paused
            break
        end
        time() - now > 0.012 && break
    end
    replay.redraw()
end

function transport_controls(parent, replay, reset; unit, rates)
    grid = parent[] = GridLayout(; default_colgap=SPACE_SM, tellwidth=false, halign=:left)
    previous_enabled = Observable(false)
    advance_enabled = Observable(false)
    play_enabled = Observable(false)
    pause_enabled = Observable(false)
    run_enabled = Observable(false)
    reset_button = button(reset, grid[1, 1], "Reset")
    previous = button(grid[1, 2], "Previous"; enabled=previous_enabled) do
        replay.transport = :paused
        replay.cursor = max(1, replay.cursor - 1)
        replay.redraw()
    end
    next = button(grid[1, 3], "Next"; enabled=advance_enabled) do
        replay.transport = :paused
        step_replay!(replay)
        replay.redraw()
    end
    play = button(grid[1, 4], "Play"; enabled=play_enabled) do
        replay.transport = :play
        replay.last_tick = 0.
        replay.redraw()
    end
    pause = button(grid[1, 5], "Pause"; enabled=pause_enabled) do
        replay.transport = :paused
        replay.redraw()
    end
    run = button(grid[1, 6], "Run"; enabled=run_enabled) do
        replay.transport = :complete
        replay.last_tick = 0.
        replay.redraw()
    end
    label(grid[1, 7], "Rate")
    speed = menu(grid[1, 8], [("$n $rates/s", n) for n in (2, 8, 20, 30)]; default=2)
    colsize!(grid, 8, Fixed(144))
    label(grid[1, 9], unit)
    position = Observable("0")
    label(grid[1, 10], position; font=:mono, fontsize=TYPE_NUMBER, halign=:right, tellwidth=false)
    colsize!(grid, 10, Fixed(52))
    function refresh()
        advance = replay.cursor < last_cursor(replay) || any(r -> r.status == :ready, replay.runs)
        previous_enabled[] = replay.cursor > 1
        advance_enabled[] = advance
        play_enabled[] = advance && !running(replay)
        pause_enabled[] = running(replay)
        run_enabled[] = advance && replay.transport != :complete
        position[] = string(replay.cursor - 1)
    end
    return (; speed=speed.selection, refresh, reset_button, previous, next, play, pause, run, position)
end
