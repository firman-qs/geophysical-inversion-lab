# Geophysical Inversion Lab 

> Not geophysical yet, huwehuwe-it's just a general inversion/optimization tool for now, though I'll be adding geophysical models gradually.

A Julia desktop app for exploring least squares, gradient descent and conjugate gradient, and differential evolution.

## Download and run

Get the archive for your system from [GitHub Releases](https://github.com/firman-qs/geophysical-inversion-lab/releases). Extract the full archive before launching.

| Platform | Launcher inside the extracted folder |
| --- | --- |
| Linux x86-64 | `./geophysical-inversion-lab` |
| Windows x86-64 | `GeophysicalInversionLab.exe` |

Both bundles include Julia. The app requires an OpenGL 3.3 or newer driver. The first launch can take several minutes.

## Screenshots

### Least Squares

![Least Squares with regression, squared residuals, and objective contours](screenshots/least-squares.png)

### Gradient-Based Optimization

![Gradient descent and conjugate gradient paths with convergence history](screenshots/gradient-optimization.png)

### Differential Evolution

![Three differential evolution strategies with shared convergence history](screenshots/differential-evolution.png)

## Run from source

Use Julia 1.13.2. From the project directory:

```sh
julia --project=. -e 'using Pkg; Pkg.instantiate()'
julia --project=. main.jl
```

Run the tests with `julia --project=. -e 'using Pkg; Pkg.test()'`.
