param(
    [int]$IntervalSeconds = 5,
    [int]$MaxHours = 0,
    [string]$CourseKeyword = '',
    [switch]$Stop,
    [switch]$Once,
    [switch]$Visible,
    [switch]$AutoNextCourse
)

# NOTE:
# This script is provided for study reference and technical testing only.
# Do not use it for illegal activities, paid services, cheating, or profit.
# See usage-note.txt for details.

$ErrorActionPreference = 'Stop'

$script:LogPath = Join-Path $PSScriptRoot 'hainan-course-watchdog-portable.log'
$script:ScriptLeaf = Split-Path -Leaf $MyInvocation.MyCommand.Path
$script:BrowserTabClassPattern = 'EdgeTab|ChromeTab'
$script:BrowserTitlePattern = ([char]0x7EE7 + [char]0x7AEF + [char]0x6559 + [char]0x80B2) + '|' +
    ([char]0x5728 + [char]0x7EBF + [char]0x57F9 + [char]0x8BAD) + '|' +
    ([char]0x7F51 + [char]0x7EDC + [char]0x57F9 + [char]0x8BAD) + '|' +
    ([char]0x57F9 + [char]0x8BAD + [char]0x5E73 + [char]0x53F0)
$script:ProgressText = -join @(
    [char]0x603B, [char]0x5B66, [char]0x65F6, [char]0x8FDB, [char]0x5EA6
)
$script:AllVideosText = -join @(
    [char]0x6240, [char]0x6709, [char]0x89C6, [char]0x9891
)
$script:ProgressPattern = [regex]::Escape($script:ProgressText) +
    '[' + [string][char]0xFF08 + '(' + ']' +
    '([\d.]+)%' +
    '[' + [string][char]0xFF09 + ')]'
$script:RunningText = -join @(
    [char]0x6B63, [char]0x5728, [char]0x64AD, [char]0x653E
)
$script:CheckCircleText = -join @(
    [char]0x68C0, [char]0x9A8C, [char]0x5708
)
$script:PauseCircleText = -join @(
    [char]0x6682, [char]0x505C, [char]0x5708
)
$script:PlayCircleText = -join @(
    [char]0x64AD, [char]0x653E, [char]0x5708
)
$script:AutoNextText = -join @(33258,21160,20999,25442)
$script:NextCourseText = -join @(19979,19968,38376,35838,31243)
$script:CompletedText = -join @(24050,23436,25104)
$script:PassedText = -join @(24050,36890,36807)
$script:AllCoursesText = -join @(20840,37027,35838,31243)
$script:ContinueText = -join @(32487,32411,23398,20064)
$script:NotStartedText = -join @(26410,24320,22987)
$script:CourseListText = -join @(35838,31243,21015,34920)
$script:CheckCircleText = -join @(0x68C0,0x9A8C,0x5708)
$script:PauseCircleText = -join @(0x6682,0x505C,0x5708)
$script:PlayCircleText = -join @(0x64AD,0x653E,0x5708)

if (-not ('PortableCourseWatchdogNative' -as [type])) {
    Add-Type @'
using System;
using System.Runtime.InteropServices;

public static class PortableCourseWatchdogNative
{
    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    public static extern bool SetCursorPos(int X, int Y);

    [DllImport("user32.dll")]
    public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extraInfo);
}
'@
}

Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

function Write-Log {
    param([string]$Message)
    $line = '{0:yyyy-MM-dd HH:mm:ss} {1}' -f (Get-Date), $Message
    Add-Content -LiteralPath $script:LogPath -Value $line -Encoding UTF8
    Write-Output $line
}

function Write-Screen {
    param([string]$Message)
    if ($Visible) {
        Write-Host $Message
    }
}

function Format-Dashboard {
    param(
        $State,
        [datetime]$StartTime,
        [string]$LastAction,
        [int]$Recoveries,
        [int]$NextClicks
    )

    $uptime = (Get-Date) - $StartTime
    $status = if ($State.IsPlaying) { $script:RunningText } else { 'PAUSED' }
    $action = if ([string]::IsNullOrWhiteSpace($LastAction)) { '-' } else { $LastAction }
    $course = if ([string]::IsNullOrWhiteSpace($State.Course)) { '-' } else { $State.Course }

    Write-Screen ('=' * 78)
    Write-Screen ("Course   : $course")
    Write-Screen ("Progress : $($State.Progress)")
    Write-Screen ("Lesson   : $($State.ActiveLesson)%    Status: $status")
    Write-Screen ("Uptime   : {0:hh\:mm\:ss}    Recoveries: $Recoveries    Next: $NextClicks" -f $uptime)
    Write-Screen ("Action   : $action")
    Write-Screen ("Log      : $script:LogPath")
    Write-Screen ('=' * 78)
}

function Get-BrowserProcess {
    Get-Process -Name @('msedge', 'chrome') -ErrorAction SilentlyContinue |
        Where-Object { $_.MainWindowHandle -ne 0 } |
        Sort-Object {
            if ($_.MainWindowTitle -match $script:BrowserTitlePattern) { 1 } else { 0 }
        } -Descending |
        Select-Object -First 1
}

function Activate-Browser {
    $browser = Get-BrowserProcess
    if ($null -eq $browser) {
        return
    }
    [PortableCourseWatchdogNative]::ShowWindow($browser.MainWindowHandle, 9) | Out-Null
    [PortableCourseWatchdogNative]::SetForegroundWindow($browser.MainWindowHandle) | Out-Null
    Start-Sleep -Milliseconds 150
}

function Get-Root {
    $browser = Get-BrowserProcess
    if ($null -eq $browser) {
        return $null
    }
    [System.Windows.Automation.AutomationElement]::FromHandle($browser.MainWindowHandle)
}

function Get-Elements {
    param($Root)
    if ($null -eq $Root) {
        return @()
    }
    try {
        $Root.FindAll(
            [System.Windows.Automation.TreeScope]::Descendants,
            [System.Windows.Automation.Condition]::TrueCondition
        )
    }
    catch {
        @()
    }
}

function Test-FiniteRect {
    param($Rect)
    -not [double]::IsInfinity($Rect.X) -and
    -not [double]::IsInfinity($Rect.Y) -and
    -not [double]::IsInfinity($Rect.Width) -and
    -not [double]::IsInfinity($Rect.Height)
}

function Click-Element {
    param($Element)
    if ($null -eq $Element) {
        return $false
    }

    try {
        $Element.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
        return $true
    }
    catch {
        $rect = $Element.Current.BoundingRectangle
        if (-not (Test-FiniteRect $rect) -or $rect.Width -le 0 -or $rect.Height -le 0) {
            return $false
        }

        Activate-Browser
        [PortableCourseWatchdogNative]::SetCursorPos(
            [int]($rect.X + ($rect.Width / 2)),
            [int]($rect.Y + ($rect.Height / 2))
        ) | Out-Null
        [PortableCourseWatchdogNative]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 80
        [PortableCourseWatchdogNative]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero)
        return $true
    }
}

function Find-Wrap {
    param($Root)
    Get-Elements $Root | Where-Object {
        $_.Current.ClassName -like 'bplayer-wrap*' -and
        (Test-FiniteRect $_.Current.BoundingRectangle)
    } | Select-Object -First 1
}

function Select-PlayerTab {
    $root = Get-Root
    if ($null -eq $root) {
        return $false
    }
    if ($null -ne (Find-Wrap $root)) {
        return $true
    }

    $tabs = Get-Elements $root | Where-Object {
        $_.Current.ControlType -eq [System.Windows.Automation.ControlType]::TabItem -and
        $_.Current.ClassName -match $script:BrowserTabClassPattern -and
        $_.Current.Name -match $script:BrowserTitlePattern
    }

    foreach ($tab in $tabs) {
        try {
            $tab.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern).Select()
        }
        catch {
            continue
        }
        Start-Sleep -Milliseconds 400
        $checkRoot = Get-Root
        if ($null -ne (Find-Wrap $checkRoot)) {
            return $true
        }
    }
    return $false
}

function Select-CourseListTab {
    $root = Get-Root
    if ($null -eq $root) {
        return $false
    }
    $tabs = Get-Elements $root | Where-Object {
        $_.Current.ControlType -eq [System.Windows.Automation.ControlType]::TabItem -and
        $_.Current.ClassName -match $script:BrowserTabClassPattern -and
        $_.Current.Name -match '继续教育|在线培训|网络培训|培训平台'
    }
    foreach ($tab in $tabs) {
        if ($tab.Current.Name -like '*播放*') {
            continue
        }
        try {
            $tab.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern).Select()
        }
        catch {
            continue
        }
        Start-Sleep -Milliseconds 400
        $checkRoot = Get-Root
        $all = Get-Elements $checkRoot
        $continueLinks = @($all | Where-Object {
            $_.Current.Name -eq '继续学习' -and
            (Test-FiniteRect $_.Current.BoundingRectangle) -and
            $_.Current.BoundingRectangle.Y -gt 300
        })
        if ($continueLinks.Count -gt 0) {
            return $true
        }
    }
    return $false
}

function Get-ProgressText {
    param([string]$Value)
    if ($Value -match $script:ProgressPattern) {
        return "$($Matches[1])%"
    }
    return $Value
}

function Get-PlayerState {
    param($Root)

    $all = Get-Elements $Root
    if ($all.Count -eq 0) {
        return $null
    }

    $wrap = Find-Wrap $Root
    if ($null -eq $wrap) {
        return $null
    }

    $playButton = $all | Where-Object {
        $_.Current.ClassName -like '*bplayer-play-btn*' -and
        (Test-FiniteRect $_.Current.BoundingRectangle)
    } | Select-Object -First 1

    $isPlaying = $wrap.Current.ClassName -like '*bplayer-playing*' -or
        ($null -ne $playButton -and $playButton.Current.ClassName -like '*playing*')
    $isPaused = -not $isPlaying

    $course = $all | Where-Object {
        $_.Current.ControlType -eq [System.Windows.Automation.ControlType]::Text -and
        $_.Current.BoundingRectangle.Y -lt 250 -and
        -not [string]::IsNullOrWhiteSpace($_.Current.Name) -and
        $_.Current.Name -notmatch '^\d{1,2}:\d{2}$' -and
        $_.Current.Name -notlike ($script:ProgressText + '*') -and
        $_.Current.Name -ne $script:AllVideosText
    } | Select-Object -First 1

    $progress = $all | Where-Object {
        $_.Current.Name -like ($script:ProgressText + '*') -and
        (Test-FiniteRect $_.Current.BoundingRectangle)
    }
    $progressValues = @()
    foreach ($p in $progress) {
        $text = Get-ProgressText $p.Current.Name
        if ($text -match '([\d.]+)%') {
            $progressValues += [pscustomobject]@{
                Element = $p
                Value = [double]$Matches[1]
            }
        }
    }
    $progress = $progressValues | Sort-Object Value -Descending | Select-Object -First 1

    $lessonItems = @()
    $items = $all | Where-Object {
        $_.Current.ControlType -eq [System.Windows.Automation.ControlType]::ListItem -and
        (Test-FiniteRect $_.Current.BoundingRectangle) -and
        $_.Current.Name -match '^\s*\d+(?:\.\d+)?%\s*\d+-\d+\s+'
    }

    foreach ($item in $items) {
        if ([string]::IsNullOrWhiteSpace($item.Current.Name)) {
            continue
        }
        $name = $item.Current.Name
        if ($name -match '^\s*(\d+(?:\.\d+)?)%\s*') {
            $percent = [double]$Matches[1]
        }
        elseif ($name -like "*$($script:CheckCircleText)*") {
            $percent = 100
        }
        else {
            continue
        }
        if ($name -match '(\d+-\d+)') {
            $index = $Matches[1]
        }
        else {
            $index = '?'
        }
        $lessonItems += [pscustomobject]@{
            Element = $item
            Percent = $percent
            Index   = $index
            Y       = $item.Current.BoundingRectangle.Y
        }
    }
    $lessonItems = @($lessonItems | Sort-Object Y)

    $partial = @($lessonItems | Where-Object { $_.Percent -gt 0 -and $_.Percent -lt 100 })
    $completed = @($lessonItems | Where-Object { $_.Percent -ge 100 })
    $activePercent = 0
    if ($partial.Count -gt 0) {
        $activePercent = $partial[0].Percent
    }

    $nextLesson = $null
    if ($completed.Count -gt 0 -and $lessonItems.Count -gt $completed.Count) {
        $nextLesson = $lessonItems |
            Where-Object { $_.Percent -lt 100 } |
            Select-Object -First 1
    }

    $needNext = $partial.Count -eq 0 -and $null -ne $nextLesson

    return [pscustomobject]@{
        Course       = if ($course) { $course.Current.Name } else { '' }
        Progress     = if ($progress) { "$($progress.Value)%" } else { '' }
        ProgressValue = if ($progress) { $progress.Value } else { 0 }
        WrapClass    = $wrap.Current.ClassName
        IsPlaying    = $isPlaying
        IsPaused     = $isPaused
        PlayButton   = $playButton
        ActiveLesson = $activePercent
        NeedNext     = $needNext
        NextLesson   = $nextLesson
        LessonCount  = $lessonItems.Count
        DoneCount    = $completed.Count
    }
}

function Get-CourseListState {
    if (-not (Select-CourseListTab)) {
        return $null
    }
    $root = Get-Root
    $all = Get-Elements $root
    $items = @($all | Where-Object {
        $_.Current.ControlType -eq [System.Windows.Automation.ControlType]::Text -and
        (Test-FiniteRect $_.Current.BoundingRectangle) -and
        $_.Current.ClassName -like 'item-title*' -and
        $_.Current.Name -match '(必修|选修)' -and
        $_.Current.Name -match '[\u4e00-\u9fff0-9A-Za-z]'
    })
    $courses = @()
    foreach ($item in $items) {
        $name = $item.Current.Name
        $rect = $item.Current.BoundingRectangle
        $status = ''
        $statusLines = @($all | Where-Object {
            $_.Current.ControlType -eq [System.Windows.Automation.ControlType]::Text -and
            (Test-FiniteRect $_.Current.BoundingRectangle) -and
            $_.Current.BoundingRectangle.Y -ge $rect.Y -and
            $_.Current.BoundingRectangle.Y -le ($rect.Y + 120) -and
            $_.Current.Name -match '^(已通过|已完成|学习中|未开始)$'
        } | Sort-Object { $_.Current.BoundingRectangle.Y })
        $statusElement = $statusLines | Select-Object -First 1
        if ($statusElement) {
            $status = $statusElement.Current.Name
        }
        $continue = @($all | Where-Object {
            $_.Current.Name -eq '继续学习' -and
            (Test-FiniteRect $_.Current.BoundingRectangle) -and
            $_.Current.BoundingRectangle.Y -ge $rect.Y -and
            $_.Current.BoundingRectangle.Y -le ($rect.Y + 120)
        } | Select-Object -First 1)
        if (-not $continue -and ($status -eq $script:CompletedText -or $status -eq $script:PassedText)) {
            continue
        }
        $courses += [pscustomobject]@{
            Element = if ($continue) { $continue[0] } else { $item }
            Title = $name
            Status = $status
            Y = $rect.Y
        }
    }
    return @($courses | Sort-Object Y)
}

function Click-InPageBack {
    $root = Get-Root
    $buttons = Get-Elements $root | Where-Object {
        $_.Current.ControlType -eq [System.Windows.Automation.ControlType]::Button -and
        $_.Current.Name -eq '返回' -and
        (Test-FiniteRect $_.Current.BoundingRectangle) -and
        $_.Current.ClassName -like 'flex shrink-0 cursor-pointer*'
    }
    foreach ($button in $buttons) {
        if (Click-Element $button) {
            Start-Sleep -Milliseconds 700
            return $true
        }
    }
    return $false
}

function Click-CourseListNav {
    $root = Get-Root
    $all = Get-Elements $root
    $nav = $all | Where-Object {
        $_.Current.ControlType -eq [System.Windows.Automation.ControlType]::ListItem -and
        $_.Current.Name -match '我的学习' -and
        (Test-FiniteRect $_.Current.BoundingRectangle)
    } | Select-Object -First 1
    if ($null -ne $nav) {
        $clicked = Click-Element $nav
    }
    else {
        $clicked = $false
    }
    if ($clicked) {
        Start-Sleep -Milliseconds 700
        return $true
    }
    return $false
}

function Open-NextCourse {
    if (-not (Click-InPageBack)) {
        Click-CourseListNav | Out-Null
    }
    $courses = @(Get-CourseListState)
    $next = $courses | Where-Object {
        $_.Status -ne $script:CompletedText -and
        $_.Status -ne $script:PassedText
    } | Select-Object -First 1
    if ($null -eq $next) {
        return ''
    }
    if (Click-Element $next.Element) {
        Start-Sleep -Seconds 4
        Select-PlayerTab | Out-Null
        $state = Get-PlayerState (Get-Root)
        if ($null -ne $state -and $state.IsPaused -and $null -ne $state.PlayButton) {
            Click-Element $state.PlayButton | Out-Null
        }
        return $next.Title
    }
    return ''
}

if ($Stop) {
    $me = $PID
    $matches = Get-CimInstance Win32_Process |
        Where-Object {
            $_.ProcessId -ne $me -and
            $_.CommandLine -and
            $_.CommandLine -like "*$script:ScriptLeaf*"
        }
    foreach ($proc in $matches) {
        Stop-Process -Id $proc.ProcessId -Force -ErrorAction SilentlyContinue
        Write-Log "Stopped watchdog PID $($proc.ProcessId)"
    }
    if (-not $matches) {
        Write-Log 'No running watchdog found.'
    }
    return
}

$startedAt = Get-Date
$lastDashboard = $startedAt
$lastLog = ''
$pausedCount = 0
$lastNextClick = $startedAt.AddMinutes(-2)
$lastRecovery = $startedAt.AddMinutes(-1)
$recoveryCount = 0
$nextClickCount = 0
$lastAction = '-'

if (-not (Select-PlayerTab)) {
    Write-Log 'No course player tab found. Open the course page and start the video first.'
    if ($Once) {
        return
    }
}

if ($Once) {
    $state = Get-PlayerState (Get-Root)
    if ($null -eq $state) {
        Write-Log 'No player state available.'
    }
    else {
        [pscustomobject]@{
            Course       = $state.Course
            Progress     = $state.Progress
            Playing      = $state.IsPlaying
            ActiveLesson = "$($state.ActiveLesson)%"
            NeedNext     = $state.NeedNext
            Log          = $script:LogPath
        } | Format-List
    }
    return
}

$existing = Get-CimInstance Win32_Process |
    Where-Object {
        $_.ProcessId -ne $PID -and
        $_.CommandLine -and
        $_.CommandLine -like "*$script:ScriptLeaf*"
    }
if ($existing) {
    $existingIds = ($existing | ForEach-Object { $_.ProcessId }) -join ', '
    $msg = "Portable watchdog already running. PID(s): $existingIds"
    Write-Log $msg
    Write-Screen $msg
    return
}

Write-Log "Portable watchdog started. Interval=$IntervalSeconds seconds. Visible=$([bool]$Visible). Log=$script:LogPath"
Write-Log "$script:AutoNextText=$([bool]$AutoNextCourse)"

while ($true) {
    if ($MaxHours -gt 0 -and ((Get-Date) - $startedAt).TotalHours -ge $MaxHours) {
        Write-Log "MaxHours reached ($MaxHours). Stopping."
        break
    }

    Start-Sleep -Seconds $IntervalSeconds
    Select-PlayerTab | Out-Null
    $root = Get-Root
    $state = Get-PlayerState $root

    if ($null -eq $state) {
        $pausedCount = 0
        Write-Log 'Player not visible; waiting.'
        continue
    }

    if ($CourseKeyword -and $state.Course -notlike "*$CourseKeyword*") {
        Write-Log "Course does not match '$CourseKeyword': $($state.Course)"
        continue
    }

    $signature = "$($state.Course)|$($state.Progress)|$($state.ActiveLesson)"
    $dashboardChanged = $false
    if ($signature -ne $lastLog) {
        Write-Log "$($state.Course) progress=$($state.Progress) lesson=$($state.ActiveLesson)%"
        $lastLog = $signature
        $dashboardChanged = $true
    }

    if ($dashboardChanged -or ((Get-Date) - $lastDashboard).TotalSeconds -ge 30) {
        Format-Dashboard -State $state -StartTime $startedAt -LastAction $lastAction -Recoveries $recoveryCount -NextClicks $nextClickCount
        $lastDashboard = Get-Date
    }

    if ($state.IsPaused) {
        $pausedCount++
        $canRecover = ((Get-Date) - $lastRecovery).TotalSeconds -ge 45
        if ($pausedCount -ge 3 -and $canRecover) {
            if (Click-Element $state.PlayButton) {
                $lastAction = 'resumed playback'
                Write-Log $lastAction
                $lastRecovery = Get-Date
                $recoveryCount++
                Format-Dashboard -State $state -StartTime $startedAt -LastAction $lastAction -Recoveries $recoveryCount -NextClicks $nextClickCount
            }
            $pausedCount = 0
        }
        continue
    }

    $pausedCount = 0

    if ($state.NeedNext -and -not $AutoNextCourse -and ((Get-Date) - $lastNextClick).TotalSeconds -ge 60) {
        if (Click-Element $state.NextLesson.Element) {
            $lastAction = "selected next lesson $($state.NextLesson.Index)"
            Write-Log $lastAction
            $lastNextClick = Get-Date
            $nextClickCount++
            $lastLog = ''
            Format-Dashboard -State $state -StartTime $startedAt -LastAction $lastAction -Recoveries $recoveryCount -NextClicks $nextClickCount
        }
    }

    if ($AutoNextCourse -and
        $state.LessonCount -gt 0 -and
        $state.DoneCount -ge $state.LessonCount -and
        ((Get-Date) - $lastNextClick).TotalSeconds -ge 120) {
        $finished = $state.Course
        $nextTitle = Open-NextCourse
        if ($nextTitle) {
            $lastAction = "auto next course: $nextTitle"
            Write-Log $lastAction
            $lastNextClick = Get-Date
            $lastLog = ''
            Format-Dashboard -State $state -StartTime $startedAt -LastAction $lastAction -Recoveries $recoveryCount -NextClicks $nextClickCount
        }
        else {
            Write-Log "No unfinished course found after: $finished"
            $lastNextClick = Get-Date
        }
    }
}

Write-Log 'Portable watchdog stopped.'
