#requires -Version 5.1
<#
.SYNOPSIS
    注册 / 卸载「音视频分离」右键菜单项（当前用户 HKCU，无需管理员）。

.DESCRIPTION
    在 HKCU\Software\Classes\SystemFileAssociations\<扩展名>\shell\AVSplit
    下写入静态动词，调用同目录的 avsplit.ps1。

    Windows 11 默认会把这类传统菜单项收进「显示更多选项」；
    右键后按 Shift+F10 可直接打开经典菜单。

.PARAMETER Extension
    要注册的扩展名列表，默认覆盖常见视频容器。

.PARAMETER Uninstall
    移除本工具写入的菜单项。

.EXAMPLE
    .\install.ps1

.EXAMPLE
    .\install.ps1 -Extension .mp4,.mkv

.EXAMPLE
    .\install.ps1 -Uninstall
#>
[CmdletBinding()]
param(
    [string[]]$Extension = @(
        '.mp4', '.mkv', '.mov', '.avi', '.wmv', '.flv', '.webm', '.m4v',
        '.ts', '.mts', '.m2ts', '.3gp', '.rmvb', '.rm',
        '.mpg', '.mpeg', '.vob', '.ogv', '.asf', '.f4v', '.divx'
    ),

    [switch]$Uninstall
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$scriptPath = Join-Path $PSScriptRoot 'avsplit.ps1'
if (-not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) {
    throw "找不到 $scriptPath，请保持 install.ps1 与 avsplit.ps1 在同一目录。"
}

$scriptPath = (Resolve-Path -LiteralPath $scriptPath).ProviderPath
$powerShellExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
if (-not (Test-Path -LiteralPath $powerShellExe -PathType Leaf)) {
    $powerShellExe = (Get-Command powershell.exe -ErrorAction Stop).Source
}

$title = '音视频分离'
$commandLine = '"{0}" -NoProfile -ExecutionPolicy Bypass -File "{1}" "%1"' -f $powerShellExe, $scriptPath

$registered = 0
$removed = 0

foreach ($item in $Extension) {
    if ([string]::IsNullOrWhiteSpace($item)) { continue }

    $ext = $item.Trim()
    if (-not $ext.StartsWith('.')) { $ext = '.' + $ext }

    $key = "HKCU:\Software\Classes\SystemFileAssociations\$ext\shell\AVSplit"

    if ($Uninstall) {
        if (Test-Path -LiteralPath $key) {
            Remove-Item -LiteralPath $key -Recurse -Force
            $removed++
        }
        continue
    }

    New-Item -Path $key -Force | Out-Null
    Set-ItemProperty -LiteralPath $key -Name '(default)' -Value $title
    New-ItemProperty -LiteralPath $key -Name 'MultiSelectModel' -Value 'Document' `
        -PropertyType String -Force | Out-Null

    $cmdKey = Join-Path $key 'command'
    New-Item -Path $cmdKey -Force | Out-Null
    Set-ItemProperty -LiteralPath $cmdKey -Name '(default)' -Value $commandLine

    $registered++
}

# 兼容清理：早期版本可能注册在感知类型 video 下
$legacyKey = 'HKCU:\Software\Classes\SystemFileAssociations\video\shell\AVSplit'
if ($Uninstall -and (Test-Path -LiteralPath $legacyKey)) {
    Remove-Item -LiteralPath $legacyKey -Recurse -Force
}

Write-Host ''
if ($Uninstall) {
    Write-Host ("已移除 {0} 个扩展名的菜单项。" -f $removed) -ForegroundColor Green
} else {
    Write-Host ("已注册 {0} 个扩展名。" -f $registered) -ForegroundColor Green
    Write-Host ''
    Write-Host '命令：' -ForegroundColor DarkGray
    Write-Host ('  ' + $commandLine) -ForegroundColor DarkGray
    Write-Host ''
    Write-Host 'Windows 11 使用方式：右键视频 →「显示更多选项」→「音视频分离」；' -ForegroundColor Yellow
    Write-Host '或直接按 Shift+F10 打开经典菜单。' -ForegroundColor Yellow
    Write-Host '如果菜单里没有出现，重启一次资源管理器（任务管理器 → 重新启动）。' -ForegroundColor DarkGray
}

Write-Host ''
Write-Host '提示：脚本使用当前用户的 HKCU，不需要管理员权限；-Uninstall 可完整移除。' -ForegroundColor DarkGray
