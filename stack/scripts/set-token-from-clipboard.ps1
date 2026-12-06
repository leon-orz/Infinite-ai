# 用途：从剪贴板读取 DeepSeek 网页版 userToken，写入 .sidecars/openseek/.env。
# 用法：先在浏览器复制 userToken，然后执行 .\stack\scripts\set-token-from-clipboard.ps1
# 安全：脚本不会把 token 打印到终端。
param(
    [switch]$NoHint
)

. (Join-Path $PSScriptRoot '_common.ps1')

$layout = Get-RepoLayout
$sidecarDir = $layout.SidecarDir

if (-not (Test-Path -LiteralPath $sidecarDir)) {
    Exit-WithMessage "找不到 $sidecarDir。先按 stack/README.md 准备 OpenSeek 源码（或运行 bootstrap.ps1）。"
}

$raw = Get-Clipboard -Raw
if ([string]::IsNullOrWhiteSpace($raw)) {
    Exit-WithMessage '剪贴板为空。先在浏览器里复制 DeepSeek 的 userToken。'
}

$token = $raw.Trim()
if ($token.StartsWith('Bearer ')) { $token = $token.Substring(7).Trim() }

if ($token.StartsWith('{')) {
    # localStorage 里可能是 {"value":"...","__version":"0"} 这种 JSON。
    try {
        $obj = $token | ConvertFrom-Json
        foreach ($name in 'value', 'token', 'userToken') {
            if ($obj.PSObject.Properties.Name -contains $name -and $obj.$name) {
                $token = [string]$obj.$name
                break
            }
        }
    } catch {
        # 保留原值；如果不对，OpenSeek 会返回鉴权错误。
    }
}

$token = $token.Trim('"').Trim("'").Trim()
if (-not $token -or $token -eq 'YOUR_DEEPSEEK_TOKEN_HERE') {
    Exit-WithMessage '剪贴板内容无效。请复制 userToken 的值（不是整段 JSON 时也可以）。'
}

$envPath = Join-Path $sidecarDir '.env'
$content = "# DeepSeek 网页版会话令牌`ntoken=$token`n"
Write-Utf8NoBom -Path $envPath -Content $content

Write-Host '已写入 .sidecars/openseek/.env（token 不会显示）。'
if (-not $NoHint) {
    Write-Host '接下来重建 OpenSeek：.\stack\scripts\restart-openseek.ps1'
}