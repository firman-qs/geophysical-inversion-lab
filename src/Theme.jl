const INK = "#24272A"
const MUTED = "#565D64"
const RULE = "#CDD1D5"
const PANEL = "#FFFFFF"
const CHROME = "#F3F4F5"
const SIDEBAR = "#ECEEF0"
const CONTROL = "#E4E7EA"
const HOVER = "#E8EDF4"
const PRESSED = "#DCE5F1"
const DISABLED = "#81878D"
const ACCENT = "#3264A8"
const BLUE = ACCENT
const ORANGE = "#D97724"
const PURPLE = "#7955A3"
const GREEN = "#348253"
const RED = "#B84A42"
const GRID = "#E8E8E8"
const SPINE = "#929292"
const DE_COLORS = (PURPLE, BLUE, ORANGE)
const TERRAIN = ["#FAFAF8", "#E8EDF1", "#D0DEE9", "#AEC6D9", "#81A3BF", "#5C819F"]

const SPACE_XS = 4
const SPACE_SM = 8
const SPACE_MD = 12
const SPACE_LG = 16
const SPACE_XL = 24
const TYPE_SECONDARY = 12
const TYPE_CONTROL = 13
const TYPE_SECTION = 14
const TYPE_TAB = 14
const TYPE_PLOT = 15
const TYPE_AXIS = 13
const TYPE_TICK = 12
const TICK_LABEL_HEIGHT = Float64(SPACE_LG)
const TICK_LABEL_WIDTH = Float64(SPACE_XL + SPACE_LG)
const TYPE_NUMBER = 13
const CONTROL_HEIGHT = 26
const TAB_HEIGHT = 32
const TABLE_ROW = 23
const CONFIG_WIDTH = 252
const NUMERIC_WIDTH = 72
const CAPTION_WIDTH = 100
const PLOT_LINE = 2
const PLOT_MARKER = 8
const POINT_OUTLINE = 1

lab_theme() = Theme(
    fontsize=TYPE_CONTROL, textcolor=INK, backgroundcolor=CHROME, rowgap=SPACE_SM, colgap=SPACE_SM,
    fonts=(mono="DejaVu Sans Mono",),
    Axis=(backgroundcolor=PANEL, titlesize=TYPE_PLOT, titlefont=:bold, titlecolor=INK,
          xlabelsize=TYPE_AXIS, ylabelsize=TYPE_AXIS, xticklabelsize=TYPE_TICK, yticklabelsize=TYPE_TICK,
          spinewidth=1, topspinevisible=false, rightspinevisible=false,
          leftspinecolor=SPINE, bottomspinecolor=SPINE, xgridcolor=GRID, ygridcolor=GRID,
          xtickcolor=SPINE, ytickcolor=SPINE, xticksize=4, yticksize=4),
    Axis3=(titlesize=TYPE_PLOT, titlefont=:bold, titlecolor=INK, xlabelsize=TYPE_AXIS,
           ylabelsize=TYPE_AXIS, zlabelsize=TYPE_AXIS, xticklabelsize=TYPE_TICK,
           yticklabelsize=TYPE_TICK, zticklabelsize=TYPE_TICK, backgroundcolor=PANEL,
           xgridcolor=GRID, ygridcolor=GRID, zgridcolor=GRID, zticklabelpad=SPACE_XL,
           xypanelcolor=PANEL, yzpanelcolor=PANEL, xzpanelcolor=PANEL,
           xspinecolor_1=SPINE, yspinecolor_1=SPINE, zspinecolor_1=SPINE),
    Label=(color=INK,),
    Box=(cornerradius=0,),
    Button=(buttoncolor=CONTROL, buttoncolor_hover=HOVER, buttoncolor_active=PRESSED,
            labelcolor=INK, labelcolor_hover=INK, labelcolor_active=INK, fontsize=TYPE_CONTROL,
            height=CONTROL_HEIGHT, strokecolor=RULE, strokewidth=1, cornerradius=2,
            padding=(SPACE_MD, SPACE_MD, SPACE_XS, SPACE_XS)),
    Menu=(fontsize=TYPE_CONTROL, textcolor=INK, textpadding=(SPACE_SM, SPACE_SM, SPACE_XS, SPACE_XS),
          height=CONTROL_HEIGHT, cell_color_hover=HOVER, cell_color_active=ACCENT,
          selection_cell_color_inactive=CONTROL, cell_color_inactive_even=PANEL,
          cell_color_inactive_odd=CHROME, dropdown_arrow_color=MUTED, searchable=false),
    Slider=(color_active=ACCENT, color_active_dimmed=ACCENT, color_inactive=RULE, linewidth=4),
    Checkbox=(checkmarkcolor_checked=:white, checkboxcolor_checked=ACCENT, checkboxcolor_unchecked=PANEL,
              size=14, roundness=0.05, checkboxstrokecolor_unchecked=SPINE),
    Textbox=(fontsize=TYPE_NUMBER, font=:mono, textcolor=INK, boxcolor=PANEL, boxcolor_focused=PANEL,
             height=CONTROL_HEIGHT, bordercolor=RULE, bordercolor_focused=ACCENT, cornerradius=2,
             textpadding=(SPACE_SM, SPACE_SM, SPACE_XS, SPACE_XS)),
    Colorbar=(labelsize=TYPE_AXIS, ticklabelsize=TYPE_TICK, labelcolor=MUTED, ticklabelcolor=MUTED,
              width=SPACE_MD),
    Legend=(labelsize=TYPE_SECONDARY, framevisible=true, framecolor=RULE,
            backgroundcolor=(:white, 0.94), padding=(SPACE_XS, SPACE_XS, SPACE_XS, SPACE_XS),
            patchsize=(SPACE_LG, SPACE_MD), colgap=SPACE_SM, rowgap=SPACE_XS),
)
