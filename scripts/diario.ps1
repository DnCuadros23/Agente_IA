<#
.SYNOPSIS
  Escribe el diario de lo que hiciste con Claude Code en _sistema/diario/AAAA-MM-DD.md.
.DESCRIPTION
  Usa solo las sesiones abiertas en la carpeta de la bóveda, sin las automáticas. Revisa hoy y los días anteriores que indiques.
  Si un día no tuvo sesiones o no cambió desde el último diario, no llama a Claude.
  Claude no usa herramientas: solo recibe el texto y devuelve el resumen. Lo que escribas en "Mis notas" se conserva.
  El detalle queda en _sistema/logs/diario.log.
.EXAMPLE
  .\diario.ps1             # hoy y ayer
  .\diario.ps1 -Dias 7     # la última semana
#>
param(
    [string]$Boveda = $(if ($env:AGENTE_IA_BOVEDA) { $env:AGENTE_IA_BOVEDA } else { Join-Path $HOME 'Desktop\Memoria_Agente_IA' }),
    [string]$Sesiones,      # por defecto, las de la carpeta de la bóveda
    [int]$Dias = 2,
    [string]$Modelo = 'sonnet',  # haiku se contradecía cuando hubo muchos chats en el día
    [string]$VersionPython = '3.13',
    [string]$Claude = (Join-Path $HOME '.local\bin\claude.exe'),
    [switch]$SinAviso
)

$Boveda = $Boveda.TrimEnd('\')
if (-not $Sesiones) { $Sesiones = Join-Path $HOME ('.claude\projects\' + ($Boveda -replace '[^A-Za-z0-9]', '-')) }
$carpeta     = Join-Path $Boveda '_sistema\diario'
$carpetaLogs = Join-Path $Boveda '_sistema\logs'
$utf8        = New-Object System.Text.UTF8Encoding($false)
$cultura     = [System.Globalization.CultureInfo]::GetCultureInfo('es-PE')
foreach ($c in $carpeta, $carpetaLogs) { if (-not (Test-Path $c)) { New-Item -ItemType Directory -Path $c | Out-Null } }
. (Join-Path $PSScriptRoot 'aviso.ps1')

function Anotar([string]$texto) {
    [System.IO.File]::AppendAllText((Join-Path $carpetaLogs 'diario.log'), "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $texto`n", $utf8)
    Write-Host $texto
}

# Entradas de la bitácora de ese día (la más nueva va arriba), hasta 60 000 caracteres
function Get-Bitacora([string]$dia) {
    $archivo = Join-Path $Boveda '_sistema\bitacora.md'
    if (-not (Test-Path $archivo)) { return '' }
    $entradas = [System.IO.File]::ReadAllText($archivo) -split '(?m)^(?=## )' | Where-Object { $_ -match "^## $dia" }
    $todo = $entradas -join ''
    if ($todo.Length -gt 60000) { $todo = $todo.Substring(0, 60000) + ' […]' }
    return $todo
}

if (-not (Test-Path $Sesiones)) { Anotar "ERROR: no encuentro las sesiones en $Sesiones"; exit 1 }
if (-not (Test-Path $Claude)) { $Claude = (Get-Command claude -ErrorAction SilentlyContinue).Source }
if (-not $Claude) { Anotar 'ERROR: Claude Code de terminal no está instalado.'; exit 1 }

# Si el diario y el resumen arrancan a la vez, uno espera al otro para no pagar dos veces
$turno = New-Object System.Threading.Mutex($false, 'AgenteIA-Diario')
try { [void]$turno.WaitOne([TimeSpan]::FromMinutes(5)) } catch [System.Threading.AbandonedMutexException] { }

$OutputEncoding = $utf8
[Console]::OutputEncoding = $utf8
$plantilla = [System.IO.File]::ReadAllText((Join-Path $PSScriptRoot 'diario_prompt.md'))
$archivoPendientes = Join-Path $Boveda '_sistema\pendientes.md'
$pendientes = if (Test-Path $archivoPendientes) { [System.IO.File]::ReadAllText($archivoPendientes) } else { '' }
$fallos = 0
try {
    foreach ($atras in ($Dias - 1)..0) {
        $fecha  = (Get-Date).Date.AddDays(-$atras)
        $dia    = $fecha.ToString('yyyy-MM-dd')
        $nota   = Join-Path $carpeta "$dia.md"
        $texto  = Join-Path ([System.IO.Path]::GetTempPath()) "diario-$PID-$dia.txt"
        $ultimo = & py "-$VersionPython" -X utf8 (Join-Path $PSScriptRoot 'diario_extraer.py') $Sesiones $dia $texto
        if ($LASTEXITCODE -ne 0) { Anotar "ERROR ${dia}: no se pudieron leer las sesiones."; $fallos++; continue }
        if (-not $ultimo) { Anotar "${dia}: sin sesiones."; continue }
        $previo = if (Test-Path $nota) { [System.IO.File]::ReadAllText($nota) } else { '' }
        if ($previo -match "(?m)^hasta: `"?$([regex]::Escape($ultimo))`"?\s*$") { Remove-Item $texto; Anotar "${dia}: sin cambios."; continue }

        $larga   = $fecha.ToString("dddd d 'de' MMMM", $cultura)
        $encargo = $plantilla.Replace('{{HOY}}', "$larga de $($fecha.Year)").Replace('{{BITACORA}}', (Get-Bitacora $dia)).Replace('{{PENDIENTES}}', $pendientes).Replace('{{CONVERSACION}}', [System.IO.File]::ReadAllText($texto))
        Remove-Item $texto
        $i = -1
        foreach ($intento in 1..2) {
            # Desde la carpeta temporal: sin CLAUDE.md de la bóveda, sin herramientas y sin conexiones
            Push-Location ([System.IO.Path]::GetTempPath())
            try {
                $respuesta = $encargo | & $Claude -p --output-format json --model $Modelo --no-session-persistence --tools '' --strict-mcp-config --permission-prompts none
            } finally { Pop-Location }
            $cuerpo = $respuesta -join ' '
            try {
                $datos = ($respuesta -join "`n") | ConvertFrom-Json
                Anotar "${dia}: $([int]($datos.duration_ms / 1000)) s, texto enviado $($encargo.Length) caracteres, entrada $($datos.usage.input_tokens) + caché nueva $($datos.usage.cache_creation_input_tokens) + caché leída $($datos.usage.cache_read_input_tokens), salida $($datos.usage.output_tokens) tokens, equivalente API USD $($datos.total_cost_usd)"
                $cuerpo = ([string]$datos.result).Trim()
                if (-not $datos.is_error) { $i = $cuerpo.IndexOf('## En una línea') }
            } catch { }
            if ($i -ge 0) { break }
            Anotar "ERROR ${dia}, intento ${intento}: respuesta no válida: $($cuerpo.Substring(0, [Math]::Min(300, $cuerpo.Length)))"
        }
        if ($i -lt 0) { $fallos++; continue }
        $cuerpo = $cuerpo.Substring($i)

        # Conserva lo que el usuario haya escrito a mano
        $mias = "`n"
        $j = $previo.IndexOf('## Mis notas')
        if ($j -ge 0) { $mias = $previo.Substring($j + '## Mis notas'.Length) }
        $titulo = $larga.Substring(0, 1).ToUpper() + $larga.Substring(1)
        $final = "---`nnombre: `"Diario del $dia`"`ntipo: diario`nfecha: $dia`nhasta: `"$ultimo`"`nrelacionados: [`"[[bitacora|Bitácora]]`"]`n---`n`n# $titulo`n`n" +
                 "> Lo escribe ``diario.ps1`` con lo conversado en Claude Code. Lo que hiciste fuera de ahí no aparece.`n`n" +
                 $cuerpo.Replace("`r`n", "`n") + "`n`n## Mis notas" + $mias
        [System.IO.File]::WriteAllText($nota, $final, $utf8)
        Anotar "${dia}: diario guardado."

        if (-not $SinAviso) {
            $secciones = $cuerpo -split '(?m)^## '
            $linea  = (($secciones | Where-Object { $_ -like 'En una línea*' }) -split "`n" | Select-Object -Skip 1 | Where-Object { $_.Trim() }) -join ' '
            $abierto = (($secciones | Where-Object { $_ -like 'Quedó abierto*' }) -split "`n" | Where-Object { $_ -match '^\s*-' } | Select-Object -First 2) -join "`n"
            if ($abierto) { $abierto = "Quedó abierto:`n" + $abierto.Replace('**', '') }
            try { Show-Aviso "Tu día: $larga" @($linea.Replace('**', ''), $abierto) $nota } catch { Anotar "ERROR al mostrar el aviso: $($_.Exception.Message)" }
        }
    }
} finally { $turno.ReleaseMutex() }
if ($fallos) { exit 1 }
exit 0
