# Kopiert die Addon-Dateien in den WoW-Forever-AddOns-Ordner.
# Aufruf: .\deploy.ps1   (danach im Spiel /reload)

$Target = "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\LootWatch"

New-Item -ItemType Directory -Force -Path $Target | Out-Null
Get-ChildItem -Path $PSScriptRoot -File |
    Where-Object { $_.Extension -in '.lua', '.toc' } |
    Copy-Item -Destination $Target -Force -PassThru |
    ForEach-Object { Write-Host "-> $($_.Name)" }

Write-Host "Deployed nach $Target"
