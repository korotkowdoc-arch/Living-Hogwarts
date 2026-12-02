using System.Diagnostics;
using System.Runtime.InteropServices;
using HidSharp;

namespace LivingHogwarts.DualSense;

internal static class Program
{
    [DllImport("user32.dll")] private static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);

    private static bool GameForeground()
    {
        if (!OperatingSystem.IsWindows()) return false;
        try
        {
            GetWindowThreadProcessId(GetForegroundWindow(), out uint pid);
            if (pid == 0) return false;
            using var p = Process.GetProcessById((int)pid);
            return p.ProcessName.Equals("HogwartsLegacy", StringComparison.OrdinalIgnoreCase);
        }
        catch { return false; }
    }

    // Standard DualSense USB only. Reject Bluetooth-length reports and ambiguous devices.
    private static HidDevice[] FindDevices() => DeviceList.Local.GetHidDevices(0x054c, 0x0ce6)
        .Where(d =>
        {
            try { return d.GetMaxInputReportLength() == 64 && d.GetMaxOutputReportLength() is 48 or 64; }
            catch { return false; }
        }).ToArray();

    private static int Main(string[] args)
    {
        if (args.Contains("--self-test")) { SelfTest.Run(); Console.WriteLine("PASS: telemetry, freshness and USB trigger encoding"); return 0; }
        if (!OperatingSystem.IsWindows()) { Console.Error.WriteLine("Windows only."); return 2; }
        bool enable = args.Contains("--enable");
        bool reset = args.Contains("--reset");
        bool list = args.Contains("--list");
        int pathIndex = Array.IndexOf(args, "--telemetry");
        if (pathIndex >= 0 && pathIndex + 1 >= args.Length) { Console.Error.WriteLine("Missing telemetry path."); return 2; }
        string path = pathIndex >= 0 ? args[pathIndex + 1] : Path.Combine(Path.GetTempPath(), "LivingHogwarts.flight.tsv");
        if (enable && reset) { Console.Error.WriteLine("Choose --enable or --reset."); return 2; }
        if (list)
        {
            var devices = FindDevices();
            Console.WriteLine($"Eligible standard USB DualSense interfaces: {devices.Length}");
            foreach (var d in devices) Console.WriteLine($"  input={d.GetMaxInputReportLength()}, output={d.GetMaxOutputReportLength()}");
            return 0;
        }

        // Dry-run does not even open a HID device.
        HidStream? stream = null;
        int length = 0;
        if (enable || reset)
        {
            var devices = FindDevices();
            if (devices.Length != 1)
            {
                Console.Error.WriteLine("Exactly one standard USB DualSense gamepad is required. Bluetooth/Edge/ambiguous interfaces refused.");
                return 3;
            }
            var device = devices[0];
            length = device.GetMaxOutputReportLength();
            if (!device.TryOpen(out stream) || stream is null) { Console.Error.WriteLine("Cannot open controller."); return 3; }
            stream.WriteTimeout = 150;
        }

        using var cancel = new CancellationTokenSource();
        Console.CancelKeyPress += (_, e) => { e.Cancel = true; cancel.Cancel(); };
        bool touched = false;
        int exitCode = 0;
        TriggerPair last = TriggerPair.Off;
        long lastSent = 0;
        var freshness = new Freshness();
        var sw = Stopwatch.StartNew();

        void Write(TriggerPair pair)
        {
            if (stream is not null)
            {
                // Mark before write: a timeout can leave delivery status ambiguous.
                touched = true;
                var report = TriggerCodec.Report(length, pair);
                stream.Write(report, 0, report.Length);
                if (pair == TriggerPair.Off) touched = false;
            }
            else Console.WriteLine($"R2 {pair.Right.Position}/{pair.Right.Strength} L2 {pair.Left.Position}/{pair.Left.Strength}");
            last = pair; lastSent = sw.ElapsedMilliseconds;
        }

        try
        {
            if (reset) { Write(TriggerPair.Off); return 0; }
            Console.WriteLine(enable ? "USB output enabled. Ctrl+C to stop; don't run competing trigger writers." : "Dry run; no HID writes. Use --enable only for an intentional hardware test.");
            Console.WriteLine($"Telemetry: {path}");
            while (!cancel.IsCancellationRequested)
            {
                long now = sw.ElapsedMilliseconds;
                bool fresh = FlightFrame.TryRead(path, out var frame) && freshness.Accept(frame, now);
                var desired = fresh && GameForeground() ? TriggerPair.ForFlight(frame) : TriggerPair.Off;
                if (desired != last || (enable && desired != TriggerPair.Off && now - lastSent >= 250)) Write(desired);
                cancel.Token.WaitHandle.WaitOne(75);
            }
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine($"Bridge stopped: {ex.Message}");
            exitCode = 4;
        }
        finally
        {
            if (stream is not null)
            {
                if (touched)
                {
                    try { Write(TriggerPair.Off); }
                    catch (Exception ex) { Console.Error.WriteLine($"Could not confirm neutral triggers: {ex.Message}. Unplug/reconnect if needed."); exitCode = 5; }
                }
                stream.Dispose();
            }
        }
        return exitCode;
    }
}
