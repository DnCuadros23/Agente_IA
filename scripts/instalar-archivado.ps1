<#
.SYNOPSIS
  Programa archivar.ps1 en Windows cada cierto número de horas. No hace falta tener abierta la app de Claude.
.DESCRIPTION
  Si la PC estaba apagada a la hora prevista, se ejecuta al volver a encenderla.
.EXAMPLE
  .\instalar-archivado.ps1             # cada 12 horas
  .\instalar-archivado.ps1 -Horas 6    # cambia la frecuencia
  .\instalar-archivado.ps1 -Quitar     # lo desinstala
#>
param(
    [string]$Boveda = $(if ($env:AGENTE_IA_BOVEDA) { $env:AGENTE_IA_BOVEDA } else { Join-Path $HOME 'Desktop\Memoria_Agente_IA' }),
    [int]$Horas = 12,
    [string]$Desde = '09:00',
    [switch]$Quitar
)
$nombre = 'AgenteIA-Archivar'

if ($Quitar) {
    Unregister-ScheduledTask -TaskName $nombre -Confirm:$false -ErrorAction Stop
    Write-Host '✅ Archivado automático desinstalado.' -ForegroundColor Green
    exit 0
}

$archivar   = Join-Path $PSScriptRoot 'archivar.ps1'
$usuario    = "$env:USERDOMAIN\$env:USERNAME"
$argumentos = "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$archivar`" -Boveda `"$Boveda`""
$accion     = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument $argumentos
$inicio     = New-ScheduledTaskTrigger -Once -At $Desde -RepetitionInterval (New-TimeSpan -Hours $Horas)
$ajustes    = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -RunOnlyIfNetworkAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 2) -MultipleInstances IgnoreNew
$permisos   = New-ScheduledTaskPrincipal -UserId $usuario -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName $nombre -Action $accion -Trigger $inicio -Settings $ajustes -Principal $permisos -Force -ErrorAction Stop | Out-Null
Write-Host "✅ Archivado automático cada $Horas horas, desde las $Desde." -ForegroundColor Green
