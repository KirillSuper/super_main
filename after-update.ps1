# Runs before every game start, right after the update (see obnovit.bat). ASCII only.
$mc = $PSScriptRoot
$utf = New-Object Text.UTF8Encoding $false
$mark = "$mc\.superior-git"
$done = @(); if (Test-Path -LiteralPath $mark) { $done = @([IO.File]::ReadAllLines($mark)) }

# Each step runs on its own: a failure never stops the game. A step with an id runs only once, so a player's later choice stays.
function Step($id, [scriptblock]$do) {
    if ($id -and $done -contains $id) { return }
    try { if ((& $do) -and $id) { [IO.File]::AppendAllText($mark, "$id`r`n") } } catch { Write-Output "[PACK] step failed: $id $($_.Exception.Message)" }
}
# Russian texts must be the first in the superior_lib lists: the first one lies on top.
function Add-First($file, $item) {
    $f = "$mc\config\$file"; if (-not (Test-Path -LiteralPath $f)) { return }
    $t = [IO.File]::ReadAllText($f); if ($t.Contains("`"$item`"")) { return }
    $sep = ','; if ($t -match '^\s*\[\s*\]\s*$') { $sep = '' }
    $n = ([regex]'\[\s*').Replace($t, "[`n  `"$item`"$sep`n  ", 1); $null = ConvertFrom-Json $n
    [IO.File]::WriteAllText($f, $n, $utf); Write-Output "[PACK] Russian added to $file"
}
$ru = 'Superior-RU-2.0.2.zip'

Step '' {
    Get-ChildItem -LiteralPath "$mc\mods" -Filter 'shownick*.jar' | ForEach-Object { Move-Item -LiteralPath $_.FullName "$($_.FullName).disabled" -Force; Write-Host "[PACK] disabled $($_.Name)" }
}
Step '' {
    if (Test-Path -LiteralPath "$mc\resourcepacks\$ru") { Add-First 'superior_lib-resource-packs.json' "file/$ru" | Write-Host }
    if (Test-Path -LiteralPath "$mc\datapacks\$ru") { Add-First 'superior_lib-global-datapacks.json' "superior_lib_global/$ru" | Write-Host }
}
Step 'lang-ru' {
    foreach ($r in 'options.txt', 'config\defaultoptions\options.txt') {
        $f = "$mc\$r"; if (-not (Test-Path -LiteralPath $f)) { continue }
        $t = [IO.File]::ReadAllText($f); if ($t -notmatch '(?m)^lang:') { continue }
        [IO.File]::WriteAllText($f, ($t -replace '(?m)^lang:[^\r\n]*', 'lang:ru_ru'), $utf); Write-Host '[PACK] language: Russian'; return $true
    }
}
# Far view: Blitz loads the CPU at full speed right after joining, Auto watches the frame time. The distance (512 chunks) stays: it is the point of this pack.
Step 'far-view-auto' {
    $f = "$mc\config\superior_skylines.json"; if (-not (Test-Path -LiteralPath $f)) { return }
    $t = [IO.File]::ReadAllText($f)
    $n = $t -replace '("performanceMode"\s*:\s*)"blitz"', '$1"auto"'
    if ($n -ne $t) { $null = ConvertFrom-Json $n; Copy-Item -LiteralPath $f "$f.bak-git" -Force; [IO.File]::WriteAllText($f, $n, $utf); Write-Host '[PACK] far view: auto mode, distance unchanged' }
    return $true
}
# Graphics and shaders for this PC, once. Later the player changes them with GRAFIKA.bat or in the game.
Step 'grafika-1' {
    if (-not (Test-Path -LiteralPath "$mc\grafika.ps1")) { return }
    powershell -NoProfile -ExecutionPolicy Bypass -File "$mc\grafika.ps1" -Auto | Write-Host
    return ($LASTEXITCODE -eq 0)
}
