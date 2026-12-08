# Panels keep the original blocks and event connections. Moving hidden slots
# outside the root viewport also keeps their controls out of hit testing.
function panel_slot(pos, shown; kwargs...)
    return only(layers(pos, (shown,); kwargs...))
end

function sized_panel!(parent, row, content, shown; fallback=CONTROL_HEIGHT, gap=SPACE_XS)
    previous = Ref(-1.)
    onany(shown, content.layoutobservables.autosize; update=true) do visible, size
        height = visible ? ceil(something(size[2], fallback)) : 0.
        if previous[] != height
            previous[] = height
            rowsize!(parent, row, Fixed(height))
            row > 1 && rowgap!(parent, row-1, Fixed(visible ? gap : 0))
        end
    end
end

function disclosure(pos, title, opened)
    caption = lift(opened) do shown
        (shown ? "▾  " : "▸  ") * title
    end
    return button(() -> (opened[] = !opened[]), pos, caption)
end

function configuration_section(grid, row, title; opened=Observable(true))
    disclosure(grid[row, 1], title, opened)
    content = panel_slot(grid[row+1, 1], opened; rowgap=SPACE_XS)
    sized_panel!(grid, row+1, content, opened)
    row > 1 && rowgap!(grid, row-1, Fixed(SPACE_MD))
    return content
end

function toolbar_check(grid, column, title, width; checked=true)
    control = checkbox(grid[1, column], title; checked)
    colsize!(grid, column, Fixed(width))
    return control
end

function panel_pair!(grid, first, second; gap=SPACE_LG)
    onany(first, second; update=true) do left, right
        colsize!(grid, 1, left ? Auto(false) : Fixed(0))
        colsize!(grid, 2, right ? Auto(false) : Fixed(0))
        colgap!(grid, 1, Fixed(left && right ? gap : 0))
    end
end

function focused_pair(first, second, focus; fallback=Observable(false))
    onany(first, second, focus, fallback) do a, b, selected, other
        if selected == :normal && !(a || b || other)
            first[] = true
        end
    end
    left = lift(first, focus) do a, selected
        selected == :left || (selected == :normal && a)
    end
    right = lift(second, focus) do b, selected
        selected == :right || (selected == :normal && b)
    end
    return left, right
end

function focus_menu(grid, column, options)
    label(grid[1, column], "Focus")
    selector = menu(grid[1, column+1], options)
    colsize!(grid, column, Fixed(38))
    colsize!(grid, column+1, Fixed(204))
    return selector
end

function optimizer_workspace(layout)
    bar = layout[1, 1] = GridLayout(; default_colgap=SPACE_SM, halign=:left, tellwidth=false)
    config_open = toolbar_check(bar, 1, "Configuration", 108)
    history_open = toolbar_check(bar, 2, "History", 72)
    diagnostics_open = toolbar_check(bar, 3, "Diagnostics", 90)
    top = layout[2, 1] = GridLayout(; default_colgap=SPACE_MD, tellheight=false)
    Box(top[1, 1]; color=SIDEBAR, visible=config_open, strokewidth=0)
    controls = panel_slot(top[1, 1], config_open; rowgap=SPACE_XS,
                          alignmode=Outside(SPACE_SM, SPACE_SM, SPACE_SM, SPACE_SM))
    controls.valign[] = :top
    Box(top[1, 2]; color=RULE, visible=config_open, width=1, strokewidth=0)
    center = top[1, 3] = GridLayout(; default_rowgap=SPACE_SM, default_colgap=SPACE_LG,
                                   alignmode=Outside(), tellheight=false)
    on(config_open; update=true) do show
        colsize!(top, 1, Fixed(show ? CONFIG_WIDTH : 0))
        colsize!(top, 2, Fixed(show ? 1 : 0))
        colgap!(top, 1, Fixed(0))
        colgap!(top, 2, Fixed(show ? SPACE_MD : 0))
    end
    Box(layout[3, 1]; color=RULE, height=1, strokewidth=0)
    Box(layout[4, 1]; color=SIDEBAR, strokewidth=0)
    rowsize!(layout, 1, Fixed(CONTROL_HEIGHT))
    rowsize!(layout, 2, Auto(false))
    return (; bar, controls, center, playback=layout[4, 1], config_open, history_open, diagnostics_open)
end
