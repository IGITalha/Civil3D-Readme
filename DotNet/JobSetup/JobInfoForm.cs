using System;
using System.Drawing;
using System.Linq;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace IGI.JobSetup;

/// <summary>
/// The small Job Info window: job number (from the drawing's folder), the client from the Project Registry,
/// and the Operator. The drafter checks it and clicks Save.
/// </summary>
public sealed class JobInfoForm : Form
{
    private readonly Settings _settings;

    private readonly TextBox _job = new() { Width = 120 };
    private readonly Button _lookUp = new() { Text = "Look up", AutoSize = true };
    private readonly Label _firm = new() { AutoSize = true, Text = "-" };
    private readonly ComboBox _operator = new() { Width = 220, DropDownStyle = ComboBoxStyle.DropDown };
    private readonly Label _status = new() { AutoSize = true, MaximumSize = new Size(380, 0), ForeColor = Color.DimGray };

    public string JobNo => _job.Text.Trim();
    public string Operator => _operator.Text.Trim().ToUpperInvariant();

    public JobInfoForm(Settings settings, string? jobFromPath, string currentOperator)
    {
        _settings = settings;

        Text = "Job Info";
        FormBorderStyle = FormBorderStyle.FixedDialog;
        MaximizeBox = MinimizeBox = false;
        StartPosition = FormStartPosition.CenterParent;
        AutoSize = true;
        AutoSizeMode = AutoSizeMode.GrowAndShrink;
        Padding = new Padding(12);
        Font = new Font("Segoe UI", 9f);

        var save = new Button { Text = "Save", DialogResult = DialogResult.OK, AutoSize = true };
        var cancel = new Button { Text = "Cancel", DialogResult = DialogResult.Cancel, AutoSize = true };
        AcceptButton = save;
        CancelButton = cancel;

        var grid = new TableLayoutPanel { ColumnCount = 2, AutoSize = true, Dock = DockStyle.Fill };
        grid.Controls.Add(new Label { Text = "Job No.", AutoSize = true, Anchor = AnchorStyles.Left }, 0, 0);
        grid.Controls.Add(Row(_job, _lookUp), 1, 0);
        grid.Controls.Add(new Label { Text = "Client (registry)", AutoSize = true, Anchor = AnchorStyles.Left }, 0, 1);
        grid.Controls.Add(_firm, 1, 1);
        grid.Controls.Add(new Label { Text = "Operator", AutoSize = true, Anchor = AnchorStyles.Left }, 0, 2);
        grid.Controls.Add(_operator, 1, 2);
        grid.Controls.Add(_status, 0, 3);
        grid.SetColumnSpan(_status, 2);
        grid.Controls.Add(Row(save, cancel), 1, 4);
        Controls.Add(grid);

        _operator.Items.AddRange(ClientNames.Operators.Cast<object>().ToArray());
        _operator.Text = currentOperator;
        _job.Text = jobFromPath ?? "";
        _lookUp.Click += async (_, _) => await LookUpAsync();

        if (jobFromPath is null)
            _status.Text = "This drawing isn't in a W:\\20YY\\job folder. Type the job number, or leave it blank.";

        // Look the job up straight away when we know it.
        Shown += async (_, _) => { if (JobNo != "") await LookUpAsync(); };
    }

    private async Task LookUpAsync()
    {
        if (JobNo == "") { _status.Text = "Type a job number first."; return; }
        if (!_settings.RegistryReady)
        {
            _status.Text = $"Project Registry isn't set up on this PC ({Settings.FilePath}). Pick the Operator yourself.";
            return;
        }

        _lookUp.Enabled = false;
        _status.Text = "Looking up the job in the Project Registry…";
        try
        {
            var job = await new ProjectRegistry(_settings).FindAsync(JobNo);
            if (job is null)
            {
                _firm.Text = "-";
                _status.Text = $"Job {JobNo} isn't in the Project Registry. Pick the Operator yourself.";
                return;
            }

            _firm.Text = job.Firm == "" ? "-" : job.Firm;
            var op = ClientNames.OperatorFor(job.Firm);
            if (op is not null)
            {
                _operator.Text = op;
                _status.Text = "Found. Check the Operator and click Save.";
            }
            else
            {
                _status.Text = $"\"{job.Firm}\" isn't in the client list yet. Pick or type the Operator.";
            }
        }
        catch (Exception ex)
        {
            _status.Text = "Couldn't read the Project Registry: " + ex.Message;
        }
        finally
        {
            _lookUp.Enabled = true;
        }
    }

    private static FlowLayoutPanel Row(params Control[] controls)
    {
        var p = new FlowLayoutPanel { AutoSize = true, WrapContents = false, Margin = Padding.Empty };
        p.Controls.AddRange(controls);
        return p;
    }
}
