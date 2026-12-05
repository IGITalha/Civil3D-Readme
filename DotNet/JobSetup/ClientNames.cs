using System;
using System.Collections.Generic;
using System.Linq;

namespace IGI.JobSetup;

/// <summary>
/// Firm in the Project Registry → Operator on page 1. Names are spelled exactly as the registry's Firm column
/// (checked 2026-12-04 against all 3,506 registry items). Operators come from the CSF dialog's Client Name.ini,
/// which is left as it is. To add a client: one line, the Firm as the registry spells it.
/// </summary>
public static class ClientNames
{
    public static readonly IReadOnlyList<KeyValuePair<string, string>> Entries =
    [
        new("Acerta Operating Corporation", "ACERTA"),
        new("C Group Energy Inc", "C GROUP"),
        new("Caledonian Midstream Corp", "CALEDONIAN"),
        new("Carbon Alpha Corp", "CARBON ALPHA"),
        new("Cenovus Energy Inc", "CVE"),
        new("CNRL", "CNRL"),
        new("Crescent Point Resources Partnership", "CRESCENT POINT"),
        new("Great Lake Power Ltd", "GL POWER"),
        new("Grizzly Resources Ltd", "GRIZZLY"),
        new("Outlier Resources Ltd", "OUTLIER"),
        new("Pembina Pipeline", "PEMBINA"),
        new("Prairie Storm Energy", "PSEC"),
        new("Ramdar Resource Management Ltd", "RAMDAR"),
        new("Rife Resources Ltd", "RIFE"),
        new("Rogers Communications Canada Inc", "ROGERS"),
        new("Saturn Oil and Gas Inc", "SATURN"),
        new("Strathcona Resources Ltd", "STRATHCONA"),
        new("Tourmaline Oil Corporation", "TOURMALINE"),
        new("Vesta Energy Ltd", "VESTA"),
        new("Westbrick Energy Ltd", "WESTBRICK"),
        new("Whitecap Resources", "WHITECAP"),
    ];

    /// <summary>
    /// The Operator for a registry Firm: the same name, ignoring capitals, spaces at the ends and a final ".".
    /// Null when the Firm isn't in the list: the drafter picks it then. Nothing is guessed.
    /// </summary>
    public static string? OperatorFor(string firm)
    {
        var f = Normal(firm);
        if (f == "") return null;
        return Entries.Where(e => Normal(e.Key) == f).Select(e => e.Value).FirstOrDefault();
    }

    /// <summary>The distinct Operator values, for the drop-down.</summary>
    public static IEnumerable<string> Operators => Entries.Select(e => e.Value).Distinct(StringComparer.OrdinalIgnoreCase).Order();

    private static string Normal(string? s) => (s ?? "").Trim().TrimEnd('.').Trim().ToUpperInvariant();
}
