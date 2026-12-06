# 用途：一键准备并启动本地 AI 网关（Windows），减少新电脑 git clone 后的手动步骤。
# 用法：
#   .\stack\scripts\bootstrap.ps1
#   .\stack\scripts\bootstrap.ps1 -DeepSeekTokenFromClipboard
#   .\stack\scripts\bootstrap.ps1 -OpenSeekZip C:\path\OpenSeek-main.zip
#   .\stack\scripts\bootstrap.ps1 -NoStart
#   .\stack\scripts\bootstrap.ps1 -WithWorkBuddy        # 同时准备并启动 T0
# 注意：new-api 管理员密码、云厂商 Key 仍由你本地配置，本脚本不代填；
#       渠道与令牌可在启动后运行 configure-newapi.ps1 自动创建。
param(
    [string]$OpenSeekRepo = 'https://github.com/reth-team/OpenSeek',
    [string]$OpenSeekZip = '',
    [switch]$DeepSeekTokenFromClipboard,
    [switch]$NoStart,
    [switch]$WithWorkBuddy
)

. (Join-Path $PSScriptRoot '_common.ps1')

$layout = Get-RepoLayout
$sidecarDir = $layout.SidecarDir
$stackEnv = $layout.StackEnv
$stackEnvExample = Join-Path $layout.StackDir '.env.example'
$sidecarEnv = Join-Path $sidecarDir '.env'
$compose = $layout.ComposeFile

if (-not (Test-Path -LiteralPath $compose)) {
    throw "找不到 compose 文件：$compose"
}

if (-not $NoStart) {
    Write-Step '检查 Docker'
    if (-not (Test-DockerReady)) {
        Exit-WithMessage 'Docker 不可用（未安装或 Desktop 未运行），先启动 Docker Desktop。'
    }
    Write-Host 'Docker OK'
}

# ---------- stack/.env ----------
Write-Step '准备 stack/.env'
if (-not (Test-Path -LiteralPath $stackEnv)) {
    if (-not (Test-Path -LiteralPath $stackEnvExample)) {
        throw "缺少 $stackEnvExample"
    }
    $secret = [guid]::NewGuid().ToString('N') + [guid]::NewGuid().ToString('N')
    Write-Utf8NoBom -Path $stackEnv -Content "SESSION_SECRET=$secret`n"
    Write-Host '已生成 stack/.env（随机 SESSION_SECRET）'
} else {
    Write-Host 'stack/.env 已存在，保留'
}

# ---------- OpenSeek 源码 ----------
Write-Step '准备 OpenSeek 源码'
$needSidecar = -not (Test-Path -LiteralPath (Join-Path $sidecarDir 'requirements.txt'))
if ($needSidecar) {
    if (Test-Path -LiteralPath $sidecarDir) {
        throw "$sidecarDir 已存在但不完整（缺 requirements.txt）。请检查或删除后重试。"
    }
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $sidecarDir) | Out-Null

    if ($OpenSeekZip) {
        if (-not (Test-Path -LiteralPath $OpenSeekZip)) {
            throw "找不到 OpenSeekZip：$OpenSeekZip"
        }
        $tmp = Join-Path $env:TEMP ("openseek-" + [guid]::NewGuid().ToString('N'))
        Expand-Archive -Path $OpenSeekZip -DestinationPath $tmp -Force
        $root = Get-ChildItem $tmp -Directory | Select-Object -First 1
        if (-not $root) {
            throw 'zip 里没有目录，无法定位 OpenSeek 源码。'
        }
        Move-Item -LiteralPath $root.FullName -Destination $sidecarDir
        Remove-Item -LiteralPath $tmp -Recurse -Force
        Write-Host "已从 zip 解压到 $sidecarDir"
    } else {
        Write-Host "从 $OpenSeekRepo 克隆（国内网络慢时可改用 -OpenSeekZip）..."
        git clone --depth 1 $OpenSeekRepo $sidecarDir
        if ($LASTEXITCODE -ne 0) {
            throw '克隆失败。可手动下载 OpenSeek zip，然后用 -OpenSeekZip <路径> 重试。'
        }
    }
} else {
    Write-Host 'OpenSeek 源码已存在，保留'
}

# 保证构建上下文排除 .env/.venv，避免 token 被 COPY 进镜像。
$dockerIgnore = Join-Path $sidecarDir '.dockerignore'
if (-not (Test-Path -LiteralPath $dockerIgnore)) {
    Write-Utf8NoBom -Path $dockerIgnore -Content ".venv/`n.env`n__pycache__/`n*.pyc`n.git/`n"
    Write-Host '已创建 .sidecars/openseek/.dockerignore（排除 .env/.venv）'
}

# ---------- DeepSeek token ----------
Write-Step '准备 DeepSeek token'
if ($DeepSeekTokenFromClipboard) {
    & (Join-Path $PSScriptRoot 'set-token-from-clipboard.ps1') -NoHint
} elseif (-not (Test-Path -LiteralPath $sidecarEnv)) {
    $example = Join-Path $sidecarDir '.env.example'
    if (Test-Path -LiteralPath $example) {
        Copy-Item $example $sidecarEnv
    } else {
        Write-Utf8NoBom -Path $sidecarEnv -Content "# DeepSeek 网页版会话令牌`ntoken=YOUR_DEEPSEEK_TOKEN_HERE`n"
    }
    Write-Host '已创建 .sidecars/openseek/.env（占位 token）'
} else {
    Write-Host '.sidecars/openseek/.env 已存在，保留'
}

$tokenReady = $false
if (Test-Path -LiteralPath $sidecarEnv) {
    $text = Get-Content -LiteralPath $sidecarEnv -Raw
    $tokenReady = ($text -match '(?m)^token=\s*\S+') -and ($text -notmatch 'YOUR_DEEPSEEK_TOKEN_HERE')
}
if (-not $tokenReady) {
    Write-Host '警告：DeepSeek token 还是占位符。OpenSeek 先不启动。'
}

# ---------- T0 WorkBuddy 配置（只准备文件） ----------
if ($WithWorkBuddy) {
    Write-Step '准备 T0 WorkBuddy 配置'
    & (Join-Path $PSScriptRoot 'init-workbuddy.ps1')
}

if ($NoStart) {
    Write-Host ''
    Write-Host 'NoStart 已指定，跳过启动。'
    return
}

# ---------- 启动 ----------
Write-Step '启动 new-api'
Set-Location $layout.RepoRoot
docker compose -f $compose up -d new-api
if ($LASTEXITCODE -ne 0) {
    Exit-WithMessage 'new-api 启动失败'
}

if ($tokenReady) {
    Write-Step '构建并启动 OpenSeek'
    docker compose -f $compose up -d --build openseek
    if ($LASTEXITCODE -ne 0) {
        Exit-WithMessage 'OpenSeek 启动失败'
    }
}

if ($WithWorkBuddy) {
    Write-Step '启动 T0 WorkBuddy'
    docker compose -f $compose --profile workbuddy up -d workbuddy
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'T0 启动失败（镜像拉取可能受网络影响），稍后可单独运行 restart-workbuddy.ps1。'
    }
}

# ---------- 等待服务 ----------
Write-Step '等待服务'
if (Wait-Http -Url 'http://127.0.0.1:33101/' -Seconds 60) {
    Write-Host 'new-api OK: http://127.0.0.1:33101'
} else {
    Write-Host 'new-api 60 秒内没有响应，查看 docker logs new-api'
}

if ($tokenReady) {
    if (Wait-Http -Url 'http://127.0.0.1:33266/v1/models' -Seconds 60) {
        Write-Host 'OpenSeek OK: http://127.0.0.1:33266'
    } else {
        Write-Host 'OpenSeek 60 秒内没有响应，查看 docker logs openseek'
    }
}

if ($WithWorkBuddy) {
    if (Wait-Http -Url 'http://127.0.0.1:33863/healthz' -Seconds 90) {
        Write-Host 'WorkBuddy OK: http://127.0.0.1:33863'
    } else {
        Write-Host 'WorkBuddy 90 秒内没有响应，查看 docker logs workbuddy'
    }
}

# ---------- 下一步 ----------
Write-Step '下一步'
Write-Host '1. 初始化 new-api 并建渠道/令牌（-WhatIf 可先预览）：'
Write-Host '     .\stack\scripts\configure-newapi.ps1 -SetupAdmin'
Write-Host '     .\stack\scripts\configure-newapi.ps1 -OpenSeek -CreateToken'
Write-Host '2. 配置 DSH：http://127.0.0.1:33101/v1，模型 auto'
if ($WithWorkBuddy) {
    Write-Host '3. T0：打开 http://127.0.0.1:33863/panel/ 用「添加账号」完成 OAuth（严格单号），'
    Write-Host '   然后 save-workbuddy-key.ps1 + test-workbuddy.ps1 + configure-newapi.ps1 -WorkBuddy'
} else {
    Write-Host '3. 需要 T0 时：init-workbuddy.ps1 + restart-workbuddy.ps1（或 bootstrap -WithWorkBuddy）'
}

if (-not $tokenReady) {
    Write-Host ''
    Write-Host 'DeepSeek token 尚未填写：'
    Write-Host '  编辑 .sidecars/openseek/.env，把 token= 改成 userToken'
    Write-Host '  或复制 userToken 后运行 .\stack\scripts\set-token-from-clipboard.ps1'
    Write-Host '  然后运行 .\stack\scripts\restart-openseek.ps1'
}