using System;
using System.Collections.Generic;
using System.IO;
using System.Text.Json;

namespace IGI.JobSetup;

/// <summary>
/// Settings, including the SharePoint login. Kept OUTSIDE the repo (the repo is public):
/// %APPDATA%\Integrated Geomatics\JobSetup\settings.json. See settings.example.json.
/// </summary>
public sealed class Settings
{
    public string TenantId { get; set; } = "";
    public string ClientId { get; set; } = "";
    public string ClientSecret { get; set; } = "";

    /// <summary>Where the Project Registry list lives, e.g. integratedgeo.sharepoint.com + /sites/Operations.</summary>
    public string SiteHost { get; set; } = "integratedgeo.sharepoint.com";
    public string SitePath { get; set; } = "/sites/IGHub";
    public string ListName { get; set; } = "Project Registry";

    /// <summary>The list's internal column names (not the names shown on screen). "IG Project Code" is indexed.</summary>
    public string JobColumn { get; set; } = "IG_x0020_Project_x0020_Code";
    public string FirmColumn { get; set; } = "Firm";

    public static string FilePath => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
        "Integrated Geomatics", "JobSetup", "settings.json");

    /// <summary>True when everything needed to read the registry is filled in.</summary>
    public bool RegistryReady =>
        TenantId != "" && ClientId != "" && ClientSecret != "" && SitePath != "" && ListName != "";

    public static Settings Load()
    {
        if (!File.Exists(FilePath)) return new Settings();
        return JsonSerializer.Deserialize<Settings>(File.ReadAllText(FilePath),
                   new JsonSerializerOptions { PropertyNameCaseInsensitive = true, ReadCommentHandling = JsonCommentHandling.Skip })
               ?? new Settings();
    }
}
