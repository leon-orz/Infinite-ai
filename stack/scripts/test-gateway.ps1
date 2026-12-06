# 用途：用 new-api 客户端令牌验证本地网关（可指定模型、流式、工具调用）。
# 用法：
#   .\stack\scripts\test-gateway.ps1                    # 默认模型 deepseek-chat，非流式
#   .\stack\scripts\test-gateway.ps1 -Model auto         # 阶段 1 起测统一模型名
#   .\stack\scripts\test-gateway.ps1 -Stream             # 测 SSE 流式与真·首字延迟
#   .\stack\scripts\test-gateway.ps1 -TestTools          # 发带 tools 的请求，验证 tool_calls
#   .\stack\scripts\test-gateway.ps1 -AllModels          # 依次测 auto / chat / deepseek-chat
#   $env:GATEWAY_URL='http://127.0.0.1:33101'; .\stack\scripts\test-gateway.ps1
# 注意：会发真实请求，可能消耗上游额度。
param(
    [string]$Model = 'deepseek-chat',
    [switch]$Stream,
    [switch]$TestTools,
    [switch]$AllModels,
    [int]$TimeoutSec = 180,
    [string]$GatewayUrl = '',
    [string]$KeyFile = ''
)

. (Join-Path $PSScriptRoot '_common.ps1')

$layout = Get-RepoLayout
$keyPath = $layout.ClientKey
if ($KeyFile) { $keyPath = $KeyFile }

if (-not (Test-Path -LiteralPath $keyPath)) {
    Exit-WithMessage "缺少 $keyPath。先在 new-api 创建令牌，复制后运行 .\stack\scripts\save-client-key.ps1"
}

$key = (Get-Content -LiteralPath $keyPath -Raw).Trim()
if (-not $key) { Exit-WithMessage "$keyPath 为空。" }

$gateway = $GatewayUrl
if (-not $gateway) {
    if ($env:GATEWAY_URL) { $gateway = $env:GATEWAY_URL } else { $gateway = 'http://127.0.0.1:33101' }
}
$gateway = $gateway.TrimEnd('/')

if ($AllModels) {
    $modelList = @('auto', 'chat', 'deepseek-chat')
} else {
    $modelList = @($Model)
}

Write-Step '网关信息'
Write-Item 'Gateway' $gateway
Write-Item 'Key 文件' $keyPath
Write-Item '模型' ($modelList -join ', ')
Write-Item '流式' ([string]([bool]$Stream))
Write-Item '工具调用' ([string]([bool]$TestTools))

$failures = 0
$summary = @()

foreach ($m in $modelList) {
    Write-Step "测试模型 $m"

    if ($Stream) {
        # 真·首字延迟：SSE 流式读取，按首个有实质内容的帧计时
        $bodyObj = @{
            model      = $m
            messages   = @(@{ role = 'user'; content = '请用一句话介绍你自己。' })
            stream     = $true
            max_tokens = 64
        }
        if ($TestTools) {
            $bodyObj['messages'] = @(@{ role = 'user'; content = '请调用 get_weather 查询上海的天气。' })
            $bodyObj['max_tokens'] = 256
            $bodyObj['tools'] = @(@{
                    type     = 'function'
                    function = @{
                        name        = 'get_weather'
                        description = '查询指定城市的实时天气'
                        parameters  = @{
                            type       = 'object'
                            properties = @{ city = @{ type = 'string' } }
                            required   = @('city')
                        }
                    }
                })
        }
        $json = $bodyObj | ConvertTo-Json -Depth 10
        $url = "$gateway/v1/chat/completions"
        $sse = Measure-SseTtfb -Url $url -ApiKey $key -JsonBody $json -TimeoutSec $TimeoutSec

        if ($sse.Ok -and $null -ne $sse.TtfbSeconds) {
            Write-Host ("  OK  首字 {0}s / 总 {1}s / 内容帧 {2}" -f $sse.TtfbSeconds, $sse.TotalSeconds, $sse.ChunkCount)
            if ($TestTools -and $sse.FirstText) { Write-Host "  首帧：$($sse.FirstText)" }
            $summary += [pscustomobject]@{ Model = $m; Mode = 'stream'; Ok = $true; Seconds = $sse.TtfbSeconds }
        } else {
            $reason = $sse.Error
            if ($sse.Ok -and $null -eq $sse.TtfbSeconds) { $reason = '流式返回但没解析到实质内容帧' }
            Write-Host ("  FAIL  HTTP {0} / {1}s：{2}" -f $sse.StatusCode, $sse.TotalSeconds, $reason)
            $failures++
            $summary += [pscustomobject]@{ Model = $m; Mode = 'stream'; Ok = $false; Seconds = $sse.TotalSeconds }
        }
        continue
    }

    # 非流式
    $r = Invoke-ChatCompletion -BaseUrl $gateway -ApiKey $key -Model $m `
        -MaxTokens 64 -TimeoutSec $TimeoutSec -TestTools:$TestTools

    if ($r.Ok) {
        Write-Host ("  OK  {0}s  HTTP {1}" -f $r.Seconds, $r.StatusCode)
        try {
            $obj = $r.Content | ConvertFrom-Json
            if ($obj.model) { Write-Host "  model: $($obj.model)" }
            $msg = $obj.choices[0].message
            if ($msg.content) { Write-Host "  content: $($msg.content)" }
            if ($msg.tool_calls) {
                $names = ($msg.tool_calls | ForEach-Object { $_.function.name }) -join ', '
                Write-Host "  tool_calls: $names"
            } elseif ($TestTools) {
                Write-Host '  tool_calls: 未返回（上游未按结构化工具调用响应）'
            }
            if ($obj.usage) { Write-Host "  usage: $($obj.usage | ConvertTo-Json -Compress)" }
        } catch {
            Write-Host "  原始响应：$(Get-ResponseSnippet -Text $r.Content -Max 400)"
        }
        $summary += [pscustomobject]@{ Model = $m; Mode = 'chat'; Ok = $true; Seconds = $r.Seconds }
    } else {
        Write-Host ("  FAIL  HTTP {0} / {1}s" -f $r.StatusCode, $r.Seconds)
        $detail = Get-ResponseSnippet -Text $r.Content -Max 300
        if ($r.Error) { $detail = $r.Error }
        Write-Host "  -> $detail"
        $failures++
        $summary += [pscustomobject]@{ Model = $m; Mode = 'chat'; Ok = $false; Seconds = $r.Seconds }
    }
}

# ---------- 汇总 ----------
Write-Step '汇总'
foreach ($s in $summary) {
    $tag = 'FAIL'
    if ($s.Ok) { $tag = 'OK  ' }
    Write-Host ("  [{0}] {1,-16} {2,-8} {3,8}s" -f $tag, $s.Model, $s.Mode, $s.Seconds)
}

Write-Host ''
if ($failures -gt 0) {
    Write-Host "有 $failures 项失败。常见原因："
    Write-Host '  - 500 INVALID_TOKEN：DeepSeek 网页 token 过期 → set-token-from-clipboard.ps1 + restart-openseek.ps1'
    Write-Host '  - 401/403：new-api 客户端令牌不对，重新 save-client-key.ps1'
    Write-Host '  - model_not_found / 无可用渠道：该模型名没在 new-api 里建映射，检查渠道与模型映射'
    Write-Host '  - connection refused：容器没起来，docker ps 看一眼'
    exit 1
}

Write-Host '全部通过。'