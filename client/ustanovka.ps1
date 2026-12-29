$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$repo='https://raw.githubusercontent.com/KirillSuper/super_main/main'; $newName='Superior GIT'
function Say($s,$c='Gray'){ Write-Host $s -ForegroundColor $c }
function Get-Mc($p){ foreach($n in 'minecraft','.minecraft'){ if(Test-Path -LiteralPath "$p\$n\mods"){ return "$p\$n" } } }
function Get-Root {
  $base=@(); if($env:SUP_TEST){ $base+=$env:SUP_TEST } else { foreach($n in 'FreesmLauncher','PrismLauncher'){ $base+="$env:APPDATA\$n" } }
  foreach($b in $base){ if(Test-Path -LiteralPath $b){
    $dir="$b\instances"
    foreach($c in 'freesmlauncher.cfg','prismlauncher.cfg'){ if(Test-Path -LiteralPath "$b\$c"){ $m=[regex]::Match([IO.File]::ReadAllText("$b\$c"),'(?m)^InstanceDir=(.+?)\r?$'); if($m.Success){ $v=$m.Groups[1].Value.Trim('"').Replace('\\','\').Replace('/','\'); if([IO.Path]::IsPathRooted($v)){ $dir=$v } else { $dir="$b\$v" } } } }
    if(Test-Path -LiteralPath $dir){ [pscustomobject]@{Base=$b;Dir=$dir} } } }
}
function Set-Cfg($file,$pairs){
  $l=New-Object Collections.Generic.List[string]; [IO.File]::ReadAllLines($file) | % { $l.Add($_) }
  $g=$l.IndexOf('[General]'); if($g -lt 0){ $l.Insert(0,'[General]'); $g=0 }
  foreach($k in $pairs.Keys){ for($i=$l.Count-1;$i -ge 0;$i--){ if($l[$i].StartsWith("$k=")){ $l.RemoveAt($i) } }; $g=$l.IndexOf('[General]'); $l.Insert($g+1,"$k=$($pairs[$k])") }
  [IO.File]::WriteAllLines($file,$l,(New-Object Text.UTF8Encoding $false))
}
function Get-Doubles($mods){
  Add-Type -A System.IO.Compression.FileSystem; $ids=@{}
  foreach($j in Get-ChildItem -LiteralPath $mods -Filter *.jar){ try{ $z=[IO.Compression.ZipFile]::OpenRead($j.FullName); try{ $e=$z.GetEntry('META-INF/mods.toml'); if($e){ $r=New-Object IO.StreamReader $e.Open(); $x=$r.ReadToEnd(); $r.Close()
    $m=[regex]::Match($x,'(?s)\[\[mods\]\].*?modId\s*=\s*["'']([^"'']+)'); if($m.Success){ $id=$m.Groups[1].Value; if(-not $ids[$id]){ $ids[$id]=@() }; $ids[$id]+=$j.Name } } } finally { $z.Dispose() } } catch {} }
  $ids.GetEnumerator() | ? { $_.Value.Count -gt 1 }
}
function Set-PackList($f,$id){
  $t="[]"; if(Test-Path -LiteralPath $f){ $t=[IO.File]::ReadAllText($f) }; if($t.Contains("`"$id`"")){ return }
  $sep=","; if($t -match "^\s*\[\s*\]\s*$"){ $sep="" }; $n=([regex]"\[\s*").Replace($t,"[`n  `"$id`"$sep`n  ",1); $null=ConvertFrom-Json $n
  $null=New-Item -ItemType Directory -Force -Path (Split-Path $f); [IO.File]::WriteAllText($f,$n,(New-Object Text.UTF8Encoding $false))
}
function Set-Ru($mc){
  $z="Superior-RU-2.0.2.zip"; if(-not (Test-Path -LiteralPath "$mc\resourcepacks\$z")){ return $false }
  Set-PackList "$mc\config\superior_lib-resource-packs.json" "file/$z"; Set-PackList "$mc\config\superior_lib-global-datapacks.json" "superior_lib_global/$z"
  foreach($r in "options.txt","config\defaultoptions\options.txt"){ $f="$mc\$r"; if(Test-Path -LiteralPath $f){ $t=[IO.File]::ReadAllText($f); if($t -match "(?m)^lang:"){ [IO.File]::WriteAllText($f,($t -replace "(?m)^lang:[^\r\n]*","lang:ru_ru"),(New-Object Text.UTF8Encoding $false)); return $true } } }
  return $true
}
try {
  Say '=== Superior с автообновлением ===' Cyan
  if(-not $env:SUP_TEST){ while(Get-Process -Name freesmlauncher,prismlauncher -EA 0){ Say 'Закрой лаунчер и игру, потом нажми Enter.' Yellow; [void](Read-Host) } }
  $roots=@(Get-Root); $all=@(foreach($r in $roots){ foreach($d in Get-ChildItem -LiteralPath $r.Dir -Directory){ $mc=Get-Mc $d.FullName; if($mc -and (Test-Path -LiteralPath "$($d.FullName)\instance.cfg") -and (Get-ChildItem -LiteralPath "$mc\mods" -Filter 'superior_lib*.jar')){ [pscustomobject]@{Name=$d.Name;Path=$d.FullName;Mc=$mc;Base=$r.Base;Dir=$r.Dir;Git=(Test-Path -LiteralPath "$mc\obnovit.bat")} } } })
  $ready=$all | ? Git | select -First 1
  if($ready){ Say "Сборка с автообновлением уже есть: $($ready.Name). Копию не делаю, только проверяю." Green; $dst=$ready.Path; $base=$ready.Base }
  else {
    if(-not $all.Count){ throw 'Не нашёл Superior 2.0.2 в Freesm или Prism. Сначала поставь её в лаунчере и запусти один раз.' }
    $src=$all[0]
    if($all.Count -gt 1){ Say 'Какую сборку копировать?'; for($i=0;$i -lt $all.Count;$i++){ Say "  $($i+1). $($all[$i].Name)" }; $n=0; while($n -lt 1 -or $n -gt $all.Count){ [void][int]::TryParse((Read-Host 'Номер'),[ref]$n) }; $src=$all[$n-1] }
    $base=$src.Base; $dst="$($src.Dir)\$newName"
    if(Test-Path -LiteralPath $dst){ throw "Папка $dst уже есть, но она не доделана. Переименуй или удали её в лаунчере и запусти снова." }
    $skip='logs','crash-reports','.mixin.out' | % { "$($src.Mc)\$_" }
    $size=(Get-ChildItem -LiteralPath $src.Path -Recurse -File -Force -EA 0 | measure Length -Sum).Sum; $free=(New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($dst))).AvailableFreeSpace
    if($free -lt $size+2GB){ throw ('Мало места на диске: нужно {0:N0} ГБ, есть {1:N0} ГБ.' -f (($size+2GB)/1GB),($free/1GB)) }
    Say ("[1/3] Копирую «{0}» в «{1}», {2:N1} ГБ. Старая сборка остаётся как есть." -f $src.Name,$newName,($size/1GB))
    robocopy $src.Path $dst /E /MT:16 /R:1 /W:1 /XD $skip /NFL /NDL /NJH /NJS /NP | Out-Null
    if($LASTEXITCODE -ge 8){ throw "Копирование не удалось, код robocopy $LASTEXITCODE." }
  }
  $mc=Get-Mc $dst
  Say '[2/3] Качаю файлы обновления и настраиваю запуск.'
  $w=New-Object Net.WebClient; foreach($f in 'obnovit.bat','packwiz-installer-bootstrap.jar'){ $w.DownloadFile("$repo/client/$f","$mc\$f") }
  $set=[ordered]@{ PreLaunchCommand='cmd /c obnovit.bat'; OverrideCommands='true' }; if(-not $ready){ $set['name']=$newName }
  Set-Cfg "$dst\instance.cfg" $set
  $java=$null; $m=[regex]::Match([IO.File]::ReadAllText("$dst\instance.cfg"),'(?m)^JavaPath=(.+?)\r?$'); if($m.Success){ $java=$m.Groups[1].Value.Trim('"').Replace('\\','\').Replace('/','\') -replace 'javaw\.exe$','java.exe' }
  if(-not $java -or -not (Test-Path -LiteralPath $java)){ $java=Get-ChildItem -LiteralPath "$base\java" -Recurse -Filter java.exe -EA 0 | select -First 1 -Expand FullName }
  if(-not $java){ $c=Get-Command java -EA 0; if($c){ $java=$c.Source } }
  if(-not $java){ Say 'Готово, но Java для проверки не нашлась. Обновление проверится при первом запуске игры.' Yellow }
  else {
    Say '[3/3] Первое обновление и проверка, около минуты.'
    $env:INST_JAVA=$java; $log="$mc\obnovlenie.log"; $ErrorActionPreference='Continue'; $out=& "$mc\obnovit.bat" 2>&1 | % { "$_" }; $ErrorActionPreference='Stop'; [IO.File]::WriteAllLines($log,[string[]]$out)
    $ok=[bool]($out -match 'Finished successfully'); $new=@($out -match '\) Downloaded ')
    $ru=$ok -and (Set-Ru $mc)
    $dbl=@(Get-Doubles "$mc\mods")
    Say ''
    if($ok){ Say "РАБОТАЕТ. Скачано файлов: $($new.Count), модов в сборке: $(@(Get-ChildItem -LiteralPath "$mc\mods" -Filter *.jar).Count)." Green } else { Say "ОБНОВЛЕНИЕ НЕ ПРОШЛО. Скинь файл $log" Red }
    if($dbl.Count){ Say 'Один и тот же мод лежит в двух версиях, игра может не запуститься. Скинь этот список:' Red; $dbl | % { Say "  $($_.Name): $($_.Value -join ' и ')" Red } }
    if($ru){ Say "Перевод на русский включён." Green } elseif($ok){ Say "Перевод не нашёлся, игра будет на английском." Yellow }
  }
  Say ''; Say "Открой лаунчер и запускай «$(if($ready){$ready.Name}else{$newName})»." Cyan
} catch { Say "НЕ ВЫШЛО: $($_.Exception.Message)" Red }
