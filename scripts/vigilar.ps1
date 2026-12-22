<#
.SYNOPSIS
  Captura automática: vigila 00_Bandeja/_entrada/ y ejecuta convertir.ps1 cuando llega un archivo.
.DESCRIPTION
  Revisa la carpeta cada pocos segundos. Un archivo se procesa cuando terminó de copiarse: mismo tamaño y
  fecha en dos revisiones seguidas, y ningún programa lo tiene abierto.
  Lo que falla se queda en _entrada y no se reintenta hasta que el archivo cambie.
  Deja un resumen en _sistema/logs/captura.log. Solo puede haber una copia en marcha.
.EXAMPLE
  .\vigilar.ps1
  .\vigilar.ps1 -Boveda "D:\MiBoveda" -Segundos 5
#>
param(
    [string]$Boveda = $(if ($env:AGENTE_IA_BOVEDA) { $env:AGENTE_IA_BOVEDA } else { Join-Path $HOME 'Desktop\Memoria_Agente_IA' }),
    [string]$ModeloWhisper = 'base',
    [int]$Segundos = 15,
    # Número de revisiones antes de terminar. 0 = no termina (se usa para pruebas)
    [int]$Vueltas = 0
)

# PATH al día: ffmpeg puede haberse instalado después de iniciar sesión
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')

$carpetaEntrada = Join-Path $Boveda '00_Bandeja\_entrada'
$carpetaLogs    = Join-Path $Boveda '_sistema\logs'
$archivoLog     = Join-Path $carpetaLogs 'captura.log'
$archivoVistos  = Join-Path $carpetaLogs 'captura-intentados.txt'
$convertir      = Join-Path $PSScriptRoot 'convertir.ps1'
$utf8SinBOM     = New-Object System.Text.UTF8Encoding($false)

# Archivos a medio descargar o propios de otros programas
$ignorar = '^(\.syncthing\.|~syncthing~|~\$|\.)|\.(tmp|part|crdownload|download)$|^(desktop\.ini|thumbs\.db)$'

function Anotar([string]$texto) {
    [System.IO.File]::AppendAllText($archivoLog, "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $texto`n", $utf8SinBOM)
}

function Firma([System.IO.FileInfo]$archivo) {
    return "$($archivo.FullName)|$($archivo.Length)|$($archivo.LastWriteTimeUtc.Ticks)"
}

function Esta-Libre([string]$ruta) {
    try { [System.IO.File]::Open($ruta, 'Open', 'Read', 'None').Close(); return $true } catch { return $false }
}

if (-not (Test-Path $carpetaEntrada)) {
    Write-Host "❌ No existe la carpeta de entrada: $carpetaEntrada" -ForegroundColor Red
    exit 1
}
if (-not (Test-Path $carpetaLogs)) { New-Item -ItemType Directory -Path $carpetaLogs | Out-Null }

# Una sola copia por bóveda
$clave = 'AgenteIA_' + ($Boveda.ToLower() -replace '[^a-z0-9]', '_')
$candado = New-Object System.Threading.Mutex($false, $clave)
try { $libre = $candado.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $libre = $true }
if (-not $libre) { Write-Host 'La captura ya está en marcha.' -ForegroundColor Yellow; exit 0 }

$intentados = @{}
if (Test-Path $archivoVistos) { [System.IO.File]::ReadAllLines($archivoVistos) | ForEach-Object { $intentados[$_] = $true } }
$anteriores = @{}
$vuelta = 0
Anotar 'Captura iniciada'

try {
    while ($true) {
        try {
            $actuales = @{}
            $listos = @()
            foreach ($archivo in @(Get-ChildItem -LiteralPath $carpetaEntrada -File -Recurse -ErrorAction Stop)) {
                $relativa = $archivo.FullName.Substring($carpetaEntrada.Length)
                if ($archivo.Name -match $ignorar -or $relativa -match '\\\.st(folder|versions)\\') { continue }
                $firma = Firma $archivo
                $actuales[$firma] = $true
                if (-not $intentados.ContainsKey($firma) -and $anteriores.ContainsKey($firma) -and (Esta-Libre $archivo.FullName)) {
                    $listos += [pscustomobject]@{ Ruta = $archivo.FullName; Firma = $firma }
                }
            }
            $anteriores = $actuales

            if ($listos.Count -gt 0) {
                $salida = & $convertir -Boveda $Boveda -ModeloWhisper $ModeloWhisper -Solo @($listos.Ruta) *>&1
                foreach ($linea in $salida) { if ("$linea".Trim()) { Anotar "$linea" } }
                # Solo se recuerda lo que sigue en _entrada (error o repetido)
                foreach ($listo in $listos) { $intentados[$listo.Firma] = $true }
                $quedan = @($intentados.Keys | Where-Object { Test-Path -LiteralPath $_.Split('|')[0] })
                $intentados = @{}
                foreach ($firma in $quedan) { $intentados[$firma] = $true }
                [System.IO.File]::WriteAllLines($archivoVistos, [string[]]$quedan, $utf8SinBOM)
            }
        } catch {
            Anotar "Error de la captura: $($_.Exception.Message)"
        }
        $vuelta++
        if ($Vueltas -gt 0 -and $vuelta -ge $Vueltas) { break }
        Start-Sleep -Seconds $Segundos
    }
} finally {
    Anotar 'Captura detenida'
    $candado.ReleaseMutex()
}
