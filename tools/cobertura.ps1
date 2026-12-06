# Pruebas con cobertura (constitucion General 8.6). Uso, desde cualquier carpeta:
#   pwsh tools/cobertura.ps1 [--detalle]
# Compila y pasa los tres bancos con coverlet: TaskManager.Tests (nucleo), TaskManager.Mobile.Tests
# (net10.0: paginas, Shell y servicios del movil) y TaskManager.Desktop.Tests (ventanas WPF en un hilo
# STA, fuera de la pantalla). Da la cobertura de toda la app, que cuenta solo codigo ejecutable
# (General 8.6, 2026-11-25) con el script comun Mobile/Shared/cobertura-app.py; lo que ningun banco
# compila (Platforms/Android y los bloques #if ANDROID) entra estimado y sin cubrir.
# Sin TaskManager.UITests: necesita Appium y un emulador (General 8.7).
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot
$benches = @('TaskManager.Tests', 'TaskManager.Mobile.Tests', 'TaskManager.Desktop.Tests') |
    ForEach-Object { @{ Project = Join-Path $repo $_; Defines = '' } }
$code = 0
foreach ($b in $benches) {
    $results = Join-Path $b.Project 'TestResults'
    if (Test-Path $results) { Remove-Item $results -Recurse -Force }
    dotnet build $b.Project -m:1 -nodeReuse:false -p:UseSharedCompilation=false -v:q -nologo | Out-Host
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
$watch = [Diagnostics.Stopwatch]::new()
foreach ($b in $benches) {
    $watch.Start()
    dotnet test $b.Project --no-build --collect:"XPlat Code Coverage" --results-directory (Join-Path $b.Project 'TestResults') -nologo | Out-Host
    $watch.Stop()
    if ($LASTEXITCODE) { $code = $LASTEXITCODE }
    $b.Xml = (Get-ChildItem (Join-Path $b.Project 'TestResults') -Recurse -Filter coverage.cobertura.xml | Select-Object -First 1).FullName
}
"Tiempo de los bancos de pruebas (dotnet test --no-build): {0:N1} s" -f $watch.Elapsed.TotalSeconds

$pyArgs = @('--app', $repo, '--excluir', 'TaskManager.UITests.Portapapeles')
foreach ($b in $benches) { $pyArgs += @('--report', $b.Xml, '--defines', $b.Defines) }
python (Join-Path $repo '..\Shared\cobertura-app.py') @pyArgs @args
exit $code
