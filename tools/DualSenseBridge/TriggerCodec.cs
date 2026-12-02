namespace LivingHogwarts.DualSense;

internal readonly record struct Trigger(int Position, int Strength)
{
    internal static Trigger Off => new(0, 0);
}
internal readonly record struct TriggerPair(Trigger Right, Trigger Left)
{
    internal static TriggerPair Off => new(Trigger.Off, Trigger.Off);
    internal static TriggerPair ForFlight(FlightFrame f)
    {
        if (!f.Active) return Off;
        // R2: acceleration resistance tracks real speed. L2: boost resistance tracks
        // the measured meter. This does not alter game input or invent an analogue speed cap.
        int throttle = f.Hover ? 1 : Math.Clamp(1 + f.SpeedCm / 1400, 1, 4);
        int boost = Math.Clamp(1 + (1000 - f.BoostPermille) / 250, 1, 4);
        if (f.Boost && f.BoostPermille > 100) boost = Math.Min(4, boost + 1);
        return new(new Trigger(5, throttle), new Trigger(4, boost));
    }
}
internal static class TriggerCodec
{
    // USB report ID 0x02; only right/left trigger valid bits. No LED/audio/rumble flags.
    internal static byte[] Report(int length, TriggerPair pair)
    {
        if (length is not (48 or 64)) throw new ArgumentOutOfRangeException(nameof(length));
        byte[] report = new byte[length];
        report[0] = 0x02; report[1] = 0x0C;
        Encode(report.AsSpan(11, 11), pair.Right);
        Encode(report.AsSpan(22, 11), pair.Left);
        return report;
    }
    private static void Encode(Span<byte> dest, Trigger t)
    {
        dest.Clear();
        if (t.Strength == 0) { dest[0] = 0x05; return; }
        if (t.Position is < 0 or > 9 || t.Strength is < 1 or > 4)
            throw new ArgumentOutOfRangeException(nameof(t));
        dest[0] = 0x21;
        uint zones = 0, forces = 0;
        for (int i = t.Position; i < 10; i++)
        {
            zones |= 1u << i;
            forces |= (uint)(t.Strength - 1) << (3 * i);
        }
        dest[1] = (byte)zones; dest[2] = (byte)(zones >> 8);
        for (int i = 0; i < 4; i++) dest[3 + i] = (byte)(forces >> (8 * i));
    }
}
