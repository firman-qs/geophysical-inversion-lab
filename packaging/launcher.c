#define _XOPEN_SOURCE 700
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int main(int argc, char **argv) {
    char root[PATH_MAX];
    if (!realpath("/proc/self/exe", root)) {
        perror("Cannot locate Geophysical Inversion Lab");
        return 1;
    }
    *strrchr(root, '/') = '\0';

    const char *home = getenv("HOME");
    if (!home || !*home) {
        fputs("Set HOME to a writable user directory before launching.\n", stderr);
        return 1;
    }
    char julia[PATH_MAX], project[PATH_MAX], entry[PATH_MAX], depot[2 * PATH_MAX];
    if (snprintf(julia, sizeof julia, "%s/runtime/bin/julia", root) >= (int)sizeof julia ||
        snprintf(project, sizeof project, "--project=%s/app", root) >= (int)sizeof project ||
        snprintf(entry, sizeof entry, "%s/app/main.jl", root) >= (int)sizeof entry ||
        snprintf(depot, sizeof depot, "%s/.geophysical-inversion-lab:%s/depot:", home, root) >= (int)sizeof depot) {
        fputs("The application or home directory path is too long.\n", stderr);
        return 1;
    }
    if (setenv("JULIA_DEPOT_PATH", depot, 1) || setenv("JULIA_LOAD_PATH", "@:@stdlib", 1)) {
        perror("Cannot configure the bundled Julia runtime");
        return 1;
    }
    if (argc == 2 && strcmp(argv[1], "--check") == 0) {
        execl(julia, julia, "--startup-file=no", project, "--compiled-modules=no", "-e",
              "using GeophysicalInversionLab; @assert Base.find_package(\"GLMakie\") !== nothing",
              (char *)NULL);
    } else {
        execl(julia, julia, "--startup-file=no", project, entry, (char *)NULL);
    }
    perror("Cannot start the bundled Julia runtime");
    return 1;
}
