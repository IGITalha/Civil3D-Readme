using System.Text.RegularExpressions;

namespace IGI.JobSetup;

/// <summary>Reads the job number from where the drawing is saved: W:\2025\25475\... gives 25475.</summary>
public static partial class JobNumber
{
    // A year folder (20YY) followed by a 5-digit job folder, anywhere in the path.
    [GeneratedRegex(@"\\(20\d{2})\\(\d{5})(\\|$)")]
    private static partial Regex JobFolder();

    /// <summary>The job number, or null when the drawing isn't in a W:\20YY\NNNNN folder (e.g. not saved yet).</summary>
    public static string? FromPath(string? drawingPath)
    {
        if (string.IsNullOrWhiteSpace(drawingPath)) return null;
        var m = JobFolder().Match(drawingPath);
        return m.Success ? m.Groups[2].Value : null;
    }
}
