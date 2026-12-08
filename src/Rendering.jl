module Rendering

# GLFW.jl selects its platform during initialization, before GLMakie can open
# a screen. On Linux GLFW.jl normally requests X11 explicitly. Let GLFW select
# the available platform on a Wayland session, but respect an explicit override.
function configure_platform!()
    if Sys.islinux() && get(ENV, "XDG_SESSION_TYPE", "") == "wayland" &&
            !isempty(get(ENV, "WAYLAND_DISPLAY", "")) && !haskey(ENV, "JULIA_GLFW_PLATFORM")
        ENV["JULIA_GLFW_PLATFORM"] = "auto"
    end
end

function screen_options(automatic; quality=get(ENV, "GEO_RENDER_QUALITY", "automatic"),
                        antialias=get(ENV, "GEO_RENDER_FXAA", "true"))
    density = if quality == "automatic"
        automatic
    elseif quality == "standard"
        1.0
    elseif quality == "high"
        2.0
    else
        throw(ArgumentError("GEO_RENDER_QUALITY must be automatic, standard, or high."))
    end
    fxaa = tryparse(Bool, antialias)
    fxaa === nothing && throw(ArgumentError("GEO_RENDER_FXAA must be true or false."))
    # Keep window sizing independent of the optional framebuffer override.
    return (; scalefactor=automatic, px_per_unit=density, fxaa)
end

end
