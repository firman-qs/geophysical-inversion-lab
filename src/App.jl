module InversionApp

Base.Experimental.@optlevel 1

include("Rendering.jl")
Rendering.configure_platform!()

using GLMakie, LaTeXStrings, LinearAlgebra, Printf, Statistics
import GLMakie: Makie
import GeophysicalInversionLab as Lab

include("Theme.jl")
include("Visualization/Controls.jl")
include("Visualization/Panels.jl")
include("Visualization/RegressionViewport.jl")
include("Visualization/Landscape.jl")
include("Views/LeastSquaresView.jl")
include("Views/GradientOptimizationView.jl")
include("Views/MutationInspector.jl")
include("Views/DifferentialEvolutionView.jl")

const TAB_NAMES = ("Least Squares", "Gradient-Based Optimization", "Differential Evolution")

function build_app(; size=(1380, 900))
    return with_theme(lab_theme()) do
        figure = Figure(; size, figure_padding=SPACE_MD, backgroundcolor=CHROME)
        tabs = figure[1, 1] = GridLayout(; default_colgap=SPACE_XS, default_rowgap=0,
                                         halign=:left, tellwidth=false)
        choices = Observable(1; ignore_equal_values=true)
        visible = ntuple(i -> lift(==(i), choices), 3)
        buttons = map(1:3) do i
            tab = button(() -> (choices[] = i), tabs[1, i], TAB_NAMES[i];
                         fontsize=TYPE_TAB, height=TAB_HEIGHT)
            Box(tabs[2, i]; color=lift(on -> on ? ACCENT : RULE, visible[i]), height=2, strokewidth=0)
            tab
        end
        on(choices; update=true) do i
            for (j, tab) in enumerate(buttons)
                tab.buttoncolor[] = i == j ? PANEL : CONTROL
            end
        end
        rowgap!(figure.layout, SPACE_SM)
        layouts = layers(figure[2, 1], visible)

        synthetic = Lab.regression_data(12, 31)
        data = Observable(Lab.Regression(synthetic.x, Lab.observations(synthetic, 0.44)))
        original_view = Observable(observation_limits(data[]))
        shared_objective = lift(d -> Lab.objective(:least_squares, d), data)
        cache = Dict{Symbol, Tuple{Lab.Objective, LandscapeGrid}}()
        least_squares = least_squares_view(layouts[1], data, original_view, shared_objective, cache, visible[1])
        gradient = gradient_view(layouts[2], data, original_view, shared_objective, cache, visible[2])
        evolution = evolution_view(layouts[3], data, original_view, shared_objective, cache, visible[3])
        return (; figure, choices, buttons, data, shared_objective, least_squares, gradient, evolution)
    end
end

function launch()
    rendering = Rendering.screen_options(Makie.automatic)
    GLMakie.activate!(; rendering...)
    app = build_app()
    window = display(GLMakie.Screen(; title="Geophysical Inversion Lab", rendering...), app.figure)
    views = (app.least_squares, app.gradient, app.evolution)
    clock = Timer(0.033; interval=0.033) do _
        isopen(window) && views[app.choices[]].tick()
    end
    try
        wait(window)
    finally
        close(clock)
    end
    return
end

end
