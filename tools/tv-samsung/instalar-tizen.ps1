# Instala Tizen Studio (CLI) con lo necesario para la TV: Certificate Manager,
# extensión de certificados Samsung y herramientas de TV. Correr como administrador:
#   Start-Process powershell -Verb RunAs -ArgumentList '-ExecutionPolicy Bypass -File C:\klasea-stock\tools\tv-samsung\instalar-tizen.ps1'
# Deja el registro en C:\tizen-instalacion.log.
param(
  [string]$Instalador = "$env:USERPROFILE\Downloads\tizen-instalador\web-cli_Tizen_SDK_10.0_windows-64.exe",
  [switch]$SoloPaquetes  # la base ya está: sólo certificados y herramientas de TV
)
$log = if ($SoloPaquetes) { "C:\tizen-paquetes.log" } else { "C:\tizen-instalacion.log" }
Start-Transcript -Path $log -Force | Out-Null
try {
  Get-Process sdb, package-manager-cli -ErrorAction SilentlyContinue | Stop-Process -Force
  Get-CimInstance Win32_Process -Filter "Name='java.exe'" | Where-Object { $_.ExecutablePath -like 'C:\tizen-studio\*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
  if (-not $SoloPaquetes) {
  if (-not (Test-Path $Instalador)) { throw "No encuentro el instalador: $Instalador" }
  foreach ($d in 'C:\tizen-studio', 'C:\tizen-studio-data') {
    if (Test-Path $d) { Write-Host "Borrando $d (instalación anterior incompleta)"; Remove-Item $d -Recurse -Force }
  }
  Write-Host "Instalando Tizen Studio..."
  $p = Start-Process -FilePath $Instalador -ArgumentList '--accept-license', 'C:\tizen-studio' -Wait -PassThru -NoNewWindow
  Write-Host "Instalador terminó con código $($p.ExitCode)"
  }
  # Directo con Java: el lanzador .exe se traba cuando el gestor se actualiza a sí mismo.
  $jar = 'C:\tizen-studio\package-manager\PackageManagerV2-cli.jar'
  if (-not (Test-Path $jar)) { throw "No quedó el gestor de paquetes en $jar" }
  Write-Host "Instalando certificados y herramientas de TV..."
  Set-Location (Split-Path $jar)
  & 'C:\tizen-studio\jdk\bin\java.exe' -jar $jar install --accept-license --proxy direct Certificate-Manager,cert-add-on,TV-SAMSUNG-Extension-Tools,TV-SAMSUNG-Extension-Resources
  Write-Host "Gestor de paquetes terminó con código $LASTEXITCODE"
  Write-Host "LISTO"
} catch {
  Write-Host "ERROR: $_"
} finally {
  Stop-Transcript | Out-Null
}
