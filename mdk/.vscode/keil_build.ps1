#Requires -Version 5.1
<#
  Keil uVision 批量 编译 / 重新编译 / 烧录 / 清理 封装脚本
  供 VS Code 的 .vscode/tasks.json 调用，也可以直接在终端里运行。

  例：
    powershell -NoProfile -ExecutionPolicy Bypass -File keil_build.ps1 -Action build
    powershell -NoProfile -ExecutionPolicy Bypass -File keil_build.ps1 -Action rebuild
    powershell -NoProfile -ExecutionPolicy Bypass -File keil_build.ps1 -Action flash
    powershell -NoProfile -ExecutionPolicy Bypass -File keil_build.ps1 -Action flash -FlashTool cube
    powershell -NoProfile -ExecutionPolicy Bypass -File keil_build.ps1 -Action clean

  烧录有两条路，都在这台机器上实测通过：
    -FlashTool keil （默认）   用 UV4 -f，走工程里配好的 Keil ST-Link 驱动
                               日志出现 "Erase Done.Programming Done.Verify OK."
    -FlashTool cube            用 STM32CubeProgrammer CLI（目标状态异常时更稳）
                               日志出现 "Download verified successfully"

  UV4 返回码约定： 0=无警告无错误  1=只有警告  2=有错误  3=致命错误
  本脚本把 0/1 当成功（exit 0），>=2 当失败（exit 原返回码），
  这样"只有 warning"不会挡住 dependsOn 后面的烧录任务。
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('build', 'rebuild', 'flash', 'clean')]
    [string]$Action,

    # 烧录用哪条路：keil = UV4 -f（默认）；cube = STM32CubeProgrammer CLI
    [ValidateSet('keil', 'cube')]
    [string]$FlashTool = 'keil',

    # Keil UV4.exe（本机探测结果：MDK v5.37 / uVision 5.37.0.0）
    [string]$Uv4Path = 'D:\stm32\Tools\keil5\keil5_core\UV4\UV4.exe',

    # STM32CubeProgrammer 命令行（本机 v2.16.0）
    [string]$CubeCli = 'D:\stm32\Tools\CubeProgrammer\bin\STM32_Programmer_CLI.exe',

    # 要下载的镜像（仅 -FlashTool cube 用）
    [string]$Image,

    # 工程文件；默认取本脚本上一级目录（即 mdk）里的 stm32f407.uvprojx
    [string]$Project,

    # 日志目录；默认就放在 .vscode 下
    [string]$LogDir,

    [int]$TimeoutSec = 900,

    # 额外传给 UV4 的参数； -j0 = 批处理模式，不弹任何对话框
    [string[]]$ExtraArgs = @('-j0')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
# 记住控制台原本的输出编码（中文 Windows 上是 GBK/936）。
# 子进程被重定向时 .NET 默认用这个编码解码它的 stdout，
# 后面把 Console.OutputEncoding 改成 UTF-8 只是为了本脚本自己的中文输出，
# 不能让它影响到子进程输出（否则 STM32CubeProgrammer 的进度条会变乱码）。
$origOutEnc = $null
try { $origOutEnc = [Console]::OutputEncoding } catch { }
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }

$here = $PSScriptRoot
if (-not $Project) { $Project = Join-Path (Split-Path -Parent $here) 'stm32f407.uvprojx' }
if (-not $LogDir) { $LogDir = $here }
$Project = [System.IO.Path]::GetFullPath($Project)
$LogDir = [System.IO.Path]::GetFullPath($LogDir)
$workDir = Split-Path -Parent $Project          # UV4 必须在这个目录里跑，否则 ..\app 之类的相对路径会错
if (-not $Image) { $Image = Join-Path $workDir 'Objects\stm32f407.axf' }

$useCube = ($Action -eq 'flash' -and $FlashTool -eq 'cube')
$log = Join-Path $LogDir ("keil_{0}{1}.log" -f $Action, $(if ($useCube) { '_cube' } else { '' }))

if (-not (Test-Path -LiteralPath $LogDir)) { New-Item -ItemType Directory -Force -Path $LogDir | Out-Null }
if (Test-Path -LiteralPath $log) { Remove-Item -LiteralPath $log -Force }

function Quote-Arg([string]$a) { if ($a -match '[\s"]') { return '"' + $a + '"' } return $a }

function Invoke-Tool {
    param([string]$Exe, [string[]]$Arguments, [int]$TimeoutSeconds)
    if (-not (Test-Path -LiteralPath $Exe)) { throw "找不到可执行文件：$Exe" }
    Write-Host ('[CMD] "' + $Exe + '" ' + (($Arguments | ForEach-Object { Quote-Arg $_ }) -join ' '))
    Write-Host "[CMD] 工作目录：$workDir"
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Exe
    $psi.WorkingDirectory = $workDir
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    if ($origOutEnc) { try { $psi.StandardOutputEncoding = $origOutEnc } catch { } }
    $psi.Arguments = (($Arguments | ForEach-Object { Quote-Arg $_ }) -join ' ')
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $proc = [System.Diagnostics.Process]::Start($psi)
    $outTask = $proc.StandardOutput.ReadToEndAsync()
    $errTask = $proc.StandardError.ReadToEndAsync()
    if (-not $proc.WaitForExit($TimeoutSeconds * 1000)) {
        try { $proc.Kill() } catch { }
        throw "工具超过 $TimeoutSeconds 秒无响应，已强制结束：$Exe"
    }
    $sw.Stop()
    return [pscustomobject]@{
        ExitCode = $proc.ExitCode
        StdOut   = $outTask.Result
        StdErr   = $errTask.Result
        Seconds  = [math]::Round($sw.Elapsed.TotalSeconds, 2)
    }
}

# ---------------------------------------------------------------- 编译 / 重编 / 清理
if ($Action -ne 'flash') {
    $switchMap = @{ build = '-b'; rebuild = '-r'; clean = '-c' }
    if (-not (Test-Path -LiteralPath $Uv4Path)) { throw "找不到 UV4.exe：$Uv4Path" }
    if (-not (Test-Path -LiteralPath $Project)) { throw "找不到工程文件：$Project" }
    $uvArgv = @($switchMap[$Action], $Project) + $ExtraArgs + @('-o', $log)
    $r = Invoke-Tool -Exe $Uv4Path -Arguments $uvArgv -TimeoutSeconds $TimeoutSec
    $code = $r.ExitCode
    $lines = @()
    if (Test-Path -LiteralPath $log) { $lines = @(Get-Content -LiteralPath $log) }
    Write-Host ''
    Write-Host '---------------- Keil 原始输出（来自 -o 日志文件） ----------------'
    foreach ($l in $lines) { Write-Host $l }
    Write-Host '------------------------------------------------------------------'
    if ($r.StdOut -and $r.StdOut.Trim()) { Write-Host '--- stdout ---'; Write-Host $r.StdOut.Trim() }
    if ($r.StdErr -and $r.StdErr.Trim()) { Write-Host '--- stderr ---'; Write-Host $r.StdErr.Trim() }
    Write-Host ("[UV4] 返回码 = $code ，耗时 $($r.Seconds) 秒")
    $errCount = -1; $warnCount = -1
    foreach ($l in $lines) {
        if ($l -match '(\d+)\s+Error\(s\),\s*(\d+)\s+Warning\(s\)') { $errCount = [int]$Matches[1]; $warnCount = [int]$Matches[2] }
    }
    if ($errCount -ge 0) { Write-Host "[UV4] 日志摘要：$errCount error / $warnCount warning" }
    $codeText = switch ($code) {
        0 { '0 = 无警告无错误' }
        1 { '1 = 只有警告' }
        2 { '2 = 有错误' }
        3 { '3 = 致命错误' }
        default { "$code （其他返回码见 Keil 手册）" }
    }
    Write-Host "[UV4] 返回码含义：$codeText"
    switch ($code) {
        0 { Write-Host '[UV4] 结果：成功（0 error / 0 warning）'; exit 0 }
        1 { Write-Host '[UV4] 结果：成功（只有 warning）'; exit 0 }
        2 { Write-Host '[UV4] 结果：失败（有 error）'; exit 2 }
        3 { Write-Host '[UV4] 结果：失败（致命错误）'; exit 3 }
        default { Write-Host "[UV4] 结果：失败（返回码 $code）"; exit $code }
    }
}

# ---------------------------------------------------------------- 烧录
# 实测发现：UV4 -f（Keil 自带的 ST-Link 驱动）偶发「第一次连接失败」，
#   日志为  Erase Failed!Internal command error
#            Error: Flash Download failed  -  "Cortex-M4"
# 紧接着原样重跑一次必定成功（本机反复复现）。所以 keil 路径默认自动重试一次。
# 想改重试次数：设环境变量 KEIL_FLASH_ATTEMPTS
$transientRe = '(?i)(erase\s+failed|internal\s+command\s+error)'
$maxAttempts = 1
if (-not $useCube) { $maxAttempts = 2 }
if ($env:KEIL_FLASH_ATTEMPTS) { $maxAttempts = [int]$env:KEIL_FLASH_ATTEMPTS }

$attempt = 0
$r = $null
$lines = @()
$okMark = @()
$badMark = @()

while ($true) {
    $attempt++
    if (Test-Path -LiteralPath $log) { Remove-Item -LiteralPath $log -Force }

    if ($useCube) {
        if (-not (Test-Path -LiteralPath $Image)) { throw "找不到要下载的镜像：$Image（先编译一次）" }
        $argv = @('-c', 'port=SWD', '-w', $Image, '-v', '-rst')
        $r = Invoke-Tool -Exe $CubeCli -Arguments $argv -TimeoutSeconds $TimeoutSec
    }
    else {
        if (-not (Test-Path -LiteralPath $Uv4Path)) { throw "找不到 UV4.exe：$Uv4Path" }
        if (-not (Test-Path -LiteralPath $Project)) { throw "找不到工程文件：$Project" }
        $argv = @('-f', $Project) + $ExtraArgs + @('-o', $log)
        $r = Invoke-Tool -Exe $Uv4Path -Arguments $argv -TimeoutSeconds $TimeoutSec
    }

    # cube 用的是 stdout，这里把它落盘，保持“日志文件”的说法一致
    if ($useCube) { [System.IO.File]::WriteAllText($log, $r.StdOut, (New-Object System.Text.UTF8Encoding($false))) }
    $lines = @()
    if (Test-Path -LiteralPath $log) { $lines = @(Get-Content -LiteralPath $log) }

    Write-Host ''
    Write-Host ("---------------- 烧录原始输出（$FlashTool，第 $attempt 次尝试，来自日志文件） ----------------")
    foreach ($l in $lines) { Write-Host $l }
    Write-Host '------------------------------------------------------------------'
    if ($useCube -and $r.StdErr -and $r.StdErr.Trim()) { Write-Host '--- stderr ---'; Write-Host $r.StdErr.Trim() }
    Write-Host ("[{0}] 返回码 = {1} ，耗时 {2} 秒" -f $FlashTool, $r.ExitCode, $r.Seconds)

    $okMark = @($lines | Where-Object { $_ -match '(?i)(programming\s+done|verify\s+ok|download\s+verified\s+successfully|application\s+running)' })
    $badMark = @($lines | Where-Object { $_ -match '(?i)(erase\s+failed|flash\s+download\s+failed|no\s+st-?link|no\s+j-?link|not\s+found|cannot\s+(open|connect|load)|failed|error\s*:)' })

    if ($okMark.Count -gt 0 -and $badMark.Count -eq 0) { break }

    # "No ST-LINK detected" 属于硬故障（没插调试器），不该盲目重试；
    # 只有内部命令错误这种"首次连接握手失败"才重试
    $joined = ($lines -join "`n")
    $transientHit = ($joined -match $transientRe) -and ($joined -notmatch '(?i)no\s+st-?link')
    if ($attempt -lt $maxAttempts -and $transientHit) {
        Write-Host ("[FLASH] 第 {0} 次失败：ST-Link 首次连接偶发 Internal command error，1.5 秒后自动重试…" -f $attempt)
        Start-Sleep -Milliseconds 1500
        continue
    }
    break
}

$code = $r.ExitCode
if ($okMark.Count -gt 0 -and $badMark.Count -eq 0) {
    Write-Host ('[FLASH] 结果：烧录成功（第 {0} 次尝试；{1}）' -f $attempt, $okMark[0].Trim())
    exit 0
}
if ($badMark.Count -gt 0) {
    Write-Host "[FLASH] 结果：烧录失败（已尝试 $attempt 次，日志里检出错误信息）"
    foreach ($b in $badMark) { Write-Host "        $b" }
    if ($FlashTool -eq 'keil') { Write-Host '[FLASH] 提示：Keil 的 -f 一直报 "Erase Failed" 时，改用「烧录备用 (STM32CubeProgrammer)」任务，或给开发板断电重上电后再试。' }
    exit 2
}
if ($code -ne 0) { Write-Host "[FLASH] 结果：烧录失败（返回码 $code）"; exit $code }
Write-Host '[FLASH] 结果：无法从日志判断烧录结果，请人工确认上面的原始输出'
exit 3