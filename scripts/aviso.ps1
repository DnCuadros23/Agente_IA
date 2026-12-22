# Muestra un aviso de Windows. Lo usan resumen-dia.ps1 y diario.ps1.
# Windows enseña hasta 4 líneas por bloque de texto; por eso el cuerpo puede ir en dos bloques.
function Show-Aviso([string]$Titulo, [string[]]$Bloques, [string]$Nota) {
    [void][Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
    [void][Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom, ContentType = WindowsRuntime]
    $textos = (@($Titulo) + @($Bloques | Where-Object { $_ }) | Select-Object -First 3 |
        ForEach-Object { '<text>' + [System.Security.SecurityElement]::Escape($_) + '</text>' }) -join ''
    # Al hacer clic se abre la nota en Obsidian
    $enlace = [System.Security.SecurityElement]::Escape('obsidian://open?path=' + [Uri]::EscapeDataString($Nota))
    $xml = New-Object Windows.Data.Xml.Dom.XmlDocument
    $xml.LoadXml("<toast activationType=`"protocol`" launch=`"$enlace`" duration=`"long`"><visual><binding template=`"ToastGeneric`">$textos</binding></visual></toast>")
    $app = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe'
    [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($app).Show((New-Object Windows.UI.Notifications.ToastNotification $xml))
}
