# Run with a dedicated build depot outside the staging directory.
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

# Package source and native libraries without copying compilation caches.
depot = joinpath(destination, "depot")
mkpath(depot)
for directory in ("packages", "artifacts")
    cp(joinpath(first(DEPOT_PATH), directory), joinpath(depot, directory))
end
