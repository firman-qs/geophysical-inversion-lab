using System;
using System.Diagnostics;
using System.IO;

internal static class Launcher
{
    private static int Main(string[] args)
    {
        var root = AppDomain.CurrentDomain.BaseDirectory;
        var app = Path.Combine(root, "app");
        var cache = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "GeophysicalInversionLab", "depot");
        var invocation = (args.Length == 1 && args[0] == "--check")
            ? "--compiled-modules=no -e \"using GeophysicalInversionLab; @assert Base.find_package(\\\"GLMakie\\\") !== nothing\""
            : "\"" + Path.Combine(app, "main.jl") + "\"";
        var start = new ProcessStartInfo(
            Path.Combine(root, "runtime", "bin", "julia.exe"),
            "--startup-file=no --project=\"" + app + "\" " + invocation)
        {
            UseShellExecute = false
        };
        start.EnvironmentVariables["JULIA_DEPOT_PATH"] = cache + ";" + Path.Combine(root, "depot") + ";";
        start.EnvironmentVariables["JULIA_LOAD_PATH"] = "@;@stdlib";
        try
        {
            using (var process = Process.Start(start))
            {
                process.WaitForExit();
                return process.ExitCode;
            }
        }
        catch (Exception error)
        {
            Console.Error.WriteLine("Cannot start the bundled Julia runtime. " + error.Message);
            return 1;
        }
    }
}
