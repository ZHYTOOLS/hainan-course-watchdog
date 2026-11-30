param(
    [int]$Port = 8765,
    [switch]$OpenBrowser,
    [switch]$AutoNextCourse
)

# Local browser console for the portable course watchdog.
# Study reference and technical testing only.
# Do not use for illegal activities, paid services, cheating, or profit.

$ErrorActionPreference = 'Stop'

$script:BaseDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:WorkerScript = Join-Path $script:BaseDir 'hainan-course-watchdog-portable.ps1'
$script:GuiScript = Join-Path $script:BaseDir 'hainan-watchdog-gui.ps1'
$script:LogPath = Join-Path $script:BaseDir 'hainan-course-watchdog-portable.log'
$script:UrlPath = Join-Path $script:BaseDir 'hainan-web-console.url'
$script:WorkerLeaf = Split-Path -Leaf $script:WorkerScript
$script:ConsoleLeaf = Split-Path -Leaf $MyInvocation.MyCommand.Path
$script:Listener = $null

function Write-Line {
    param([string]$Message)
    Write-Output ("{0:yyyy-MM-dd HH:mm:ss} {1}" -f (Get-Date), $Message)
}

function Get-WorkerProcesses {
    Get-CimInstance Win32_Process |
        Where-Object {
            $_.ProcessId -ne $PID -and
            $_.CommandLine -and
            $_.CommandLine -like "*$script:WorkerLeaf*"
        }
}

function Get-ConsoleProcesses {
    Get-CimInstance Win32_Process |
        Where-Object {
            $_.ProcessId -ne $PID -and
            $_.CommandLine -and
            $_.CommandLine -like "*$script:ConsoleLeaf*" -and
            $_.CommandLine -notlike '*Get-CimInstance*'
        }
}

function Json-String {
    param([string]$Value)
    if ($null -eq $Value) {
        return ''
    }
    return ($Value -replace '\\', '\\' -replace '"', '\"' -replace "`r", '' -replace "`n", '\n')
}

function Send-Json {
    param(
        $Context,
        [object]$Data,
        [int]$StatusCode = 200
    )
    $text = $Data | ConvertTo-Json -Depth 4 -Compress
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($text)
    $Context.Response.StatusCode = $StatusCode
    $Context.Response.ContentType = 'application/json; charset=utf-8'
    $Context.Response.ContentLength64 = $bytes.Length
    $Context.Response.OutputStream.Write($bytes, 0, $bytes.Length)
    $Context.Response.Close()
}

function Send-Html {
    param($Context)

    $html = @'
<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<title>课程监听控制台</title>
<style>
body { font-family: Segoe UI, Arial, sans-serif; margin: 24px; background: #f5f7fb; color: #16213e; }
h1 { margin: 0 0 4px; font-size: 22px; }
.sub { color: #667085; margin-bottom: 18px; }
.panel { background: #fff; border: 1px solid #e4e7ec; border-radius: 8px; padding: 18px; margin-bottom: 16px; }
.row { display: flex; gap: 10px; flex-wrap: wrap; align-items: center; }
button { border: 0; border-radius: 6px; padding: 9px 16px; font-weight: 600; cursor: pointer; color: #fff; background: #2563eb; }
button.secondary { background: #475467; }
button.danger { background: #d92d20; }
button:disabled { opacity: .45; cursor: not-allowed; }
input[type=number] { width: 72px; padding: 7px; border: 1px solid #d0d5dd; border-radius: 6px; }
.status { font-weight: 700; font-size: 18px; margin: 14px 0 6px; }
.ok { color: #067647; }
.bad { color: #b42318; }
.kv { display: grid; grid-template-columns: 130px 1fr; gap: 7px; margin-top: 10px; }
.k { color: #667085; }
pre { background: #111827; color: #d1fae5; padding: 14px; border-radius: 7px; min-height: 330px; max-height: 480px; overflow: auto; white-space: pre-wrap; word-break: break-word; }
.note { color: #667085; font-size: 13px; margin-top: 10px; }
</style>
</head>
<body>
<h1>课程监听控制台</h1>
<div class="sub">本地浏览器控制台，无需联网和额外软件。</div>

<div class="panel">
  <div class="row">
    <button id="btnStart">启动</button>
    <button id="btnStop" class="danger">停止</button>
    <button id="btnOnce" class="secondary">单次检测</button>
    <button id="btnMute" class="secondary">静音</button>
    <button id="btnRefresh" class="secondary">刷新</button>
    <label>间隔秒</label>
    <input id="interval" type="number" min="2" max="60" value="5">
    <label><input id="autoNext" type="checkbox"> 自动切换下一门课程</label>
  </div>
  <div id="status" class="status bad">加载中...</div>
  <div class="kv">
    <div class="k">当前课程</div><div id="course">-</div>
    <div class="k">总进度</div><div id="progress">-</div>
    <div class="k">最近记录</div><div id="latest">-</div>
    <div class="k">进程号</div><div id="pid">-</div>
  </div>
  <div class="note">请先打开课程页面并手动播放视频；本工具只保持播放，并在小节到 100% 后进入下一节。</div>
  <div class="note">说明：本项目开源、仅供学习参考和技术测试。软件不是商品，不提供付费授权，也不使用前置 star 验证。喜欢的话欢迎到 GitHub 仓库自愿点 Star。</div>
</div>

<div class="panel">
  <div class="row"><strong>日志</strong><button id="btnOpenLog" class="secondary">打开日志</button></div>
  <pre id="log"></pre>
</div>

<script>
const $ = id => document.getElementById(id);
async function req(path, options) {
  const r = await fetch(path, options);
  return await r.json();
}
function setStatus(running, pidText) {
  $('status').textContent = running ? '运行中' : '已停止';
  $('status').className = running ? 'status ok' : 'status bad';
  $('btnStart').disabled = running;
  $('btnStop').disabled = !running;
  $('pid').textContent = pidText || '-';
}
async function refresh() {
  try {
    const s = await req('/status');
    setStatus(s.running, s.pids);
    $('course').textContent = s.course || '-';
    $('progress').textContent = s.progress || '-';
    $('latest').textContent = s.latest || '-';
    $('log').textContent = s.log || '';
  } catch (e) {
    $('status').textContent = '控制台错误';
    $('status').className = 'status bad';
    $('log').textContent = String(e);
  }
}
$('btnStart').onclick = async () => {
  const interval = parseInt($('interval').value || '5', 10);
  const auto = $('autoNext').checked ? '1' : '0';
  const r = await req('/start?interval=' + interval + '&autoNext=' + auto, {method:'POST'});
  alert(r.message || '已启动');
  refresh();
};
$('btnStop').onclick = async () => {
  const r = await req('/stop', {method:'POST'});
  alert(r.message || '已停止');
  refresh();
};
$('btnOnce').onclick = async () => {
  const r = await req('/once', {method:'POST'});
  alert(r.output || r.message || '无输出');
};
$('btnMute').onclick = async () => {
  await fetch('/mute', {method:'POST'});
  $('btnMute').textContent = '已发送静音';
  setTimeout(() => $('btnMute').textContent = '静音', 2000);
};
$('btnRefresh').onclick = refresh;
$('btnOpenLog').onclick = () => fetch('/open-log', {method:'POST'});
refresh();
setInterval(refresh, 3000);
</script>
</body>
</html>
'@
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($html)
    $Context.Response.StatusCode = 200
    $Context.Response.ContentType = 'text/html; charset=utf-8'
    $Context.Response.ContentLength64 = $bytes.Length
    $Context.Response.OutputStream.Write($bytes, 0, $bytes.Length)
    $Context.Response.Close()
}

function Get-StatusObject {
    $procs = @(Get-WorkerProcesses)
    $lines = @()
    if (Test-Path -LiteralPath $script:LogPath) {
        $lines = @(Get-Content -LiteralPath $script:LogPath -Tail 80 -Encoding UTF8)
    }
    $latest = ''
    $course = ''
    $progress = ''
    for ($i = $lines.Count - 1; $i -ge 0; $i--) {
        $line = $lines[$i]
        if ($line -match 'progress=.*lesson=') {
            $latest = $line
            if ($line -match '^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2} (.*?) progress=') {
                $course = $Matches[1]
            }
            if ($line -match 'progress=([^ ]+)') {
                $progress = $Matches[1]
            }
            break
        }
    }
    [pscustomobject]@{
        running = $procs.Count -gt 0
        pids    = (($procs | ForEach-Object { $_.ProcessId }) -join ', ')
        course  = $course
        progress = $progress
        latest  = $latest
        log     = ($lines -join "`n")
    }
}

function Start-Worker {
    param([int]$IntervalSeconds)
    $procs = @(Get-WorkerProcesses)
    if ($procs.Count -gt 0) {
        return "Already running. PID(s): $(($procs | ForEach-Object { $_.ProcessId }) -join ', ')"
    }
    if (-not (Test-Path -LiteralPath $script:WorkerScript)) {
        return 'Worker script not found.'
    }
    $arguments = @(
        '-NoProfile',
        '-ExecutionPolicy', 'Bypass',
        '-File', ('"' + $script:WorkerScript + '"'),
        '-IntervalSeconds', $IntervalSeconds
    )
    if ($script:AutoNextCourse) {
        $arguments += '-AutoNextCourse'
    }
    Start-Process -FilePath 'powershell.exe' -ArgumentList $arguments -WindowStyle Hidden | Out-Null
    Start-Sleep -Milliseconds 800
    return '已启动。'
}

function Stop-Worker {
    if (-not (Test-Path -LiteralPath $script:WorkerScript)) {
        return 'Worker script not found.'
    }
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script:WorkerScript -Stop | Out-Null
    return '已停止。'
}

function Invoke-Once {
    if (-not (Test-Path -LiteralPath $script:WorkerScript)) {
        return 'Worker script not found.'
    }
    $out = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script:WorkerScript -Once 2>&1 | Out-String
    return $out.Trim()
}

function Invoke-Mute {
    Add-Type -AssemblyName System.Windows.Forms
    [System.Windows.Forms.SendKeys]::SendWait('^{m}')
    return 'Mute shortcut sent.'
}

$listener = $null
$chosenPort = $Port
for ($p = $Port; $p -lt ($Port + 20); $p++) {
    $candidate = New-Object System.Net.HttpListener
    $prefix = "http://127.0.0.1:$p/"
    try {
        $candidate.Prefixes.Add($prefix)
        $candidate.Start()
        $listener = $candidate
        $chosenPort = $p
        break
    }
    catch {
        try { $candidate.Close() } catch {}
    }
}

if ($null -eq $listener) {
    throw "Cannot bind local console port starting from $Port."
}

$url = "http://127.0.0.1:$chosenPort/"
Set-Content -LiteralPath $script:UrlPath -Value $url -Encoding ASCII
Write-Line "Course watchdog console listening on $url"

if ($OpenBrowser) {
    Start-Process $url
}

try {
    while ($listener.IsListening) {
        $context = $listener.GetContext()
        $path = $context.Request.Url.AbsolutePath
        $method = $context.Request.HttpMethod

        try {
            if ($path -eq '/' -or $path -eq '/index.html') {
                Send-Html $context
            }
            elseif ($path -eq '/status') {
                Send-Json $context (Get-StatusObject)
            }
            elseif ($path -eq '/start' -and $method -eq 'POST') {
                $interval = 5
                if ($context.Request.QueryString['interval']) {
                    $interval = [int]$context.Request.QueryString['interval']
                }
                $script:AutoNextCourse = $context.Request.QueryString['autoNext'] -eq '1'
                $message = Start-Worker -IntervalSeconds $interval
                Send-Json $context @{ ok = $true; message = $message }
            }
            elseif ($path -eq '/stop' -and $method -eq 'POST') {
                $message = Stop-Worker
                Send-Json $context @{ ok = $true; message = $message }
            }
            elseif ($path -eq '/once' -and $method -eq 'POST') {
                $output = Invoke-Once
                Send-Json $context @{ ok = $true; output = $output }
            }
            elseif ($path -eq '/mute' -and $method -eq 'POST') {
                Activate-Browser | Out-Null
                $output = Invoke-Mute
                Send-Json $context @{ ok = $true; output = $output }
            }
            elseif ($path -eq '/open-log' -and $method -eq 'POST') {
                if (Test-Path -LiteralPath $script:LogPath) {
                    Start-Process -FilePath 'notepad.exe' -ArgumentList ('"' + $script:LogPath + '"')
                }
                Send-Json $context @{ ok = $true }
            }
            else {
                Send-Json $context @{ ok = $false; message = 'Not found' } 404
            }
        }
        catch {
            Send-Json $context @{ ok = $false; message = $_.Exception.Message } 500
        }
    }
}
finally {
    try { $listener.Stop() } catch {}
    try { $listener.Close() } catch {}
}
