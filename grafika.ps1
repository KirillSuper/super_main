param([switch]$Auto,[int]$Level=0,[string]$Shaders='')
# Graphics for this PC. -Auto: silent, once, from after-update.ps1. Distance 512 is never touched.
$ErrorActionPreference='Stop'; $mc=$PSScriptRoot; $utf=New-Object Text.UTF8Encoding $false
function Get-Pc {
  $best=$null
  foreach($k in Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}' -EA 0){
    $p=Get-ItemProperty $k.PSPath -EA 0; if(-not $p.DriverDesc -or $p.DriverDesc -match 'Basic|Remote|Virtual|Parsec|Mirror'){ continue }
    $v=$p.'HardwareInformation.qwMemorySize'; if($v -is [byte[]]){ $v=[BitConverter]::ToInt64($v,0) }; $gb=[Math]::Round([double]$v/1GB,1)
    if(-not $best -or $gb -gt $best.Vram){ $best=[pscustomobject]@{Gpu=$p.DriverDesc;Vram=$gb;Ram=0} } }
  if(-not $best){ $best=[pscustomobject]@{Gpu='?';Vram=0;Ram=0} }
  $best.Ram=[int]((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory/1GB); $best
}
function Get-Level($pc){
  if($pc.Gpu -eq '?'){ return 0 }
  $l=if($pc.Vram -ge 11.5){4}elseif($pc.Vram -ge 7.5){3}elseif($pc.Vram -ge 3.5){2}else{1}
  # many gigabytes, but an old or built-in chip
  if($l -ge 3 -and $pc.Gpu -match 'GTX (9|10)\d\d|RX (4|5)\d\d\b|Vega|Tesla|Quadro [KMP]'){ $l=2 }
  if($pc.Gpu -match 'UHD|HD Graphics|Iris|Radeon(\(TM\)|\s)*Graphics$'){ $l=1 }
  if($pc.Ram -lt 15 -and $l -gt 2){ $l=2 }
  $l
}
function Set-Text($rel,[scriptblock]$edit){
  $f="$mc\$rel"; if(-not (Test-Path -LiteralPath $f)){ return }
  $t=[IO.File]::ReadAllText($f); $n=& $edit $t; if($n -eq $t){ return }
  if($rel -like '*.json'){ $null=ConvertFrom-Json $n }
  if(-not (Test-Path -LiteralPath "$f.bak-grafika")){ Copy-Item -LiteralPath $f "$f.bak-grafika" }
  [IO.File]::WriteAllText($f,$n,$utf)
}
function Set-Graphics($l,$sh,$onlyShaders){
  $p=@{ 1=@{g=0;p=2;c='false';m=0;px=160;q='FAST'}; 2=@{g=1;p=1;c='fast';m=1;px=110;q='DEFAULT'}; 3=@{g=1;p=1;c='true';m=1;px=80;q='DEFAULT'}; 4=@{g=1;p=1;c='true';m=1;px=80;q='DEFAULT'} }[$l]
  if(-not $onlyShaders){
    Set-Text 'options.txt' { param($t) $t=$t -replace '(?m)^graphicsMode:[^\r\n]*',"graphicsMode:$($p.g)" -replace '(?m)^particles:[^\r\n]*',"particles:$($p.p)" -replace '(?m)^renderClouds:[^\r\n]*',"renderClouds:`"$($p.c)`""; $t -replace '(?m)^mipmapLevels:[^\r\n]*',"mipmapLevels:$($p.m)" }
    Set-Text 'config\embeddium-options.json' { param($t) $t -replace '("(?:weather|leaves)_quality"\s*:\s*)"\w+"',"`$1`"$($p.q)`"" }
    Set-Text 'config\superior_skylines.json' { param($t) $t -replace '("lodSubdivisionPixels"\s*:\s*)\d+',"`${1}$($p.px)" }
  }
  $on=($sh -ne 'off'); $pack=''
  if($on){ $want=@{light='ComplementaryReimagined*.zip';full='photon*.zip'}[$sh]; $x=Get-ChildItem -LiteralPath "$mc\shaderpacks" -EA 0 | ? Name -like $want | select -First 1; if($x){ $pack=$x.Name } }
  Set-Text 'config\oculus.properties' { param($t) $t=$t -replace '(?m)^enableShaders=[^\r\n]*',"enableShaders=$("$on".ToLower())"; if($pack){ $t=$t -replace '(?m)^shaderPack=[^\r\n]*',"shaderPack=$pack" }; $t }
}
$def=@{1='off';2='off';3='light';4='full'}
$pc=Get-Pc; $l=Get-Level $pc
if($Level){ if(-not $Shaders){ $Shaders=$def[$Level] }; Set-Graphics $Level $Shaders $false; Write-Host "[PACK] graphics: level $Level, shaders $Shaders"; exit 0 }
if($Auto){
  if($l -eq 0){ Write-Host '[PACK] graphics: video card not recognised, nothing changed'; exit 0 }
  # strong PC: the pack defaults are already right; a player who has chosen another shader keeps it
  $f="$mc\config\oculus.properties"; $own=(Test-Path -LiteralPath $f) -and ([IO.File]::ReadAllText($f) -notmatch '(?m)^shaderPack=photon_v1\.3b\.zip' -or [IO.File]::ReadAllText($f) -match '(?m)^enableShaders=false')
  if($l -lt 4 -and -not $own){ Set-Graphics $l $def[$l] $false }
  Write-Host "[PACK] graphics: $($pc.Gpu), $($pc.Vram) GB, level $l$(if($own){', own settings kept'})"; exit 0
}
$names=@{1='слабый: быстро, без шейдеров';2='средний: красиво, без шейдеров';3='хороший: лёгкие шейдеры';4='мощный: полные шейдеры'}
Write-Host "Видеокарта: $($pc.Gpu), $($pc.Vram) ГБ. Память: $($pc.Ram) ГБ." -ForegroundColor Cyan
while($true){ $j=Get-ChildItem -LiteralPath "$mc\mods" -Filter 'superior_lib*.jar' | select -First 1; try{ $s=[IO.File]::Open($j.FullName,'Open','ReadWrite','None'); $s.Close(); break }catch{ [void](Read-Host 'Игра открыта, она затрёт настройки. Закрой её и нажми Enter') } }
if($l){ Write-Host "  Enter. Подобрать самому: $($names[$l])" -ForegroundColor Green }
1..4 | % { Write-Host "  $_. $($names[$_])" }; Write-Host '  5. Только выключить шейдеры'; Write-Host '  6. Только включить лёгкие шейдеры'; Write-Host '  7. Только включить полные шейдеры'
do{ $a=(Read-Host 'Что ставим').Trim(); if(-not $a -and $l){ $a="$l" } }until($a -match '^[1-7]$')
$a=[int]$a; if($a -le 4){ Set-Graphics $a $def[$a] $false } else { Set-Graphics 4 @{5='off';6='light';7='full'}[$a] $true }
Write-Host 'Готово. Дальность видимости не менялась. Запускай игру.' -ForegroundColor Green
