<#
.SYNOPSIS
  Instala los comandos de comandos/ (/guardar, /contexto, /hoy, /agendar…) en Claude Code, para usarlos desde cualquier carpeta.
.DESCRIPTION
  Copia cada carpeta de comandos/ a ~/.claude/skills y escribe en ella la ruta de tu bóveda.
  Vuelve a ejecutarlo si cambias un comando o mueves la bóveda.
  No reemplaza ni quita un comando con el mismo nombre que no haya instalado este script.
.EXAMPLE
  .\instalar-comandos.ps1             # instala o actualiza
  .\instalar-comandos.ps1 -Quitar     # los desinstala
#>
param(
    [string]$Boveda = $(if ($env:AGENTE_IA_BOVEDA) { $env:AGENTE_IA_BOVEDA } else { Join-Path $HOME 'Desktop\Memoria_Agente_IA' }),
    [string]$Destino = (Join-Path $HOME '.claude\skills'),
    [switch]$Quitar
)
$ErrorActionPreference = 'Stop'
$origen = Join-Path (Split-Path $PSScriptRoot -Parent) 'comandos'
$marca  = '.agente-ia'   # señala las carpetas creadas por este script
$utf8   = New-Object System.Text.UTF8Encoding($false)

if (-not $Quitar) {
    if (-not (Test-Path (Join-Path $Boveda 'INICIO.md'))) {
        Write-Host "❌ No encuentro la bóveda (falta INICIO.md) en: $Boveda" -ForegroundColor Red
        exit 1
    }
    $Boveda = (Resolve-Path $Boveda).Path.TrimEnd('\')
}
# Las reglas de permisos usan rutas como //c/Users/...
$regla = '//' + $Boveda.Substring(0, 1).ToLower() + $Boveda.Substring(2).Replace('\', '/')

$fallos = 0
foreach ($comando in Get-ChildItem $origen -Directory) {
    $carpeta = Join-Path $Destino $comando.Name
    $archivo = Join-Path $carpeta 'SKILL.md'
    $propio  = Test-Path (Join-Path $carpeta $marca)

    if ((Test-Path $carpeta) -and -not $propio) {
        Write-Host "⚠️  /$($comando.Name) ya existe y no es de este script: no se toca." -ForegroundColor Yellow
        $fallos++
        continue
    }
    if ($Quitar) {
        if ($propio) {
            Remove-Item $archivo, (Join-Path $carpeta $marca) -Force
            if (-not (Get-ChildItem $carpeta -Force)) { Remove-Item $carpeta }
            Write-Host "✅ /$($comando.Name) desinstalado." -ForegroundColor Green
        }
        continue
    }
    New-Item -ItemType Directory -Force -Path $carpeta | Out-Null
    $texto = [System.IO.File]::ReadAllText((Join-Path $comando.FullName 'SKILL.md'))
    $texto = $texto.Replace('{{BOVEDA}}', $Boveda).Replace('{{BOVEDA_REGLA}}', $regla)
    [System.IO.File]::WriteAllText($archivo, $texto, $utf8)
    [System.IO.File]::WriteAllText((Join-Path $carpeta $marca), '', $utf8)
    Write-Host "✅ /$($comando.Name) instalado." -ForegroundColor Green
}
if ($fallos) { exit 1 }
