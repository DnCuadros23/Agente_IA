<#
.SYNOPSIS
  Convierte a Markdown lo que hay en la Bandeja de la bóveda y lo deja listo para clasificar.
.DESCRIPTION
  - Audio  -> transcripción local con Whisper
  - .ipynb -> nbconvert
  - Otros  -> markitdown (PDF, DOCX, PPTX, XLSX, HTML...)
  A cada .md le agrega un encabezado YAML (fuente, fecha, tipo), mueve el original a
  _entrada/procesados/ y registra todo en _sistema/logs/.
.EXAMPLE
  .\convertir.ps1
  .\convertir.ps1 -Boveda "D:\MiBoveda" -ModeloWhisper small
#>
param(
    # Ruta de la bóveda. Prioridad: parámetro > variable AGENTE_IA_BOVEDA > valor por defecto.
    [string]$Boveda = $(if ($env:AGENTE_IA_BOVEDA) { $env:AGENTE_IA_BOVEDA } else { Join-Path $HOME 'Desktop\Memoria_Agente_IA' }),
    # Modelo de Whisper: tiny | base | small | medium | large (más grande = mejor y más lento)
    [string]$ModeloWhisper = 'base'
)

# ================= CONFIGURACIÓN =================
$carpetaEntrada    = Join-Path $Boveda '00_Bandeja\_entrada'
$carpetaSalida     = Join-Path $Boveda '00_Bandeja'
$carpetaProcesados = Join-Path $carpetaEntrada 'procesados'
$carpetaLogs       = Join-Path $Boveda '_sistema\logs'
$archivoLog        = Join-Path $carpetaLogs ("convertir_{0}.log" -f (Get-Date -Format 'yyyy-MM'))
$extensionesAudio  = @('.mp3', '.wav', '.ogg', '.m4a', '.flac', '.aac')
# =================================================

$utf8SinBOM = New-Object System.Text.UTF8Encoding($false)

function Escribir-Log([string]$estado, [string]$archivo, [string]$detalle = '') {
    $linea = '{0} | {1,-8} | {2} | {3}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $estado, $archivo, $detalle
    Add-Content -Path $archivoLog -Value $linea -Encoding UTF8
}

function Agregar-Encabezado([string]$rutaMd, [string]$fuente, [string]$tipo) {
    $contenido = [System.IO.File]::ReadAllText($rutaMd)
    $yaml = @(
        '---'
        "fuente: `"$($fuente -replace '"', "'")`""
        "fecha: $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
        "tipo: $tipo"
        'estado: sin-clasificar'
        '---'
        ''
    ) -join "`n"
    [System.IO.File]::WriteAllText($rutaMd, $yaml + $contenido, $utf8SinBOM)
}

function Mover-Procesado([System.IO.FileInfo]$archivo) {
    $destino = Join-Path $carpetaProcesados $archivo.Name
    if (Test-Path $destino) {
        $destino = Join-Path $carpetaProcesados ("{0}_{1}{2}" -f $archivo.BaseName, (Get-Date -Format 'yyyyMMdd-HHmmss'), $archivo.Extension)
    }
    Move-Item -LiteralPath $archivo.FullName -Destination $destino
}

# --- Comprobaciones iniciales ---
if (-not (Test-Path $carpetaEntrada)) {
    Write-Host "❌ No existe la carpeta de entrada: $carpetaEntrada" -ForegroundColor Red
    Write-Host '   Revisa la ruta de la bóveda (parámetro -Boveda o variable AGENTE_IA_BOVEDA).' -ForegroundColor Red
    exit 1
}
foreach ($c in @($carpetaProcesados, $carpetaLogs)) {
    if (-not (Test-Path $c)) { New-Item -ItemType Directory -Path $c | Out-Null }
}

$archivos = @(Get-ChildItem -LiteralPath $carpetaEntrada -File | Where-Object { $_.Extension.ToLower() -ne '.md' })
if ($archivos.Count -eq 0) {
    Write-Host '📭 La bandeja de entrada está vacía.' -ForegroundColor Gray
    exit 0
}

$ok = 0; $saltados = 0; $errores = 0

foreach ($archivo in $archivos) {
    $nombreSalida = "$($archivo.BaseName).md"
    $rutaSalida   = Join-Path $carpetaSalida $nombreSalida
    $ext          = $archivo.Extension.ToLower().Trim()

    if (Test-Path $rutaSalida) {
        Write-Host "⏭️ Saltado (ya existe): $($archivo.Name)" -ForegroundColor Yellow
        Escribir-Log 'SALTADO' $archivo.Name "ya existe $nombreSalida"
        $saltados++
        continue
    }

    $exito = $false

    # 1. ARCHIVOS DE AUDIO
    if ($extensionesAudio -contains $ext) {
        $tipo = 'audio'
        Write-Host "🎙️ Transcribiendo audio local: $($archivo.Name)..." -ForegroundColor Magenta
        # Las rutas van como argumentos (sys.argv), no dentro del código: así no fallan con comillas o tildes.
        $codigoPython = @'
import sys, whisper
entrada, salida, nombre, modelo = sys.argv[1:5]
try:
    result = whisper.load_model(modelo).transcribe(entrada)
    with open(salida, 'w', encoding='utf-8') as f:
        f.write('# Transcripción de ' + nombre + '\n\n' + result['text'].strip() + '\n')
    sys.exit(0)
except Exception as e:
    print(e)
    sys.exit(1)
'@
        python -c $codigoPython $archivo.FullName $rutaSalida $archivo.Name $ModeloWhisper 2>$null
        $exito = ($LASTEXITCODE -eq 0 -and (Test-Path $rutaSalida))

    # 2. NOTEBOOKS DE JUPYTER (.ipynb)
    } elseif ($ext -eq '.ipynb') {
        $tipo = 'notebook'
        Write-Host "📓 Convirtiendo Notebook Jupyter: $($archivo.Name)..." -ForegroundColor DarkMagenta
        python -m nbconvert --to markdown $archivo.FullName --output-dir $carpetaSalida 2>$null
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path $rutaSalida)) {
            # Reintento sin las salidas de las celdas (a veces son las que rompen la conversión)
            python -m nbconvert --to markdown --ClearOutputPreprocessor.enabled=True $archivo.FullName --output-dir $carpetaSalida 2>$null
        }
        $exito = ($LASTEXITCODE -eq 0 -and (Test-Path $rutaSalida))

    # 3. OTROS DOCUMENTOS (PDF, DOCX, etc.)
    } else {
        $tipo = 'documento'
        Write-Host "⏳ Convirtiendo documento: $($archivo.Name) ($($archivo.Extension))..." -ForegroundColor Cyan
        markitdown $archivo.FullName -o $rutaSalida 2>$null
        $exito = ($LASTEXITCODE -eq 0 -and (Test-Path $rutaSalida))
    }

    # Un .md vacío también cuenta como error (el original se queda en _entrada)
    if ($exito -and (Get-Item -LiteralPath $rutaSalida).Length -eq 0) { $exito = $false }

    if ($exito) {
        Agregar-Encabezado $rutaSalida $archivo.Name $tipo
        Mover-Procesado $archivo
        Write-Host "✅ Convertido con éxito: $nombreSalida" -ForegroundColor Green
        Escribir-Log 'OK' $archivo.Name "$tipo -> $nombreSalida"
        $ok++
    } else {
        Write-Host "❌ Error al convertir ($tipo): $($archivo.Name)" -ForegroundColor Red
        if (Test-Path $rutaSalida) { Remove-Item $rutaSalida -Force }
        Escribir-Log 'ERROR' $archivo.Name $tipo
        $errores++
    }
}

Write-Host ''
Write-Host "Resumen: $ok convertidos, $saltados saltados, $errores con error. Log: $archivoLog" -ForegroundColor White
