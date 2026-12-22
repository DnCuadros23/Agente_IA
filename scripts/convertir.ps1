<#
.SYNOPSIS
  Procesa la entrada única de la bóveda (00_Bandeja/_entrada/) y deja todo en Markdown listo para archivar.
.DESCRIPTION
  Recorre _entrada/ y sus subcarpetas (una por proyecto) y respeta la subcarpeta en la salida:
    _entrada/<proyecto>/archivo.pdf  ->  00_Bandeja/_por_archivar/<proyecto>/archivo.md
  - Audio  -> transcripción local con Whisper, en español (en inglés si está en una carpeta "ingles...")
  - .ipynb -> nbconvert
  - .md    -> se mueve tal cual (solo se le agrega YAML si no lo tiene)
  - .pdf   -> pdf_a_md.py: texto limpio en local; fórmulas, figuras y escaneos quedan como imagen "por leer"
  - Fotos  -> quedan "por leer"
  - Código y .txt -> se copian completos, sin cambios
  - Otros  -> markitdown (DOCX, PPTX, XLSX, HTML...)
  Las imágenes por leer van a 00_Bandeja/_por_leer/<proyecto>/<archivo>/ y las lee el agente.
  El original convertido va a 00_Bandeja/_procesados/<proyecto>/.
  Cada archivo deja una línea en 00_Bandeja/_registro.md: fecha | original | tipo | destino | estado.
  Los que fallan se avisan también en _sistema/preguntas.md, que el agente lee al iniciar cada chat.
.EXAMPLE
  .\convertir.ps1
  .\convertir.ps1 -Boveda "D:\MiBoveda" -ModeloWhisper small
#>
param(
    # Ruta de la bóveda. Prioridad: parámetro > variable AGENTE_IA_BOVEDA > valor por defecto.
    [string]$Boveda = $(if ($env:AGENTE_IA_BOVEDA) { $env:AGENTE_IA_BOVEDA } else { Join-Path $HOME 'Desktop\Memoria_Agente_IA' }),
    # Modelo de Whisper: tiny | base | small | medium | large (más grande = mejor y más lento)
    [string]$ModeloWhisper = 'base',
    # Idioma de los audios. Fijo, porque Whisper se equivoca al adivinarlo en audios cortos o con ruido
    [string]$Idioma = 'es',
    # Rutas completas a procesar. Vacío = todo lo que haya en _entrada (lo usa vigilar.ps1)
    [string[]]$Solo = @()
)

# ================= CONFIGURACIÓN =================
$carpetaBandeja    = Join-Path $Boveda '00_Bandeja'
$carpetaEntrada    = Join-Path $carpetaBandeja '_entrada'
$carpetaProcesados = Join-Path $carpetaBandeja '_procesados'
$carpetaEspera     = Join-Path $carpetaBandeja '_por_archivar'
$archivoRegistro   = Join-Path $carpetaBandeja '_registro.md'
$extensionesAudio  = @('.mp3', '.wav', '.ogg', '.m4a', '.flac', '.aac')
$carpetaPorLeer    = Join-Path $carpetaBandeja '_por_leer'
$extensionesFoto   = @('.png', '.jpg', '.jpeg', '.webp')
$lenguajes         = @{ '.py' = 'python'; '.cpp' = 'cpp'; '.h' = 'cpp'; '.hpp' = 'cpp'; '.c' = 'c'; '.java' = 'java'; '.r' = 'r'; '.sql' = 'sql'
                        '.js' = 'javascript'; '.ts' = 'typescript'; '.sh' = 'bash'; '.ps1' = 'powershell'; '.json' = 'json' }
$archivoPreguntas  = Join-Path $Boveda '_sistema\preguntas.md'
$versionPython     = '-3.13'   # versión de Python que tiene markitdown, whisper y nbconvert (lanzador py)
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

# Aviso de un archivo que falló. No se repite si ese archivo ya tiene un aviso abierto
function Avisar-Error([string]$original, [string]$tipo) {
    $dir = Split-Path $archivoPreguntas
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    $texto = if (Test-Path $archivoPreguntas) { [System.IO.File]::ReadAllText($archivoPreguntas) } else { "# Preguntas para el próximo chat`n" }
    $marca = "No se pudo convertir ``$original``"
    if ($texto.Contains($marca)) { return }
    $causa = if ($tipo -eq 'audio') { 'no se entendió ninguna voz o el audio está dañado' } else { 'el archivo está dañado, vacío, protegido o es de un tipo que no se puede leer' }
    $aviso = "`n## $(Get-Date -Format 'yyyy-MM-dd HH:mm') · $marca`n- Causa probable: $causa.`n- Sigue en ``00_Bandeja/_entrada/$original``.`n- ¿Qué hago? a) Lo vuelves a enviar o grabar (recomendado) · b) Lo reviso contigo · c) Lo descarto`n"
    [System.IO.File]::WriteAllText($archivoPreguntas, $texto.TrimEnd() + "`n" + $aviso, $utf8SinBOM)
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

# --- Comprobaciones iniciales ---
if (-not (Test-Path $carpetaEntrada)) {
    Write-Host "❌ No existe la carpeta de entrada: $carpetaEntrada" -ForegroundColor Red
    Write-Host '   Revisa la ruta de la bóveda (parámetro -Boveda o variable AGENTE_IA_BOVEDA).' -ForegroundColor Red
    exit 1
}
if (-not (Test-Path $carpetaProcesados)) { New-Item -ItemType Directory -Path $carpetaProcesados | Out-Null }

$archivos = @(Get-ChildItem -LiteralPath $carpetaEntrada -File -Recurse)
if ($Solo.Count -gt 0) { $archivos = @($archivos | Where-Object { $Solo -contains $_.FullName }) }
if ($archivos.Count -eq 0) {
    Write-Host '📭 La bandeja de entrada está vacía.' -ForegroundColor Gray
    exit 0
}

# Si hay documentos, markitdown tiene que cargar. Si no, se detiene aquí sin tocar ni registrar nada.
$documentos = @($archivos | Where-Object { $_.Extension -notin (@('.md', '.ipynb', '.pdf', '.txt') + $extensionesAudio + $extensionesFoto + @($lenguajes.Keys)) })
if ($documentos.Count -gt 0) {
    py $versionPython -c 'import markitdown' 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "❌ markitdown no carga en Python $versionPython (código $LASTEXITCODE). No se tocó ningún archivo." -ForegroundColor Red
        Write-Host '   Código -1073741819: actualiza Microsoft Visual C++ Redistributable x64.' -ForegroundColor Red
        exit 1
    }
}

$ok = 0; $saltados = 0; $errores = 0; $porLeer = 0

foreach ($archivo in $archivos) {
    # Subcarpeta del proyecto dentro de _entrada (vacía si el archivo está suelto)
    $subcarpeta   = $archivo.DirectoryName.Substring($carpetaEntrada.Length).Trim('\')
    $carpetaSalida = if ($subcarpeta) { Join-Path $carpetaEspera $subcarpeta } else { $carpetaEspera }
    if (-not (Test-Path $carpetaSalida)) { New-Item -ItemType Directory -Path $carpetaSalida | Out-Null }

    $ext          = $archivo.Extension.ToLower().Trim()
    # El código conserva su extensión en el nombre: así main.py y main.cpp no chocan
    $nombreSalida = if ($lenguajes.ContainsKey($ext)) { "$($archivo.Name).md" } else { "$($archivo.BaseName).md" }
    $rutaSalida   = Join-Path $carpetaSalida $nombreSalida
    $estado       = 'pendiente'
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
        # Carpetas de inglés (ingles, ingles-b2, grabaciones/ingles...): se transcriben en inglés
        $idiomaAudio = if ($subcarpeta -match '(^|\\)ingl[eé]s') { 'en' } else { $Idioma }
        # Las rutas van como argumentos (sys.argv), no dentro del código: así no fallan con comillas o tildes.
        $codigoPython = @'
import sys, whisper
entrada, salida, nombre, modelo, idioma = sys.argv[1:6]
try:
    result = whisper.load_model(modelo).transcribe(entrada, language=idioma)
    if not result['text'].strip():
        sys.exit('Sin voz: la transcripción salió vacía')
    with open(salida, 'w', encoding='utf-8') as f:
        f.write('# Transcripción de ' + nombre + '\n\n' + result['text'].strip() + '\n')
    sys.exit(0)
except Exception as e:
    print(e)
    sys.exit(1)
'@
        py $versionPython -c $codigoPython $archivo.FullName $rutaSalida $archivo.Name $ModeloWhisper $idiomaAudio 2>$null
        $exito = ($LASTEXITCODE -eq 0 -and (Test-Path $rutaSalida))

    # 2. NOTEBOOKS DE JUPYTER (.ipynb)
    } elseif ($ext -eq '.ipynb') {
        $tipo = 'notebook'
        Write-Host "📓 Convirtiendo Notebook Jupyter: $original..." -ForegroundColor DarkMagenta
        py $versionPython -m nbconvert --to markdown $archivo.FullName --output-dir $carpetaSalida 2>$null
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path $rutaSalida)) {
            # Reintento sin las salidas de las celdas (a veces son las que rompen la conversión)
            py $versionPython -m nbconvert --to markdown --ClearOutputPreprocessor.enabled=True $archivo.FullName --output-dir $carpetaSalida 2>$null
        }
        $exito = ($LASTEXITCODE -eq 0 -and (Test-Path $rutaSalida))

    # 3. PDF: página por página
    } elseif ($ext -eq '.pdf') {
        $tipo = 'documento'
        Write-Host "📄 Leyendo PDF por páginas: $original..." -ForegroundColor Cyan
        $dirImagenes = Join-Path (Join-Path $carpetaPorLeer $subcarpeta) $archivo.BaseName
        $conteo = py $versionPython (Join-Path $PSScriptRoot 'pdf_a_md.py') $archivo.FullName $rutaSalida $dirImagenes (Ruta-Relativa $dirImagenes) 2>$null
        $exito = ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $rutaSalida))
        if ($exito) {
            $total, $limpias, $leer, $omitidas = "$($conteo | Select-Object -Last 1)".Split(';')
            Write-Host "   $total páginas: $limpias con texto, $leer por leer, $omitidas repetidas"
            if ([int]$leer -gt 0) { $estado = "por leer ($leer pág.)"; $porLeer++ }
        }

    # 4. FOTOS: las lee el agente
    } elseif ($extensionesFoto -contains $ext) {
        $tipo = 'foto'
        Write-Host "🖼️ Foto por leer: $original" -ForegroundColor Cyan
        $dirImagenes = Join-Path $carpetaPorLeer $subcarpeta
        if (-not (Test-Path $dirImagenes)) { New-Item -ItemType Directory -Path $dirImagenes | Out-Null }
        $copia = Join-Path $dirImagenes $archivo.Name
        Copy-Item -LiteralPath $archivo.FullName -Destination $copia
        [System.IO.File]::WriteAllText($rutaSalida, "# $($archivo.BaseName)`n`n> POR LEER (foto)`n`n![[$(Ruta-Relativa $copia)]]`n", $utf8SinBOM)
        $estado = 'por leer (foto)'; $porLeer++
        $exito = $true

    # 5. CÓDIGO Y TEXTO: se conserva completo
    } elseif ($lenguajes.ContainsKey($ext) -or $ext -eq '.txt') {
        $tipo = if ($ext -eq '.txt') { 'texto' } else { 'código' }
        Write-Host "🧾 Copiando ${tipo}: $original..." -ForegroundColor Blue
        # Si no es UTF-8 válido, se lee con la codificación de Windows
        try { $contenido = [System.IO.File]::ReadAllText($archivo.FullName, (New-Object System.Text.UTF8Encoding($false, $true))) }
        catch { $contenido = [System.IO.File]::ReadAllText($archivo.FullName, [System.Text.Encoding]::Default) }
        if ($contenido.Trim()) {
            if ($ext -ne '.txt') { $contenido = "````````$($lenguajes[$ext])`n$($contenido.TrimEnd())`n````````" }
            [System.IO.File]::WriteAllText($rutaSalida, "# $($archivo.Name)`n`n$contenido`n", $utf8SinBOM)
            $exito = $true
        }

    # 6. OTROS DOCUMENTOS (DOCX, XLSX, PPTX, HTML...)
    } else {
        $tipo = 'documento'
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
        Escribir-Registro $original $tipo (Ruta-Relativa $rutaSalida) $estado
        $ok++
    } else {
        Write-Host "❌ Error al convertir ($tipo): $original" -ForegroundColor Red
        if (Test-Path $rutaSalida) { Remove-Item $rutaSalida -Force }
        Escribir-Registro $original $tipo (Ruta-Relativa $archivo.FullName) 'error'
        Avisar-Error $original $tipo
        $errores++
    }
}

Write-Host ''
Write-Host "Resumen: $ok listos, $saltados saltados, $porLeer con partes por leer, $errores con error. Registro: $archivoRegistro" -ForegroundColor White
