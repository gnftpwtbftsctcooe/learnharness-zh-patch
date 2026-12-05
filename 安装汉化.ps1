<#
  LearnHarness 汉化补丁
  用法：
    .\安装汉化.ps1                          # 自动找安装目录并安装
    .\安装汉化.ps1 -AppDir "D:\xxx\LearnHarness"
    .\安装汉化.ps1 -Restore                 # 还原成英文原版
    .\安装汉化.ps1 -Force                   # 版本校验不通过也强行装
#>
param(
    [string]$AppDir = "",
    [switch]$Restore,
    [switch]$Force
)
$ErrorActionPreference = "Stop"
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$specPath = [IO.Path]::Combine($here, "spec.json")
if (-not [IO.File]::Exists($specPath)) {
    Write-Host "缺少 spec.json，请保持压缩包内文件结构。" -ForegroundColor Red
    exit 1
}
$spec = Get-Content -LiteralPath $specPath -Raw -Encoding UTF8 | ConvertFrom-Json

function Find-AppDir {
    $cands = @(
        "E:\Software\LearnHarness",
        ([IO.Path]::Combine($env:LOCALAPPDATA, "Programs\LearnHarness")),
        ([IO.Path]::Combine($env:LOCALAPPDATA, "LearnHarness")),
        "C:\Program Files\LearnHarness",
        "D:\Software\LearnHarness"
    )
    foreach ($c in $cands) {
        if ($c -and [IO.Directory]::Exists([IO.Path]::Combine($c, "resources\server\standalone\.next"))) { return $c }
    }
    return $null
}

if (-not $AppDir) { $AppDir = Find-AppDir }
if (-not $AppDir) {
    Write-Host "没找到 LearnHarness 安装目录，请用 -AppDir 指定（该目录下应有 resources\server\standalone\.next）。" -ForegroundColor Red
    exit 1
}
if (-not [IO.Directory]::Exists([IO.Path]::Combine($AppDir, "resources\server\standalone\.next"))) {
    Write-Host "这个目录不像 LearnHarness：$AppDir" -ForegroundColor Red
    exit 1
}

Write-Host "=== LearnHarness 汉化补丁 ===" -ForegroundColor Cyan
Write-Host "安装目录: $AppDir"

$running = @()
try {
    $running = @(Get-Process -Name "LearnHarness" -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -and $_.Path.StartsWith($AppDir, [StringComparison]::OrdinalIgnoreCase) })
} catch { $running = @() }
if ($running.Count -gt 0 -and -not $Restore) {
    if (-not $Force) {
        Write-Host "LearnHarness 正在运行，请先完全退出（托盘也要退）再运行本脚本，或加 -Force。" -ForegroundColor Red
        exit 1
    }
    Write-Host "LearnHarness 正在运行，-Force 已指定，继续（下次启动生效）。" -ForegroundColor Yellow
}

$backupRoot = [IO.Path]::Combine($AppDir, ".zh-backup")

# ---------------- 还原 ----------------
if ($Restore) {
    $n = 0
    if ([IO.Directory]::Exists($backupRoot)) {
        foreach ($f in [IO.Directory]::GetFiles($backupRoot, "*", [IO.SearchOption]::AllDirectories)) {
            $rel = $f.Substring($backupRoot.Length).TrimStart('\')
            $dst = [IO.Path]::Combine($AppDir, $rel)
            $dir = [IO.Path]::GetDirectoryName($dst)
            if (-not [IO.Directory]::Exists($dir)) { [IO.Directory]::CreateDirectory($dir) | Out-Null }
            [IO.File]::Copy($f, $dst, $true)
            Write-Host "  还原 $rel"
            $n++
        }
        Write-Host ""
        Write-Host "完成：已从本机备份还原 $n 个文件。重启 LearnHarness 即为英文原版。" -ForegroundColor Green
        exit 0
    }
    Write-Host "本机没有 .zh-backup（可能不是用本补丁装的），改用包内英文原版还原界面文件。" -ForegroundColor Yellow
    foreach ($c in $spec.chunks) {
        $rel = $c.rel -replace '/', '\'
        $src = [IO.Path]::Combine($here, "files-en", $rel)
        $dst = [IO.Path]::Combine($AppDir, $rel)
        if ([IO.File]::Exists($src) -and [IO.File]::Exists($dst)) {
            [IO.File]::Copy($src, $dst, $true)
            Write-Host ("  还原 " + $rel)
            $n++
        }
    }
    Write-Host ""
    Write-Host "完成：已还原 $n 个界面文件。插件名（编码题/画板/闪卡/富代码块）要变回英文需重装官方安装包。" -ForegroundColor Green
    exit 0
}

# ---------------- 安装 ----------------
$entries = @()
foreach ($c in $spec.chunks) { $entries += , @{ rel = $c.rel; new = $c.new; orig = $c.orig; label = $c.rel } }
foreach ($p in $spec.plugins) { $entries += , @{ rel = $p.rel; new = ""; orig = ""; label = ("插件 " + $p.id) } }

$copied = 0; $skipped = 0; $mismatch = @()
foreach ($e in $entries) {
    $rel = $e.rel -replace '/', '\'
    $src = [IO.Path]::Combine($here, "files", $rel)
    $dst = [IO.Path]::Combine($AppDir, $rel)

    if (-not [IO.File]::Exists($src)) { Write-Host ("包内缺少文件: " + $rel) -ForegroundColor Red; exit 1 }
    if (-not [IO.File]::Exists($dst)) { Write-Host ("目标不存在: " + $rel) -ForegroundColor Red; exit 1 }

    $h = (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash.ToLower()
    if ($e.new -and $h -eq $e.new.ToLower()) {
        Write-Host ("  跳过 " + $rel + "（已是汉化版）") -ForegroundColor DarkGray
        $skipped++
        continue
    }
    if ($e.orig -and $h -ne $e.orig.ToLower() -and -not $Force) {
        $mismatch += , @{ rel = $rel; h = $h; label = $e.label; orig = $e.orig }
        continue
    }

    $bdst = [IO.Path]::Combine($backupRoot, $rel)
    $bdir = [IO.Path]::GetDirectoryName($bdst)
    if (-not [IO.Directory]::Exists($bdir)) { [IO.Directory]::CreateDirectory($bdir) | Out-Null }
    if (-not [IO.File]::Exists($bdst)) { [IO.File]::Copy($dst, $bdst, $true) }

    [IO.File]::Copy($src, $dst, $true)
    Write-Host ("  已汉化 " + $rel) -ForegroundColor Green
    $copied++
}

if ($mismatch.Count -gt 0) {
    Write-Host ""
    Write-Host "以下文件校验值不匹配，说明版本不同，已跳过：" -ForegroundColor Red
    foreach ($m in $mismatch) {
        Write-Host ("  {0}`n    当前 {1}`n    期望 {2}" -f $m.label, $m.h, $m.orig)
    }
    Write-Host "确认是同一版本（或愿意承担风险）可加 -Force 再跑一次。" -ForegroundColor Yellow
    exit 1
}

Write-Host ""
Write-Host ("完成：共替换 {0} 个文件（跳过 {1} 个）。原文件备份在 {2}" -f $copied, $skipped, $backupRoot) -ForegroundColor Green
Write-Host "接下来："
Write-Host "  1) 打开 LearnHarness，到「设置 → 通用」把「自动更新」关掉（否则更新会冲掉汉化）"
Write-Host "  2) 想还原：.\安装汉化.ps1 -Restore"
