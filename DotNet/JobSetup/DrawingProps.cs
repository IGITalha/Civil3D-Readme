using System.Collections;
using Autodesk.AutoCAD.DatabaseServices;

namespace IGI.JobSetup;

/// <summary>Reads and writes the drawing's custom properties (DWGPROPS → Custom).</summary>
public static class DrawingProps
{
    /// <summary>The custom property names this tool writes. Other routines (WNH, UDP) read the same names.</summary>
    public const string Operator = "Operator";
    /// <summary>Same name the CSF dialog writes.</summary>
    public const string JobNo = "Job No.";

    public static string Get(Database db, string name)
    {
        var table = db.SummaryInfo.CustomProperties;
        while (table.MoveNext())
            if (string.Equals((string)table.Key, name, System.StringComparison.OrdinalIgnoreCase))
                return (table.Value as string) ?? "";
        return "";
    }

    /// <summary>Sets (or adds) one custom property. Call with the document locked.</summary>
    public static void Set(Database db, string name, string value)
    {
        var b = new DatabaseSummaryInfoBuilder(db.SummaryInfo);
        IDictionary t = b.CustomPropertyTable;
        // Keep the existing spelling of the key if it's already there.
        object key = name;
        foreach (DictionaryEntry e in t)
            if (string.Equals((string)e.Key, name, System.StringComparison.OrdinalIgnoreCase)) { key = e.Key; break; }
        t[key] = value;
        db.SummaryInfo = b.ToDatabaseSummaryInfo();
    }
}
