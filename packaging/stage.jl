# Run with an empty JULIA_DEPOT_PATH pointing into the staging directory.
using Pkg

length(ARGS) == 1 || error("Usage: julia packaging/stage.jl STAGING_DIRECTORY")
destination = abspath(only(ARGS))
source = dirname(@__DIR__)
app = joinpath(destination, "app")
mkpath(app)

for file in ("Project.toml", "Manifest.toml", "main.jl", "README.md", "screenshots", "src")
    cp(joinpath(source, file), joinpath(app, file))
end
cp(dirname(Sys.BINDIR), joinpath(destination, "runtime"); follow_symlinks=false)

Pkg.activate(app)
Pkg.instantiate(; allow_autoprecomp=false)

# Keep dependency source and platform artifacts in the portable depot.
depot = joinpath(destination, "depot")
for directory in ("registries", "logs", "compiled", "scratchspaces")
    rm(joinpath(depot, directory); recursive=true, force=true)
end
