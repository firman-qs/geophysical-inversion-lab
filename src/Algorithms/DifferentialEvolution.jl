const DE_STRATEGIES = (:rand, :best, :current_to_best)
const DE_NAMES = ("DE/rand/1/bin", "DE/best/1/bin", "DE/current-to-best/1/bin")

struct TrialTrace
    donors::Vector{Int}
    target::ModelPoint
    base::ModelPoint
    best::ModelPoint
    difference::ModelPoint
    scaled_difference::ModelPoint
    attraction::ModelPoint
    raw::ModelPoint
    repaired::ModelPoint
    trial::ModelPoint
    mask::NTuple{2, Bool}
    forced::Int
    parent_value::Float64
    trial_value::Float64
    accepted::Bool
end

struct DEFrame
    generation::Int
    population::Matrix{Float64}
    values::Vector{Float64}
    best::Int
    evaluations::Int
    accepted::Int
    traces::Vector{TrialTrace}
end

mutable struct DERun{O <: Objective, R <: AbstractRNG}
    objective::O
    strategy::Symbol
    rng::R
    F::Float64
    CR::Float64
    max_generations::Int
    max_evaluations::Int
    history::Vector{DEFrame}
    status::Symbol
end

valid_bounds(bounds) = all(limit -> all(isfinite, limit) && limit[1] < limit[2] &&
    isfinite(2 * (limit[2] - limit[1])), bounds)

function initial_population(bounds::Bounds2, size::Integer, seed::Integer)
    size >= 4 || throw(ArgumentError("All strategies require a population of at least four."))
    valid_bounds(bounds) || throw(ArgumentError("Each bound requires a finite positive width."))
    rng = Xoshiro(seed)
    return [bounds[d][1] + rand(rng) * (bounds[d][2] - bounds[d][1]) for d in 1:2, _ in 1:size]
end

function DERun(o::Objective, population, strategy::Symbol, seed::Integer; F=0.8, CR=0.9,
               generations=200, evaluations=100_000)
    count = size(population, 2)
    size(population, 1) == 2 && count >= 4 || throw(ArgumentError("Supply at least four two-parameter individuals."))
    strategy_id = findfirst(==(strategy), DE_STRATEGIES)
    isnothing(strategy_id) && throw(ArgumentError("Unknown DE strategy."))
    0 < F <= 2 && 0 <= CR <= 1 && generations >= 1 && evaluations >= count ||
        throw(ArgumentError("Invalid DE weights or budgets."))
    valid_bounds(o.bounds) || throw(ArgumentError("Each bound requires a finite positive width."))
    all(o.bounds[d][1] <= population[d, i] <= o.bounds[d][2] for d in 1:2, i in 1:count) ||
        throw(ArgumentError("The initial population must lie within the search bounds."))
    parent = Matrix{Float64}(population)
    values = [o.value((parent[1, i], parent[2, i])) for i in 1:count]
    frame = DEFrame(0, parent, values, argmin(values), count, 0, TrialTrace[])
    # Use the same strategy-specific stream in single and comparison modes.
    rng = Xoshiro(UInt64(seed) ⊻ (0x9e3779b97f4a7c15 * UInt64(strategy_id)))
    status = all(isfinite, values) ? :ready : :numerical_failure
    return DERun(o, strategy, rng, F, CR, generations, evaluations, [frame], status)
end

@inline individual(frame::DEFrame, i) = (frame.population[1, i], frame.population[2, i])

"""Fold any finite overshoot back into [lo, hi], even after multiple crossings."""
function reflect(x, lo, hi)
    lo <= x <= hi && return x
    width = hi - lo
    phase = mod(x - lo, 2width)
    return clamp(lo + min(phase, 2width - phase), lo, hi)
end

function draw_donors(rng, count, target, excluded, needed)
    donors = Int[]
    sizehint!(donors, needed)
    while length(donors) < needed
        index = rand(rng, 1:count)
        if index != target && index != excluded && index ∉ donors
            push!(donors, index)
        end
    end
    return donors
end

function de_trial(run, parent, i)
    target, best = individual(parent, i), individual(parent, parent.best)
    random_base = run.strategy == :rand
    donors = draw_donors(run.rng, length(parent.values), i, random_base ? 0 : parent.best, random_base ? 3 : 2)
    current_to_best = run.strategy == :current_to_best
    base = random_base ? individual(parent, donors[1]) : current_to_best ? target : best
    pos, neg = individual(parent, donors[end-1]), individual(parent, donors[end])
    difference = ntuple(d -> pos[d] - neg[d], 2)
    scaled = ntuple(d -> run.F * difference[d], 2)
    attraction = current_to_best ? ntuple(d -> run.F * (best[d] - target[d]), 2) : (0., 0.)
    raw = ntuple(d -> base[d] + attraction[d] + scaled[d], 2)
    repaired = ntuple(d -> reflect(raw[d], run.objective.bounds[d]...), 2)
    forced = rand(run.rng, 1:2)
    mask = ntuple(d -> rand(run.rng) <= run.CR || d == forced, 2)
    trial = ntuple(d -> mask[d] ? repaired[d] : target[d], 2)
    fitness = run.objective.value(trial)
    parent_value = parent.values[i]
    return TrialTrace(donors, target, base, best, difference, scaled, attraction, raw, repaired,
                      trial, mask, forced, parent_value, fitness, isfinite(fitness) && fitness <= parent_value)
end

function advance!(run::DERun)
    run.status == :ready || return false
    parent = last(run.history)
    count = length(parent.values)
    if parent.evaluations + count > run.max_evaluations
        run.status = :max_evaluations
        return false
    end
    population, values = copy(parent.population), copy(parent.values)
    traces = Vector{TrialTrace}(undef, count)
    accepted = 0
    for i in 1:count
        trace = traces[i] = de_trial(run, parent, i)
        if trace.accepted
            population[1, i], population[2, i] = trace.trial
            values[i] = trace.trial_value
            accepted += 1
        end
    end
    generation = parent.generation + 1
    evaluations = parent.evaluations + count
    push!(run.history, DEFrame(generation, population, values, argmin(values), evaluations, accepted, traces))
    if all(t -> !isfinite(t.trial_value), traces)
        run.status = :numerical_failure
    elseif generation >= run.max_generations
        run.status = :max_generations
    elseif evaluations + count > run.max_evaluations
        run.status = :max_evaluations
    end
    return true
end

inspect_trial(frame::DEFrame, i::Integer) = frame.traces[i]

centroid(frame::DEFrame) = ntuple(d -> mean(view(frame.population, d, :)), 2)

function diversity(frame::DEFrame, bounds; normalized=false)
    center = centroid(frame)
    scale = normalized ? ntuple(d -> bounds[d][2] - bounds[d][1], 2) : (1., 1.)
    return sqrt(sum(i -> sum(d -> abs2((frame.population[d, i] - center[d]) / scale[d]), 1:2),
                    eachindex(frame.values)) / length(frame.values))
end
