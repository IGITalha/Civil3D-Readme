using System.Windows.Forms;
using Autodesk.AutoCAD.ApplicationServices;
using Autodesk.AutoCAD.Runtime;
using AcApp = Autodesk.AutoCAD.ApplicationServices.Application;

[assembly: CommandClass(typeof(IGI.JobSetup.Commands))]

namespace IGI.JobSetup;

public sealed class Commands
{
    /// <summary>
    /// JOBINFO: fills in Job No. and Operator in the drawing properties.
    /// Job No. comes from the drawing's folder, the client from the SharePoint Project Registry (read-only).
    /// </summary>
    [CommandMethod("JOBINFO")]
    public void JobInfo()
    {
        var doc = AcApp.DocumentManager.MdiActiveDocument;
        if (doc is null) return;
        var db = doc.Database;
        var ed = doc.Editor;

        var settings = Settings.Load();

        // An unsaved drawing has no real folder yet.
        bool saved = System.Convert.ToInt32(AcApp.GetSystemVariable("DWGTITLED")) != 0;
        var jobFromPath = saved ? JobNumber.FromPath(db.Filename) : null;

        using var form = new JobInfoForm(settings, jobFromPath, DrawingProps.Get(db, DrawingProps.Operator));
        if (AcApp.ShowModalDialog(form) != DialogResult.OK)
        {
            ed.WriteMessage("\nJob Info: cancelled, nothing changed.");
            return;
        }

        using (doc.LockDocument())
        {
            if (form.JobNo != "") DrawingProps.Set(db, DrawingProps.JobNo, form.JobNo);
            if (form.Operator != "") DrawingProps.Set(db, DrawingProps.Operator, form.Operator);
        }
        ed.Regen(); // fields that show these properties update on regen / UPDATEFIELD
        ed.WriteMessage($"\nJob Info: Job No. = {Show(form.JobNo)}, Operator = {Show(form.Operator)}.");
    }

    private static string Show(string v) => v == "" ? "(left as it was)" : v;
}
