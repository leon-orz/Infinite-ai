# 用途：从剪贴板读取 new-api 客户端令牌，写入 stack/client-key.txt。
# 用法：先在 new-api 复制令牌，然后执行 .\stack\scripts\save-client-key.ps1
# 安全：脚本不会把内容打印到终端。
param(
    [string]$KeyFile = ''
)

. (Join-Path $PSScriptRoot '_common.ps1')

$layout = Get-RepoLayout
$keyPath = $layout.ClientKey
if ($KeyFile) { $keyPath = $KeyFile }

$raw = Get-Clipboard -Raw
if ([string]::IsNullOrWhiteSpace($raw)) {
    Exit-WithMessage '剪贴板为空。先在 new-api 里复制令牌。'
}

$value = $raw.Trim()
if ($value.StartsWith('Bearer ')) { $value = $value.Substring(7).Trim() }
$value = $value.Trim('"').Trim("'").Trim()
if ([string]::IsNullOrWhiteSpace($value)) {
    Exit-WithMessage '剪贴板内容无效。'
}

Set-Content -LiteralPath $keyPath -Value $value -Encoding ascii

Write-Host "已保存到 $keyPath（内容不会显示）。"
Write-Host '下一步：.\stack\scripts\test-gateway.ps1'