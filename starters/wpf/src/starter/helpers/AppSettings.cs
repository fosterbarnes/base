using System.IO;
using System.Text.Json;

namespace Starter.Helpers;

/// <summary>Everything the app remembers. It is one file, so Import and Export are copies of it.</summary>
internal sealed record AppSettings
{
    private const string _APP = "starter";
    private const int _FORMAT = 1;

    private static readonly JsonSerializerOptions _json = new(JsonSerializerDefaults.Web) { WriteIndented = true };

    // APP_DATA_DIR keeps tests away from the real settings.
    public static readonly string Folder = Environment.GetEnvironmentVariable("APP_DATA_DIR") is { Length: > 0 } folder
        ? folder
        : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), _APP);

    private static readonly string _path = Path.Combine(Folder, "settings.json");

    // No default values, so a file from another app isn't taken for this one's.
    public string? App { get; init; }
    public int Format { get; init; }

    public bool CheckForUpdates { get; init; }
    public bool RememberWindow { get; init; } = true;
    public string? Page { get; init; }
    public double? Left { get; init; }
    public double? Top { get; init; }

    public static AppSettings Load()
    {
        if (!File.Exists(_path))
            return new AppSettings();

        try
        {
            return Read(_path);
        }
        catch (InvalidDataException)
        {
            // Keep a file that can't be read, so the next save doesn't erase it.
            File.Move(_path, _path + ".bad", overwrite: true);
            return new AppSettings();
        }
    }

    /// <summary>Reads a settings file, or throws an exception with a message for the user.</summary>
    public static AppSettings Read(string path)
    {
        AppSettings? settings;
        try
        {
            settings = JsonSerializer.Deserialize<AppSettings>(File.ReadAllText(path), _json);
        }
        catch (JsonException)
        {
            throw new InvalidDataException("That file is not a settings file.");
        }

        if (settings?.App != _APP)
            throw new InvalidDataException($"That file has no {_APP} settings.");
        if (settings.Format is < 1 or > _FORMAT)
            throw new InvalidDataException($"That file is from a newer version of {_APP}.");
        return settings;
    }

    public void Save() => Write(_path);

    /// <summary>Writes a new file and swaps it in, so a crash never leaves half a file.</summary>
    public void Write(string path)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        var draft = path + ".new";
        File.WriteAllText(draft, JsonSerializer.Serialize(this with { App = _APP, Format = _FORMAT }, _json));
        File.Move(draft, path, overwrite: true);
    }
}
