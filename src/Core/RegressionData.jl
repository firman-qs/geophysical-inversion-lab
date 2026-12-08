const ModelPoint = NTuple{2, Float64}
const Bounds2 = NTuple{2, Tuple{Float64, Float64}}

struct SyntheticData
    x::Vector{Float64}
    clean::Vector{Float64}
    noise::Vector{Float64}
end

function regression_data(count::Integer, seed::Integer)
    count >= 2 || throw(ArgumentError("At least two observations are required."))
    rng = Xoshiro(seed)
    x = collect(range(-2.8, 2.8; length=count))
    return SyntheticData(x, 0.7 .+ 0.75 .* x, randn(rng, count))
end

function observations(data::SyntheticData, amplitude::Real, edits=zeros(length(data.x)))
    isfinite(amplitude) && amplitude >= 0 || throw(ArgumentError("Noise must be finite and nonnegative."))
    return data.clean .+ amplitude .* data.noise .+ edits
end

struct Regression
    x::Vector{Float64}
    y::Vector{Float64}
    G::Matrix{Float64}
    H::Matrix{Float64}
    q::Vector{Float64}
    optimum::Vector{Float64}
    full_rank::Bool
end

function Regression(x, y)
    length(x) == length(y) >= 2 || throw(ArgumentError("Supply at least two paired observations."))
    all(isfinite, x) && all(isfinite, y) || throw(ArgumentError("Observations must be finite."))
    xx, yy = collect(Float64, x), collect(Float64, y)
    G = hcat(ones(length(xx)), xx)
    return Regression(xx, yy, G, 2 * (G' * G), 2 * (G' * yy), G \ yy, rank(G) == 2)
end

direct_solution(data::Regression) = copy(data.optimum)
predict(model, x::Real) = muladd(model[2], x, model[1])

function sse(data::Regression, model)
    return sum(i -> abs2(data.y[i] - predict(model, data.x[i])), eachindex(data.x))
end

"""The first edge is the vertical residual, and the horizontal side is |residual|."""
function residual_square(x, predicted, observed)
    lateral = x + abs(observed - predicted)
    return ((x, predicted), (x, observed), (lateral, observed), (lateral, predicted))
end
