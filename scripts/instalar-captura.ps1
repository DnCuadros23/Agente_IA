<#
.SYNOPSIS
  Hace que vigilar.ps1 arranque solo, sin ventana, al iniciar sesión en Windows.
.EXAMPLE
  .\instalar-captura.ps1           # instala y arranca
  .\instalar-captura.ps1 -Quitar   # detiene y desinstala
#>
param(
    [string]$Boveda = $(if ($env:AGENTE_IA_BOVEDA) { $env:AGENTE_IA_BOVEDA } else { Join-Path $HOME 'Desktop\Memoria_Agente_IA' }),
    [switch]$Quitar
)
$nombre = 'AgenteIA-Captura'

if ($Quitar) {
    Stop-ScheduledTask -TaskName $nombre -ErrorAction SilentlyContinue
    Unregister-ScheduledTask -TaskName $nombre -Confirm:$false -ErrorAction Stop
    Write-Host '✅ Captura automática desinstalada.' -ForegroundColor Green
    exit 0
}

$vigilar    = Join-Path $PSScriptRoot 'vigilar.ps1'
$usuario    = "$env:USERDOMAIN\$env:USERNAME"
# conhost --headless evita que se vea la ventana de PowerShell
$argumentos = "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$vigilar`" -Boveda `"$Boveda`""
$accion     = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument $argumentos
$inicio     = New-ScheduledTaskTrigger -AtLogOn -User $usuario
$ajustes    = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
$permisos   = New-ScheduledTaskPrincipal -UserId $usuario -LogonType Interactive -RunLevel Limited

Register-ScheduledTask -TaskName $nombre -Action $accion -Trigger $inicio -Settings $ajustes -Principal $permisos -Force -ErrorAction Stop | Out-Null
Start-ScheduledTask -TaskName $nombre
Write-Host '✅ Captura automática instalada y en marcha.' -ForegroundColor Green
