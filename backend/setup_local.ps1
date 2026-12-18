$ErrorActionPreference = 'Stop'
$base = $PSScriptRoot
$models = Join-Path $base 'models'
New-Item -ItemType Directory -Force -Path $models | Out-Null

$python = Join-Path $base '.venv\Scripts\python.exe'
if (-not (Test-Path -LiteralPath $python)) {
    & python -m venv (Join-Path $base '.venv')
    if ($LASTEXITCODE -ne 0) { throw 'Python virtual environment creation failed.' }
}
& $python -m pip install 'vosk==0.3.45'
if ($LASTEXITCODE -ne 0) { throw 'Vosk installation failed.' }

$voskName = 'vosk-model-small-en-us-0.15'
if (-not (Test-Path -LiteralPath (Join-Path $models $voskName))) {
    $zip = Join-Path $models "$voskName.zip"
    Invoke-WebRequest "https://alphacephei.com/vosk/models/$voskName.zip" -OutFile $zip
    Expand-Archive -LiteralPath $zip -DestinationPath $models -Force
}

$server = Join-Path $models 'llama-cpu\llama-server.exe'
if (-not (Test-Path -LiteralPath $server)) {
    $zip = Join-Path $models 'llama-cpu.zip'
    Invoke-WebRequest 'https://github.com/ggml-org/llama.cpp/releases/download/b13435/llama-b13435-bin-win-cpu-x64.zip' -OutFile $zip
    Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $models 'llama-cpu') -Force
}
$model = Join-Path $models 'qwen2.5-1.5b-instruct-q4_k_m.gguf'
if (-not (Test-Path -LiteralPath $model)) {
    Invoke-WebRequest 'https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_k_m.gguf?download=true' -OutFile $model
}
Write-Host 'Local models installed. Run start_local.ps1 before playing.'
