<#
.SYNOPSIS
  Procesa la entrada única de la bóveda (00_Bandeja/_entrada/) y deja todo en Markdown listo para archivar.
.DESCRIPTION
  Recorre _entrada/ y sus subcarpetas (una por proyecto) y respeta la subcarpeta en la salida:
    _entrada/<proyecto>/archivo.pdf  ->  00_Bandeja/<proyecto>/archivo.md
  - Audio  -> transcripción local con Whisper
  - .ipynb -> nbconvert
  - .md    -> se mueve tal cual (solo se le agrega YAML si no lo tiene)
  - Otros  -> markitdown (PDF, DOCX, PPTX, XLSX, HTML...)
  El original convertido va a 00_Bandeja/_procesados/<proyecto>/.
  Cada archivo deja una línea en 00_Bandeja/_registro.md: fecha | original | tipo | destino | estado.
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
$carpetaBandeja    = Join-Path $Boveda '00_Bandeja'
$carpetaEntrada    = Join-Path $carpetaBandeja '_entrada'
$carpetaProcesados = Join-Path $carpetaBandeja '_procesados'
$archivoRegistro   = Join-Path $carpetaBandeja '_registro.md'
$extensionesAudio  = @('.mp3', '.wav', '.ogg', '.m4a', '.flac', '.aac')
$versionPython     = '-3.13'   # versión de Python que tiene markitdown (lanzador py)
$minimoPorPagina   = 60        # un PDF con menos caracteres por página se toma como escaneado o manuscrito
# =================================================

$utf8SinBOM = New-Object System.Text.UTF8Encoding($false)

function Ruta-Relativa([string]$ruta) {
    return $ruta.Substring($Boveda.TrimEnd('\').Length + 1).Replace('\', '/')
}

function Escribir-Registro([string]$original, [string]$tipo, [string]$destino, [string]$estado) {
    if (-not (Test-Path $archivoRegistro)) {
        $cabecera = "# Registro de la Bandeja`n`n| fecha | archivo original | tipo | destino | estado |`n|---|---|---|---|---|`n"
        [System.IO.File]::WriteAllText($archivoRegistro, $cabecera, $utf8SinBOM)
    }
    $celdas = @((Get-Date -Format 'yyyy-MM-dd HH:mm'), $original, $tipo, $destino, $estado) | ForEach-Object { $_ -replace '\|', '\|' }
    [System.IO.File]::AppendAllText($archivoRegistro, ('| ' + ($celdas -join ' | ') + " |`n"), $utf8SinBOM)
}

function Agregar-Encabezado([string]$rutaMd, [string]$fuente, [string]$tipo) {
    $contenido = [System.IO.File]::ReadAllText($rutaMd)
    if ($contenido.TrimStart().StartsWith('---')) { return }   # ya trae YAML: no se toca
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

function Mover-Procesado([System.IO.FileInfo]$archivo, [string]$subcarpeta) {
    $dirDestino = if ($subcarpeta) { Join-Path $carpetaProcesados $subcarpeta } else { $carpetaProcesados }
    if (-not (Test-Path $dirDestino)) { New-Item -ItemType Directory -Path $dirDestino | Out-Null }
    $destino = Join-Path $dirDestino $archivo.Name
    if (Test-Path $destino) {
        $destino = Join-Path $dirDestino ("{0}_{1}{2}" -f $archivo.BaseName, (Get-Date -Format 'yyyyMMdd-HHmmss'), $archivo.Extension)
    }
    Move-Item -LiteralPath $archivo.FullName -Destination $destino
}

# Caracteres con texto real por página de un PDF (-1 si no se pudo medir)
function Medir-TextoPdf([string]$rutaPdf) {
    $codigoPython = @'
import sys, pypdfium2
pdf = pypdfium2.PdfDocument(sys.argv[1])
total = sum(len(''.join(pagina.get_textpage().get_text_range().split())) for pagina in pdf)
print(total // max(len(pdf), 1))
'@
    $medida = py $versionPython -c $codigoPython $rutaPdf 2>$null
    if ($LASTEXITCODE -ne 0) { return -1 }
    return [int]($medida | Select-Object -Last 1)
}

# --- Comprobaciones iniciales ---
if (-not (Test-Path $carpetaEntrada)) {
    Write-Host "❌ No existe la carpeta de entrada: $carpetaEntrada" -ForegroundColor Red
    Write-Host '   Revisa la ruta de la bóveda (parámetro -Boveda o variable AGENTE_IA_BOVEDA).' -ForegroundColor Red
    exit 1
}
if (-not (Test-Path $carpetaProcesados)) { New-Item -ItemType Directory -Path $carpetaProcesados | Out-Null }

$archivos = @(Get-ChildItem -LiteralPath $carpetaEntrada -File -Recurse)
if ($archivos.Count -eq 0) {
    Write-Host '📭 La bandeja de entrada está vacía.' -ForegroundColor Gray
    exit 0
}

# Si hay documentos, markitdown tiene que cargar. Si no, se detiene aquí sin tocar ni registrar nada.
$documentos = @($archivos | Where-Object { $_.Extension -notin (@('.md', '.ipynb') + $extensionesAudio) })
if ($documentos.Count -gt 0) {
    py $versionPython -c 'import markitdown' 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "❌ markitdown no carga en Python $versionPython (código $LASTEXITCODE). No se tocó ningún archivo." -ForegroundColor Red
        Write-Host '   Código -1073741819: actualiza Microsoft Visual C++ Redistributable x64.' -ForegroundColor Red
        exit 1
    }
}

$ok = 0; $saltados = 0; $errores = 0; $escaneados = 0

foreach ($archivo in $archivos) {
    # Subcarpeta del proyecto dentro de _entrada (vacía si el archivo está suelto)
    $subcarpeta   = $archivo.DirectoryName.Substring($carpetaEntrada.Length).Trim('\')
    $carpetaSalida = if ($subcarpeta) { Join-Path $carpetaBandeja $subcarpeta } else { $carpetaBandeja }
    if (-not (Test-Path $carpetaSalida)) { New-Item -ItemType Directory -Path $carpetaSalida | Out-Null }

    $nombreSalida = "$($archivo.BaseName).md"
    $rutaSalida   = Join-Path $carpetaSalida $nombreSalida
    $ext          = $archivo.Extension.ToLower().Trim()
    $original     = if ($subcarpeta) { "$($subcarpeta.Replace('\','/'))/$($archivo.Name)" } else { $archivo.Name }

    if (Test-Path $rutaSalida) {
        Write-Host "⏭️ Saltado (ya existe): $original" -ForegroundColor Yellow
        Escribir-Registro $original '-' (Ruta-Relativa $rutaSalida) 'pendiente (ya existía)'
        $saltados++
        continue
    }

    $exito = $false

    # 0. MARKDOWN: ya está listo, solo se mueve
    if ($ext -eq '.md') {
        $tipo = 'md'
        Write-Host "📝 Moviendo Markdown: $original..." -ForegroundColor Blue
        Move-Item -LiteralPath $archivo.FullName -Destination $rutaSalida
        Agregar-Encabezado $rutaSalida $archivo.Name $tipo
        Write-Host "✅ Listo para archivar: $nombreSalida" -ForegroundColor Green
        Escribir-Registro $original $tipo (Ruta-Relativa $rutaSalida) 'pendiente'
        $ok++
        continue

    # 1. ARCHIVOS DE AUDIO
    } elseif ($extensionesAudio -contains $ext) {
        $tipo = 'audio'
        Write-Host "🎙️ Transcribiendo audio local: $original..." -ForegroundColor Magenta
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
        Write-Host "📓 Convirtiendo Notebook Jupyter: $original..." -ForegroundColor DarkMagenta
        python -m nbconvert --to markdown $archivo.FullName --output-dir $carpetaSalida 2>$null
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path $rutaSalida)) {
            # Reintento sin las salidas de las celdas (a veces son las que rompen la conversión)
            python -m nbconvert --to markdown --ClearOutputPreprocessor.enabled=True $archivo.FullName --output-dir $carpetaSalida 2>$null
        }
        $exito = ($LASTEXITCODE -eq 0 -and (Test-Path $rutaSalida))

    # 3. OTROS DOCUMENTOS (PDF, DOCX, etc.)
    } else {
        $tipo = 'documento'
        if ($ext -eq '.pdf') {
            $porPagina = Medir-TextoPdf $archivo.FullName
            if ($porPagina -ge 0 -and $porPagina -lt $minimoPorPagina) {
                # Sin texto útil: no se genera .md y el original se queda en _entrada
                Write-Host "🖼️ Escaneado o manuscrito ($porPagina caracteres por página): $original" -ForegroundColor Yellow
                Escribir-Registro $original $tipo (Ruta-Relativa $archivo.FullName) 'escaneado'
                $escaneados++
                continue
            }
        }
        Write-Host "⏳ Convirtiendo documento: $original..." -ForegroundColor Cyan
        py $versionPython -m markitdown $archivo.FullName -o $rutaSalida 2>$null
        $exito = ($LASTEXITCODE -eq 0 -and (Test-Path $rutaSalida))
    }

    # Un .md vacío también cuenta como error (el original se queda en _entrada)
    if ($exito -and (Get-Item -LiteralPath $rutaSalida).Length -eq 0) { $exito = $false }

    if ($exito) {
        Agregar-Encabezado $rutaSalida $archivo.Name $tipo
        Mover-Procesado $archivo $subcarpeta
        Write-Host "✅ Convertido con éxito: $nombreSalida" -ForegroundColor Green
        Escribir-Registro $original $tipo (Ruta-Relativa $rutaSalida) 'pendiente'
        $ok++
    } else {
        Write-Host "❌ Error al convertir ($tipo): $original" -ForegroundColor Red
        if (Test-Path $rutaSalida) { Remove-Item $rutaSalida -Force }
        Escribir-Registro $original $tipo (Ruta-Relativa $archivo.FullName) 'error'
        $errores++
    }
}

Write-Host ''
Write-Host "Resumen: $ok listos, $saltados saltados, $escaneados escaneados, $errores con error. Registro: $archivoRegistro" -ForegroundColor White
