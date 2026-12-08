# Geophysical Inversion Lab

A Julia desktop application for teaching least squares, gradient-based optimization, and differential evolution. The three modules share one GLMakie window and one editable regression dataset.

## Download

Get the archive for your system from the [GitHub Releases](../../releases). The archives bundle the Julia runtime and its pinned dependencies. A separate Julia installation is optional.

| Platform | Download | Launch after extracting |
| --- | --- | --- |
| Linux x86-64 | `geophysical-inversion-lab-linux-x86_64.tar.gz` | Run `./geophysical-inversion-lab` from inside the extracted folder. |
| Windows x86-64 | `geophysical-inversion-lab-windows-x86_64.zip` | Open `GeophysicalInversionLab.exe` from inside the extracted folder. |

Keep the launcher beside the bundled `app`, `runtime`, and `depot` directories. Use a desktop session and a graphics driver with OpenGL 3.3 or later. The first launch can take several minutes while Julia compiles graphics dependencies. A window of approximately 1280 × 800 or larger leaves room for the three-strategy comparison.

## Screenshots

### Least Squares

Adjust the intercept and slope, visualize the squared residuals, and compare the current model with the direct least-squares solution.

![Least Squares with observed and predicted data, squared residuals, and objective contours](docs/screenshots/least-squares.png)

### Gradient-Based Optimization

Compare gradient descent and conjugate gradient on a shared objective, inspect their search paths, and replay convergence.

![Gradient-Based Optimization with a contour, a surface, and convergence history](docs/screenshots/gradient-optimization.png)

### Differential Evolution

Compare three mutation strategies from the same seeded population, or focus one strategy and inspect its mutation steps.

![Differential Evolution with three population panels and shared convergence history](docs/screenshots/differential-evolution.png)

## Run from source

Use Julia 1.13.2 for the pinned environment. Run the following commands from the project directory.

```sh
julia --project=. -e 'using Pkg; Pkg.instantiate()'
julia --project=. main.jl
```

Run the numerical tests from a graphical or headless session.

```sh
julia --project=. -e 'using Pkg; Pkg.test()'
```

Release builds run on Linux and Windows and package each platform’s runtime and dependencies with its launcher. The tagged workflow publishes both archives and their SHA-256 checksums to GitHub Releases. See the [release workflow](.github/workflows/release.yml).

## Display and rendering

Linux Wayland sessions use GLFW’s automatic platform selection. On the tested Sway 1.2× output, native Wayland matched the GLMakie framebuffer to the compositor’s pixel density while keeping the logical application size. The previous XWayland window reported 1.0× and Sway scaled that lower-resolution window buffer.

Automatic density and FXAA are the defaults. Choose a preset before launch. Standard renders at one pixel per logical unit and costs less on high-density displays. High uses two pixels per logical unit and may cost more without improving the final display.

```sh
GEO_RENDER_QUALITY=standard julia --project=. main.jl
GEO_RENDER_QUALITY=high julia --project=. main.jl
GEO_RENDER_FXAA=false julia --project=. main.jl
JULIA_GLFW_PLATFORM=x11 julia --project=. main.jl
```

The X11 command is a compatibility fallback. On a fractionally scaled XWayland window, increasing the internal render density still leaves the compositor enlarging the native window buffer. Restart the application to change the rendering options. The tested GLFW build emitted a native Wayland compose-table warning under `C.UTF-8`. On systems with the standard X11 compose file, the following per-process setting resolved that warning.

```sh
XCOMPOSEFILE=/usr/share/X11/locale/en_US.UTF-8/Compose julia --project=. main.jl
```

## Classroom walkthrough

- **Least Squares.** Move the intercept and slope or click in model space. The left plot shows the observed and predicted data. The equal-scale blue and red squares represent positive and negative vertical residuals, and their total area is the SSE. The data viewport stays fixed as the model changes. Use **Fit Data** for the current observations, **Fit All** for the model and visible residual squares, or **Reset View** for the original frame. Clear **Lock View** to pan or zoom. Drag an observed point vertically to test how an outlier changes the landscape. Use **Find Optimal Model** to display the direct reference solution.
- **Gradient-Based Optimization.** Click the landscape or enter an initial model. The comparison starts both methods at the same model. Switch between iteration and evaluation counts to compare the path and computational cost. Open **Advanced Settings** for the nonlinear CG rule, line search, and rotated ellipsoid controls. Use **Exact quadratic search** on the rotated ellipsoid to compare orthogonality and Hessian conjugacy. Drag the benchmark surface to rotate it and scroll to zoom.
- **Differential Evolution.** Compare the three strategies from the same seeded population. Select **Mutation Inspection**, advance at least one generation, pick a strategy and individual, and step through its recorded donor selection, mutation, crossover, evaluation, and selection. Use **Previous** and **Next** to replay stored generations.

Use the panel checkboxes to release unused plot or configuration space. **Focus** temporarily gives one plot the available space and **Default layout** restores the panel selections. In the DE comparison, focusing one strategy keeps the hidden strategies in the same run. **Details** shows the additional gradient diagnostics. Commit numeric text fields with Enter. **Play** advances at the selected rate. **Run** batches steps while yielding between display updates. Changing tabs pauses playback and preserves each tab’s current settings and history. Editing the shared observations resets any optimizer currently using the regression objective.

The [algorithm notes](docs/algorithms.md) describe the equations, numerical choices, and diagnostics. The core and algorithms in `src/Core` and `src/Algorithms` run independently of the desktop plotting code.
