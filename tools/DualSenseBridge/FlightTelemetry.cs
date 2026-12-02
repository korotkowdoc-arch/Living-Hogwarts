using System.Globalization;
using System.Text;

namespace LivingHogwarts.DualSense;

internal readonly record struct FlightFrame(long UnixTime, string Session, long Sequence,
    bool Active, int SpeedCm, int BoostPermille, bool Boost, bool Hover)
{
    internal static bool TryParse(string line, long now, out FlightFrame frame)
    {
        frame = default;
        if (line.Length > 256 || !line.EndsWith('\n') || line[..^1].Contains('\n')) return false;
        string[] p = line.TrimEnd('\r', '\n').Split('\t');
        if (p.Length != 9 || p[0] != "LHFL1") return false;
        if (!long.TryParse(p[1], NumberStyles.None, CultureInfo.InvariantCulture, out long stamp)
            || stamp < now - 2 || stamp > now + 1
            || p[2].Length is < 1 or > 64 || p[2].Any(x => !char.IsAsciiLetterOrDigit(x) && x != '-')
            || !long.TryParse(p[3], NumberStyles.None, CultureInfo.InvariantCulture, out long seq) || seq < 1
            || !Bit(p[4], out bool active)
            || !int.TryParse(p[5], NumberStyles.None, CultureInfo.InvariantCulture, out int speed) || speed is < 0 or > 10000
            || !int.TryParse(p[6], NumberStyles.None, CultureInfo.InvariantCulture, out int ratio) || ratio is < 0 or > 1000
            || !Bit(p[7], out bool boost) || !Bit(p[8], out bool hover)) return false;
        if (!active && (speed != 0 || ratio != 0 || boost || hover)) return false;
        frame = new(stamp, p[2], seq, active, speed, ratio, boost, hover);
        return true;
    }

    private static bool Bit(string s, out bool value)
    {
        value = s == "1";
        return value || s == "0";
    }
    internal static bool TryRead(string path, out FlightFrame frame)
    {
        frame = default;
        try
        {
            using var stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
            if (stream.Length is < 1 or > 256) return false;
            byte[] data = new byte[256];
            int count = 0;
            while (count < data.Length)
            {
                int read = stream.Read(data, count, data.Length - count);
                if (read == 0) break;
                count += read;
            }
            return TryParse(Encoding.ASCII.GetString(data, 0, count), DateTimeOffset.UtcNow.ToUnixTimeSeconds(), out frame);
        }
        catch (IOException) { return false; }
        catch (UnauthorizedAccessException) { return false; }
    }
}

internal sealed class Freshness
{
    private FlightFrame _latest;
    private bool _hasFrame;
    private bool _armed;
    private long _lastArrival;
    internal bool Accept(FlightFrame f, long ticks)
    {
        if (!_hasFrame || f.Session != _latest.Session)
        {
            _latest = f; _lastArrival = ticks; _hasFrame = true; _armed = false;
            return false; // two different heartbeats prove the writer is alive
        }
        if (f.Sequence > _latest.Sequence)
        {
            _armed = ticks >= _lastArrival && ticks - _lastArrival <= 750;
            _latest = f; _lastArrival = ticks;
        }
        else if (f.Sequence < _latest.Sequence || f != _latest) return false;
        return _armed && f.Active && ticks >= _lastArrival && ticks - _lastArrival <= 750;
    }
}
