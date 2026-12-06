# 用途：直连验证 T1 三家云厂商（腾讯混元 / 阿里百炼 / 火山方舟）的 OpenAI 兼容端点。
# 解决的问题：new-api 渠道里 base_url 到底写哪一种形态（带不带 /v1、版本段怎么放）——
# 本脚本对每家依次探测候选路径，直接告诉你哪条真的返回 200，照着填进 new-api 渠道即可。
#
# 用法：
#   $env:TENCENT_HUNYUAN_KEY = '<腾讯混元 Key>'
#   $env:DASHSCOPE_API_KEY   = '<阿里百炼 Key>'
#   $env:ARK_API_KEY         = '<火山方舟 Key>'
#   .\stack\scripts\test-t1-providers.ps1              # 只测已配置 Key 的厂商
#   .\stack\scripts\test-t1-providers.ps1 -All         # 三家全测（缺 Key 的会交互询问）
#   .\stack\scripts\test-t1-providers.ps1 -All -Models # 加测各家 /models
#   .\stack\scripts\test-t1-providers.ps1 -All -Tools  # 加测 tool_calls
#   .\stack\scripts\test-t1-providers.ps1 -All -Stream # 加测流式首字延迟
#   .\stack\scripts\test-t1-providers.ps1 -Provider ark -Model doubao-seed-1-6-250615
#
# 注意：会发真实请求，可能产生少量费用；Key 只从环境变量或剪贴板读取，不落盘、不打印。
param(
    [ValidateSet('hunyuan', 'dashscope', 'ark', 'auto')]
    [string[]]$Provider = @('auto'),

    [switch]$All,
    [switch]$Models,
    [switch]$Stream,
    [switch]$Tools,

    # 覆盖默认 base URL（填到版本段为止，脚本自己拼候选路径）
    [string]$BaseUrl,

    # 覆盖默认模型名；不传则用各厂商默认值
    [string]$Model,

    [int]$TimeoutSec = 120
)

. (Join-Path $PSScriptRoot '_common.ps1')

# 厂商画像：DefaultBase 是「new-api 渠道里要填的那个根」的候选起点。
$providerProfiles = @{
    hunyuan = @{
        Name         = '腾讯混元'
        EnvKey       = 'TENCENT_HUNYUAN_KEY'
        AltEnvKeys   = @('HUNYUAN_API_KEY', 'TENCENT_API_KEY')
        DefaultBase  = 'https://api.hunyuan.cloud.tencent.com'
        DefaultModel = 'hunyuan-turbos-latest'
        ConsoleUrl   = 'https://console.cloud.tencent.com/hunyuan/api-key'
    }
    dashscope = @{
        Name         = '阿里百炼'
        EnvKey       = 'DASHSCOPE_API_KEY'
        AltEnvKeys   = @('ALIYUN_DASHSCOPE_KEY', 'BAILIAN_API_KEY')
        DefaultBase  = 'https://dashscope.aliyuncs.com/compatible-mode'
        DefaultModel = 'qwen-plus'
        ConsoleUrl   = 'https://bailian.console.aliyun.com/?tab=model#/api-key'
    }
    ark = @{
        Name         = '火山方舟'
        EnvKey       = 'ARK_API_KEY'
        AltEnvKeys   = @('VOLCENGINE_ARK_KEY', 'VOLC_ARK_API_KEY')
        DefaultBase  = 'https://ark.cn-beijing.volces.com/api/v3'
        DefaultModel = 'doubao-seed-1-6-250615'
        ConsoleUrl   = 'https://console.volcengine.com/ark/region:ark+cn-beijing/apiKey'
    }
}

function Get-CandidateChatPaths {
    # 两种常见 OpenAI 兼容拼法：
    #   A）根 + /v1/chat/completions   —— 混元的 api.hunyuan.cloud.tencent.com 属这类
    #   B）根 + /chat/completions      —— 根自身已含版本段（/api/v3、/compatible-mode）
    param([Parameter(Mandatory = $true)][string]$Root)

    $trimmed = $Root.TrimEnd('/')
    return @(
        [pscustomobject]@{ Label = 'A: root + /v1/chat/completions'; Url = ($trimmed + '/v1/chat/completions') },
        [pscustomobject]@{ Label = 'B: root + /chat/completions'; Url = ($trimmed + '/chat/completions') }
    )
}

function Get-ProviderEnvNames {
    param([Parameter(Mandatory = $true)][string]$Id)
    $profile = $providerProfiles[$Id]
    return (@($profile.EnvKey) + $profile.AltEnvKeys)
}

function Find-ProviderEnvKey {
    param([Parameter(Mandatory = $true)][string]$Id)
    foreach ($name in (Get-ProviderEnvNames -Id $Id)) {
        $value = [Environment]::GetEnvironmentVariable($name)
        if (-not [string]::IsNullOrWhiteSpace($value)) {
            return [pscustomobject]@{ Key = $value.Trim(); Source = "环境变量 $name" }
        }
    }
    return $null
}

function Get-ProviderKeyInteractive {
    # 交互兜底：允许把 Key 复制到剪贴板后回车，避免明文进终端历史。
    param([Parameter(Mandatory = $true)][string]$Id)

    $profile = $providerProfiles[$Id]
    $names = Get-ProviderEnvNames -Id $Id
    Write-Host ''
    Write-Host "未找到 $($profile.Name) 的 API Key（已查：$($names -join ', ')）。"
    Write-Host "控制台：$($profile.ConsoleUrl)"
    Write-Host '把 Key 复制到剪贴板后按回车读取；输入 s 跳过该厂商：' -NoNewline
    $answer = Read-Host
    if ($answer -eq 's') { return $null }

    $key = Read-SecretFromClipboard -EmptyHint '剪贴板为空。先复制 API Key。'
    return [pscustomobject]@{ Key = $key; Source = '剪贴板' }
}

function Test-SingleProvider {
    param(
        [Parameter(Mandatory = $true)][string]$Id,
        [string]$OverrideBase,
        [string]$OverrideModel
    )

    $profile = $providerProfiles[$Id]
    $base = $profile.DefaultBase
    if ($OverrideBase) { $base = $OverrideBase }
    $model = $profile.DefaultModel
    if ($OverrideModel) { $model = $OverrideModel }

    Write-Step "$($profile.Name)（$Id）"

    $cred = Find-ProviderEnvKey -Id $Id
    if (-not $cred) { $cred = Get-ProviderKeyInteractive -Id $Id }
    if (-not $cred) {
        Write-Host '  已跳过。'
        return $null
    }
    Write-Item 'Key 来源' $cred.Source
    Write-Item 'Base' $base
    Write-Item 'Model' $model

    $headers = @{ Authorization = "Bearer $($cred.Key)" }
    $result = [pscustomobject]@{
        Provider   = $Id
        Name       = $profile.Name
        Base       = $base
        Model      = $model
        ChatOk     = $false
        ChatPath   = $null
        ChatStatus = 0
        ChatTime   = 0
        ModelsOk   = $null
        ToolsOk    = $null
        Ttfb       = $null
        Suggested  = $null
        Detail     = ''
    }

    # 1) 逐个候选路径探测 chat/completions
    foreach ($cand in (Get-CandidateChatPaths -Root $base)) {
        $body = @{
            model      = $model
            messages   = @(@{ role = 'user'; content = 'Reply with exactly: OK' })
            max_tokens = 16
            stream     = $false
        } | ConvertTo-Json -Depth 6

        $r = Invoke-HttpRequestSafe -Uri $cand.Url -Method Post -Headers $headers `
            -Body $body -ContentType 'application/json' -TimeoutSec $TimeoutSec

        Write-Item $cand.Label ("HTTP {0} / {1}s" -f $r.StatusCode, $r.Seconds)
        if (-not $r.Ok) {
            $snippet = Get-ResponseSnippet -Text $r.Content -Max 160
            if ($r.Error) { $snippet = $r.Error }
            Write-Host "    -> $snippet"
        }

        if ($r.Ok) {
            $result.ChatOk = $true
            $result.ChatPath = $cand.Url
            $result.ChatStatus = $r.StatusCode
            $result.ChatTime = $r.Seconds
            # new-api 渠道 base_url = chat 路径去掉末尾 /chat/completions
            $suggested = $cand.Url.Substring(0, $cand.Url.Length - '/chat/completions'.Length)
            $result.Suggested = $suggested
            $result.Detail = "new-api 渠道 base_url 建议填：$suggested"
            break
        }
    }

    if (-not $result.ChatOk) {
        $result.Detail = '两个候选路径都不通：检查 Key、模型名、账号开通状态或网络。'
        Write-Host "  x $($result.Detail)"
        return $result
    }
    Write-Host "  ok $($result.Detail)"

    # 2) 可选：/models
    if ($Models) {
        $modelsUrl = ($base.TrimEnd('/')) + '/v1/models'
        $r = Invoke-HttpRequestSafe -Uri $modelsUrl -Method Get -Headers $headers -TimeoutSec 30
        if (-not $r.Ok) {
            $modelsUrl = ($base.TrimEnd('/')) + '/models'
            $r = Invoke-HttpRequestSafe -Uri $modelsUrl -Method Get -Headers $headers -TimeoutSec 30
        }
        $result.ModelsOk = $r.Ok
        $modelsNote = Get-ResponseSnippet -Text $r.Content -Max 120
        if ($r.Ok) { $modelsNote = $modelsUrl }
        Write-Item '/models' ("HTTP {0}  {1}" -f $r.StatusCode, $modelsNote)
    }

    # 3) 可选：工具调用
    if ($Tools) {
        $body = @{
            model      = $model
            messages   = @(@{ role = 'user'; content = '请调用 get_weather 查询上海的天气。' })
            max_tokens = 256
            tools      = @(@{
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
        } | ConvertTo-Json -Depth 10
        $r = Invoke-HttpRequestSafe -Uri $result.ChatPath -Method Post -Headers $headers `
            -Body $body -ContentType 'application/json' -TimeoutSec $TimeoutSec
        $hasToolCalls = ($r.Ok -and ($r.Content -match '"tool_calls"'))
        $result.ToolsOk = $hasToolCalls
        $note = "HTTP $($r.StatusCode)"
        if ($hasToolCalls) { $note = '返回 tool_calls' }
        Write-Item '工具调用' $note
    }

    # 4) 可选：真·首字延迟（SSE 流式，按首个有实质内容的帧计时）
    if ($Stream) {
        $body = @{
            model      = $model
            messages   = @(@{ role = 'user'; content = '请写一句 20 字以内的问候语。' })
            max_tokens = 64
            stream     = $true
        } | ConvertTo-Json -Depth 6

        $sse = Measure-SseTtfb -Url $result.ChatPath -ApiKey $cred.Key -JsonBody $body -TimeoutSec $TimeoutSec
        if ($sse.Ok) {
            $result.Ttfb = $sse.TtfbSeconds
            $note = "首字 $($sse.TtfbSeconds)s（总 $($sse.TotalSeconds)s）"
            if ($null -eq $sse.TtfbSeconds) { $note = '流式返回但没有解析到内容帧' }
            Write-Item '流式' $note
        } else {
            Write-Item '流式' ("失败 HTTP {0}: {1}" -f $sse.StatusCode, $sse.Error)
        }
    }

    return $result
}

# ---------- 主流程 ----------
if ($All) {
    $Provider = @('hunyuan', 'dashscope', 'ark')
} elseif ($Provider -contains 'auto') {
    # 自动模式：只测已配置 Key 的厂商
    $configured = @()
    foreach ($id in @('hunyuan', 'dashscope', 'ark')) {
        if (Find-ProviderEnvKey -Id $id) { $configured += $id }
    }
    if ($configured.Count -eq 0) {
        Write-Host '未检测到任何 T1 厂商的 Key 环境变量。'
        Write-Host ''
        Write-Host '设置后重试（示例）：'
        Write-Host '  $env:TENCENT_HUNYUAN_KEY = "<腾讯混元 Key>"'
        Write-Host '  $env:DASHSCOPE_API_KEY   = "<阿里百炼 Key>"'
        Write-Host '  $env:ARK_API_KEY         = "<火山方舟 Key>"'
        Write-Host '  .\stack\scripts\test-t1-providers.ps1 -All'
        Write-Host ''
        Write-Host '或直接 -All，缺 Key 的厂商会提示从剪贴板读取。'
        exit 1
    }
    $Provider = $configured
}

$results = @()
foreach ($id in $Provider) {
    $r = Test-SingleProvider -Id $id -OverrideBase $BaseUrl -OverrideModel $Model
    if ($r) { $results += $r }
}

if ($results.Count -eq 0) {
    Exit-WithMessage '没有测试任何厂商（全部被跳过）。'
}

# ---------- 汇总 ----------
Write-Step '汇总'
$okCount = 0
foreach ($r in $results) {
    if ($r.ChatOk) { $okCount++ }
    $status = 'FAIL'
    if ($r.ChatOk) { $status = 'OK  ' }
    Write-Host ("  [{0}] {1,-10} {2,6}s  base_url={3}" -f $status, $r.Name, $r.ChatTime, $r.Suggested)
}

Write-Host ''
if ($okCount -eq 0) {
    Exit-WithMessage '没有任何厂商验证通过。先确认 Key / 模型名 / 账号开通状态。'
}

Write-Host "通过 $okCount / $($results.Count) 家。"
Write-Host ''
Write-Host '下一步：把上面 base_url 原样填进 new-api 渠道的「代理地址」（不要自己再加 /v1）。'
Write-Host '若命中 B 形态（root + /chat/completions），说明该厂商根地址自带版本段：'
Write-Host '  腾讯混元/阿里百炼/火山方舟在 new-api 中通常仍按「OpenAI 类型 + 带版本段的 base」配置，'
Write-Host '  实测细节记录到 docs/roadmap.md 的开放问题，联调时以实际 200 的路径为准。'