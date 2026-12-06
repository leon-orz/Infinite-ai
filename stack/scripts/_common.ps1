# 共用工具函数：运维脚本通过 `. (Join-Path $PSScriptRoot '_common.ps1')` 点源加载，不单独执行。
# 兼容 Windows PowerShell 5.1 与 PowerShell 7+；不依赖当前工作目录；不输出任何密钥原文。

$ErrorActionPreference = 'Stop'

# 仓库路径（本文件位于 stack/scripts/）
$script:ScriptsDir = $PSScriptRoot
$script:StackDir = Split-Path -Parent $PSScriptRoot
$script:RepoRoot = Split-Path -Parent $script:StackDir
$script:ComposeFile = Join-Path $script:StackDir 'docker-compose.yml'
$script:SidecarDir = Join-Path $script:RepoRoot '.sidecars\openseek'
$script:WorkBuddyDir = Join-Path $script:StackDir 'workbuddy'
$script:DataDir = Join-Path $script:RepoRoot 'data'

function Get-RepoLayout {
    # 返回仓库关键路径，避免各脚本重复拼路径。
    [pscustomobject]@{
        RepoRoot     = $script:RepoRoot
        StackDir     = $script:StackDir
        ScriptsDir   = $script:ScriptsDir
        ComposeFile  = $script:ComposeFile
        SidecarDir   = $script:SidecarDir
        WorkBuddyDir = $script:WorkBuddyDir
        DataDir      = $script:DataDir
        StackEnv     = Join-Path $script:StackDir '.env'
        ClientKey    = Join-Path $script:StackDir 'client-key.txt'
        WorkBuddyKey = Join-Path $script:StackDir 'workbuddy-key.txt'
        WorkBuddyEnv = Join-Path $script:WorkBuddyDir '.env'
        WorkBuddyCfg = Join-Path $script:WorkBuddyDir 'config.json'
    }
}

function Write-Step([string]$Text) {
    Write-Host ''
    Write-Host "== $Text =="
}

function Write-Item([string]$Label, [string]$Value) {
    Write-Host ("  {0,-16} : {1}" -f $Label, $Value)
}

function Write-Utf8NoBom {
    # 统一写无 BOM UTF-8：Windows PowerShell 5.1 的 Set-Content -Encoding utf8 会带 BOM，
    # 导致 .env 首个键被读成带 BOM 的键名、JSON 解析失败。
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Content
    )
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    [System.IO.File]::WriteAllText($Path, $Content, (New-Object System.Text.UTF8Encoding($false)))
}

function Read-DotEnv {
    # 解析 KEY=VALUE 形式的 .env；忽略空行、# 注释与包裹引号；文件不存在返回空表。
    param([Parameter(Mandatory = $true)][string]$Path)

    $map = @{}
    if (-not (Test-Path -LiteralPath $Path)) { return $map }

    foreach ($line in Get-Content -LiteralPath $Path) {
        $trimmed = $line.Trim()
        if (-not $trimmed -or $trimmed.StartsWith('#')) { continue }
        $idx = $trimmed.IndexOf('=')
        if ($idx -lt 1) { continue }
        $name = $trimmed.Substring(0, $idx).Trim()
        $value = $trimmed.Substring($idx + 1).Trim()
        if ($value.Length -ge 2) {
            if (($value.StartsWith('"') -and $value.EndsWith('"')) -or
                ($value.StartsWith("'") -and $value.EndsWith("'"))) {
                $value = $value.Substring(1, $value.Length - 2)
            }
        }
        $map[$name] = $value
    }
    return $map
}

function Get-DotEnvValue {
    # 读 .env 中某个键；不存在且未给默认值时报错，避免带着空值继续跑。
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name,
        [string]$DefaultValue
    )
    $map = Read-DotEnv -Path $Path
    if ($map.ContainsKey($Name) -and $map[$Name]) { return $map[$Name] }
    if ($PSBoundParameters.ContainsKey('DefaultValue')) { return $DefaultValue }
    throw "缺少配置项 $Name（文件：$Path）。"
}

function Read-SecretFromClipboard {
    # 从剪贴板读取密钥并清洗：去空白/引号/Bearer 前缀；不打印原文。
    param([string]$EmptyHint = '剪贴板为空。')

    $raw = Get-Clipboard -Raw
    if ([string]::IsNullOrWhiteSpace($raw)) { throw $EmptyHint }

    $value = $raw.Trim()
    if ($value.StartsWith('Bearer ')) { $value = $value.Substring(7).Trim() }
    $value = $value.Trim('"').Trim("'").Trim()
    if ([string]::IsNullOrWhiteSpace($value)) { throw '剪贴板内容无效。' }
    return $value
}

function Invoke-HttpRequestSafe {
    # 兼容 5.1 / 7+ 的 HTTP 调用：非 2xx 不抛错，统一返回
    # [pscustomobject]@{ Ok; StatusCode; Content; Seconds; Error; Url }。
    param(
        [Parameter(Mandatory = $true)][string]$Uri,
        [string]$Method = 'Get',
        [hashtable]$Headers = @{},
        [string]$Body,
        [string]$ContentType = 'application/json',
        [int]$TimeoutSec = 180
    )

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $params = @{
        Uri             = $Uri
        Method          = $Method
        TimeoutSec      = $TimeoutSec
        UseBasicParsing = $true
    }
    if ($Headers.Count -gt 0) { $params['Headers'] = $Headers }
    if ($PSBoundParameters.ContainsKey('Body') -and $null -ne $Body) {
        $params['Body'] = $Body
        $params['ContentType'] = $ContentType
    }

    # PowerShell 7+ 支持 -SkipHttpErrorCheck，直接拿状态码；5.1 只能靠异常分支取响应体。
    if ($PSVersionTable.PSVersion.Major -ge 6) { $params['SkipHttpErrorCheck'] = $true }

    try {
        $resp = Invoke-WebRequest @params
        $sw.Stop()
        return [pscustomobject]@{
            Ok         = ($resp.StatusCode -ge 200 -and $resp.StatusCode -lt 300)
            StatusCode = [int]$resp.StatusCode
            Content    = [string]$resp.Content
            Seconds    = [math]::Round($sw.Elapsed.TotalSeconds, 2)
            Error      = $null
            Url        = $Uri
        }
    } catch {
        $sw.Stop()
        $status = 0
        $content = $null
        try {
            $webResp = $_.Exception.Response
            if ($webResp) {
                $status = [int]$webResp.StatusCode
                $stream = $webResp.GetResponseStream()
                if ($stream) {
                    $reader = New-Object System.IO.StreamReader($stream)
                    $content = $reader.ReadToEnd()
                    $reader.Dispose()
                }
            }
        } catch {
            # 拿不到响应体时保留异常信息
        }
        return [pscustomobject]@{
            Ok         = $false
            StatusCode = $status
            Content    = $content
            Seconds    = [math]::Round($sw.Elapsed.TotalSeconds, 2)
            Error      = $_.Exception.Message
            Url        = $Uri
        }
    }
}

function Get-ResponseSnippet {
    # 截取响应体前 N 字符用于排错输出（不落盘、不含凭证）。
    param([AllowNull()][string]$Text, [int]$Max = 240)
    if ([string]::IsNullOrWhiteSpace($Text)) { return '(空响应)' }
    $flat = ($Text -replace '\s+', ' ').Trim()
    if ($flat.Length -le $Max) { return $flat }
    return $flat.Substring(0, $Max) + '…'
}

function Wait-Http {
    # 轮询直到返回 2xx~4xx（说明端口已监听），超时返回 $false。
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [int]$Seconds = 60
    )
    $deadline = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $deadline) {
        $r = Invoke-HttpRequestSafe -Uri $Url -Method Get -TimeoutSec 5
        if ($r.StatusCode -ge 200 -and $r.StatusCode -lt 500) { return $true }
        Start-Sleep -Seconds 2
    }
    return $false
}

function Measure-SseTtfb {
    # 真·首字延迟：用 HttpClient 以 ResponseHeadersRead 流式读取 SSE，
    # 记录「发出请求 → 收到第一个有实质内容的 data 帧」的耗时，而不是整体下载耗时。
    # 返回 [pscustomobject]@{ Ok; StatusCode; TtfbSeconds; TotalSeconds; ChunkCount; FirstText; Error }
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$ApiKey,
        [Parameter(Mandatory = $true)][string]$JsonBody,
        [int]$TimeoutSec = 180,
        [hashtable]$ExtraHeaders = @{}
    )

    try { Add-Type -AssemblyName System.Net.Http -ErrorAction Stop } catch { }

    $client = $null
    $resp = $null
    $reader = $null
    $sw = [System.Diagnostics.Stopwatch]::StartNew()

    try {
        $client = New-Object System.Net.Http.HttpClient
        $client.Timeout = [TimeSpan]::FromSeconds($TimeoutSec)

        $req = New-Object System.Net.Http.HttpRequestMessage([System.Net.Http.HttpMethod]::Post, $Url)
        [void]$req.Headers.TryAddWithoutValidation('Authorization', "Bearer $ApiKey")
        foreach ($k in $ExtraHeaders.Keys) {
            [void]$req.Headers.TryAddWithoutValidation($k, [string]$ExtraHeaders[$k])
        }
        $content = New-Object System.Net.Http.StringContent($JsonBody, [System.Text.Encoding]::UTF8, 'application/json')
        $req.Content = $content

        $task = $client.SendAsync($req, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead)
        $resp = $task.GetAwaiter().GetResult()
        $status = [int]$resp.StatusCode

        if (-not $resp.IsSuccessStatusCode) {
            $sw.Stop()
            $errText = $null
            try { $errText = $resp.Content.ReadAsStringAsync().GetAwaiter().GetResult() } catch { }
            return [pscustomobject]@{
                Ok           = $false
                StatusCode   = $status
                TtfbSeconds  = $null
                TotalSeconds = [math]::Round($sw.Elapsed.TotalSeconds, 2)
                ChunkCount   = 0
                FirstText    = $null
                Error        = Get-ResponseSnippet -Text $errText -Max 300
            }
        }

        $stream = $resp.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
        $reader = New-Object System.IO.StreamReader($stream)

        $ttfb = $null
        $chunkCount = 0
        $firstText = $null
        $guard = 0
        while (-not $reader.EndOfStream -and $guard -lt 200000) {
            $guard++
            $line = $reader.ReadLine()
            if ($null -eq $line) { break }
            if (-not $line.StartsWith('data:')) { continue }
            $payload = $line.Substring(5).Trim()
            if (-not $payload -or $payload -eq '[DONE]') { continue }
            # JSON 中只要有非空 content / reasoning / tool_calls 才算「有实质内容」
            if ($payload -match '"(content|reasoning_content|tool_calls)"\s*:\s*("(?!")|\[)') {
                $chunkCount++
                if ($null -eq $ttfb) {
                    $ttfb = [math]::Round($sw.Elapsed.TotalSeconds, 2)
                    $firstText = Get-ResponseSnippet -Text $payload -Max 200
                }
                if ($chunkCount -ge 3) { break }
            }
        }
        $sw.Stop()

        return [pscustomobject]@{
            Ok           = $true
            StatusCode   = $status
            TtfbSeconds  = $ttfb
            TotalSeconds = [math]::Round($sw.Elapsed.TotalSeconds, 2)
            ChunkCount   = $chunkCount
            FirstText    = $firstText
            Error        = $null
        }
    } catch {
        $sw.Stop()
        return [pscustomobject]@{
            Ok           = $false
            StatusCode   = 0
            TtfbSeconds  = $null
            TotalSeconds = [math]::Round($sw.Elapsed.TotalSeconds, 2)
            ChunkCount   = 0
            FirstText    = $null
            Error        = $_.Exception.Message
        }
    } finally {
        if ($reader) { try { $reader.Dispose() } catch { } }
        if ($resp) { try { $resp.Dispose() } catch { } }
        if ($client) { try { $client.Dispose() } catch { } }
    }
}

function Invoke-ChatCompletion {
    # 发一次 chat/completions，返回 HTTP 结果对象，额外带 Model/Stream/TestTools 标记。
    param(
        [Parameter(Mandatory = $true)][string]$BaseUrl,
        [Parameter(Mandatory = $true)][string]$ApiKey,
        [string]$Model = 'deepseek-chat',
        [switch]$Stream,
        [int]$MaxTokens = 32,
        [int]$TimeoutSec = 180,
        [switch]$TestTools,
        [hashtable]$ExtraHeaders = @{}
    )

    $url = ($BaseUrl.TrimEnd('/')) + '/v1/chat/completions'
    $headers = @{ Authorization = "Bearer $ApiKey" } + $ExtraHeaders

    if ($TestTools) {
        $body = @{
            model      = $Model
            messages   = @(@{ role = 'user'; content = '请调用 get_weather 查询上海的天气。' })
            stream     = [bool]$Stream
            max_tokens = [math]::Max($MaxTokens, 256)
            tools      = @(@{
                    type     = 'function'
                    function = @{
                        name        = 'get_weather'
                        description = '查询指定城市的实时天气'
                        parameters  = @{
                            type       = 'object'
                            properties = @{ city = @{ type = 'string'; description = '城市名' } }
                            required   = @('city')
                        }
                    }
                })
        }
    } else {
        $body = @{
            model      = $Model
            messages   = @(@{ role = 'user'; content = 'Reply with exactly: OK' })
            stream     = [bool]$Stream
            max_tokens = $MaxTokens
        }
    }

    $json = $body | ConvertTo-Json -Depth 10
    $r = Invoke-HttpRequestSafe -Uri $url -Method Post -Headers $headers `
        -Body $json -ContentType 'application/json' -TimeoutSec $TimeoutSec
    $r | Add-Member -NotePropertyName Model -NotePropertyValue $Model -Force
    $r | Add-Member -NotePropertyName Stream -NotePropertyValue ([bool]$Stream) -Force
    $r | Add-Member -NotePropertyName TestTools -NotePropertyValue ([bool]$TestTools) -Force
    return $r
}

function Exit-WithMessage {
    # 统一失败退出：打印一行中文原因并 exit 1。
    param([string]$Message)
    Write-Host ''
    Write-Host "FAILED: $Message"
    exit 1
}

function Test-ComposeFile {
    # 校验 compose 文件存在，统一报错文案。
    param([string]$Path = $script:ComposeFile)
    if (-not (Test-Path -LiteralPath $Path)) { throw "找不到 compose 文件：$Path" }
    return $Path
}

function Test-DockerReady {
    # Docker 可用性检查；返回 $true/$false，不抛错。
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { return $false }
    $null = & docker info --format '{{.ServerVersion}}' 2>$null
    return ($LASTEXITCODE -eq 0)
}