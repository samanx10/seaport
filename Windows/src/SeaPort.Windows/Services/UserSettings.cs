using System.Text.Json;

namespace SeaPort.Windows.Services;

public enum ThemeChoice
{
    System,
    Dark,
    Light
}

public sealed record UserSettings(ThemeChoice Theme, int RefreshSeconds)
{
    private static readonly string SettingsPath = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "SeaPort", "settings.json");
    public static UserSettings Default { get; } = new(ThemeChoice.System, 4);

    public static UserSettings Load()
    {
        try
        {
            var saved = JsonSerializer.Deserialize<UserSettings>(File.ReadAllText(SettingsPath));
            return saved is not null
                && Enum.IsDefined(saved.Theme)
                && (saved.RefreshSeconds == 0 || saved.RefreshSeconds is >= 2 and <= 30)
                    ? saved
                    : Default;
        }
        catch (IOException) { return Default; }
        catch (JsonException) { return Default; }
        catch (UnauthorizedAccessException) { return Default; }
    }

    public void Save()
    {
        Directory.CreateDirectory(Path.GetDirectoryName(SettingsPath)!);
        File.WriteAllText(SettingsPath, JsonSerializer.Serialize(this));
    }
}
