#requires -Version 5.1
<#
.SYNOPSIS
    音视频分离：为视频文件原地生成「无声视频」和「音频」两个文件。

.DESCRIPTION
    右键菜单原型。全程使用 ffmpeg 流复制（-c copy），不重新编码：
    速度快、画质/音质无损，HDR、字幕、章节都会保留。

    输出命名：
      <原名> (静音)<原扩展名>    去掉音轨的视频
      <原名><音频扩展名>         单独的音轨（按编码自动选择容器）

.PARAMETER Path
    一个或多个视频文件路径。由资源管理器右键菜单传入。

.PARAMETER NoPause
    结束后不暂停（供脚本或自动化调用）。

.EXAMPLE
    .\avsplit.ps1 'D:\video\a.mp4' -NoPause

.NOTES
    依赖 ffmpeg / ffprobe，查找顺序：
      1. 环境变量 AVSPLIT_FFMPEG / AVSPLIT_FFPROBE
      2. 本脚本同目录（或同目录下 bin\）
      3. winget 的 Links 目录、C:\ffmpeg\bin、PATH
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
    [string[]]$Path,

    [switch]$NoPause
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

# ---- 控制台编码 / 标题 -----------------------------------------------------
try {
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [Console]::OutputEncoding = $utf8
    $OutputEncoding = $utf8
} catch { }
try { $Host.UI.RawUI.WindowTitle = '音视频分离' } catch { }

# ---- 日志 -----------------------------------------------------------------
$logRoot = $env:LOCALAPPDATA
if (-not $logRoot) { $logRoot = $env:TEMP }
$script:LogDir  = Join-Path $logRoot 'ToolboxAVSplit'
$script:LogFile = Join-Path $script:LogDir 'avsplit.log'

try {
    if ((Test-Path -LiteralPath $script:LogFile) -and
        ((Get-Item -LiteralPath $script:LogFile).Length -gt 2MB)) {
        Move-Item -LiteralPath $script:LogFile -Destination ($script:LogFile + '.old') -Force
    }
} catch { }

function Write-Log {
    param(
        [string]$Message,
        [string]$Level = 'INFO'
    )
    $line = '{0} [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message
    try {
        if (-not (Test-Path -LiteralPath $script:LogDir)) {
            New-Item -ItemType Directory -Path $script:LogDir -Force | Out-Null
        }
        Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8
    } catch { }
}

# ---- 工具函数 --------------------------------------------------------------
function Resolve-Tool {
    param(
        [string]$Name,
        [string]$EnvVar
    )
    if ($EnvVar) {
        $v = [Environment]::GetEnvironmentVariable($EnvVar, 'Process')
        if ($v -and (Test-Path -LiteralPath $v -PathType Leaf)) {
            return (Resolve-Path -LiteralPath $v).ProviderPath
        }
    }

    $candidates = @()
    if ($PSScriptRoot) {
        $candidates += (Join-Path $PSScriptRoot ($Name + '.exe'))
        $candidates += (Join-Path $PSScriptRoot ('bin\' + $Name + '.exe'))
    }
    if ($env:LOCALAPPDATA) {
        $candidates += (Join-Path $env:LOCALAPPDATA ('Microsoft\WinGet\Links\' + $Name + '.exe'))
    }
    if ($env:ProgramFiles) {
        $candidates += (Join-Path $env:ProgramFiles ('ffmpeg\bin\' + $Name + '.exe'))
    }
    $candidates += ('C:\ffmpeg\bin\' + $Name + '.exe')

    foreach ($c in $candidates) {
        if ($c -and (Test-Path -LiteralPath $c -PathType Leaf)) {
            return (Resolve-Path -LiteralPath $c).ProviderPath
        }
    }

    $cmd = Get-Command ($Name + '.exe') -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Source }
    return $null
}

function Get-StreamInfo {
    param([string]$File)

    $json = & $script:FFprobe -v error -show_entries stream=index,codec_type,codec_name -of json -i $File 2>$null | Out-String
    $code = $LASTEXITCODE

    if ($code -ne 0) { throw "无法读取媒体信息（ffprobe 退出码 $code）" }
    if ([string]::IsNullOrWhiteSpace($json)) { throw 'ffprobe 没有返回数据' }

    try {
        $obj = $json | ConvertFrom-Json
    } catch {
        throw 'ffprobe 输出不是有效的 JSON'
    }

    if ($null -eq $obj.PSObject.Properties['streams']) { return @() }
    return @($obj.streams)
}

function Get-UniquePath {
    param(
        [string]$Directory,
        [string]$BaseName,
        [string]$Extension
    )
    $candidate = Join-Path $Directory ($BaseName + $Extension)
    if (-not (Test-Path -LiteralPath $candidate)) { return $candidate }

    for ($i = 2; $i -lt 1000; $i++) {
        $candidate = Join-Path $Directory ('{0} ({1}){2}' -f $BaseName, $i, $Extension)
        if (-not (Test-Path -LiteralPath $candidate)) { return $candidate }
    }
    throw "无法为「$BaseName」找到可用的输出文件名"
}

function Get-AudioExtension {
    param([string]$Codec)

    switch -Regex ($Codec) {
        '^aac$'    { return '.m4a' }
        '^alac$'   { return '.m4a' }
        '^mp3$'    { return '.mp3' }
        '^opus$'   { return '.opus' }
        '^vorbis$' { return '.ogg' }
        '^flac$'   { return '.flac' }
        '^ac3$'    { return '.ac3' }
        '^eac3$'   { return '.eac3' }
        '^dts$'    { return '.dts' }
        '^truehd$' { return '.thd' }
        '^pcm_'    { return '.wav' }
        default    { return '.mka' }
    }
}

function Test-OutputFile {
    param([string]$File)
    try {
        $item = Get-Item -LiteralPath $File -ErrorAction Stop
        return ($item.Length -gt 0)
    } catch {
        return $false
    }
}

function Invoke-FFmpeg {
    param([string[]]$Arguments)

    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    & $script:FFmpeg @Arguments
    $code = $LASTEXITCODE
    $watch.Stop()

    Write-Log ('ffmpeg exit={0} elapsed={1:n1}s args={2}' -f $code, $watch.Elapsed.TotalSeconds, ($Arguments -join ' '))
    return $code
}

function Invoke-Split {
    param([string]$File)

    if (-not (Test-Path -LiteralPath $File -PathType Leaf)) {
        throw "文件不存在：$File"
    }

    $full = (Resolve-Path -LiteralPath $File).ProviderPath
    $dir  = [System.IO.Path]::GetDirectoryName($full)
    $stem = [System.IO.Path]::GetFileNameWithoutExtension($full)
    $ext  = [System.IO.Path]::GetExtension($full)
    if ([string]::IsNullOrEmpty($ext)) { $ext = '.mkv' }

    Write-Host '  读取媒体信息...' -ForegroundColor DarkGray
    $streams = @(Get-StreamInfo -File $full)
    $videos  = @($streams | Where-Object { $_.codec_type -eq 'video' })
    $audios  = @($streams | Where-Object { $_.codec_type -eq 'audio' })

    if ($videos.Count -eq 0) {
        Write-Host '  没有视频流，跳过。' -ForegroundColor Yellow
        return [pscustomobject]@{ Status = 'skipped'; Message = '没有视频流'; Outputs = @() }
    }
    if ($audios.Count -eq 0) {
        Write-Host '  该文件本来就没有音轨，无需分离，跳过。' -ForegroundColor Yellow
        return [pscustomobject]@{ Status = 'skipped'; Message = '没有音轨'; Outputs = @() }
    }

    $result = [pscustomobject]@{
        Status  = 'ok'
        Message = ''
        Outputs = @()
    }

    # ---- 1. 无声视频 ------------------------------------------------------
    $mutedBase = $stem + ' (静音)'
    $mutedExts = @($ext)
    if ($ext -ne '.mkv') { $mutedExts += '.mkv' }

    $mutedOut = $null
    $lastError = ''

    for ($i = 0; $i -lt $mutedExts.Count; $i++) {
        $me  = $mutedExts[$i]
        $out = Get-UniquePath -Directory $dir -BaseName $mutedBase -Extension $me
        Write-Host ('  [1/2] 生成无声视频 -> {0}' -f [System.IO.Path]::GetFileName($out)) -ForegroundColor Gray

        $code = Invoke-FFmpeg -Arguments @(
            '-hide_banner', '-nostdin', '-y', '-loglevel', 'warning',
            '-i', $full,
            '-map', '0', '-map', '-0:a', '-c', 'copy',
            $out
        )

        if ($code -eq 0 -and (Test-OutputFile -File $out)) {
            $mutedOut = $out
            break
        }

        Remove-Item -LiteralPath $out -Force -ErrorAction SilentlyContinue
        $lastError = "ffmpeg 退出码 $code"
        if ($i -lt ($mutedExts.Count - 1)) {
            Write-Host '  当前容器写入失败，改用 .mkv 重试...' -ForegroundColor Yellow
        }
    }

    if (-not $mutedOut) {
        throw "无声视频生成失败：$lastError"
    }
    $result.Outputs += $mutedOut

    # ---- 2. 音频 ----------------------------------------------------------
    $codec    = [string]$audios[0].codec_name
    $audioExt = Get-AudioExtension -Codec $codec
    $audioExts = @($audioExt)
    if ($audioExt -ne '.mka') { $audioExts += '.mka' }

    $audioOut = $null

    for ($i = 0; $i -lt $audioExts.Count; $i++) {
        $ae  = $audioExts[$i]
        $out = Get-UniquePath -Directory $dir -BaseName $stem -Extension $ae
        Write-Host ('  [2/2] 提取音频（{0}） -> {1}' -f $codec, [System.IO.Path]::GetFileName($out)) -ForegroundColor Gray

        $rc = Invoke-FFmpeg -Arguments @(
            '-hide_banner', '-nostdin', '-y', '-loglevel', 'warning',
            '-i', $full,
            '-map', '0:a:0', '-vn', '-c', 'copy',
            $out
        )

        if ($rc -eq 0 -and (Test-OutputFile -File $out)) {
            $audioOut = $out
            break
        }

        Remove-Item -LiteralPath $out -Force -ErrorAction SilentlyContinue
        $lastError = "ffmpeg 退出码 $rc"
        if ($i -lt ($audioExts.Count - 1)) {
            Write-Host '  音频容器不兼容，改用 .mka 重试...' -ForegroundColor Yellow
        }
    }

    if (-not $audioOut) {
        throw "音频生成失败：$lastError（无声视频已生成：$mutedOut）"
    }
    $result.Outputs += $audioOut

    foreach ($o in $result.Outputs) {
        $len = (Get-Item -LiteralPath $o).Length
        Write-Host ('  ✓ {0}  ({1:n1} MB)' -f [System.IO.Path]::GetFileName($o), ($len / 1MB)) -ForegroundColor Green
    }

    if ($audios.Count -gt 1) {
        $result.Message = "文件含 $($audios.Count) 条音轨，仅提取了第一条"
        Write-Host ('  提示：{0}' -f $result.Message) -ForegroundColor Yellow
    }

    return $result
}

function Wait-Close {
    param([string]$Message = '按回车键关闭...')
    if ($NoPause) { return }
    try {
        [void](Read-Host $Message)
    } catch {
        Start-Sleep -Seconds 3
    }
}

# ---- 主流程 ----------------------------------------------------------------
$targets = @()
foreach ($p in @($Path)) {
    if (-not [string]::IsNullOrWhiteSpace($p)) { $targets += $p }
}

if ($targets.Count -eq 0) {
    Write-Host '用法：avsplit.ps1 <视频文件> [更多文件...]' -ForegroundColor Yellow
    Write-Host '（正常使用时由右键菜单调用，不需要手动输入）'
    Wait-Close
    exit 2
}

$script:FFmpeg  = Resolve-Tool -Name 'ffmpeg'  -EnvVar 'AVSPLIT_FFMPEG'
$script:FFprobe = Resolve-Tool -Name 'ffprobe' -EnvVar 'AVSPLIT_FFPROBE'

if (-not $script:FFprobe -and $script:FFmpeg) {
    $cand = Join-Path ([System.IO.Path]::GetDirectoryName($script:FFmpeg)) 'ffprobe.exe'
    if (Test-Path -LiteralPath $cand -PathType Leaf) { $script:FFprobe = $cand }
}

if (-not $script:FFmpeg -or -not $script:FFprobe) {
    Write-Host '未找到 ffmpeg / ffprobe。' -ForegroundColor Red
    Write-Host ''
    Write-Host '安装方式（任选其一）：' -ForegroundColor Yellow
    Write-Host '  1) winget install Gyan.FFmpeg'
    Write-Host '  2) 把 ffmpeg.exe、ffprobe.exe 放到本脚本同一目录'
    Write-Host ''
    Write-Host '也可以用环境变量 AVSPLIT_FFMPEG / AVSPLIT_FFPROBE 指定完整路径。'
    Write-Log 'ffmpeg/ffprobe not found' 'ERROR'
    Wait-Close
    exit 3
}

Write-Log ('START files={0}' -f ($targets -join ' | '))

$ok = 0
$skipped = 0
$failed = 0

foreach ($t in $targets) {
    Write-Host ''
    Write-Host ('▶ {0}' -f $t) -ForegroundColor Cyan
    try {
        $r = Invoke-Split -File $t
        switch ($r.Status) {
            'ok'      { $ok++ }
            'skipped' { $skipped++ }
            default   { $failed++ }
        }
        if ($r.Message) { Write-Log ('NOTE {0} :: {1}' -f $t, $r.Message) }
    } catch {
        $failed++
        Write-Host ('  ✖ 失败：{0}' -f $_.Exception.Message) -ForegroundColor Red
        Write-Log ('FAIL {0} :: {1}' -f $t, $_.Exception.Message) 'ERROR'
    }
}

Write-Host ''
$summaryColor = 'Green'
if ($failed -gt 0) { $summaryColor = 'Red' }
elseif ($skipped -gt 0) { $summaryColor = 'Yellow' }
Write-Host ('完成：成功 {0}，跳过 {1}，失败 {2}' -f $ok, $skipped, $failed) -ForegroundColor $summaryColor
Write-Host ('日志：{0}' -f $script:LogFile) -ForegroundColor DarkGray

if ($failed -gt 0) {
    Wait-Close
    exit 1
}

if (-not $NoPause) { Start-Sleep -Milliseconds 2000 }
exit 0
