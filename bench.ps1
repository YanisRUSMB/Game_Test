# bench.ps1 - lance une experience : 1 serveur + N bots pendant X secondes.
# Exemple :
#   powershell -ExecutionPolicy Bypass -File bench.ps1 -Godot "C:\Godot\Godot_v4.7.2-stable_win64_console.exe" -Bots 10 -Seconds 60
# Le nom d'experience (Tag) ne doit pas contenir de "_".
param(
    [Parameter(Mandatory = $true)][string]$Godot,
    [int]$Bots = 5,
    [int]$Seconds = 60,
    [string]$Tag = ""
)
if ($Tag -eq "") { $Tag = "bots$Bots" }
$proj = $PSScriptRoot
$inv = [System.Globalization.CultureInfo]::InvariantCulture

$metrics = Join-Path $env:APPDATA "Godot\app_userdata\Cobaye Roguelike\metrics"
New-Item -ItemType Directory -Force -Path $metrics | Out-Null
$procFile = Join-Path $metrics "process_$Tag.csv"

$server = Start-Process -FilePath $Godot -PassThru -NoNewWindow `
    -ArgumentList @("--headless", "--path", "`"$proj`"", "--", "--server", "--metrics", "--tag=$Tag")
Start-Sleep -Seconds 2

$botProcs = @()
for ($i = 1; $i -le $Bots; $i++) {
    $botProcs += Start-Process -FilePath $Godot -PassThru -WindowStyle Hidden `
        -ArgumentList @("--headless", "--path", "`"$proj`"", "--", "--bot", "--metrics", "--tag=$Tag")
}
Write-Host "Experience '$Tag' : $Bots bot(s) pendant $Seconds s..."

# Memoire totale et temps CPU du processus serveur, vus par Windows (1 ligne/s)
"t_s,working_set_mb,cpu_s" | Out-File $procFile -Encoding ascii
for ($t = 1; $t -le $Seconds; $t++) {
    Start-Sleep -Seconds 1
    $server.Refresh()
    [string]::Format($inv, "{0},{1:F2},{2:F3}", $t, ($server.WorkingSet64 / 1MB), $server.TotalProcessorTime.TotalSeconds) |
        Out-File $procFile -Append -Encoding ascii
}

$botProcs | Stop-Process -Force -ErrorAction SilentlyContinue
$server | Stop-Process -Force -ErrorAction SilentlyContinue
Write-Host "Termine. Analyse : python analyse.py"
