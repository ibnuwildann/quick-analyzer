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

if (-not ('QuickAnalyzerV3.NativeHelper' -as [type])) {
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

namespace QuickAnalyzerV3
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
        private const int EM_SETCUEBANNER = 0x1501;

        [DllImport("user32.dll")]
        private static extern bool SetProcessDpiAwarenessContext(IntPtr dpiFlag);

        [DllImport("user32.dll")]
        private static extern bool SetProcessDPIAware();

        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool RegisterHotKey(IntPtr hWnd, int id, uint fsModifiers, uint vk);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool UnregisterHotKey(IntPtr hWnd, int id);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr wParam, string lParam);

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

        public static void SetCueBanner(IntPtr handle, string text)
        {
            if (handle == IntPtr.Zero || text == null) return;
            try
            {
                SendMessage(handle, EM_SETCUEBANNER, new IntPtr(1), text);
            }
            catch { }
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
                    if (url.IndexOf("/interactions", StringComparison.OrdinalIgnoreCase) >= 0)
                    {
                        req.Headers.Add("Api-Revision", "2026-05-20");
                    }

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

        private const int HOTKEY_ID = 1;
        private const uint MOD_NOREPEAT = 0x4000;
        private const uint VK_SNAPSHOT = 0x2C;

        private const int WM_HOTKEY = 0x0312;
        private const int WM_CUSTOM_SNAPSHOT = 0x8001;
        private const int WH_KEYBOARD_LL = 13;
        private const int WM_KEYDOWN = 0x0100;
        private const int WM_KEYUP = 0x0101;
        private const int WM_SYSKEYDOWN = 0x0104;
        private const int WM_SYSKEYUP = 0x0105;

        private delegate IntPtr LowLevelKeyboardProc(int nCode, IntPtr wParam, IntPtr lParam);

        [DllImport("user32.dll", SetLastError = true)]
        private static extern IntPtr SetWindowsHookEx(int idHook, LowLevelKeyboardProc lpfn, IntPtr hMod, uint dwThreadId);

        [DllImport("user32.dll", SetLastError = true)]
        private static extern bool UnhookWindowsHookEx(IntPtr hhk);

        [DllImport("user32.dll")]
        private static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);

        [DllImport("kernel32.dll", CharSet = CharSet.Auto)]
        private static extern IntPtr GetModuleHandle(string lpModuleName);

        [DllImport("user32.dll")]
        private static extern bool PostMessage(IntPtr hWnd, int Msg, IntPtr wParam, IntPtr lParam);

        [DllImport("user32.dll")]
        private static extern short GetAsyncKeyState(int vKey);

        private bool _hotkeyRegistered;
        private IntPtr _hookId = IntPtr.Zero;
        private LowLevelKeyboardProc _hookProc;
        private bool _suppressHotkey;

        public bool IsHotkeyActive
        {
            get { return _hotkeyRegistered || _hookId != IntPtr.Zero; }
        }

        public bool SuppressHotkey
        {
            get { return _suppressHotkey; }
            set { _suppressHotkey = value; }
        }

        protected override void OnHandleCreated(EventArgs e)
        {
            base.OnHandleCreated(e);
            CleanupHotkey();

            _hotkeyRegistered = NativeHelper.RegisterHotKey(this.Handle, HOTKEY_ID, MOD_NOREPEAT, VK_SNAPSHOT);
            if (!_hotkeyRegistered)
            {
                _hookProc = new LowLevelKeyboardProc(HookCallback);
                IntPtr hMod = GetModuleHandle(null);
                _hookId = SetWindowsHookEx(WH_KEYBOARD_LL, _hookProc, hMod, 0);
            }
        }

        private IntPtr HookCallback(int nCode, IntPtr wParam, IntPtr lParam)
        {
            if (nCode >= 0 && !_suppressHotkey)
            {
                int vkCode = Marshal.ReadInt32(lParam);
                if (vkCode == (int)VK_SNAPSHOT)
                {
                    bool modifierDown =
                        ((GetAsyncKeyState(0x11) & 0x8000) != 0) ||
                        ((GetAsyncKeyState(0x12) & 0x8000) != 0) ||
                        ((GetAsyncKeyState(0x5B) & 0x8000) != 0) ||
                        ((GetAsyncKeyState(0x5C) & 0x8000) != 0);

                    if (!modifierDown)
                    {
                        int msg = wParam.ToInt32();
                        if (msg == WM_KEYDOWN || msg == WM_SYSKEYDOWN)
                        {
                            if (this.IsHandleCreated)
                            {
                                PostMessage(this.Handle, WM_CUSTOM_SNAPSHOT, IntPtr.Zero, IntPtr.Zero);
                            }
                            return new IntPtr(1);
                        }
                        if (msg == WM_KEYUP || msg == WM_SYSKEYUP)
                        {
                            return new IntPtr(1);
                        }
                    }
                }
            }
            return CallNextHookEx(_hookId, nCode, wParam, lParam);
        }

        protected override void WndProc(ref Message m)
        {
            if ((m.Msg == WM_HOTKEY || m.Msg == WM_CUSTOM_SNAPSHOT) && !_suppressHotkey)
            {
                EventHandler handler = HotkeyPressed;
                if (handler != null)
                {
                    handler(this, EventArgs.Empty);
                }
            }
            base.WndProc(ref m);
        }

        private void CleanupHotkey()
        {
            if (_hotkeyRegistered && this.IsHandleCreated)
            {
                try { NativeHelper.UnregisterHotKey(this.Handle, HOTKEY_ID); } catch { }
            }
            _hotkeyRegistered = false;

            if (_hookId != IntPtr.Zero)
            {
                try { UnhookWindowsHookEx(_hookId); } catch { }
                _hookId = IntPtr.Zero;
            }
        }

        protected override void Dispose(bool disposing)
        {
            CleanupHotkey();
            base.Dispose(disposing);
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

                string sizeText = string.Format("{0}x{1}", _selection.Width, _selection.Height);
                using (Font f = new Font("Segoe UI", 8.5f, FontStyle.Bold))
                {
                    SizeF textSize = g.MeasureString(sizeText, f);
                    int badgeX = _selection.X;
                    int badgeY = _selection.Y - (int)textSize.Height - 6;
                    if (badgeY < 4) badgeY = _selection.Y + 4;
                    RectangleF badgeRect = new RectangleF(badgeX, badgeY, textSize.Width + 8, textSize.Height + 3);
                    using (SolidBrush bg = new SolidBrush(Color.FromArgb(220, 15, 23, 42)))
                    using (SolidBrush fg = new SolidBrush(Color.FromArgb(56, 189, 248)))
                    {
                        g.FillRectangle(bg, badgeRect);
                        g.DrawString(sizeText, f, fg, badgeX + 4, badgeY + 1);
                    }
                }
            }
            else
            {
                string hint = "Drag area layar  |  ESC batal";
                using (Font f = new Font("Segoe UI", 9.5f, FontStyle.Bold))
                {
                    SizeF size = g.MeasureString(hint, f);
                    Rectangle primary = Screen.PrimaryScreen.Bounds;
                    float localCenterX = (primary.Left - this.Left) + (primary.Width / 2f);
                    float localTopY = (primary.Top - this.Top) + 20f;
                    RectangleF pill = new RectangleF(localCenterX - (size.Width / 2f) - 14f, localTopY, size.Width + 28f, size.Height + 10f);
                    g.SmoothingMode = SmoothingMode.AntiAlias;
                    using (SolidBrush bg = new SolidBrush(Color.FromArgb(225, 15, 23, 42)))
                    using (Pen border = new Pen(Color.FromArgb(56, 189, 248), 1.5f))
                    using (SolidBrush fg = new SolidBrush(Color.FromArgb(248, 250, 252)))
                    {
                        g.FillRectangle(bg, pill);
                        g.DrawRectangle(border, pill.X, pill.Y, pill.Width, pill.Height);
                        g.DrawString(hint, f, fg, pill.X + 14f, pill.Y + 5f);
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

[QuickAnalyzerV3.NativeHelper]::EnableDpiAwareness()

$freeTierModels = @(
    'gemini-4-hydrogen'
    'gemini-3.8-flash'
    'gemini-3.6-flash'
    'gemini-3.5-flash-lite'
    'gemini-3.1-flash-lite'
    'gemini-3-flash-preview'
    'gemini-robotics-er-2-preview'
    'gemma-4-31b-it'
    'gemma-4-26b-a4b-it'
    'gemini-2.5-pro'
    'gemini-2.5-flash'
    'gemini-2.5-flash-lite'
)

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
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = 'Quick Analyzer - API Key'
    $dlg.ClientSize = New-Object System.Drawing.Size(340, 100)
    $dlg.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
    $dlg.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedDialog
    $dlg.MaximizeBox = $false
    $dlg.MinimizeBox = $false
    $dlg.TopMost = $true
    $dlg.BackColor = [System.Drawing.Color]::FromArgb(15, 23, 42)
    $dlg.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
    $dlg.Font = New-Object System.Drawing.Font('Segoe UI', 9)

    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = 'Gemini API Key (hanya di RAM sesi ini):'
    $lbl.ForeColor = [System.Drawing.Color]::FromArgb(148, 163, 184)
    $lbl.Location = New-Object System.Drawing.Point(12, 10)
    $lbl.AutoSize = $true
    $dlg.Controls.Add($lbl)

    $txtKey = New-Object System.Windows.Forms.TextBox
    $txtKey.Location = New-Object System.Drawing.Point(12, 32)
    $txtKey.Size = New-Object System.Drawing.Size(256, 24)
    $txtKey.BackColor = [System.Drawing.Color]::FromArgb(30, 41, 59)
    $txtKey.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
    $txtKey.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
    $txtKey.UseSystemPasswordChar = $true
    $dlg.Controls.Add($txtKey)

    $btnPaste = New-Object System.Windows.Forms.Button
    $btnPaste.Text = 'Paste'
    $btnPaste.Location = New-Object System.Drawing.Point(274, 31)
    $btnPaste.Size = New-Object System.Drawing.Size(54, 24)
    $btnPaste.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $btnPaste.BackColor = [System.Drawing.Color]::FromArgb(51, 65, 85)
    $btnPaste.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
    $btnPaste.FlatAppearance.BorderSize = 0
    $btnPaste.Add_Click({
        $clip = [QuickAnalyzerV3.NativeHelper]::GetClipboardText()
        if (-not [string]::IsNullOrWhiteSpace($clip)) {
            $txtKey.Text = $clip.Trim()
        }
    })
    $dlg.Controls.Add($btnPaste)

    $lnkKey = New-Object System.Windows.Forms.LinkLabel
    $lnkKey.Text = 'aistudio.google.com/apikey'
    $lnkKey.Location = New-Object System.Drawing.Point(12, 68)
    $lnkKey.AutoSize = $true
    $lnkKey.LinkColor = [System.Drawing.Color]::FromArgb(56, 189, 248)
    $lnkKey.Add_LinkClicked({
        Start-Process 'https://aistudio.google.com/apikey'
    })
    $dlg.Controls.Add($lnkKey)

    $btnOk = New-Object System.Windows.Forms.Button
    $btnOk.Text = 'Mulai'
    $btnOk.Location = New-Object System.Drawing.Point(254, 63)
    $btnOk.Size = New-Object System.Drawing.Size(74, 26)
    $btnOk.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $btnOk.BackColor = [System.Drawing.Color]::FromArgb(2, 132, 199)
    $btnOk.ForeColor = [System.Drawing.Color]::White
    $btnOk.FlatAppearance.BorderSize = 0
    $btnOk.Add_Click({
        if ([string]::IsNullOrWhiteSpace($txtKey.Text)) {
            $txtKey.Focus()
            return
        }
        $dlg.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $dlg.Close()
    })
    $dlg.Controls.Add($btnOk)

    $btnCancel = New-Object System.Windows.Forms.Button
    $btnCancel.Text = 'Batal'
    $btnCancel.Location = New-Object System.Drawing.Point(190, 63)
    $btnCancel.Size = New-Object System.Drawing.Size(58, 26)
    $btnCancel.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $btnCancel.BackColor = [System.Drawing.Color]::FromArgb(30, 41, 59)
    $btnCancel.ForeColor = [System.Drawing.Color]::FromArgb(203, 213, 225)
    $btnCancel.FlatAppearance.BorderSize = 0
    $btnCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    $dlg.Controls.Add($btnCancel)

    $dlg.AcceptButton = $btnOk
    $dlg.CancelButton = $btnCancel

    $dlg.Add_Shown({
        [QuickAnalyzerV3.NativeHelper]::SetCueBanner($txtKey.Handle, 'Paste Gemini API Key...')
        $txtKey.Focus()
    })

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
        [string]$ImageBase64,
        [string]$CustomPrompt,
        [string]$Model = 'gemini-4-hydrogen'
    )

    $sysPrompt = 'Kamu adalah asisten analisis layar serbaguna. Analisis tangkapan layar ini dengan teliti dan ringkas. Jika berisi soal (pilihan ganda, isian, matematika, koding, kuis), berikan JAWABAN LANGSUNG di baris pertama (misal: "Jawaban: B. ..."), lalu penjelasan singkat. Jika berisi teks, error, atau aplikasi, jelaskan inti dan solusinya secara langsung tanpa markdown berlebihan.'

    $userPrompt = if ([string]::IsNullOrWhiteSpace($CustomPrompt)) {
        'Analisis tangkapan layar ini dan berikan jawaban atau penjelasan terbaik yang langsung ke intinya.'
    }
    else {
        $CustomPrompt.Trim()
    }

    if ($Model -like 'gemma-*') {
        $payloadObj = @{
            contents = @(
                @{
                    parts = @(
                        @{ text = "$sysPrompt`n`nTugas: $userPrompt" }
                        @{
                            inline_data = @{
                                mime_type = 'image/png'
                                data      = $ImageBase64
                            }
                        }
                    )
                }
            )
        }
        $url = "https://generativelanguage.googleapis.com/v1beta/models/$($Model):generateContent"
    }
    else {
        $payloadObj = @{
            model              = $Model
            store              = $false
            system_instruction = $sysPrompt
            input              = @(
                @{
                    type = 'text'
                    text = $userPrompt
                }
                @{
                    type      = 'image'
                    data      = $ImageBase64
                    mime_type = 'image/png'
                }
            )
        }
        $url = 'https://generativelanguage.googleapis.com/v1beta/interactions'
    }

    $jsonBody = $payloadObj | ConvertTo-Json -Depth 10 -Compress
    return [QuickAnalyzerV3.NativeHelper]::PostJsonAsync($url, $ApiKey, $jsonBody)
}

function Parse-GeminiResponse {
    param(
        [Parameter(Mandatory = $true)]
        [QuickAnalyzerV3.HttpResult]$Result
    )

    if ($Result.Success) {
        try {
            $parsed = $Result.Body | ConvertFrom-Json
            if ($parsed.PSObject.Properties['status'] -and $parsed.status -eq 'failed') {
                $failMsg = 'Permintaan gagal diproses oleh Gemini.'
                if ($parsed.errors) {
                    $failMsg = ($parsed.errors | ConvertTo-Json -Compress)
                }
                return @{
                    Ok    = $false
                    Error = $failMsg
                }
            }

            $texts = New-Object System.Collections.Generic.List[string]

            # Interactions API format (steps -> model_output -> content)
            if ($parsed.PSObject.Properties['steps'] -and $parsed.steps) {
                foreach ($step in $parsed.steps) {
                    if ($step.type -eq 'model_output' -and $step.content) {
                        foreach ($item in $step.content) {
                            if ($item.type -eq 'text' -and -not [string]::IsNullOrEmpty($item.text)) {
                                $texts.Add($item.text)
                            }
                        }
                    }
                }
            }

            # Fallback outputs array format
            if ($texts.Count -eq 0 -and $parsed.PSObject.Properties['outputs'] -and $parsed.outputs) {
                foreach ($out in $parsed.outputs) {
                    if ($out.PSObject.Properties['text'] -and -not [string]::IsNullOrEmpty($out.text)) {
                        $texts.Add($out.text)
                    }
                }
            }

            # generateContent format (candidates -> content -> parts, used by Gemma)
            if ($texts.Count -eq 0 -and $parsed.PSObject.Properties['candidates'] -and $parsed.candidates -and $parsed.candidates.Count -gt 0) {
                $parts = $parsed.candidates[0].content.parts
                foreach ($part in $parts) {
                    if ($part.PSObject.Properties['thought'] -and $part.thought -eq $true) {
                        continue
                    }
                    if ($part.PSObject.Properties['text'] -and -not [string]::IsNullOrEmpty($part.text)) {
                        $texts.Add($part.text)
                    }
                }
            }

            if ($texts.Count -gt 0) {
                return @{
                    Ok   = $true
                    Text = ($texts -join "`n").Trim()
                }
            }

            return @{
                Ok    = $false
                Error = 'Respons model kosong atau tidak dikenali.'
            }
        }
        catch {
            return @{
                Ok    = $false
                Error = "Gagal mem-parsing JSON: $($_.Exception.Message)"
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
            Ok    = $false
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
})
$initialKey = $null

# --- Build Compact Floating Main Window ---
$workArea = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$winW = 320
$winH = 215

$form = New-Object QuickAnalyzerV3.HotkeyMainForm
$form.Text = 'Quick Analyzer • Siap'
$form.Size = New-Object System.Drawing.Size($winW, $winH)
$form.MinimumSize = New-Object System.Drawing.Size(270, 165)
$form.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
$form.Location = New-Object System.Drawing.Point(($workArea.Right - $winW - 16), ($workArea.Bottom - $winH - 16))
$form.TopMost = $true
$form.MaximizeBox = $false
$form.BackColor = [System.Drawing.Color]::FromArgb(15, 23, 42)
$form.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9)

# Top compact bar (32px)
$pnlTop = New-Object System.Windows.Forms.Panel
$pnlTop.Dock = [System.Windows.Forms.DockStyle]::Top
$pnlTop.Height = 32
$pnlTop.BackColor = [System.Drawing.Color]::FromArgb(15, 23, 42)

$btnCapture = New-Object System.Windows.Forms.Button
$btnCapture.Text = 'Capture (PrtSc)'
$btnCapture.Location = New-Object System.Drawing.Point(6, 4)
$btnCapture.Size = New-Object System.Drawing.Size(98, 24)
$btnCapture.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$btnCapture.BackColor = [System.Drawing.Color]::FromArgb(2, 132, 199)
$btnCapture.ForeColor = [System.Drawing.Color]::White
$btnCapture.Font = New-Object System.Drawing.Font('Segoe UI', 8, [System.Drawing.FontStyle]::Bold)
$btnCapture.FlatAppearance.BorderSize = 0
$pnlTop.Controls.Add($btnCapture)

$cmbModel = New-Object System.Windows.Forms.ComboBox
$cmbModel.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
$cmbModel.Location = New-Object System.Drawing.Point(108, 4)
$cmbModel.Size = New-Object System.Drawing.Size(($form.ClientSize.Width - 166), 24)
$cmbModel.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
$cmbModel.DropDownWidth = 230
$cmbModel.MaxDropDownItems = 12
$cmbModel.BackColor = [System.Drawing.Color]::FromArgb(30, 41, 59)
$cmbModel.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
$cmbModel.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$cmbModel.Font = New-Object System.Drawing.Font('Segoe UI', 8.25)
foreach ($m in $freeTierModels) {
    [void]$cmbModel.Items.Add($m)
}
$cmbModel.SelectedIndex = 0
$pnlTop.Controls.Add($cmbModel)

$btnCopy = New-Object System.Windows.Forms.Button
$btnCopy.Text = 'Copy'
$btnCopy.Location = New-Object System.Drawing.Point(($form.ClientSize.Width - 52), 4)
$btnCopy.Size = New-Object System.Drawing.Size(46, 24)
$btnCopy.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right
$btnCopy.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$btnCopy.BackColor = [System.Drawing.Color]::FromArgb(30, 41, 59)
$btnCopy.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
$btnCopy.Font = New-Object System.Drawing.Font('Segoe UI', 8.25)
$btnCopy.FlatAppearance.BorderSize = 0
$btnCopy.Enabled = $false
$pnlTop.Controls.Add($btnCopy)

# Bottom 1-line prompt bar (26px)
$pnlBottom = New-Object System.Windows.Forms.Panel
$pnlBottom.Dock = [System.Windows.Forms.DockStyle]::Bottom
$pnlBottom.Height = 26
$pnlBottom.Padding = New-Object System.Windows.Forms.Padding(6, 2, 6, 4)
$pnlBottom.BackColor = [System.Drawing.Color]::FromArgb(15, 23, 42)

$txtPrompt = New-Object System.Windows.Forms.TextBox
$txtPrompt.Dock = [System.Windows.Forms.DockStyle]::Fill
$txtPrompt.BackColor = [System.Drawing.Color]::FromArgb(30, 41, 59)
$txtPrompt.ForeColor = [System.Drawing.Color]::FromArgb(248, 250, 252)
$txtPrompt.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$txtPrompt.Font = New-Object System.Drawing.Font('Segoe UI', 8.5)
$pnlBottom.Controls.Add($txtPrompt)

# Center answer box (Fill)
$pnlBody = New-Object System.Windows.Forms.Panel
$pnlBody.Dock = [System.Windows.Forms.DockStyle]::Fill
$pnlBody.Padding = New-Object System.Windows.Forms.Padding(6, 2, 6, 2)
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
$txtAnswer.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)
$txtAnswer.Text = "Tekan PrtSc atau klik Capture.`r`nPilih model Free Tier di bar atas bila kuota salah satu model sedang limit."
$pnlBody.Controls.Add($txtAnswer)

$form.Controls.Add($pnlBody)
$form.Controls.Add($pnlTop)
$form.Controls.Add($pnlBottom)

$pollTimer = New-Object System.Windows.Forms.Timer
$pollTimer.Interval = 100

$submitAnalysis = {
    if ([string]::IsNullOrWhiteSpace($state.LastImageBase64)) { return }
    if ($state.CurrentTask -ne $null -and -not $state.CurrentTask.IsCompleted) { return }

    $selectedModel = [string]$cmbModel.SelectedItem
    $form.Text = 'Quick Analyzer • Analisis...'
    $btnCapture.Enabled = $false
    $cmbModel.Enabled = $false
    $btnCopy.Enabled = $false
    $txtAnswer.Text = "Mengirim ke $selectedModel..."

    $state.RequestStarted = Get-Date
    $state.CurrentTask = Start-GeminiAnalysisTask `
        -ApiKey $state.ApiKey `
        -Model $selectedModel `
        -ImageBase64 $state.LastImageBase64 `
        -CustomPrompt $txtPrompt.Text

    $pollTimer.Start()
}

$pollTimer.Add_Tick({
    if ($state.CurrentTask -eq $null -or -not $state.CurrentTask.IsCompleted) { return }
    $pollTimer.Stop()

    $elapsed = ((Get-Date) - $state.RequestStarted).TotalSeconds
    $res = $state.CurrentTask.Result
    $state.CurrentTask = $null

    $parsed = Parse-GeminiResponse -Result $res
    $btnCapture.Enabled = $true
    $cmbModel.Enabled = $true

    if ($parsed.Ok) {
        $txtAnswer.Text = ($parsed.Text -replace "\r?\n", "`r`n")
        $btnCopy.Enabled = $true
        $form.Text = ("Quick Analyzer • {0:N1} dtk" -f $elapsed)
    }
    else {
        $txtAnswer.Text = "Error: $($parsed.Error)"
        $btnCopy.Enabled = $false
        $form.Text = 'Quick Analyzer • Error'
    }
})

$invokeCapture = {
    if ($state.IsCapturing) { return }
    if ($state.CurrentTask -ne $null -and -not $state.CurrentTask.IsCompleted) { return }

    $state.IsCapturing = $true
    $form.SuppressHotkey = $true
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

            $overlay = New-Object QuickAnalyzerV3.SnipOverlayForm($screenBmp, $vBounds)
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
        $form.SuppressHotkey = $false
        $state.IsCapturing = $false
    }
}

$btnCapture.Add_Click($invokeCapture)

$cmbModel.Add_SelectedIndexChanged({
    if ($null -ne $state.LastImageBase64 -and ($state.CurrentTask -eq $null -or $state.CurrentTask.IsCompleted)) {
        & $submitAnalysis
    }
})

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
            [QuickAnalyzerV3.NativeHelper]::SetClipboardText($txtAnswer.Text)
            $form.Text = 'Quick Analyzer • Disalin'
        }
        catch {
            $form.Text = 'Quick Analyzer • Gagal copy'
        }
    }
})

$form.Add_HotkeyPressed({
    & $invokeCapture
})

$form.Add_Shown({
    [QuickAnalyzerV3.NativeHelper]::SetCueBanner($txtPrompt.Handle, 'Instruksi / tanya ulang (Enter)...')
    if (-not $form.IsHotkeyActive) {
        $form.Text = 'Quick Analyzer • Klik Capture'
    }
})

$form.Add_FormClosed({
    $pollTimer.Stop()
    $pollTimer.Dispose()
    $state.ApiKey = $null
    $state.LastImageBase64 = $null
    $state.CurrentTask = $null
    [GC]::Collect()
})

[void]$form.ShowDialog()
$form.Dispose()
