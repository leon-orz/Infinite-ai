# 用途：用 new-api 管理 API 自动完成渠道与客户端令牌配置（免去浏览器里逐项点选）。
#       支持 T0 WorkBuddy、T2 OpenSeek，以及可选的 T1 三家云厂商；并建立统一模型名 auto。
# 用法：
#   # 首次：初始化管理员（若系统未初始化）
#   .\stack\scripts\configure-newapi.ps1 -SetupAdmin -AdminUser admin
#
#   # 常用：建 T2 OpenSeek 渠道 + T0 WorkBuddy 渠道 + 客户端令牌
#   .\stack\scripts\configure-newapi.ps1 -OpenSeek -WorkBuddy -CreateToken
#
#   # 带 T1 云厂商（Key 从环境变量读，见 test-t1-providers.ps1）
#   .\stack\scripts\configure-newapi.ps1 -T1 -CreateToken
#
#   # 只看将要做什么，不真正改服务端
#   .\stack\scripts\configure-newapi.ps1 -OpenSeek -WorkBuddy -CreateToken -WhatIf
#
# 说明：
#   - 管理员密码用 Read-Host -AsSecureString 读取，不落盘、不回显；也可用 -AdminUser/-AdminPassEnv 走环境变量。
#   - new-api 1.x 用 15 分钟有效的 JWT，本脚本在单次执行内完成全部操作。
#   - 幂等：按渠道名匹配，已存在则更新（PUT），不存在则新建（POST）。
param(
    [string]$NewApiUrl = '',
    [string]$AdminUser = 'admin',
    [string]$AdminPassEnv = 'NEWAPI_ADMIN_PASSWORD',

    [switch]$SetupAdmin,
    [switch]$OpenSeek,
    [switch]$WorkBuddy,
    [switch]$T1,
    [switch]$CreateToken,

    [string]$TokenName = 'dsh',
    [string]$Group = 'default',
    [switch]$WhatIf
)

. (Join-Path $PSScriptRoot '_common.ps1')

$layout = Get-RepoLayout

# ---------- 基础参数 ----------
$base = $NewApiUrl
if (-not $base) { if ($env:NEWAPI_URL) { $base = $env:NEWAPI_URL } else { $base = 'http://127.0.0.1:33101' } }
$base = $base.TrimEnd('/')

Write-Step '目标网关'
Write-Item 'new-api' $base
Write-Item '管理员' $AdminUser
Write-Item '分组' $Group

$h = Invoke-HttpRequestSafe -Uri "$base/api/status" -Method Get -TimeoutSec 15
if (-not $h.Ok) {
    Exit-WithMessage "无法访问 $base/api/status（HTTP $($h.StatusCode)）：$($h.Error) 。先启动 new-api 容器。"
}

# ---------- 管理员密码 ----------
$adminPass = [Environment]::GetEnvironmentVariable($AdminPassEnv)
if ([string]::IsNullOrWhiteSpace($adminPass)) {
    Write-Host ''
    Write-Host '输入 new-api 管理员密码（不回显，仅本次进程内使用）：' -NoNewline
    $sec = Read-Host -AsSecureString
    $adminPass = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
        [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))
}
if ([string]::IsNullOrWhiteSpace($adminPass)) { Exit-WithMessage '管理员密码为空。' }

# ---------- 初始化状态 ----------
Write-Step '检查初始化状态'
$setupInfo = $null
$s = Invoke-HttpRequestSafe -Uri "$base/api/setup" -Method Get -TimeoutSec 15
if ($s.Ok) {
    try { $setupInfo = $s.Content | ConvertFrom-Json } catch { }
}
$initialized = $false
if ($setupInfo -and $setupInfo.data -and $null -ne $setupInfo.data.status) {
    $initialized = [bool]$setupInfo.data.status
}
Write-Item '已初始化' ([string]$initialized)

if (-not $initialized) {
    if (-not $SetupAdmin) {
        Exit-WithMessage '系统尚未初始化。加 -SetupAdmin 先创建管理员账号（用户名 ≤12 字符）。'
    }
    if ($AdminUser.Length -gt 12) { Exit-WithMessage '用户名超过 new-api 的 12 字符上限。' }

    $body = @{
        username        = $AdminUser
        password        = $adminPass
        confirmPassword = $adminPass
        SelfUseModeEnabled = $false
        DemoSiteEnabled    = $false
    } | ConvertTo-Json -Depth 4

    if ($WhatIf) {
        Write-Host "  [WhatIf] POST $base/api/setup（创建管理员 $AdminUser）"
    } else {
        $r = Invoke-HttpRequestSafe -Uri "$base/api/setup" -Method Post -Body $body -TimeoutSec 60
        if (-not $r.Ok) {
            Exit-WithMessage "创建管理员失败：$(Get-ResponseSnippet -Text $r.Content -Max 300)"
        }
        Write-Host '  管理员创建成功。'
    }
}

# ---------- 登录拿 JWT ----------
Write-Step '登录'
$jwt = $null
if ($WhatIf) {
    Write-Host "  [WhatIf] POST $base/api/user/login"
} else {
    $loginBody = @{ username = $AdminUser; password = $adminPass } | ConvertTo-Json -Depth 3
    $r = Invoke-HttpRequestSafe -Uri "$base/api/user/login" -Method Post -Body $loginBody -TimeoutSec 30
    if (-not $r.Ok) {
        Exit-WithMessage "登录失败：$(Get-ResponseSnippet -Text $r.Content -Max 300)"
    }
    try {
        $lj = $r.Content | ConvertFrom-Json
        $jwt = $lj.data.access_token
        $role = $lj.data.user.role
    } catch {
        Exit-WithMessage '登录响应解析失败（可能开启了两步验证）。'
    }
    if (-not $jwt) { Exit-WithMessage '登录成功但没有返回 access_token（可能启用 2FA）。' }
    if ($role -lt 10) { Exit-WithMessage "该账号角色为 $role，不是管理员（需 >= 10）。" }
    Write-Host "  登录成功，角色 $role。"
}

$auth = @{ Authorization = "Bearer $jwt" }

function Invoke-NewApi {
    # 统一带鉴权的 new-api 调用；返回 HTTP 结果对象。
    param(
        [string]$Path,
        [string]$Method = 'Get',
        [string]$Body = $null
    )
    $splat = @{ Uri = ($base + $Path); Method = $Method; Headers = $auth; TimeoutSec = 120 }
    if ($null -ne $Body) { $splat['Body'] = $Body }
    return Invoke-HttpRequestSafe @splat
}

function Get-ChannelNameIndex {
    # 拉全部渠道，返回 名称 -> 渠道对象 的映射。
    $map = @{}
    $page = 1
    while ($true) {
        $r = Invoke-NewApi -Path "/api/channel/?p=$page&page_size=100"
        if (-not $r.Ok) { Exit-WithMessage "读渠道列表失败：$(Get-ResponseSnippet -Text $r.Content -Max 200)" }
        $j = $r.Content | ConvertFrom-Json
        $items = $j.data.items
        if (-not $items) { break }
        foreach ($it in $items) { $map[[string]$it.name] = $it }
        if ($items.Count -lt 100) { break }
        $page++
    }
    return $map
}

function Set-Channel {
    # 幂等建/改渠道：返回渠道 id。
    param(
        [string]$Name,
        [string]$Url,
        [string]$Models,
        [string]$ChannelKey,
        [int]$Priority,
        [string]$ModelMapping
    )

    $channel = @{
        type     = 1                 # 1 = OpenAI 兼容
        name     = $Name
        key      = $ChannelKey
        base_url = $Url
        models   = $Models
        group    = $Group
        priority = $Priority
        weight   = 1
        status   = 1
    }
    if ($ModelMapping) { $channel['model_mapping'] = $ModelMapping }

    $existing = $script:channelIndex[$Name]

    if ($existing) {
        $channel['id'] = $existing.id
        $out = $channel | ConvertTo-Json -Depth 6 -Compress
        if ($WhatIf) {
            Write-Host "    [WhatIf] PUT /api/channel/（更新 id=$($existing.id)）"
            return [int]$existing.id
        }
        $r = Invoke-NewApi -Path '/api/channel/' -Method Put -Body $out
        if (-not $r.Ok) {
            Write-Host "    更新失败：$(Get-ResponseSnippet -Text $r.Content -Max 300)"
            return $null
        }
        Write-Host "    已更新（id=$($existing.id)）"
        return [int]$existing.id
    }

    $wrapper = @{ mode = 'single'; channel = $channel } | ConvertTo-Json -Depth 8 -Compress
    if ($WhatIf) {
        Write-Host '    [WhatIf] POST /api/channel/（新建）'
        return $null
    }
    $r = Invoke-NewApi -Path '/api/channel/' -Method Post -Body $wrapper
    if (-not $r.Ok) {
        Write-Host "    新建失败：$(Get-ResponseSnippet -Text $r.Content -Max 300)"
        return $null
    }
    $id = $null
    try {
        $j = $r.Content | ConvertFrom-Json
        if ($j.data.id) { $id = [int]$j.data.id }
        elseif ($j.data.ids -and $j.data.ids.Count -gt 0) { $id = [int]$j.data.ids[0] }
    } catch { }
    Write-Host "    已新建（id=$id）"
    return $id
}

function Test-ChannelById {
    param([int]$Id, [string]$TestModel)
    if ($WhatIf -or -not $Id) { return }
    $path = "/api/channel/test/$Id"
    if ($TestModel) { $path += "?model=$([uri]::EscapeDataString($TestModel))" }
    $r = Invoke-NewApi -Path $path
    if (-not $r.Ok) {
        Write-Host "    测试请求失败：HTTP $($r.StatusCode)"
        return
    }
    try {
        $j = $r.Content | ConvertFrom-Json
        if ($j.success) {
            Write-Host ("    测试通过（{0}s）" -f $j.time)
        } else {
            Write-Host ("    测试未通过：{0}" -f (Get-ResponseSnippet -Text $j.message -Max 200))
        }
    } catch {
        Write-Host "    测试响应：$(Get-ResponseSnippet -Text $r.Content -Max 200)"
    }
}

if ($WhatIf) {
    Write-Host ''
    Write-Host '（-WhatIf 模式：只打印计划，不实际改动服务端）'
} else {
    Write-Step '读取现有渠道'
    $script:channelIndex = Get-ChannelNameIndex
    Write-Host "  现有渠道 $($script:channelIndex.Count) 个：$(($script:channelIndex.Keys | Sort-Object) -join ', ')"
}

$created = @()

# ---------- T2：OpenSeek ----------
if ($OpenSeek) {
    Write-Step 'T2 OpenSeek 渠道'
    $name = 'OpenSeek DeepSeek'
    $models = 'auto,chat,deepseek-chat,deepseek-reasoning'
    # auto -> deepseek-chat；chat -> deepseek-chat（纯对话兜底同一模型）
    $mapping = '{"auto":"deepseek-chat","chat":"deepseek-chat"}'
    $id = Set-Channel -Name $name -Url 'http://openseek:2666' -Models $models `
        -ChannelKey 'sk-dummy' -Priority 20 -ModelMapping $mapping
    Test-ChannelById -Id $id -TestModel 'deepseek-chat'
    $created += "T2 OpenSeek(id=$id)"
}

# ---------- T0：WorkBuddy ----------
if ($WorkBuddy) {
    Write-Step 'T0 WorkBuddy 渠道'
    $name = 'WorkBuddy T0'
    # WorkBuddy 的模型名带 cn:/global: 域前缀；auto 映射到默认 CN 域快模型。
    $models = 'auto,chat,cn:deepseek-v4.1-flash,cn:glm-5.3-flash'
    $mapping = '{"auto":"cn:deepseek-v4.1-flash","chat":"cn:deepseek-v4.1-flash"}'
    # 容器间用服务名访问；不带 /v1
    $id = Set-Channel -Name $name -Url 'http://workbuddy:7863' -Models $models `
        -ChannelKey 'sk-dummy' -Priority 100 -ModelMapping $mapping
    Test-ChannelById -Id $id -TestModel 'cn:deepseek-v4.1-flash'
    $created += "T0 WorkBuddy(id=$id)"
}

# ---------- T1：云厂商 ----------
if ($T1) {
    Write-Step 'T1 云厂商渠道'

    $providers = @(
        @{ Id = 'hunyuan';  Name = 'T1 腾讯混元'; Base = 'https://api.hunyuan.cloud.tencent.com'; Model = 'hunyuan-turbos-latest'; Env = @('TENCENT_HUNYUAN_KEY','HUNYUAN_API_KEY','TENCENT_API_KEY') },
        @{ Id = 'dashscope'; Name = 'T1 阿里百炼'; Base = 'https://dashscope.aliyuncs.com/compatible-mode'; Model = 'qwen-plus'; Env = @('DASHSCOPE_API_KEY','ALIYUN_DASHSCOPE_KEY','BAILIAN_API_KEY') },
        @{ Id = 'ark';      Name = 'T1 火山方舟'; Base = 'https://ark.cn-beijing.volces.com/api/v3'; Model = 'doubao-seed-1-6-250615'; Env = @('ARK_API_KEY','VOLCENGINE_ARK_KEY','VOLC_ARK_API_KEY') }
    )

    foreach ($p in $providers) {
        Write-Host ''
        Write-Host "  --- $($p.Name) ---"
        $providerKey = $null
        foreach ($envName in $p.Env) {
            $v = [Environment]::GetEnvironmentVariable($envName)
            if (-not [string]::IsNullOrWhiteSpace($v)) { $providerKey = $v.Trim(); break }
        }
        if (-not $providerKey) {
            Write-Host "    跳过：未设置环境变量（$($p.Env -join ' / ')）"
            continue
        }
        $mapping = "{`"auto`":`"$($p.Model)`",`"chat`":`"$($p.Model)`"}"
        $models = "auto,chat,$($p.Model)"
        $id = Set-Channel -Name $p.Name -Url $p.Base -Models $models `
            -ChannelKey $providerKey -Priority 60 -ModelMapping $mapping
        Test-ChannelById -Id $id -TestModel $p.Model
        $created += "$($p.Name)(id=$id)"
    }
}

# ---------- 客户端令牌 ----------
$newClientKey = $null
if ($CreateToken) {
    Write-Step "客户端令牌（$TokenName）"

    if ($WhatIf) {
        Write-Host "  [WhatIf] POST /api/token/ 然后 POST /api/token/{id}/key"
    } else {
        # 记录创建前的 id 集合，用于定位新令牌（创建接口不返回 id）
        $beforeIds = @()
        $lr = Invoke-NewApi -Path '/api/token/?p=1&page_size=100'
        if ($lr.Ok) {
            try {
                $lj = $lr.Content | ConvertFrom-Json
                $beforeIds = @($lj.data.items | ForEach-Object { [int]$_.id })
            } catch { }
        }

        $tokenBody = @{
            name              = $TokenName
            remain_quota      = 0
            unlimited_quota   = $true
            expired_time      = -1
            model_limits      = ''
            model_limits_enabled = $false
            allow_ips         = ''
            group             = ''
            cross_group_retry = $false
        } | ConvertTo-Json -Depth 4

        $r = Invoke-NewApi -Path '/api/token/' -Method Post -Body $tokenBody
        if (-not $r.Ok) {
            Write-Host "    创建失败：$(Get-ResponseSnippet -Text $r.Content -Max 300)"
        } else {
            # 回查新令牌 id（按 name 匹配且不在旧集合中，取最大 id）
            $tokenId = $null
            $lr2 = Invoke-NewApi -Path '/api/token/?p=1&page_size=100'
            if ($lr2.Ok) {
                try {
                    $lj2 = $lr2.Content | ConvertFrom-Json
                    $cands = @($lj2.data.items | Where-Object { $_.name -eq $TokenName -and ($beforeIds -notcontains [int]$_.id) })
                    if ($cands.Count -eq 0) {
                        # 已存在同名令牌：直接复用最新那个
                        $cands = @($lj2.data.items | Where-Object { $_.name -eq $TokenName })
                    }
                    if ($cands.Count -gt 0) {
                        $tokenId = [int](($cands | Sort-Object { [int]$_.id } -Descending | Select-Object -First 1).id)
                    }
                } catch { }
            }

            if (-not $tokenId) {
                Write-Host '    已创建，但回查 id 失败；请在面板手动复制令牌 key。'
            } else {
                $kr = Invoke-NewApi -Path "/api/token/$tokenId/key" -Method Post
                if ($kr.Ok) {
                    try {
                        $kj = $kr.Content | ConvertFrom-Json
                        $newClientKey = $kj.data.key
                    } catch { }
                }
                if ($newClientKey) {
                    $keyPath = $layout.ClientKey
                    Set-Content -LiteralPath $keyPath -Value $newClientKey -Encoding ascii
                    Write-Host "    已创建令牌 id=$tokenId，明文已写入 $keyPath（不显示）。"
                } else {
                    Write-Host "    已创建令牌 id=$tokenId，但读取明文失败；请在面板手动复制。"
                }
            }
        }
    }
}

# ---------- 汇总 ----------
Write-Step '汇总'
if ($created.Count -eq 0) {
    Write-Host '  未创建/更新任何渠道（检查是否漏了 -OpenSeek / -WorkBuddy / -T1）。'
} else {
    foreach ($c in $created) { Write-Host "  $c" }
}

if ($WhatIf) {
    Write-Host ''
    Write-Host '这是 -WhatIf 预览；去掉该参数才会真正写入 new-api。'
    exit 0
}

Write-Host ''
Write-Host '下一步：'
Write-Host '  .\stack\scripts\test-gateway.ps1 -Model auto -TestTools'
Write-Host '  然后把 DSH 的 baseURL 指向 http://127.0.0.1:33101/v1，模型填 auto'