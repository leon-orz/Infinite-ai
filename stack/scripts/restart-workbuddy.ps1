# 用途：启动/重建 T0 WorkBuddy 面板容器（profile: workbuddy）。
# 用法：
#   .\stack\scripts\restart-workbuddy.ps1            # 拉镜像并启动
#   .\stack\scripts\restart-workbuddy.ps1 -Build     # 从源码构建（需先 clone 上游源码，见 docs/workbuddy-t0.md）
#   .\stack\scripts\restart-workbuddy.ps1 -Logs      # 启动后持续跟踪日志（Ctrl+C 退出）
param(
    [switch]$Build,
    [switch]$Logs
)

. (Join-Path $PSScriptRoot '_common.ps1')

$layout = Get-RepoLayout
Test-ComposeFile -Path $layout.ComposeFile | Out-Null

$cfgPath = Join-Path (Join-Path $layout.DataDir 'workbuddy') 'config.json'
if (-not (Test-Path -LiteralPath $cfgPath)) {
    Exit-WithMessage "缺少 $cfgPath。先运行 .\stack\scripts\init-workbuddy.ps1"
}

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Exit-WithMessage '未找到 docker。先安装并启动 Docker Desktop。'
}
if (-not (Test-DockerReady)) {
    Exit-WithMessage 'Docker Desktop 未运行（docker info 失败）。'
}

Write-Step '启动 workbuddy（profile: workbuddy）'

$dockerArgs = @('compose', '-f', $layout.ComposeFile, '--profile', 'workbuddy', 'up', '-d')
if ($Build) { $dockerArgs += '--build' }
$dockerArgs += 'workbuddy'

Set-Location $layout.RepoRoot
& docker @dockerArgs
if ($LASTEXITCODE -ne 0) {
    Exit-WithMessage 'workbuddy 启动失败（首次拉取 ghcr 镜像可能较慢，检查网络/代理）'
}

Write-Step '等待健康检查'
$ok = Wait-Http -Url 'http://127.0.0.1:33863/healthz' -Seconds 90
if ($ok) {
    Write-Host '  workbuddy 已就绪：http://127.0.0.1:33863'
} else {
    Write-Host '  90 秒内没有响应，下面是最近日志：'
    & docker logs workbuddy --tail 40 2>&1 | ForEach-Object { Write-Host $_ }
}

Write-Step '状态'
$psOut = & docker ps --filter name=workbuddy --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'
$psOut | ForEach-Object { Write-Host $_ }

Write-Host ''
Write-Host '面板地址：http://127.0.0.1:33863'
Write-Host 'new-api 侧代理地址：http://workbuddy:7863（容器间通过服务名访问，不带 /v1）'
Write-Host '登录账号：面板「添加账号」走 OAuth 设备授权，严格只加 1 个号。'

if ($Logs) {
    Write-Step '跟踪日志（Ctrl+C 退出）'
    & docker logs -f workbuddy
}