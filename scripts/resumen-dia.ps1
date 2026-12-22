<#
.SYNOPSIS
  Prepara el resumen del día con Google Calendar, los pendientes y el diario, y lo muestra como aviso de Windows.
.DESCRIPTION
  Dice qué toca ahora, qué sigue, qué tocaba antes y en qué trabajaste de verdad. Antes pone al día el diario (diario.ps1).
  Guarda el resultado en _sistema/hoy.md (solo en tu PC). Si el resumen de hoy ya existe, no vuelve a llamar a Claude.
  Claude solo puede leer eventos: no escribe archivos ni cambia el calendario.
  El detalle queda en _sistema/logs/resumen-dia.log.
.EXAMPLE
  .\resumen-dia.ps1            # una vez al día
  .\resumen-dia.ps1 -Forzar    # lo vuelve a preparar
#>
param(
    [string]$Boveda = $(if ($env:AGENTE_IA_BOVEDA) { $env:AGENTE_IA_BOVEDA } else { Join-Path $HOME 'Desktop\Memoria_Agente_IA' }),
    [string]$Modelo = 'haiku',
    [string]$Claude = (Join-Path $HOME '.local\bin\claude.exe'),
    [int]$Espera = 30,      # segundos antes del segundo intento
    [datetime]$Fecha = (Get-Date),   # otro día, para probar
    [switch]$Forzar,
    [switch]$SinAviso
)

$carpetaLogs = Join-Path $Boveda '_sistema\logs'
$archivoLog  = Join-Path $carpetaLogs 'resumen-dia.log'
$salida      = Join-Path $Boveda '_sistema\hoy.md'
$utf8        = New-Object System.Text.UTF8Encoding($false)
$hoy         = $Fecha.ToString('yyyy-MM-dd')
$cultura     = [System.Globalization.CultureInfo]::GetCultureInfo('es-PE')
$fechaLarga  = $Fecha.ToString("dddd d 'de' MMMM", $cultura)
if (-not (Test-Path $carpetaLogs)) { New-Item -ItemType Directory -Path $carpetaLogs | Out-Null }

function Anotar([string]$texto) {
    [System.IO.File]::AppendAllText($archivoLog, "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $texto`n", $utf8)
    Write-Host $texto
}

. (Join-Path $PSScriptRoot 'aviso.ps1')
function Avisar([string]$titulo, [string[]]$bloques) {
    if ($SinAviso) { return }
    try { Show-Aviso $titulo $bloques $salida } catch { Anotar "ERROR al mostrar el aviso: $($_.Exception.Message)" }
}

if (-not $Forzar -and (Test-Path $salida) -and ([System.IO.File]::ReadAllText($salida) -match "(?m)^fecha: $hoy\s*$")) {
    Anotar 'El resumen de hoy ya existe: no se llamó a Claude.'
    exit 0
}
if (-not (Test-Path $Claude)) { $Claude = (Get-Command claude -ErrorAction SilentlyContinue).Source }
if (-not $Claude) { Anotar 'ERROR: Claude Code de terminal no está instalado.'; exit 1 }

# Tildes correctas al enviar el encargo y al leer la respuesta
$OutputEncoding = $utf8
[Console]::OutputEncoding = $utf8
# Espera a que cargue la conexión de Calendar antes de empezar
$env:MCP_CONNECTION_NONBLOCKING = 'false'
# Las reglas y los pendientes van en el encargo: Claude solo tiene que leer el calendario
$reglas     = Join-Path $Boveda '_sistema\agenda.md'
$pendientes = Join-Path $Boveda '_sistema\pendientes.md'
if (-not (Test-Path $reglas)) { Anotar "ERROR: falta $reglas (copia templates/agenda.md)."; exit 1 }
$abiertos = @()
if (Test-Path $pendientes) {
    $abiertos = @([System.IO.File]::ReadAllLines($pendientes) | Where-Object { $_ -match '^\s*- \[ \]' -and $_ -match '\d' -and $_ -notmatch 'en pausa' })
}
$encargo = [System.IO.File]::ReadAllText((Join-Path $PSScriptRoot 'resumen_dia_prompt.md'))
& (Join-Path $PSScriptRoot 'diario.ps1') -Boveda $Boveda -SinAviso
$diario = foreach ($d in $Fecha.AddDays(-1), $Fecha) {
    $archivo = Join-Path $Boveda "_sistema\diario\$($d.ToString('yyyy-MM-dd')).md"
    if (Test-Path $archivo) { [System.IO.File]::ReadAllText($archivo) } else { "Sin diario del $($d.ToString('yyyy-MM-dd'))." }
}
$encargo = $encargo.Replace('{{HOY}}', "$fechaLarga de $($Fecha.Year) ($hoy)").Replace('{{HORA}}', $Fecha.ToString('HH:mm')).Replace('{{DIARIO}}', ($diario -join "`n`n"))
$encargo = $encargo.Replace('{{REGLAS}}', [System.IO.File]::ReadAllText($reglas)).Replace('{{PENDIENTES}}', ($abiertos -join "`n"))

$texto = ''
foreach ($intento in 1..2) {
    Push-Location $Boveda
    try {
        $respuesta = $encargo | & $Claude -p --output-format json --model $Modelo --max-turns 25 --no-session-persistence `
            --tools 'ToolSearch' --permission-prompts none `
            --allowedTools 'mcp__claude_ai_Google_Calendar__list_events' 'mcp__claude_ai_Google_Calendar__list_calendars'
    } finally { Pop-Location }
    try {
        $datos = ($respuesta -join "`n") | ConvertFrom-Json
        $uso = $datos.usage
        Anotar "Intento ${intento}: $($datos.num_turns) turnos, $([int]($datos.duration_ms / 1000)) s, entrada $($uso.input_tokens) + caché nueva $($uso.cache_creation_input_tokens) + caché leída $($uso.cache_read_input_tokens), salida $($uso.output_tokens) tokens, equivalente API USD $($datos.total_cost_usd)"
        if (-not $datos.is_error) { $texto = [string]$datos.result }
    } catch { Anotar "Intento ${intento}: respuesta no válida: $($respuesta -join ' ')" }
    # Une las líneas partidas y quita negritas o viñetas
    $lineas = @()
    foreach ($l in ($texto -split "`r?`n")) {
        $l = $l.Replace('**', '').Trim() -replace '^[-*]\s+', ''
        if ($l -match '^(Toca|Después|Tocaba|Hiciste|Importante|Ojo)\s*:') { $lineas += $l }
        elseif ($l -and $lineas.Count) { $lineas[-1] += " $l" }
        # A veces la primera línea llega sin su etiqueta
        elseif ($l -and $l -ne 'SIN_CALENDARIO' -and $texto -match '(?m)^\W*Hiciste' -and $texto -notmatch '(?m)^\W*Toca\s*:') { $lineas += "Toca: $l" }
    }
    $faltan = @('Toca', 'Tocaba', 'Hiciste' | Where-Object { $n = $_; -not ($lineas -match "^$n\s*:") })
    if ($faltan.Count -eq 0) { break }
    Anotar "Intento ${intento}: faltó $($faltan -join ', '). Respuesta: $texto"
    # En el segundo intento vale lo que haya, si dice al menos qué toca
    if ($intento -eq 2 -and $faltan -notcontains 'Toca') { break }
    $lineas = @()
    if ($intento -eq 1) { Start-Sleep -Seconds $Espera }
}

if ($lineas.Count -eq 0) {
    Anotar "ERROR: no hubo resumen. Última respuesta: $texto"
    Avisar 'No pude preparar tu resumen de hoy' @('Google Calendar o Claude no respondieron. Escribe /hoy en Claude Code para intentarlo otra vez.')
    exit 1
}

$nota = @"
---
nombre: Resumen de hoy
tipo: sistema
fecha: $hoy
hora: "$(Get-Date -Format 'HH:mm')"
---

# $($fechaLarga.Substring(0, 1).ToUpper() + $fechaLarga.Substring(1))

$(($lineas | ForEach-Object { "- $_" }) -join "`n")

> Lo escribe ``resumen-dia.ps1`` cada mañana y reemplaza el del día anterior.
"@
[System.IO.File]::WriteAllText($salida, $nota.Replace("`r`n", "`n") + "`n", $utf8)
# Primero lo que viene; abajo, lo que ya pasó. Las líneas de Importante y Ojo suben al primer bloque
$arriba = @($lineas | Where-Object { $_ -match '^(Importante|Ojo):' }) + @($lineas | Where-Object { $_ -match '^(Toca|Después):' })
$abajo  = @($lineas | Where-Object { $_ -match '^(Tocaba|Hiciste):' })
Avisar ($fechaLarga.Substring(0, 1).ToUpper() + $fechaLarga.Substring(1)) @(($arriba -join "`n"), ($abajo -join "`n"))
Anotar "Listo: $($lineas -join ' | ')"
exit 0
