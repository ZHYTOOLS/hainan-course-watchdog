param(
    [switch]$SelfTest
)

# NOTE:
# This GUI is provided for study reference and technical testing only.
# Do not use it for illegal activities, paid services, cheating, or profit.

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$script:BaseDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:WorkerScript = Join-Path $script:BaseDir 'hainan-course-watchdog-portable.ps1'
$script:LogPath = Join-Path $script:BaseDir 'hainan-course-watchdog-portable.log'
$script:UsagePath = Join-Path $script:BaseDir 'usage-note.txt'
$script:WorkerLeaf = Split-Path -Leaf $script:WorkerScript

if ($SelfTest) {
    Write-Output "GUI self-test OK"
    Write-Output ("Worker script exists: " + (Test-Path -LiteralPath $script:WorkerScript))
    Write-Output ("Usage note exists: " + (Test-Path -LiteralPath $script:UsagePath))
    Write-Output ("Log path: " + $script:LogPath)
    return
}

function Get-WorkerProcesses {
    Get-CimInstance Win32_Process |
        Where-Object {
            $_.ProcessId -ne $PID -and
            $_.CommandLine -and
            $_.CommandLine -like "*$script:WorkerLeaf*"
        }
}

function Set-StatusLabel {
    param([string]$Text, [string]$Color = 'Black')
    $script:LblStatus.Text = $Text
    $script:LblStatus.ForeColor = [System.Drawing.Color]::FromName($Color)
}

function Refresh-Status {
    $procs = @(Get-WorkerProcesses)
    if ($procs.Count -gt 0) {
        $script:BtnStart.Enabled = $false
        $script:BtnStop.Enabled = $true
        Set-StatusLabel ("RUNNING  PID: " + (($procs | ForEach-Object { $_.ProcessId }) -join ', ')) 'Green'
    }
    else {
        $script:BtnStart.Enabled = $true
        $script:BtnStop.Enabled = $false
        Set-StatusLabel 'STOPPED' 'Firebrick'
    }

    $lines = @()
    if (Test-Path -LiteralPath $script:LogPath) {
        $lines = @(Get-Content -LiteralPath $script:LogPath -Tail 20 -Encoding UTF8)
    }
    $script:TxtLog.Text = ($lines -join [Environment]::NewLine)
    $script:TxtLog.SelectionStart = $script:TxtLog.Text.Length
    $script:TxtLog.ScrollToCaret()
}

$script:Form = New-Object System.Windows.Forms.Form
$script:Form.Text = 'Course Watchdog'
$script:Form.Size = New-Object System.Drawing.Size(820, 560)
$script:Form.MinimumSize = New-Object System.Drawing.Size(680, 420)
$script:Form.StartPosition = 'CenterScreen'
$script:Form.Font = New-Object System.Drawing.Font('Segoe UI', 9)

$script:LblTitle = New-Object System.Windows.Forms.Label
$script:LblTitle.Text = 'Course Watchdog - single-instance playback monitor'
$script:LblTitle.Font = New-Object System.Drawing.Font('Segoe UI', 14, [System.Drawing.FontStyle]::Bold)
$script:LblTitle.Location = New-Object System.Drawing.Point(18, 16)
$script:LblTitle.Size = New-Object System.Drawing.Size(760, 28)
$script:Form.Controls.Add($script:LblTitle)

$script:LblStatus = New-Object System.Windows.Forms.Label
$script:LblStatus.Text = 'STOPPED'
$script:LblStatus.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
$script:LblStatus.Location = New-Object System.Drawing.Point(20, 52)
$script:LblStatus.Size = New-Object System.Drawing.Size(360, 24)
$script:Form.Controls.Add($script:LblStatus)

$script:BtnStart = New-Object System.Windows.Forms.Button
$script:BtnStart.Text = 'Start'
$script:BtnStart.Location = New-Object System.Drawing.Point(20, 88)
$script:BtnStart.Size = New-Object System.Drawing.Size(110, 34)
$script:Form.Controls.Add($script:BtnStart)

$script:BtnStop = New-Object System.Windows.Forms.Button
$script:BtnStop.Text = 'Stop'
$script:BtnStop.Location = New-Object System.Drawing.Point(140, 88)
$script:BtnStop.Size = New-Object System.Drawing.Size(110, 34)
$script:Form.Controls.Add($script:BtnStop)

$script:BtnCheck = New-Object System.Windows.Forms.Button
$script:BtnCheck.Text = 'Check Once'
$script:BtnCheck.Location = New-Object System.Drawing.Point(260, 88)
$script:BtnCheck.Size = New-Object System.Drawing.Size(120, 34)
$script:Form.Controls.Add($script:BtnCheck)

$script:BtnLog = New-Object System.Windows.Forms.Button
$script:BtnLog.Text = 'Open Log'
$script:BtnLog.Location = New-Object System.Drawing.Point(390, 88)
$script:BtnLog.Size = New-Object System.Drawing.Size(110, 34)
$script:Form.Controls.Add($script:BtnLog)

$script:BtnNote = New-Object System.Windows.Forms.Button
$script:BtnNote.Text = 'Usage Note'
$script:BtnNote.Location = New-Object System.Drawing.Point(510, 88)
$script:BtnNote.Size = New-Object System.Drawing.Size(120, 34)
$script:Form.Controls.Add($script:BtnNote)

$script:LblInterval = New-Object System.Windows.Forms.Label
$script:LblInterval.Text = 'Interval (sec)'
$script:LblInterval.Location = New-Object System.Drawing.Point(20, 136)
$script:LblInterval.Size = New-Object System.Drawing.Size(100, 24)
$script:Form.Controls.Add($script:LblInterval)

$script:NumInterval = New-Object System.Windows.Forms.NumericUpDown
$script:NumInterval.Minimum = 2
$script:NumInterval.Maximum = 60
$script:NumInterval.Value = 5
$script:NumInterval.Location = New-Object System.Drawing.Point(122, 132)
$script:NumInterval.Size = New-Object System.Drawing.Size(80, 26)
$script:Form.Controls.Add($script:NumInterval)

$script:LblHint = New-Object System.Windows.Forms.Label
$script:LblHint.Text = 'Open the course page and start the video first. This tool only keeps it playing and moves to the next lesson after 100%.'
$script:LblHint.Location = New-Object System.Drawing.Point(220, 132)
$script:LblHint.Size = New-Object System.Drawing.Size(560, 34)
$script:Form.Controls.Add($script:LblHint)

$script:TxtLog = New-Object System.Windows.Forms.TextBox
$script:TxtLog.Multiline = $true
$script:TxtLog.ReadOnly = $true
$script:TxtLog.ScrollBars = [System.Windows.Forms.ScrollBars]::Vertical
$script:TxtLog.Location = New-Object System.Drawing.Point(20, 176)
$script:TxtLog.Size = New-Object System.Drawing.Size(760, 320)
$script:TxtLog.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor
    [System.Windows.Forms.AnchorStyles]::Bottom -bor
    [System.Windows.Forms.AnchorStyles]::Left -bor
    [System.Windows.Forms.AnchorStyles]::Right
$script:Form.Controls.Add($script:TxtLog)

$script:TrayIcon = New-Object System.Windows.Forms.NotifyIcon
$script:TrayIcon.Icon = [System.Drawing.SystemIcons]::Application
$script:TrayIcon.Text = 'Course Watchdog'
$script:TrayIcon.Visible = $true

$script:TrayMenu = New-Object System.Windows.Forms.ContextMenuStrip
$script:MenuShow = $script:TrayMenu.Items.Add('Show')
$script:MenuStart = $script:TrayMenu.Items.Add('Start')
$script:MenuStop = $script:TrayMenu.Items.Add('Stop')
$script:MenuExit = $script:TrayMenu.Items.Add('Exit')
$script:TrayIcon.ContextMenuStrip = $script:TrayMenu

$script:BtnStart.Add_Click({
    if (@(Get-WorkerProcesses).Count -gt 0) {
        Set-StatusLabel 'ALREADY RUNNING' 'DarkOrange'
        return
    }
    if (-not (Test-Path -LiteralPath $script:WorkerScript)) {
        [System.Windows.Forms.MessageBox]::Show('Worker script not found.', 'Course Watchdog')
        return
    }
    $args = @(
        '-NoProfile',
        '-ExecutionPolicy', 'Bypass',
        '-File', ('"' + $script:WorkerScript + '"'),
        '-IntervalSeconds', ([int]$script:NumInterval.Value)
    )
    Start-Process -FilePath 'powershell.exe' -ArgumentList $args -WindowStyle Hidden | Out-Null
    Set-StatusLabel 'STARTING...' 'Orange'
    Start-Sleep -Milliseconds 800
    Refresh-Status
})

$script:BtnStop.Add_Click({
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script:WorkerScript -Stop | Out-Null
    Set-StatusLabel 'STOPPED' 'Firebrick'
    Start-Sleep -Milliseconds 500
    Refresh-Status
})

$script:BtnCheck.Add_Click({
    if (-not (Test-Path -LiteralPath $script:WorkerScript)) {
        [System.Windows.Forms.MessageBox]::Show('Worker script not found.', 'Course Watchdog')
        return
    }
    $out = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script:WorkerScript -Once 2>&1 | Out-String
    [System.Windows.Forms.MessageBox]::Show($out, 'Check Once')
    Refresh-Status
})

$script:BtnLog.Add_Click({
    if (Test-Path -LiteralPath $script:LogPath) {
        Start-Process -FilePath 'notepad.exe' -ArgumentList ('"' + $script:LogPath + '"')
    }
    else {
        [System.Windows.Forms.MessageBox]::Show('Log file not created yet.', 'Course Watchdog')
    }
})

$script:BtnNote.Add_Click({
    if (Test-Path -LiteralPath $script:UsagePath) {
        Start-Process -FilePath 'notepad.exe' -ArgumentList ('"' + $script:UsagePath + '"')
    }
    else {
        [System.Windows.Forms.MessageBox]::Show('Usage note not found.', 'Course Watchdog')
    }
})

$script:MenuShow.Add_Click({
    $script:Form.Show()
    $script:Form.WindowState = [System.Windows.Forms.FormWindowState]::Normal
    $script:Form.Activate()
})

$script:MenuStart.Add_Click({ $script:BtnStart.PerformClick() })
$script:MenuStop.Add_Click({ $script:BtnStop.PerformClick() })
$script:MenuExit.Add_Click({ $script:Form.Close() })

$script:TrayIcon.Add_DoubleClick({
    $script:Form.Show()
    $script:Form.WindowState = [System.Windows.Forms.FormWindowState]::Normal
    $script:Form.Activate()
})

$script:Form.Add_Resize({
    if ($script:Form.WindowState -eq [System.Windows.Forms.FormWindowState]::Minimized) {
        $script:Form.Hide()
        $script:TrayIcon.Visible = $true
    }
})

$script:Form.Add_FormClosed({
    $script:TrayIcon.Visible = $false
    $script:TrayIcon.Dispose()
})

$script:Timer = New-Object System.Windows.Forms.Timer
$script:Timer.Interval = 3000
$script:Timer.Add_Tick({ Refresh-Status })
$script:Timer.Start()

Refresh-Status
[System.Windows.Forms.Application]::Run($script:Form)
