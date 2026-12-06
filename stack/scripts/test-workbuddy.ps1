# 用途：验证 T0 WorkBuddy 面板本身（不经过 new-api），确认账号池、模型列表、对话与工具调用可用。
# 用法：
#   .\stack\scripts\test-workbuddy.ps1                    # 健康检查 + 模型列表 + 一次对话
#   .\stack\scripts\test-workbuddy.ps1 -TestTools         # 追加 tool_calls 验证
#   .\stack\scripts\test-workbuddy.ps1 -Stream            # 改测流式首字延迟
#   .\stack\scripts\test-workbuddy.ps1 -Model 'cn:deepseek-v4.1-flash'
# 注意：会发真实请求，消耗 WorkBuddy 积分。
param(
    [string]$Model = '',
    [switch]$TestTools,
    [switch]$Stream,
    [int]$TimeoutSec = 180,
    [string]$PanelUrl = '',
    [string]$KeyFile = ''
)

. (Join-Path $PSScriptRoot '_common.ps1')

$layout = Get-RepoLayout
$keyPath = $layout.WorkBuddyKey
if ($KeyFile) { $keyPath = $KeyFile }

if (-not (Test-Path -LiteralPath $keyPath)) {
    Exit-WithMessage "缺少 $keyPath。先在面板复制 API Key，再运行 .\stack\scripts\save-workbuddy-key.ps1"
}
$apiKey = (Get-Content -LiteralPath $keyPath -Raw).Trim()
if (-not $apiKey) { Exit-WithMessage "$keyPath 为空。" }

$base = $PanelUrl
if (-not $base) {
    if ($env:WORKBUDDY_URL) { $base = $env:WORKBUDDY_URL } else { $base = 'http://127.0.0.1:33863' }
}
$base = $base.TrimEnd('/')

$headers = @{ Authorization = "Bearer $apiKey" }
$failures = 0

# ---------- 1. 健康检查（无鉴权） ----------
Write-Step '健康检查 /healthz'
$h = Invoke-HttpRequestSafe -Uri "$base/healthz" -Method Get -TimeoutSec 15
if ($h.Ok) {
    try {
        $hj = $h.Content | ConvertFrom-Json
        Write-Host ("  OK  {0}s  healthy={1}/total={2}" -f $h.Seconds, $hj.healthy, $hj.total)
        if ($hj.realm_servable) {
            Write-Host ("  realm：cn={0} global={1}" -f $hj.realm_servable.cn, $hj.realm_servable.global)
        }
        if ($hj.reauth_required -gt 0) { Write-Host "  注意：$($hj.reauth_required) 个账号需要重新登录" }
        if ($null -ne $hj.zero_credit -and $hj.zero_credit -gt 0) { Write-Host "  注意：$($hj.zero_credit) 个账号积分为 0" }
        if ($hj.total -eq 0) {
            Write-Host '  账号池为空：先在面板「添加账号」完成 OAuth 登录（严格单号）。'
            $failures++
        }
    } catch {
        Write-Host "  OK 但响应不是 JSON：$(Get-ResponseSnippet -Text $h.Content -Max 200)"
    }
} elseif ($h.StatusCode -eq 503) {
    Write-Host "  503：服务在场但当前无可服务账号（池满/全部冷却/无号）。"
    Write-Host "  -> $(Get-ResponseSnippet -Text $h.Content -Max 240)"
    $failures++
} else {
    Write-Host ("  FAIL  HTTP {0}：{1}" -f $h.StatusCode, (Get-ResponseSnippet -Text $h.Content -Max 200))
    Exit-WithMessage '面板不可达。先运行 .\stack\scripts\restart-workbuddy.ps1'
}

# ---------- 2. 模型列表 ----------
Write-Step '模型列表 /v1/models'
$picked = $Model
$m = Invoke-HttpRequestSafe -Uri "$base/v1/models" -Method Get -Headers $headers -TimeoutSec 60
if ($m.Ok) {
    try {
        $mj = $m.Content | ConvertFrom-Json
        $ids = @($mj.data | ForEach-Object { $_.id })
        Write-Host ("  OK  {0}s  共 {1} 个模型" -f $m.Seconds, $ids.Count)
        if ($ids.Count -eq 0) {
            Write-Host '  列表为空：通常是无可用账号或上游目录未拉到（不等于网关故障）。'
        } else {
            $preview = $ids | Select-Object -First 12
            Write-Host ("  预览：{0}" -f ($preview -join ', '))
            if (-not $picked) {
                # 优先挑对话用、带 cn: 前缀的模型
                $cand = $ids | Where-Object { $_ -match '^cn:(deepseek|hy|glm)' } | Select-Object -First 1
                if (-not $cand) { $cand = $ids | Where-Object { $_ -notmatch 'image|video' } | Select-Object -First 1 }
                if (-not $cand) { $cand = $ids[0] }
                $picked = $cand
            }
        }
    } catch {
        Write-Host "  响应不是 JSON：$(Get-ResponseSnippet -Text $m.Content -Max 200)"
        $failures++
    }
} else {
    Write-Host ("  FAIL  HTTP {0}：{1}" -f $m.StatusCode, (Get-ResponseSnippet -Text $m.Content -Max 200))
    $failures++
}

if (-not $picked) { $picked = 'cn:deepseek-v4.1-flash' }
Write-Item '测试模型' $picked

# ---------- 3. 对话 / 流式 / 工具调用 ----------
if ($Stream) {
    Write-Step '流式对话'
    $body = @{
        model      = $picked
        messages   = @(@{ role = 'user'; content = '请用一句话介绍你自己。' })
        stream     = $true
        max_tokens = 64
    }
    if ($TestTools) {
        $body['messages'] = @(@{ role = 'user'; content = '请调用 get_weather 查询上海的天气。' })
        $body['max_tokens'] = 256
        $body['tools'] = @(@{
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
    $json = $body | ConvertTo-Json -Depth 10
    $sse = Measure-SseTtfb -Url "$base/v1/chat/completions" -ApiKey $apiKey -JsonBody $json -TimeoutSec $TimeoutSec
    if ($sse.Ok -and $null -ne $sse.TtfbSeconds) {
        Write-Host ("  OK  首字 {0}s / 总 {1}s / 内容帧 {2}" -f $sse.TtfbSeconds, $sse.TotalSeconds, $sse.ChunkCount)
        if ($TestTools -and $sse.FirstText) { Write-Host "  首帧：$($sse.FirstText)" }
    } else {
        $reason = $sse.Error
        if ($sse.Ok -and $null -eq $sse.TtfbSeconds) { $reason = '流式返回但没解析到实质内容帧' }
        Write-Host ("  FAIL  HTTP {0} / {1}s：{2}" -f $sse.StatusCode, $sse.TotalSeconds, $reason)
        $failures++
    }
} else {
    Write-Step '非流式对话'
    $r = Invoke-ChatCompletion -BaseUrl $base -ApiKey $apiKey -Model $picked `
        -MaxTokens 64 -TimeoutSec $TimeoutSec -TestTools:$TestTools
    if ($r.Ok) {
        Write-Host ("  OK  {0}s  HTTP {1}" -f $r.Seconds, $r.StatusCode)
        try {
            $obj = $r.Content | ConvertFrom-Json
            $msg = $obj.choices[0].message
            if ($msg.content) { Write-Host "  content: $(Get-ResponseSnippet -Text $msg.content -Max 200)" }
            if ($msg.tool_calls) {
                $names = ($msg.tool_calls | ForEach-Object { $_.function.name }) -join ', '
                Write-Host "  tool_calls: $names"
            } elseif ($TestTools) {
                Write-Host '  tool_calls: 未返回（上游未给出结构化工具调用）'
            }
            if ($obj.usage) { Write-Host "  usage: $($obj.usage | ConvertTo-Json -Compress)" }
        } catch {
            Write-Host "  原始响应：$(Get-ResponseSnippet -Text $r.Content -Max 300)"
        }
    } else {
        Write-Host ("  FAIL  HTTP {0} / {1}s" -f $r.StatusCode, $r.Seconds)
        $detail = Get-ResponseSnippet -Text $r.Content -Max 300
        if ($r.Error) { $detail = $r.Error }
        Write-Host "  -> $detail"
        $failures++
    }
}

# ---------- 汇总 ----------
Write-Host ''
if ($failures -gt 0) {
    Write-Host "有 $failures 项失败。常见原因："
    Write-Host '  - 401 invalid_api_key：stack/workbuddy-key.txt 与 config.json 的 api_key 不一致'
    Write-Host '  - 503 no_healthy_account：账号未登录 / 额度耗尽 / 全在冷却'
    Write-Host '  - 400 model_not_allowed：模型被 models.hidden 或模型规则挡住'
    Write-Host '  - 429 pool_busy：单号在途占满，等一会或降低并发'
    exit 1
}
Write-Host 'T0 面板自检通过。下一步接入 new-api：.\stack\scripts\configure-newapi.ps1 -WorkBuddy'