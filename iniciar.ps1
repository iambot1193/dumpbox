# Uso pessoal no PC do dev: sobe o Ollama (se preciso) e o servidor em http://127.0.0.1:8000 com o banco REAL.
# Banco real: $env:DUMPBOX_HOME (padrão D:\dumpbox, com backups diários em D:\dumpbox\backups).
# Desenvolvimento (python run.py, testes) continua usando data/private/, separado.
# Sem senha ainda: abra http://127.0.0.1:8000 no próprio PC e crie pela tela.
$env:DUMPBOX_HOME = if ($env:DUMPBOX_HOME) { $env:DUMPBOX_HOME } else { "D:\dumpbox" }
$env:OLLAMA_MODELS = if ($env:OLLAMA_MODELS) { $env:OLLAMA_MODELS } else { "D:\Ollama\models" }
$ollama = if ($env:OLLAMA_EXE) { $env:OLLAMA_EXE } else { "D:\Ollama\ollama.exe" }
if (-not (Get-Process ollama -ErrorAction SilentlyContinue)) { Start-Process $ollama -ArgumentList serve -WindowStyle Hidden; Start-Sleep 5 }
try { $tags = (Invoke-RestMethod http://127.0.0.1:11434/api/tags -TimeoutSec 5).models.name } catch { $tags = @() }
if (-not ($tags -match '^qwen2\.5:')) {  # outro Ollama (app instalado, modelos no C:) ocupou a porta: notas vão falhar
    Write-Host "AVISO: o Ollama na porta 11434 não tem o qwen2.5 (tem: $($tags -join ', ')). Feche esse Ollama (ícone na bandeja > Quit) e rode de novo." -ForegroundColor Yellow
}
Write-Host "dumpbox: banco em $env:DUMPBOX_HOME -> http://127.0.0.1:8000"
python -m uvicorn dumpbox.api:app --app-dir "$PSScriptRoot\backend" --host 127.0.0.1 --port 8000
