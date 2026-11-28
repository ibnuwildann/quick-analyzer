# Quick Analyzer - Gemini Screen Analyzer
# Run directly via:
# irm https://raw.githubusercontent.com/ibnuwildann/quick-analyzer/main/run.ps1 | iex

$ErrorActionPreference = 'Stop'

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor 12288
}
catch {
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    }
    catch { }
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

if (-not ('QuickAnalyzerV1.NativeHelper' -as [type])) {
    $csharpSource = @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Net;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace QuickAnalyzerV1
{
    public class HttpResult
    {
        public bool Success { get; set; }
        public int StatusCode { get; set; }
        public string Body { get; set; }
        public string ErrorMessage { get; set; }
    }

    public static class NativeHelper
    {
        [DllImport("user32.dll")]
        private static extern bool SetProcessDpiAwarenessContext(IntPtr dpiFlag);

        [DllImport("user32.dll")]
        private static extern bool SetProcessDPIAware();

        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool RegisterHotKey(IntPtr hWnd, int id, uint fsModifiers, uint vk);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool UnregisterHotKey(IntPtr hWnd, int id);

        public static void EnableDpiAwareness()
        {
            try
            {
                // DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 = -4
                if (!SetProcessDpiAwarenessContext(new IntPtr(-4)))
                {
                    SetProcessDPIAware();
                }
            }
            catch
            {
                try { SetProcessDPIAware(); } catch { }
            }
        }

        public static void SetClipboardText(string text)
        {
            if (text == null) text = string.Empty;
            Exception threadEx = null;
            Thread thread = new Thread(delegate()
            {
                try
                {
                    Clipboard.SetText(text);
                }
                catch (Exception ex)
                {
                    threadEx = ex;
                }
            });
            thread.SetApartmentState(ApartmentState.STA);
            thread.Start();
            thread.Join();
            if (threadEx != null)
            {
                throw threadEx;
            }
        }

        public static string GetClipboardText()
        {
            string result = string.Empty;
            Thread thread = new Thread(delegate()
            {
                try
                {
                    if (Clipboard.ContainsText())
                    {
                        result = Clipboard.GetText();
                    }
                }
                catch { }
            });
            thread.SetApartmentState(ApartmentState.STA);
            thread.Start();
            thread.Join();
            return result;
        }

        public static Task<HttpResult> PostJsonAsync(string url, string apiKey, string jsonBody)
        {
            return Task<HttpResult>.Factory.StartNew(delegate()
            {
                HttpResult res = new HttpResult();
                try
                {
                    HttpWebRequest req = (HttpWebRequest)WebRequest.Create(url);
                    req.Method = "POST";
                    req.ContentType = "application/json; charset=utf-8";
                    req.Timeout = 60000;
                    req.ReadWriteTimeout = 60000;
                    req.Headers.Add("x-goog-api-key", apiKey);

                    byte[] payloadBytes = Encoding.UTF8.GetBytes(jsonBody);
                    req.ContentLength = payloadBytes.Length;
                    using (Stream reqStream = req.GetRequestStream())
                    {
                        reqStream.Write(payloadBytes, 0, payloadBytes.Length);
                    }

                    using (HttpWebResponse resp = (HttpWebResponse)req.GetResponse())
                    using (Stream respStream = resp.GetResponseStream())
                    using (StreamReader reader = new StreamReader(respStream, Encoding.UTF8))
                    {
                        res.Success = true;
                        res.StatusCode = (int)resp.StatusCode;
                        res.Body = reader.ReadToEnd();
                    }
                }
                catch (WebException wex)
                {
                    res.Success = false;
                    res.ErrorMessage = wex.Message;
                    if (wex.Response != null)
                    {
                        try
                        {
                            HttpWebResponse errResp = (HttpWebResponse)wex.Response;
                            res.StatusCode = (int)errResp.StatusCode;
                            using (Stream errStream = errResp.GetResponseStream())
                            using (StreamReader reader = new StreamReader(errStream, Encoding.UTF8))
                            {
                                res.Body = reader.ReadToEnd();
                            }
                        }
                        catch { }
                    }
                }
                catch (Exception ex)
                {
                    res.Success = false;
                    res.ErrorMessage = ex.Message;
                }
                return res;
            });
        }
    }

    public class HotkeyMainForm : Form
    {
        public event EventHandler HotkeyPressed;
        private const int WM_HOTKEY = 0x0312;

        protected override void WndProc(ref Message m)
        {
            if (m.Msg == WM_HOTKEY)
            {
                EventHandler handler = HotkeyPressed;
                if (handler != null)
                {
                    handler(this, EventArgs.Empty);
                }
            }
            base.WndProc(ref m);
        }
    }

    public class SnipOverlayForm : Form
    {
        private readonly Bitmap _sourceBitmap;
        private Bitmap _darkBitmap;
        private Point _startPoint;
        private Rectangle _selection;
        private bool _isDragging;

        public Bitmap SelectedBitmap { get; private set; }

        public SnipOverlayForm(Bitmap sourceBitmap, Rectangle virtualBounds)
        {
            _sourceBitmap = sourceBitmap;

            this.FormBorderStyle = FormBorderStyle.None;
            this.StartPosition = FormStartPosition.Manual;
            this.Bounds = virtualBounds;
            this.TopMost = true;
            this.Cursor = Cursors.Cross;
            this.DoubleBuffered = true;
            this.ShowInTaskbar = false;
            this.KeyPreview = true;

            _darkBitmap = new Bitmap(_sourceBitmap.Width, _sourceBitmap.Height, PixelFormat.Format32bppArgb);
            using (Graphics g = Graphics.FromImage(_darkBitmap))
            {
                g.DrawImageUnscaled(_sourceBitmap, 0, 0);
                using (SolidBrush overlayBrush = new SolidBrush(Color.FromArgb(135, 0, 0, 0)))
                {
                    g.FillRectangle(overlayBrush, 0, 0, _darkBitmap.Width, _darkBitmap.Height);
                }
            }
        }

        protected override void OnShown(EventArgs e)
        {
            base.OnShown(e);
            this.Activate();
            this.Focus();
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Escape)
            {
                this.DialogResult = DialogResult.Cancel;
                this.Close();
                return;
            }
            base.OnKeyDown(e);
        }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            if (e.Button == MouseButtons.Left)
            {
                _isDragging = true;
                _startPoint = e.Location;
                _selection = new Rectangle(e.X, e.Y, 0, 0);
                this.Invalidate();
            }
            else if (e.Button == MouseButtons.Right)
            {
                this.DialogResult = DialogResult.Cancel;
                this.Close();
            }
            base.OnMouseDown(e);
        }

        protected override void OnMouseMove(MouseEventArgs e)
        {
            if (_isDragging)
            {
                int x = Math.Min(_startPoint.X, e.X);
                int y = Math.Min(_startPoint.Y, e.Y);
                int w = Math.Abs(e.X - _startPoint.X);
                int h = Math.Abs(e.Y - _startPoint.Y);
                _selection = new Rectangle(x, y, w, h);
                this.Invalidate();
            }
            base.OnMouseMove(e);
        }

        protected override void OnMouseUp(MouseEventArgs e)
        {
            if (e.Button == MouseButtons.Left && _isDragging)
            {
                _isDragging = false;
                if (_selection.Width >= 8 && _selection.Height >= 8)
                {
                    Rectangle safeRect = Rectangle.Intersect(_selection, new Rectangle(0, 0, _sourceBitmap.Width, _sourceBitmap.Height));
                    if (safeRect.Width >= 8 && safeRect.Height >= 8)
                    {
                        Bitmap crop = new Bitmap(safeRect.Width, safeRect.Height, PixelFormat.Format32bppArgb);
                        using (Graphics g = Graphics.FromImage(crop))
                        {
                            g.DrawImage(_sourceBitmap, new Rectangle(0, 0, safeRect.Width, safeRect.Height), safeRect, GraphicsUnit.Pixel);
                        }
                        this.SelectedBitmap = crop;
                        this.DialogResult = DialogResult.OK;
                        this.Close();
                        return;
                    }
                }
                _selection = Rectangle.Empty;
                this.Invalidate();
            }
            base.OnMouseUp(e);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.DrawImageUnscaled(_darkBitmap, 0, 0);

            if (_selection.Width > 2 && _selection.Height > 2)
            {
                g.DrawImage(_sourceBitmap, _selection, _selection, GraphicsUnit.Pixel);
                using (Pen borderPen = new Pen(Color.FromArgb(56, 189, 248), 2))
                {
                    g.DrawRectangle(borderPen, _selection);
                }

                string sizeText = string.Format("{0} x {1}", _selection.Width, _selection.Height);
                using (Font f = new Font("Segoe UI", 9f, FontStyle.Bold))
                {
                    SizeF textSize = g.MeasureString(sizeText, f);
                    int badgeX = _selection.X;
                    int badgeY = _selection.Y - (int)textSize.Height - 8;
                    if (badgeY < 4) badgeY = _selection.Y + 4;
                    RectangleF badgeRect = new RectangleF(badgeX, badgeY, textSize.Width + 10, textSize.Height + 4);
                    using (SolidBrush bg = new SolidBrush(Color.FromArgb(220, 15, 23, 42)))
                    using (SolidBrush fg = new SolidBrush(Color.FromArgb(56, 189, 248)))
                    {
                        g.FillRectangle(bg, badgeRect);
                        g.DrawString(sizeText, f, fg, badgeX + 5, badgeY + 2);
                    }
                }
            }
            else
            {
                string hint = "Drag area layar untuk dianalisis  |  ESC atau Klik Kanan untuk batal";
                using (Font f = new Font("Segoe UI", 10.5f, FontStyle.Bold))
                {
                    SizeF size = g.MeasureString(hint, f);
                    Rectangle primary = Screen.PrimaryScreen.Bounds;
                    float localCenterX = (primary.Left - this.Left) + (primary.Width / 2f);
                    float localTopY = (primary.Top - this.Top) + 24f;
                    RectangleF pill = new RectangleF(localCenterX - (size.Width / 2f) - 16f, localTopY, size.Width + 32f, size.Height + 14f);
                    g.SmoothingMode = SmoothingMode.AntiAlias;
                    using (SolidBrush bg = new SolidBrush(Color.FromArgb(225, 15, 23, 42)))
                    using (Pen border = new Pen(Color.FromArgb(56, 189, 248), 1.5f))
                    using (SolidBrush fg = new SolidBrush(Color.FromArgb(248, 250, 252)))
                    {
                        g.FillRectangle(bg, pill);
                        g.DrawRectangle(border, pill.X, pill.Y, pill.Width, pill.Height);
                        g.DrawString(hint, f, fg, pill.X + 16f, pill.Y + 7f);
                    }
                }
            }
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing)
            {
                if (_darkBitmap != null)
                {
                    _darkBitmap.Dispose();
                    _darkBitmap = null;
                }
            }
            base.Dispose(disposing);
        }
    }
}
'@
    Add-Type -TypeDefinition $csharpSource -ReferencedAssemblies @('System.Windows.Forms', 'System.Drawing')
}

[QuickAnalyzerV1.NativeHelper]::EnableDpiAwareness()

function Convert-BitmapToBase64Png {
    param(
        [Parameter(Mandatory = $true)]
        [System.Drawing.Bitmap]$Bitmap
    )
    $ms = New-Object System.IO.MemoryStream
    try {
        $Bitmap.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
        return [Convert]::ToBase64String($ms.ToArray())
    }
    finally {
        $ms.Dispose()
    }
}

function Show-ApiKeyDialog {
    param(
        [string]$CurrentKey = ''
    )

    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = 'Quick Analyzer - Gemini API Key'
    $dlg.Size = New-Object System.Drawing.Size(470, 255)
    $dlg.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
    $dlg.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedDialog
    $dlg.MaximizeBox = $false
    $dlg.MinimizeBox = $false
    $dlg.TopMost = $true
    $dlg.BackColor = [System.Drawing.Color]::FromArgb(15, 23, 42)
    $dlg.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)

    $lblTitle = New-Object System.Windows.Forms.Label
    $lblTitle.Text = 'Masukkan Gemini API Key Anda'
    $lblTitle.Font = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
    $lblTitle.Location = New-Object System.Drawing.Point(18, 16)
    $lblTitle.AutoSize = $true
    $dlg.Controls.Add($lblTitle)

    $lblNote = New-Object System.Windows.Forms.Label
    $lblNote.Text = 'Key hanya disimpan di memori (RAM) selama sesi berjalan dan otomatis hilang saat ditutup.'
    $lblNote.ForeColor = [System.Drawing.Color]::FromArgb(148, 163, 184)
    $lblNote.Location = New-Object System.Drawing.Point(18, 44)
    $lblNote.Size = New-Object System.Drawing.Size(420, 34)
    $dlg.Controls.Add($lblNote)

    $txtKey = New-Object System.Windows.Forms.TextBox
    $txtKey.Location = New-Object System.Drawing.Point(18, 86)
    $txtKey.Size = New-Object System.Drawing.Size(344, 26)
    $txtKey.BackColor = [System.Drawing.Color]::FromArgb(30, 41, 59)
    $txtKey.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
    $txtKey.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
    $txtKey.UseSystemPasswordChar = $true
    $txtKey.Text = $CurrentKey
    $dlg.Controls.Add($txtKey)

    $btnPaste = New-Object System.Windows.Forms.Button
    $btnPaste.Text = 'Paste'
    $btnPaste.Location = New-Object System.Drawing.Point(368, 85)
    $btnPaste.Size = New-Object System.Drawing.Size(68, 26)
    $btnPaste.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $btnPaste.BackColor = [System.Drawing.Color]::FromArgb(51, 65, 85)
    $btnPaste.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
    $btnPaste.FlatAppearance.BorderSize = 0
    $btnPaste.Add_Click({
        $clip = [QuickAnalyzerV1.NativeHelper]::GetClipboardText()
        if (-not [string]::IsNullOrWhiteSpace($clip)) {
            $txtKey.Text = $clip.Trim()
        }
    })
    $dlg.Controls.Add($btnPaste)

    $chkShow = New-Object System.Windows.Forms.CheckBox
    $chkShow.Text = 'Tampilkan API Key'
    $chkShow.Location = New-Object System.Drawing.Point(18, 120)
    $chkShow.AutoSize = $true
    $chkShow.ForeColor = [System.Drawing.Color]::FromArgb(203, 213, 225)
    $chkShow.Add_CheckedChanged({
        $txtKey.UseSystemPasswordChar = -not $chkShow.Checked
    })
    $dlg.Controls.Add($chkShow)

    $lnkGetKey = New-Object System.Windows.Forms.LinkLabel
    $lnkGetKey.Text = 'Buat key gratis di aistudio.google.com/apikey'
    $lnkGetKey.Location = New-Object System.Drawing.Point(18, 148)
    $lnkGetKey.AutoSize = $true
    $lnkGetKey.LinkColor = [System.Drawing.Color]::FromArgb(56, 189, 248)
    $lnkGetKey.Add_LinkClicked({
        Start-Process 'https://aistudio.google.com/apikey'
    })
    $dlg.Controls.Add($lnkGetKey)

    $btnCancel = New-Object System.Windows.Forms.Button
    $btnCancel.Text = 'Batal'
    $btnCancel.Location = New-Object System.Drawing.Point(254, 178)
    $btnCancel.Size = New-Object System.Drawing.Size(86, 32)
    $btnCancel.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $btnCancel.BackColor = [System.Drawing.Color]::FromArgb(51, 65, 85)
    $btnCancel.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
    $btnCancel.FlatAppearance.BorderSize = 0
    $btnCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    $dlg.Controls.Add($btnCancel)

    $btnOk = New-Object System.Windows.Forms.Button
    $btnOk.Text = 'Mulai'
    $btnOk.Location = New-Object System.Drawing.Point(348, 178)
    $btnOk.Size = New-Object System.Drawing.Size(88, 32)
    $btnOk.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $btnOk.BackColor = [System.Drawing.Color]::FromArgb(2, 132, 199)
    $btnOk.ForeColor = [System.Drawing.Color]::White
    $btnOk.FlatAppearance.BorderSize = 0
    $btnOk.Add_Click({
        if ([string]::IsNullOrWhiteSpace($txtKey.Text)) {
            [System.Windows.Forms.MessageBox]::Show(
                $dlg,
                'API Key tidak boleh kosong.',
                'Quick Analyzer',
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Warning
            ) | Out-Null
            return
        }
        $dlg.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $dlg.Close()
    })
    $dlg.Controls.Add($btnOk)

    $dlg.AcceptButton = $btnOk
    $dlg.CancelButton = $btnCancel

    $dlg.Add_Shown({ $txtKey.Focus() })

    try {
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            return $txtKey.Text.Trim()
        }
        return $null
    }
    finally {
        $txtKey.Text = ''
        $dlg.Dispose()
    }
}

function Start-GeminiAnalysisTask {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ApiKey,
        [Parameter(Mandatory = $true)]
        [string]$Model,
        [Parameter(Mandatory = $true)]
        [string]$ImageBase64,
        [string]$CustomPrompt
    )

    $sysPrompt = 'Kamu adalah asisten analisis layar serbaguna. Analisis gambar tangkapan layar yang diberikan dengan teliti. Jika berisi soal (pilihan ganda, isian, matematika, koding, kuis), berikan JAWABAN LANGSUNG secara tegas di baris pertama (misal: "Jawaban: B. ..."), lalu diikuti penjelasan singkat dan jelas. Jika berisi teks, error kode, tabel, atau tampilan aplikasi, jelaskan inti masalah/isinya dan berikan solusi praktis. Gunakan bahasa yang sesuai dengan konteks gambar (utamakan Bahasa Indonesia jika user bertanya dalam Bahasa Indonesia atau jika netral) dengan teks rapi yang mudah dibaca tanpa simbol markdown berlebihan.'

    $userPrompt = if ([string]::IsNullOrWhiteSpace($CustomPrompt)) {
        'Analisis tangkapan layar ini dan berikan jawaban atau penjelasan terbaik yang langsung ke intinya.'
    }
    else {
        $CustomPrompt.Trim()
    }

    $payloadObj = @{
        system_instruction = @{
            parts = @(
                @{ text = $sysPrompt }
            )
        }
        contents = @(
            @{
                parts = @(
                    @{ text = $userPrompt }
                    @{
                        inline_data = @{
                            mime_type = 'image/png'
                            data = $ImageBase64
                        }
                    }
                )
            }
        )
    }

    $jsonBody = $payloadObj | ConvertTo-Json -Depth 10 -Compress
    $url = "https://generativelanguage.googleapis.com/v1beta/models/$($Model):generateContent"
    return [QuickAnalyzerV1.NativeHelper]::PostJsonAsync($url, $ApiKey, $jsonBody)
}

function Parse-GeminiResponse {
    param(
        [Parameter(Mandatory = $true)]
        [QuickAnalyzerV1.HttpResult]$Result
    )

    if ($Result.Success) {
        try {
            $parsed = $Result.Body | ConvertFrom-Json
            if ($parsed.candidates -and $parsed.candidates.Count -gt 0) {
                $parts = $parsed.candidates[0].content.parts
                $texts = New-Object System.Collections.Generic.List[string]
                foreach ($part in $parts) {
                    if ($part.PSObject.Properties['thought'] -and $part.thought -eq $true) {
                        continue
                    }
                    if ($part.PSObject.Properties['text'] -and -not [string]::IsNullOrEmpty($part.text)) {
                        $texts.Add($part.text)
                    }
                }
                if ($texts.Count -gt 0) {
                    return @{
                        Ok = $true
                        Text = ($texts -join "`n").Trim()
                    }
                }
                $finishReason = $parsed.candidates[0].finishReason
                return @{
                    Ok = $false
                    Error = "Gemini tidak mengembalikan teks jawaban (finishReason: $finishReason)."
                }
            }
            if ($parsed.promptFeedback -and $parsed.promptFeedback.blockReason) {
                return @{
                    Ok = $false
                    Error = "Permintaan diblokir oleh filter keamanan ($($parsed.promptFeedback.blockReason))."
                }
            }
            return @{
                Ok = $false
                Error = 'Respons Gemini kosong atau tidak dikenali.'
            }
        }
        catch {
            return @{
                Ok = $false
                Error = "Gagal mem-parsing respons JSON: $($_.Exception.Message)"
            }
        }
    }
    else {
        $errMsg = $Result.ErrorMessage
        if (-not [string]::IsNullOrWhiteSpace($Result.Body)) {
            try {
                $errObj = $Result.Body | ConvertFrom-Json
                if ($errObj.error -and $errObj.error.message) {
                    $errMsg = "$($errObj.error.message) (HTTP $($Result.StatusCode))"
                }
            }
            catch { }
        }
        return @{
            Ok = $false
            Error = $errMsg
        }
    }
}

if ($env:QUICK_ANALYZER_DRYRUN -eq '1') {
    return
}

# --- Startup: Prompt for RAM-only Gemini API Key ---
$initialKey = Show-ApiKeyDialog
if ([string]::IsNullOrWhiteSpace($initialKey)) {
    return
}

$state = [hashtable]::Synchronized(@{
    ApiKey          = $initialKey
    LastImageBase64 = $null
    CurrentTask     = $null
    RequestStarted  = $null
    IsCapturing     = $false
    HotkeyId        = 1
    HotkeyActive    = $false
})
$initialKey = $null

# --- Build Floating Main Window ---
$form = New-Object QuickAnalyzerV1.HotkeyMainForm
$form.Text = 'Quick Analyzer (Gemini)'
$form.Size = New-Object System.Drawing.Size(480, 540)
$form.MinimumSize = New-Object System.Drawing.Size(390, 420)
$form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
$form.TopMost = $true
$form.BackColor = [System.Drawing.Color]::FromArgb(15, 23, 42)
$form.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)

# Top bar panel
$pnlTop = New-Object System.Windows.Forms.Panel
$pnlTop.Dock = [System.Windows.Forms.DockStyle]::Top
$pnlTop.Height = 48
$pnlTop.Padding = New-Object System.Windows.Forms.Padding(10, 8, 10, 6)
$pnlTop.BackColor = [System.Drawing.Color]::FromArgb(15, 23, 42)

$btnCapture = New-Object System.Windows.Forms.Button
$btnCapture.Text = 'Capture (Ctrl+Alt+Q)'
$btnCapture.Location = New-Object System.Drawing.Point(10, 9)
$btnCapture.Size = New-Object System.Drawing.Size(172, 32)
$btnCapture.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$btnCapture.BackColor = [System.Drawing.Color]::FromArgb(2, 132, 199)
$btnCapture.ForeColor = [System.Drawing.Color]::White
$btnCapture.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
$btnCapture.FlatAppearance.BorderSize = 0
$pnlTop.Controls.Add($btnCapture)

$cmbModel = New-Object System.Windows.Forms.ComboBox
$cmbModel.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
$cmbModel.Location = New-Object System.Drawing.Point(190, 11)
$cmbModel.Size = New-Object System.Drawing.Size(155, 28)
$cmbModel.BackColor = [System.Drawing.Color]::FromArgb(30, 41, 59)
$cmbModel.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
$cmbModel.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
[void]$cmbModel.Items.Add('gemini-2.5-flash')
[void]$cmbModel.Items.Add('gemini-2.5-flash-lite')
[void]$cmbModel.Items.Add('gemini-2.5-pro')
$cmbModel.SelectedIndex = 0
$pnlTop.Controls.Add($cmbModel)

$chkPin = New-Object System.Windows.Forms.CheckBox
$chkPin.Text = 'Pin'
$chkPin.Checked = $true
$chkPin.Location = New-Object System.Drawing.Point(356, 13)
$chkPin.AutoSize = $true
$chkPin.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right
$chkPin.ForeColor = [System.Drawing.Color]::FromArgb(203, 213, 225)
$chkPin.Add_CheckedChanged({
    $form.TopMost = $chkPin.Checked
})
$pnlTop.Controls.Add($chkPin)

# Prompt bar panel
$pnlPrompt = New-Object System.Windows.Forms.Panel
$pnlPrompt.Dock = [System.Windows.Forms.DockStyle]::Top
$pnlPrompt.Height = 40
$pnlPrompt.BackColor = [System.Drawing.Color]::FromArgb(15, 23, 42)

$txtPrompt = New-Object System.Windows.Forms.TextBox
$txtPrompt.Location = New-Object System.Drawing.Point(10, 6)
$txtPrompt.Size = New-Object System.Drawing.Size(338, 26)
$txtPrompt.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
$txtPrompt.BackColor = [System.Drawing.Color]::FromArgb(30, 41, 59)
$txtPrompt.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
$txtPrompt.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$pnlPrompt.Controls.Add($txtPrompt)

$btnReask = New-Object System.Windows.Forms.Button
$btnReask.Text = 'Tanya Ulang'
$btnReask.Location = New-Object System.Drawing.Point(354, 5)
$btnReask.Size = New-Object System.Drawing.Size(100, 27)
$btnReask.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right
$btnReask.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$btnReask.BackColor = [System.Drawing.Color]::FromArgb(51, 65, 85)
$btnReask.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
$btnReask.FlatAppearance.BorderSize = 0
$btnReask.Enabled = $false
$pnlPrompt.Controls.Add($btnReask)

# Hint label panel
$pnlHint = New-Object System.Windows.Forms.Panel
$pnlHint.Dock = [System.Windows.Forms.DockStyle]::Top
$pnlHint.Height = 24
$pnlHint.BackColor = [System.Drawing.Color]::FromArgb(15, 23, 42)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Text = 'Siap • Klik Capture atau tekan Ctrl+Alt+Q (prompt di atas opsional)'
$lblStatus.Location = New-Object System.Drawing.Point(10, 2)
$lblStatus.Size = New-Object System.Drawing.Size(444, 20)
$lblStatus.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
$lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(56, 189, 248)
$lblStatus.Font = New-Object System.Drawing.Font('Segoe UI', 8.5)
$pnlHint.Controls.Add($lblStatus)

# Bottom bar panel
$pnlBottom = New-Object System.Windows.Forms.Panel
$pnlBottom.Dock = [System.Windows.Forms.DockStyle]::Bottom
$pnlBottom.Height = 46
$pnlBottom.BackColor = [System.Drawing.Color]::FromArgb(15, 23, 42)

$btnCopy = New-Object System.Windows.Forms.Button
$btnCopy.Text = 'Copy Jawaban'
$btnCopy.Location = New-Object System.Drawing.Point(10, 8)
$btnCopy.Size = New-Object System.Drawing.Size(124, 30)
$btnCopy.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$btnCopy.BackColor = [System.Drawing.Color]::FromArgb(30, 41, 59)
$btnCopy.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
$btnCopy.FlatAppearance.BorderSize = 0
$btnCopy.Enabled = $false
$pnlBottom.Controls.Add($btnCopy)

$btnChangeKey = New-Object System.Windows.Forms.Button
$btnChangeKey.Text = 'Ganti Key'
$btnChangeKey.Location = New-Object System.Drawing.Point(142, 8)
$btnChangeKey.Size = New-Object System.Drawing.Size(96, 30)
$btnChangeKey.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$btnChangeKey.BackColor = [System.Drawing.Color]::FromArgb(30, 41, 59)
$btnChangeKey.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
$btnChangeKey.FlatAppearance.BorderSize = 0
$pnlBottom.Controls.Add($btnChangeKey)

$btnClear = New-Object System.Windows.Forms.Button
$btnClear.Text = 'Bersihkan'
$btnClear.Location = New-Object System.Drawing.Point(358, 8)
$btnClear.Size = New-Object System.Drawing.Size(96, 30)
$btnClear.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right
$btnClear.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$btnClear.BackColor = [System.Drawing.Color]::FromArgb(51, 65, 85)
$btnClear.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
$btnClear.FlatAppearance.BorderSize = 0
$pnlBottom.Controls.Add($btnClear)

# Center Answer Area
$pnlBody = New-Object System.Windows.Forms.Panel
$pnlBody.Dock = [System.Windows.Forms.DockStyle]::Fill
$pnlBody.Padding = New-Object System.Windows.Forms.Padding(10, 4, 10, 4)
$pnlBody.BackColor = [System.Drawing.Color]::FromArgb(15, 23, 42)

$txtAnswer = New-Object System.Windows.Forms.TextBox
$txtAnswer.Multiline = $true
$txtAnswer.ReadOnly = $true
$txtAnswer.ScrollBars = [System.Windows.Forms.ScrollBars]::Vertical
$txtAnswer.WordWrap = $true
$txtAnswer.Dock = [System.Windows.Forms.DockStyle]::Fill
$txtAnswer.BackColor = [System.Drawing.Color]::FromArgb(30, 41, 59)
$txtAnswer.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
$txtAnswer.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$txtAnswer.Font = New-Object System.Drawing.Font('Segoe UI', 10)
$txtAnswer.Text = "Petunjuk penggunaan:`r`n1. Klik 'Capture (Ctrl+Alt+Q)' untuk memilih area layar.`r`n2. (Opsional) Ketik instruksi khusus di kolom atas sebelum capture atau setelahnya untuk 'Tanya Ulang'.`r`n3. Jawaban dari Gemini akan muncul di sini."
$pnlBody.Controls.Add($txtAnswer)

# Add panels in WinForms dock order
$form.Controls.Add($pnlBody)
$form.Controls.Add($pnlHint)
$form.Controls.Add($pnlPrompt)
$form.Controls.Add($pnlTop)
$form.Controls.Add($pnlBottom)

# Async polling timer
$pollTimer = New-Object System.Windows.Forms.Timer
$pollTimer.Interval = 100

$submitAnalysis = {
    if ([string]::IsNullOrWhiteSpace($state.LastImageBase64)) {
        return
    }
    if ($state.CurrentTask -ne $null -and -not $state.CurrentTask.IsCompleted) {
        return
    }

    $selectedModel = [string]$cmbModel.SelectedItem
    $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(250, 204, 21)
    $lblStatus.Text = "Menganalisis dengan $selectedModel..."
    $btnCapture.Enabled = $false
    $btnReask.Enabled = $false
    $btnCopy.Enabled = $false
    $txtAnswer.Text = 'Sedang mengirim gambar ke Gemini dan menunggu jawaban...'

    $state.RequestStarted = Get-Date
    $state.CurrentTask = Start-GeminiAnalysisTask `
        -ApiKey $state.ApiKey `
        -Model $selectedModel `
        -ImageBase64 $state.LastImageBase64 `
        -CustomPrompt $txtPrompt.Text

    $pollTimer.Start()
}

$pollTimer.Add_Tick({
    if ($state.CurrentTask -eq $null -or -not $state.CurrentTask.IsCompleted) {
        return
    }
    $pollTimer.Stop()

    $elapsed = ((Get-Date) - $state.RequestStarted).TotalSeconds
    $res = $state.CurrentTask.Result
    $state.CurrentTask = $null

    $parsed = Parse-GeminiResponse -Result $res
    $btnCapture.Enabled = $true
    $btnReask.Enabled = ($null -ne $state.LastImageBase64)

    if ($parsed.Ok) {
        $formatted = $parsed.Text -replace "\r?\n", "`r`n"
        $txtAnswer.Text = $formatted
        $btnCopy.Enabled = $true
        $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(74, 222, 128)
        $lblStatus.Text = ("Selesai dalam {0:N1} dtk • Siap capture lagi" -f $elapsed)
    }
    else {
        $txtAnswer.Text = "Error: $($parsed.Error)"
        $btnCopy.Enabled = $false
        $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(248, 113, 113)
        $lblStatus.Text = 'Gagal menganalisis • Cek API Key atau koneksi internet'
    }
})

$invokeCapture = {
    if ($state.IsCapturing) { return }
    if ($state.CurrentTask -ne $null -and -not $state.CurrentTask.IsCompleted) { return }

    $state.IsCapturing = $true
    try {
        $wasVisible = $form.Visible
        $form.Hide()
        [System.Windows.Forms.Application]::DoEvents()
        Start-Sleep -Milliseconds 180
        [System.Windows.Forms.Application]::DoEvents()

        $vBounds = [System.Windows.Forms.SystemInformation]::VirtualScreen
        $screenBmp = New-Object System.Drawing.Bitmap($vBounds.Width, $vBounds.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        try {
            $g = [System.Drawing.Graphics]::FromImage($screenBmp)
            try {
                $g.CopyFromScreen($vBounds.Left, $vBounds.Top, 0, 0, $vBounds.Size, [System.Drawing.CopyPixelOperation]::SourceCopy)
            }
            finally {
                $g.Dispose()
            }

            $overlay = New-Object QuickAnalyzerV1.SnipOverlayForm($screenBmp, $vBounds)
            try {
                $dlgResult = $overlay.ShowDialog()
                if ($dlgResult -eq [System.Windows.Forms.DialogResult]::OK -and $null -ne $overlay.SelectedBitmap) {
                    $cropped = $overlay.SelectedBitmap
                    try {
                        $state.LastImageBase64 = Convert-BitmapToBase64Png -Bitmap $cropped
                    }
                    finally {
                        $cropped.Dispose()
                    }
                    if ($wasVisible) {
                        $form.Show()
                        $form.Activate()
                    }
                    & $submitAnalysis
                    return
                }
            }
            finally {
                $overlay.Dispose()
            }
        }
        finally {
            $screenBmp.Dispose()
        }

        if ($wasVisible) {
            $form.Show()
            $form.Activate()
        }
    }
    finally {
        $state.IsCapturing = $false
    }
}

$btnCapture.Add_Click($invokeCapture)
$btnReask.Add_Click($submitAnalysis)

$txtPrompt.Add_KeyDown({
    param($sender, $e)
    if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Enter -and $null -ne $state.LastImageBase64) {
        $e.SuppressKeyPress = $true
        & $submitAnalysis
    }
})

$btnCopy.Add_Click({
    if (-not [string]::IsNullOrWhiteSpace($txtAnswer.Text)) {
        try {
            [QuickAnalyzerV1.NativeHelper]::SetClipboardText($txtAnswer.Text)
            $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(74, 222, 128)
            $lblStatus.Text = 'Jawaban berhasil disalin ke clipboard!'
        }
        catch {
            $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(248, 113, 113)
            $lblStatus.Text = "Gagal menyalin ke clipboard: $($_.Exception.Message)"
        }
    }
})

$btnChangeKey.Add_Click({
    $newKey = Show-ApiKeyDialog -CurrentKey $state.ApiKey
    if (-not [string]::IsNullOrWhiteSpace($newKey)) {
        $state.ApiKey = $newKey
        $newKey = $null
        $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(56, 189, 248)
        $lblStatus.Text = 'API Key di memori berhasil diperbarui.'
    }
})

$btnClear.Add_Click({
    $state.LastImageBase64 = $null
    $btnReask.Enabled = $false
    $btnCopy.Enabled = $false
    $txtPrompt.Text = ''
    $txtAnswer.Text = ''
    $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(56, 189, 248)
    $lblStatus.Text = 'Tampilan & cache screenshot di RAM dibersihkan.'
})

$form.Add_HotkeyPressed({
    & $invokeCapture
})

$form.Add_HandleCreated({
    # MOD_ALT (0x1) | MOD_CONTROL (0x2) | MOD_NOREPEAT (0x4000) = 0x4003, VK_Q = 0x51
    $ok = [QuickAnalyzerV1.NativeHelper]::RegisterHotKey($form.Handle, $state.HotkeyId, 0x4003, 0x51)
    $state.HotkeyActive = $ok
    if (-not $ok) {
        $lblStatus.Text = 'Siap • Klik Capture (hotkey Ctrl+Alt+Q dipakai aplikasi lain)'
    }
})

$form.Add_FormClosed({
    $pollTimer.Stop()
    $pollTimer.Dispose()
    if ($state.HotkeyActive) {
        try {
            [QuickAnalyzerV1.NativeHelper]::UnregisterHotKey($form.Handle, $state.HotkeyId) | Out-Null
        }
        catch { }
    }
    $state.ApiKey = $null
    $state.LastImageBase64 = $null
    $state.CurrentTask = $null
    [GC]::Collect()
})

[void]$form.ShowDialog()
$form.Dispose()
