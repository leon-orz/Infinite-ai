# 用途：初始化 T0 WorkBuddy 面板所需的本地文件（config.json + 随机 api_key + 数据目录）。
#       只准备文件，不启动容器——启动用 restart-workbuddy.ps1。
# 用法：
#   .\stack\scripts\init-workbuddy.ps1              # 首次初始化（已存在则跳过，不改动）
#   .\stack\scripts\init-workbuddy.ps1 -Force       # 覆盖 config.json（api_key 不变，除非 -RotateKey）
#   .\stack\scripts\init-workbuddy.ps1 -RotateKey   # 同时轮换 api_key（需重启容器生效）
# 说明：
#   - 配置落在 data/workbuddy/config.json（gitignore），模板来自 stack/workbuddy/config.example.json。
#   - api_key 以明文写在 config.json 里（面板需要热更新它）；同时导出一份到
#     stack/workbuddy-key.txt 供 test-workbuddy.ps1 使用，两者都不要提交。
param(
    [switch]$Force,
    [switch]$RotateKey
)

. (Join-Path $PSScriptRoot '_common.ps1')

$layout = Get-RepoLayout
$dataDir = Join-Path $layout.DataDir 'workbuddy'
$authsDir = Join-Path $dataDir 'auths'
$runtimeDir = Join-Path $dataDir 'data'
$cfgPath = Join-Path $dataDir 'config.json'
$templatePath = Join-Path $layout.WorkBuddyDir 'config.example.json'
$keyOut = $layout.WorkBuddyKey

Write-Step '准备目录'
foreach ($d in @($dataDir, $authsDir, $runtimeDir)) {
    if (-not (Test-Path -LiteralPath $d)) {
        New-Item -ItemType Directory -Force -Path $d | Out-Null
        Write-Item '新建' $d
    } else {
        Write-Item '已存在' $d
    }
}

if (-not (Test-Path -LiteralPath $templatePath)) {
    Exit-WithMessage "缺少配置模板 $templatePath"
}

function New-RandomApiKey {
    # 48 位 URL 安全随机串；只用大小写字母与数字，避免 shell/URL 转义问题。
    $chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'
    $bytes = New-Object byte[] 48
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $rng.GetBytes($bytes)
    $rng.Dispose()
    $sb = New-Object System.Text.StringBuilder
    foreach ($b in $bytes) {
        [void]$sb.Append($chars[$b % $chars.Length])
    }
    return $sb.ToString()
}

Write-Step '生成 config.json'

$needWrite = $true
$existingKey = $null

if ((Test-Path -LiteralPath $cfgPath) -and -not $Force) {
    Write-Item '已存在' $cfgPath
    Write-Host '  保留现有配置（要覆盖加 -Force）。'
    $needWrite = $false
    try {
        $existing = Get-Content -LiteralPath $cfgPath -Raw | ConvertFrom-Json
        $existingKey = $existing.api_key
    } catch {
        Write-Host '  警告：现有 config.json 不是合法 JSON，建议用 -Force 重建。'
    }
}

if ($needWrite) {
    $tplText = Get-Content -LiteralPath $templatePath -Raw

    $apiKey = $existingKey
    if ($RotateKey -or -not $apiKey -or $apiKey -eq 'REPLACE_WITH_RANDOM_KEY') {
        $apiKey = New-RandomApiKey
    }

    # 用字符串替换而不是 JSON 序列化，保留模板里的字段顺序与注释语义。
    $outText = $tplText.Replace('REPLACE_WITH_RANDOM_KEY', $apiKey)
    Write-Utf8NoBom -Path $cfgPath -Content $outText
    Write-Item '已写入' $cfgPath
    $existingKey = $apiKey
}

if (-not $existingKey -or $existingKey -eq 'REPLACE_WITH_RANDOM_KEY') {
    Exit-WithMessage "config.json 里没有可用的 api_key，请加 -Force -RotateKey 重建。"
}

# 同步一份 key 给测试脚本用（与 config.json 的 api_key 必须一致）
Write-Utf8NoBom -Path $keyOut -Content $existingKey
Write-Item '已写入' $keyOut

Write-Step '容器内路径对应关系'
Write-Host '  宿主 data/workbuddy/config.json  -> /app/config.json'
Write-Host '  宿主 data/workbuddy/auths/       -> /app/auths（账号凭证）'
Write-Host '  宿主 data/workbuddy/data/        -> /app/data（state/日志/余额历史）'

Write-Step '下一步'
Write-Host '1. 启动：.\stack\scripts\restart-workbuddy.ps1'
Write-Host '2. 打开面板：http://127.0.0.1:33863  用面板「添加账号」完成 OAuth 登录（严格单号）'
Write-Host '3. 验证：.\stack\scripts\test-workbuddy.ps1'
Write-Host '4. 接入 new-api：.\stack\scripts\configure-newapi.ps1 -WorkBuddy'

if (-not (Test-DockerReady)) {
    Write-Host ''
    Write-Host '注意：当前环境没有可用的 docker，以上启动步骤需在装有 Docker 的机器上执行。'
}