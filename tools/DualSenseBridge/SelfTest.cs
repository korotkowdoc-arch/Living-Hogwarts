namespace LivingHogwarts.DualSense;

internal static class SelfTest
{
    private static void Check(bool ok, string name) { if (!ok) throw new InvalidOperationException(name); }
    internal static void Run()
    {
        const long now = 1760000000;
        string line = $"LHFL1\t{now}\t123-abc\t1\t1\t3500\t500\t1\t0\n";
        Check(FlightFrame.TryParse(line, now, out var f), "valid frame");
        Check(!FlightFrame.TryParse(line.TrimEnd(), now, out _), "partial file");
        Check(!FlightFrame.TryParse(line, now + 3, out _), "stale frame");
        Check(!FlightFrame.TryParse(line.Replace("\t500\t", "\t1001\t"), now, out _), "invalid meter");
        var fresh = new Freshness();
        Check(fresh.Accept(f, 0), "initial frame");
        Check(fresh.Accept(f, 700), "duplicate inside lease");
        Check(!fresh.Accept(f, 751), "heartbeat timeout");
        Check(fresh.Accept(f with { Sequence = 2 }, 800), "new heartbeat");
        Check(!fresh.Accept(f, 801), "old sequence");
        var off = TriggerCodec.Report(48, TriggerPair.Off);
        Check(off[0] == 2 && off[1] == 0x0C && off[11] == 5 && off[22] == 5, "neutral packet");
        var packet = TriggerCodec.Report(64, new(new Trigger(5, 2), Trigger.Off));
        Check(packet[11] == 0x21 && packet[12] == 0xE0 && packet[13] == 0x03, "zone mask");
        uint forces = 0;
        for (int i = 0; i < 4; i++) forces |= (uint)packet[14 + i] << (8 * i);
        Check(forces == ((1u << 15) | (1u << 18) | (1u << 21) | (1u << 24) | (1u << 27)), "packed resistance");
        Check(packet[2] == 0 && packet[3] == 0 && packet[4] == 0 && packet[44] == 0, "no LED or rumble flags");
        var pair = TriggerPair.ForFlight(f);
        Check(pair.Right.Strength == 3 && pair.Left.Strength == 4, "real speed and boost mapping");
    }
}
