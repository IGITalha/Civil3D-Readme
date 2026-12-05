using System;
using System.Collections.Generic;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Text.Json;
using System.Threading.Tasks;

namespace IGI.JobSetup;

/// <summary>One job's row in the Project Registry (only what we use).</summary>
public sealed record RegistryJob(string JobNumber, string Firm);

/// <summary>
/// Reads the SharePoint Project Registry through Microsoft Graph. READ-ONLY: this class only sends GET
/// requests (plus the login). It uses the same app login as SearchRequestAutomation.
/// </summary>
public sealed class ProjectRegistry(Settings s)
{
    private static readonly HttpClient Http = new() { Timeout = TimeSpan.FromSeconds(20) };
    private const string Graph = "https://graph.microsoft.com/v1.0";

    /// <summary>The job's row, or null when the job number isn't in the registry.</summary>
    public async Task<RegistryJob?> FindAsync(string jobNumber)
    {
        var token = await GetTokenAsync();
        var list = Uri.EscapeDataString(s.ListName);
        var filter = Uri.EscapeDataString($"fields/{s.JobColumn} eq '{jobNumber.Replace("'", "''")}'");
        var url = $"{Graph}/sites/{s.SiteHost}:{s.SitePath}:/lists/{list}/items?$expand=fields&$top=2&$filter={filter}";

        using var req = new HttpRequestMessage(HttpMethod.Get, url);
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        // The job column may not be indexed; Graph then needs this header to filter on it.
        req.Headers.Add("Prefer", "HonorNonIndexedQueriesWarningMayFailRandomly");

        using var resp = await Http.SendAsync(req);
        var body = await resp.Content.ReadAsStringAsync();
        if (!resp.IsSuccessStatusCode)
            throw new InvalidOperationException($"Project Registry read failed ({(int)resp.StatusCode}): {Short(body)}");

        using var doc = JsonDocument.Parse(body);
        foreach (var item in doc.RootElement.GetProperty("value").EnumerateArray())
        {
            var f = item.GetProperty("fields");
            return new RegistryJob(jobNumber, Text(f, s.FirmColumn));
        }
        return null;
    }

    private async Task<string> GetTokenAsync()
    {
        var form = new FormUrlEncodedContent(new Dictionary<string, string>
        {
            ["client_id"] = s.ClientId,
            ["client_secret"] = s.ClientSecret,
            ["scope"] = "https://graph.microsoft.com/.default",
            ["grant_type"] = "client_credentials",
        });
        using var resp = await Http.PostAsync($"https://login.microsoftonline.com/{s.TenantId}/oauth2/v2.0/token", form);
        var body = await resp.Content.ReadAsStringAsync();
        if (!resp.IsSuccessStatusCode)
            throw new InvalidOperationException($"SharePoint login failed ({(int)resp.StatusCode}).");
        using var doc = JsonDocument.Parse(body);
        return doc.RootElement.GetProperty("access_token").GetString()!;
    }

    private static string Text(JsonElement fields, string column) =>
        fields.TryGetProperty(column, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString()!.Trim() : "";

    private static string Short(string s) => s.Length > 300 ? s[..300] + "…" : s;
}
