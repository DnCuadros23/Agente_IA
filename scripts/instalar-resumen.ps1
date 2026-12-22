<#
.SYNOPSIS
  Programa resumen-dia.ps1 en Windows todos los días. No hace falta tener abierta la app de Claude.
.DESCRIPTION
  Si la PC estaba apagada a esa hora, se ejecuta al volver a encenderla.
.EXAMPLE
  .\instalar-resumen.ps1                # todos los días a las 07:30
  .\instalar-resumen.ps1 -Hora 06:45    # cambia la hora
  .\instalar-resumen.ps1 -Quitar        # lo desinstala
#>
param(
    [string]$Boveda = $(if ($env:AGENTE_IA_BOVEDA) { $env:AGENTE_IA_BOVEDA } else { Join-Path $HOME 'Desktop\Memoria_Agente_IA' }),
    [string]$Hora = '07:30',
    [switch]$Quitar
)
$nombre = 'AgenteIA-ResumenDia'

if ($Quitar) {
    Unregister-ScheduledTask -TaskName $nombre -Confirm:$false -ErrorAction Stop
    Write-Host '✅ Resumen del día desinstalado.' -ForegroundColor Green
    exit 0
}

$resumen    = Join-Path $PSScriptRoot 'resumen-dia.ps1'
$usuario    = "$env:USERDOMAIN\$env:USERNAME"
$argumentos = "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$resumen`" -Boveda `"$Boveda`""
$accion     = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument $argumentos
$inicio     = New-ScheduledTaskTrigger -Daily -At $Hora
$ajustes    = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -RunOnlyIfNetworkAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 10) -MultipleInstances IgnoreNew
$permisos   = New-ScheduledTaskPrincipal -UserId $usuario -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName $nombre -Action $accion -Trigger $inicio -Settings $ajustes -Principal $permisos -Force -ErrorAction Stop | Out-Null
Write-Host "✅ Resumen del día programado a las $Hora." -ForegroundColor Green
