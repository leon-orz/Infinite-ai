# 用途：修改 .sidecars/openseek/.env 或 config.json 后，重建 OpenSeek 容器。
# 用法：.\stack\scripts\restart-openseek.ps1
#       .\stack\scripts\restart-openseek.ps1 -NoBuild   # 只重建容器，不重新构建镜像
param(
    [switch]$NoBuild
)

. (Join-Path $PSScriptRoot '_common.ps1')

$layout = Get-RepoLayout
Test-ComposeFile -Path $layout.ComposeFile | Out-Null

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Exit-WithMessage '未找到 docker。先安装并启动 Docker Desktop。'
}

$dockerArgs = @('compose', '-f', $layout.ComposeFile, 'up', '-d', '--force-recreate')
if (-not $NoBuild) { $dockerArgs += '--build' }
$dockerArgs += 'openseek'

Set-Location $layout.RepoRoot
& docker @dockerArgs
if ($LASTEXITCODE -ne 0) {
    Exit-WithMessage 'OpenSeek 重建失败'
}

Write-Step 'OpenSeek 最近日志'
& docker logs openseek --tail 20 2>&1 | ForEach-Object { Write-Host $_ }

Write-Step '健康检查'
if (Wait-Http -Url 'http://127.0.0.1:33266/v1/models' -Seconds 45) {
    Write-Host '  OpenSeek 已响应：http://127.0.0.1:33266/v1/models'
} else {
    Write-Host '  45 秒内无响应，检查 docker logs openseek（常见：token 无效 → INVALID_TOKEN）'
}