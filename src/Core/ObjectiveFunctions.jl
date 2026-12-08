const OBJECTIVE_KEYS = (:least_squares, :sphere, :ellipsoid, :rosenbrock, :himmelblau, :rastrigin)
const OBJECTIVE_NAMES = ("Linear least squares", "Sphere", "Rotated ellipsoid", "Rosenbrock", "Himmelblau", "Rastrigin")

struct Quadratic
    H::Matrix{Float64}
    q::Vector{Float64}
end

struct Objective{F, G, H}
    key::Symbol
    name::String
    expression::String
    value::F
    gradient::G
    hessian::H
    quadratic::Union{Quadratic, Nothing}
    domain::Bounds2
    bounds::Bounds2
    minimizers::Vector{ModelPoint}
    minimum::Float64
    initial::ModelPoint
    recommended_rate::Float64
    classification::String
    explanation::String
end

function benchmark(key, expression, f, g, h, domain, minima, initial, rate, classification, explanation;
                   quadratic=nothing)
    name = OBJECTIVE_NAMES[findfirst(==(key), OBJECTIVE_KEYS)]
    return Objective(key, name, expression, f, g, h, quadratic, domain, domain,
                     collect(minima), 0.0, initial, rate, classification, explanation)
end

function objective(key::Symbol, data::Union{Regression, Nothing}=nothing; condition=100.0, angle=30.0)
    if key == :least_squares
        isnothing(data) && throw(ArgumentError("Least squares requires the shared observations."))
        a, b = data.optimum
        domain = ((min(-4., a - 1), max(4., a + 1)), (min(-3., b - 1), max(3., b + 1)))
        quadratic = data.full_rank ? Quadratic(data.H, data.q) : nothing
        classification = data.full_rank ? "Convex · unique minimizer" : "Convex · rank deficient"
        explanation = data.full_rank ?
            "A linear forward model produces a quadratic full sum of squared errors." :
            "The observations admit a line of minimizing models. The direct solve shows one representative."
        return Objective(key, first(OBJECTIVE_NAMES), raw"\Phi(a,b)=\sum_i [y_i-(bx_i+a)]^2",
            m -> sse(data, m), m -> 2 * (data.G' * (data.G * collect(m) - data.y)), m -> data.H,
            quadratic, domain, domain, [Tuple(data.optimum)], sse(data, data.optimum),
            (-2., 1.8), 0.006, classification, explanation)
    elseif key == :sphere
        H = [2. 0.; 0. 2.]
        return benchmark(key, raw"f(x,y)=x^2+y^2", m -> abs2(m[1]) + abs2(m[2]),
            m -> [2m[1], 2m[2]], m -> H, ((-5., 5.), (-5., 5.)),
            [(0., 0.)], (-3.5, 3.), 0.2, "Convex · isotropic",
            "All directions have the same curvature.", quadratic=Quadratic(H, zeros(2)))
    elseif key == :ellipsoid
        isfinite(condition) && condition >= 1 && isfinite(angle) ||
            throw(ArgumentError("Use a finite angle and a condition number of at least one."))
        c, s = cosd(angle), sind(angle)
        R = [c s; -s c]
        H = 2 * R' * Diagonal([1., Float64(condition)]) * R
        return benchmark(key, raw"f(x,y)=u^2+\kappa v^2", m -> begin
                x, y = m
                (c*x + s*y)^2 + condition * (-s*x + c*y)^2
            end, m -> H * collect(m), m -> H, ((-5., 5.), (-5., 5.)),
            [(0., 0.)], (-3., 3.5), 0.4 / condition, "Convex · variable conditioning",
            "Rotation changes the orientation of the valley. κ sets the ratio of curvatures.",
            quadratic=Quadratic(H, zeros(2)))
    elseif key == :rosenbrock
        return benchmark(key, raw"f(x,y)=(1-x)^2+100(y-x^2)^2",
            m -> (1-m[1])^2 + 100(m[2]-m[1]^2)^2,
            m -> begin
                x, y = m
                r = y-x^2
                [2(x-1)-400x*r, 200r]
            end,
            m -> [2-400m[2]+1200m[1]^2 -400m[1]; -400m[1] 200.],
            ((-2., 2.), (-1., 3.)), [(1., 1.)], (-1.2, 1.), 0.0008,
            "Nonconvex · one minimizer", "The narrow, curved valley tests how search directions adapt.")
    elseif key == :himmelblau
        return benchmark(key, raw"f(x,y)=(x^2+y-11)^2+(x+y^2-7)^2",
            m -> (m[1]^2 + m[2] - 11)^2 + (m[1] + m[2]^2 - 7)^2,
            m -> begin
                x, y = m
                a, b = x^2+y-11, x+y^2-7
                [4x*a+2b, 2a+4y*b]
            end,
            m -> begin
                x, y = m
                [12x^2+4y-42 4(x+y); 4(x+y) 12y^2+4x-26]
            end,
            ((-6., 6.), (-6., 6.)),
            [(3., 2.), (-2.80511808695, 3.13131251825), (-3.77931025338, -3.28318599129),
             (3.58442834033, -1.84812652696)],
            (-1.5, 1.5), 0.006, "Nonconvex · four global minimizers",
            "Different basins can lead to different models with the same minimum objective value.")
    elseif key == :rastrigin
        return benchmark(key, raw"f(x,y)=20+x^2+y^2-10\cos(2\pi x)-10\cos(2\pi y)",
            m -> sum(x -> x^2 + 20sinpi(x)^2, m),
            m -> [2x+20π*sinpi(2x) for x in m],
            m -> Matrix(Diagonal([2+40π^2*cospi(2x) for x in m])),
            ((-5.12, 5.12), (-5.12, 5.12)), [(0., 0.)], (3.6, -2.8), 0.002,
            "Nonconvex · highly multimodal", "Small gradients occur in many basins with suboptimal objective values.")
    end
    throw(ArgumentError("Unknown objective: $key"))
end

function nearest_minimum(o::Objective, model)
    if o.key == :least_squares && isnothing(o.quadratic)
        # The minimizers form a line. Project the model displacement onto the
        # rank-one range of the Hessian to measure distance to that line.
        difference = collect(model) - collect(only(o.minimizers))
        H = o.hessian(model)
        return norm(H * difference) / opnorm(H)
    end
    return minimum(p -> hypot(model[1] - p[1], model[2] - p[2]), o.minimizers)
end

objective_gap(o::Objective, value) = max(0., value - o.minimum)
