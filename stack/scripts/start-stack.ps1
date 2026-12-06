# 用途：启动/更新本地 AI 网关栈（new-api + openseek），可选一并拉起 T0 WorkBuddy。
# 用法：
#   .\stack\scripts\start-stack.ps1                    # 只起 new-api + openseek
#   .\stack\scripts\start-stack.ps1 -WithWorkBuddy     # 同时构建并启动 T0 WorkBuddy 面板
#   .\stack\scripts\start-stack.ps1 -WhatIf            # 只打印将要执行的命令，不启动
param(
    [switch]$WithWorkBuddy,
    [switch]$WhatIf
)

. (Join-Path $PSScriptRoot '_common.ps1')

$layout = Get-RepoLayout
Test-ComposeFile -Path $layout.ComposeFile | Out-Null

if (-not $WhatIf) {
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        Exit-WithMessage '未找到 docker。先安装并启动 Docker Desktop。'
    }
    if (-not (Test-DockerReady)) {
        Exit-WithMessage 'Docker Desktop 未运行（docker info 失败），先启动 Docker Desktop。'
    }
}

$composeArgs = @('compose', '-f', $layout.ComposeFile, 'up', '-d')
if ($WithWorkBuddy) { $composeArgs += @('--profile', 'workbuddy') }

Write-Step '启动服务'
$display = 'docker ' + ($composeArgs -join ' ')
if ($WhatIf) {
    Write-Host "  [WhatIf] $display"
    Write-Host '  未执行。'
    exit 0
}

Set-Location $layout.RepoRoot
& docker @composeArgs
if ($LASTEXITCODE -ne 0) {
    Exit-WithMessage 'docker compose up 失败'
}

Write-Step '服务状态'
# 先取表头再过滤数据行，避免 Select-String 把表头一起过滤掉
$psOut = & docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'
if ($psOut) {
    $header = $psOut | Select-Object -First 1
    $rows = $psOut | Select-Object -Skip 1 | Select-String -Pattern 'new-api|openseek|workbuddy'
    Write-Host $header
    $rows | ForEach-Object { Write-Host $_.Line }
}

Write-Step '访问地址'
Write-Host '  new-api    : http://127.0.0.1:33101'
Write-Host '  openseek   : http://127.0.0.1:33266 (调试用)'
if ($WithWorkBuddy) {
    Write-Host '  workbuddy  : http://127.0.0.1:33863 (T0 面板)'
} else {
    Write-Host '  workbuddy  : 未启动（加 -WithWorkBuddy 或 docker compose --profile workbuddy up -d）'
}
Write-Host ''
Write-Host '下一步：.\stack\scripts\test-gateway.ps1'