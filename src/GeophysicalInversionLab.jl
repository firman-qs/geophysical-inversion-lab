module GeophysicalInversionLab

using LinearAlgebra, Random, Statistics

include("Core/RegressionData.jl")
include("Core/ObjectiveFunctions.jl")
include("Algorithms/LineSearch.jl")
include("Algorithms/GradientMethods.jl")
include("Algorithms/DifferentialEvolution.jl")

end
