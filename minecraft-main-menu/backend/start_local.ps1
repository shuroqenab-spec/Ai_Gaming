param(
    [int]$ProxyPort = 8787,
    [int]$ModelPort = 8089
)

$ErrorActionPreference = 'Stop'
$base = $PSScriptRoot
$python = Join-Path $base '.venv\Scripts\python.exe'
$server = Join-Path $base 'models\llama-cpu\llama-server.exe'
$model = Join-Path $base 'models\qwen2.5-1.5b-instruct-q4_k_m.gguf'
foreach ($path in @($python, $server, $model)) {
    if (-not (Test-Path -LiteralPath $path)) {
        throw "Missing $path. Run setup_local.ps1 first."
    }
}

$names = @('GEMINI_API_KEY', 'ANTHROPIC_API_KEY', 'LLM_API_KEY', 'LLM_BASE_URL', 'LLM_MODEL', 'PORT')
$previous = @{}
foreach ($name in $names) {
    $previous[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
}
$modelProcess = $null
try {
    $modelProcess = Start-Process -FilePath $server -ArgumentList @(
        '-m', "`"$model`"", '--host', '127.0.0.1', '--port', "$ModelPort",
        '--alias', 'qwen-local', '-c', '2048', '-ngl', '0'
    ) -WindowStyle Hidden -PassThru
    $ready = $false
    for ($i = 0; $i -lt 120; $i++) {
        if ($modelProcess.HasExited) { throw 'Local model server exited during startup.' }
        try {
            $health = Invoke-RestMethod "http://127.0.0.1:$ModelPort/health" -TimeoutSec 2
            if ($health.status -eq 'ok') { $ready = $true; break }
        } catch {}
        Start-Sleep -Seconds 1
    }
    if (-not $ready) { throw 'Local model did not become ready.' }
    [Environment]::SetEnvironmentVariable('GEMINI_API_KEY', $null, 'Process')
    [Environment]::SetEnvironmentVariable('ANTHROPIC_API_KEY', $null, 'Process')
    $env:LLM_API_KEY = 'local'
    $env:LLM_BASE_URL = "http://127.0.0.1:$ModelPort/v1"
    $env:LLM_MODEL = 'qwen-local'
    $env:PORT = "$ProxyPort"
    Write-Host "Local Golem is ready. Keep this window open while playing."
    & $python (Join-Path $base 'proxy.py') --local-model-url "http://127.0.0.1:$ModelPort/v1" --port $ProxyPort
} finally {
    if ($null -ne $modelProcess -and -not $modelProcess.HasExited) {
        Stop-Process -Id $modelProcess.Id
    }
    foreach ($name in $names) {
        [Environment]::SetEnvironmentVariable($name, $previous[$name], 'Process')
    }
}
