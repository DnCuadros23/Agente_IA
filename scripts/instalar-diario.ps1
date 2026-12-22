<#
.SYNOPSIS
  Programa diario.ps1 en Windows todas las noches. No hace falta tener abierta la app de Claude.
.DESCRIPTION
  Si la PC estaba apagada a esa hora, se ejecuta al volver a encenderla.
.EXAMPLE
  .\instalar-diario.ps1                # todos los días a las 23:00
  .\instalar-diario.ps1 -Hora 22:00    # cambia la hora
  .\instalar-diario.ps1 -Quitar        # lo desinstala
#>
param(
    [string]$Boveda = $(if ($env:AGENTE_IA_BOVEDA) { $env:AGENTE_IA_BOVEDA } else { Join-Path $HOME 'Desktop\Memoria_Agente_IA' }),
    [string]$Hora = '23:00',
    [switch]$Quitar
)
$nombre = 'AgenteIA-Diario'

if ($Quitar) {
    Unregister-ScheduledTask -TaskName $nombre -Confirm:$false -ErrorAction Stop
    Write-Host '✅ Diario desinstalado.' -ForegroundColor Green
    exit 0
}

$diario     = Join-Path $PSScriptRoot 'diario.ps1'
$usuario    = "$env:USERDOMAIN\$env:USERNAME"
$argumentos = "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$diario`" -Boveda `"$Boveda`""
$accion     = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument $argumentos
$inicio     = New-ScheduledTaskTrigger -Daily -At $Hora
$ajustes    = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -RunOnlyIfNetworkAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 10) -MultipleInstances IgnoreNew
$permisos   = New-ScheduledTaskPrincipal -UserId $usuario -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName $nombre -Action $accion -Trigger $inicio -Settings $ajustes -Principal $permisos -Force -ErrorAction Stop | Out-Null
Write-Host "✅ Diario programado a las $Hora." -ForegroundColor Green
