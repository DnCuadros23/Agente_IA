<#
.SYNOPSIS
  Ejecuta Claude Code sin ventana para leer lo "por leer" y archivar lo pendiente de la Bandeja.
.DESCRIPTION
  Si no hay nada pendiente termina sin llamar a Claude, así que no gasta tokens.
  Claude solo puede leer, buscar y escribir notas dentro de la bóveda: no ejecuta comandos ni usa internet.
  Las dudas quedan en _sistema/preguntas.md y el resultado en _sistema/logs/archivar.log.
.EXAMPLE
  .\archivar.ps1
#>
param(
    [string]$Boveda = $(if ($env:AGENTE_IA_BOVEDA) { $env:AGENTE_IA_BOVEDA } else { Join-Path $HOME 'Desktop\Memoria_Agente_IA' }),
    [string]$Modelo = 'sonnet',
    [int]$MaxTurnos = 120
)

$registro    = Join-Path $Boveda '00_Bandeja\_registro.md'
$carpetaLogs = Join-Path $Boveda '_sistema\logs'
$archivoLog  = Join-Path $carpetaLogs 'archivar.log'
$utf8        = New-Object System.Text.UTF8Encoding($false)
if (-not (Test-Path $carpetaLogs)) { New-Item -ItemType Directory -Path $carpetaLogs | Out-Null }

function Anotar([string]$texto) {
    [System.IO.File]::AppendAllText($archivoLog, "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $texto`n", $utf8)
    Write-Host $texto
}

$pendientes = @()
if (Test-Path $registro) {
    $pendientes = @([System.IO.File]::ReadAllLines($registro) | Where-Object { $_ -match '^\|.*\|\s*(pendiente|por leer)[^|]*\|\s*$' })
}
if ($pendientes.Count -eq 0) { Anotar 'Nada pendiente: no se llamó a Claude.'; exit 0 }

$claude = Join-Path $HOME '.local\bin\claude.exe'
if (-not (Test-Path $claude)) { $claude = (Get-Command claude -ErrorAction SilentlyContinue).Source }
if (-not $claude) { Anotar 'ERROR: Claude Code de terminal no está instalado.'; exit 1 }

# Tildes correctas al enviar el encargo y al leer la respuesta
$OutputEncoding = $utf8
[Console]::OutputEncoding = $utf8
$encargo = [System.IO.File]::ReadAllText((Join-Path $PSScriptRoot 'archivar_prompt.md'))

Anotar "Inicio: $($pendientes.Count) por procesar, modelo $Modelo"
Push-Location $Boveda
try {
    $respuesta = $encargo | & $claude -p --output-format json --model $Modelo --max-turns $MaxTurnos `
        --tools 'Read,Glob,Grep,Edit,Write' --strict-mcp-config --permission-mode acceptEdits --permission-prompts none `
        --disallowedTools 'Edit(/CLAUDE.md)' 'Edit(/.claude/**)' 'Edit(/.obsidian/**)'
    $codigo = $LASTEXITCODE
} finally { Pop-Location }
try {
    $datos = ($respuesta -join "`n") | ConvertFrom-Json
    $uso = $datos.usage
    Anotar "Uso: $($datos.num_turns) turnos, $([int]($datos.duration_ms / 1000)) s | entrada $($uso.input_tokens), caché nueva $($uso.cache_creation_input_tokens), caché leída $($uso.cache_read_input_tokens), salida $($uso.output_tokens) | equivalente API USD $($datos.total_cost_usd)"
    $texto = $datos.result
} catch { $texto = $respuesta -join ' ' }
Anotar "Fin (código $codigo): $texto"
exit $codigo
