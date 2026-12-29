$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$repo='https://raw.githubusercontent.com/KirillSuper/super_main/main'; $newName='Superior GIT'; $hook='cmd /c obnovit.bat'
$T=$env:SUP_TEST; $app=$env:APPDATA; $loc=$env:LOCALAPPDATA; $usr=$env:USERPROFILE; if($T){ $app=$loc=$usr=$T }
function Say($s,$c='Gray'){ Write-Host $s -ForegroundColor $c }
function Get-Entry($mc,$launcher,$base,$dir){
  if(-not (Test-Path -LiteralPath "$mc\mods") -or (Test-Path -LiteralPath "$mc\server.properties")){ return }
  if(-not (Get-ChildItem -LiteralPath "$mc\mods" -Filter 'superior_lib*.jar' -EA 0)){ return }
  $mc=(Get-Item -LiteralPath $mc -Force).FullName; $up=Split-Path $mc; $leaf=Split-Path $mc -Leaf; $kind='plain'; $path=$mc
  if($leaf -in 'minecraft','.minecraft' -and (Test-Path -LiteralPath "$up\instance.cfg")){ $kind='prism'; $path=$up; if(-not $dir){ $dir=Split-Path $up; $base=Split-Path $dir } }
  elseif((Test-Path -LiteralPath "$mc\instance.json") -and [regex]::IsMatch([IO.File]::ReadAllText("$mc\instance.json"),'"launcher"\s*:\s*\{')){ $kind='atl'; $launcher='ATLauncher' }
  elseif($leaf -eq 'instance' -or $leaf -in 'minecraft','.minecraft' -and (Test-Path -LiteralPath "$up\instance.json")){ $path=$up }
  if($mc -match '\\(ModrinthApp|com\.modrinth\.theseus)\\'){ $launcher='Modrinth' }
  [pscustomobject]@{Name=(Split-Path $path -Leaf);Path=$path;Mc=$mc;Base=$base;Dir=$dir;Kind=$kind;Launcher=$launcher;Git=(Test-Path -LiteralPath "$mc\obnovit.bat")}
}
function Get-Under($dir,$launcher,$base){
  if(Test-Path -LiteralPath $dir){ foreach($d in Get-ChildItem -LiteralPath $dir -Directory -EA 0){ foreach($s in '','\minecraft','\.minecraft','\instance'){ Get-Entry ($d.FullName+$s) $launcher $base $dir } } }
}
function Get-Known {
  $prism=@(if($T){ $T } else { foreach($n in 'FreesmLauncher','PrismLauncher','PolyMC','MultiMC'){ "$app\$n" } })
  foreach($b in $prism){ if(Test-Path -LiteralPath $b){
    $dir="$b\instances"
    foreach($c in 'freesmlauncher.cfg','prismlauncher.cfg','polymc.cfg','multimc.cfg'){ if(Test-Path -LiteralPath "$b\$c"){ $m=[regex]::Match([IO.File]::ReadAllText("$b\$c"),'(?m)^InstanceDir=(.+?)\r?$'); if($m.Success){ $v=$m.Groups[1].Value.Trim('"').Replace('\\','\').Replace('/','\'); if([IO.Path]::IsPathRooted($v)){ $dir=$v } else { $dir="$b\$v" } } } }
    Get-Under $dir (Split-Path $b -Leaf) $b } }
  Get-Under "$app\ModrinthApp\profiles" 'Modrinth'
  Get-Under "$app\com.modrinth.theseus\profiles" 'Modrinth'
  Get-Under "$usr\curseforge\minecraft\Instances" 'CurseForge'
  Get-Under "$usr\Documents\Curse\Minecraft\Instances" 'CurseForge'
  Get-Under "$app\ATLauncher\instances" 'ATLauncher'
  Get-Under "$app\gdlauncher_carbon\data\instances" 'GDLauncher'
  Get-Under "$app\gdlauncher_next\instances" 'GDLauncher'
  Get-Under "$loc\.ftba\instances" 'FTB'
  Get-Under "$app\.technic\modpacks" 'Technic'
  Get-Under "$app\.minecraft\versions" 'TLauncher / .minecraft'
  Get-Under "$app\.minecraft\home" 'TLauncher / .minecraft'
  Get-Entry "$app\.minecraft" 'TLauncher / .minecraft'
}
function Get-Scan {
  $roots=@(if($env:SUP_SCAN){ $env:SUP_SCAN } else { [IO.DriveInfo]::GetDrives() | ? { $_.DriveType -eq 'Fixed' -and $_.IsReady } | % { $_.Name } })
  foreach($r in $roots){ Say "  смотрю $r"
    $o=[Console]::OutputEncoding; try{ [Console]::OutputEncoding=[Text.Encoding]::Unicode; $found=@(cmd /u /c "dir /s /b /a-d `"$($r.TrimEnd('\'))\superior_lib*.jar`" 2>nul") } finally { [Console]::OutputEncoding=$o }
    foreach($f in $found){ if($f -match '\\mods\\[^\\]+\.jar$' -and $f -notmatch '\\\$Recycle\.Bin\\|\\bekap-do-git\\'){ Get-Entry (Split-Path (Split-Path $f)) 'найдено на диске' } } }
}
function Set-Cfg($file,$pairs){
  $l=New-Object Collections.Generic.List[string]; [IO.File]::ReadAllLines($file) | % { $l.Add($_) }
  $g=$l.IndexOf('[General]'); if($g -lt 0){ $l.Insert(0,'[General]'); $g=0 }
  foreach($k in $pairs.Keys){ for($i=$l.Count-1;$i -ge 0;$i--){ if($l[$i].StartsWith("$k=")){ $l.RemoveAt($i) } }; $g=$l.IndexOf('[General]'); $l.Insert($g+1,"$k=$($pairs[$k])") }
  [IO.File]::WriteAllLines($file,$l,(New-Object Text.UTF8Encoding $false))
}
function Set-Atl($file){
  $x=[IO.File]::ReadAllText($file); $cmd='"cmd /c set INST_JAVA=$INST_JAVA&& obnovit.bat"'
  foreach($p in @('preLaunchCommand',$cmd),@('enableCommands','true')){
    $re=[regex]('"'+$p[0]+'"\s*:\s*("(?:[^"\\]|\\.)*"|true|false|null)'); $v=('"'+$p[0]+'": '+$p[1])
    $m=$re.Match($x); if($m.Success){ $x=$x.Remove($m.Index,$m.Length).Insert($m.Index,$v) }
    else { $m=[regex]::Match($x,'"launcher"\s*:\s*\{(\s*\})?'); if(-not $m.Success){ return $false }; $empty=$m.Groups[1].Success; $at=$x.IndexOf('{',$m.Index)+1; $x=$x.Insert($at,$(if($empty){ $v }else{ "$v," })) } }
  try{ $j=$x | ConvertFrom-Json; if($j.launcher.enableCommands -ne $true -or -not $j.launcher.preLaunchCommand){ return $false } }catch{ return $false }
  if(-not (Test-Path -LiteralPath "$file.bak-git")){ Copy-Item -LiteralPath $file "$file.bak-git" }
  [IO.File]::WriteAllText($file,$x,(New-Object Text.UTF8Encoding $false)); $true
}
function Find-Java($e){
  if($e.Kind -eq 'prism'){ $m=[regex]::Match([IO.File]::ReadAllText("$($e.Path)\instance.cfg"),'(?m)^JavaPath=(.+?)\r?$'); if($m.Success){ $j=$m.Groups[1].Value.Trim('"').Replace('\\','\').Replace('/','\') -replace 'javaw\.exe$','java.exe'; if(Test-Path -LiteralPath $j){ return $j } } }
  $dirs=@(if($e.Base){ "$($e.Base)\java" }) + "$app\ModrinthApp\meta\java_versions","$app\com.modrinth.theseus\meta\java_versions","$usr\curseforge\minecraft\Install\runtime","$app\ATLauncher\runtimes","$app\gdlauncher_carbon\data\managed_runtimes","$loc\.ftba\runtime","$app\.minecraft\runtime","$app\.tlauncher","$loc\Packages\Microsoft.4297127D64EC6_8wekyb3d8bbwe\LocalCache\Local\runtime","$env:ProgramFiles\Java","$env:ProgramFiles\Eclipse Adoptium","$env:ProgramFiles\Microsoft"
  foreach($d in $dirs){ if(Test-Path -LiteralPath $d){ $j=Get-ChildItem -LiteralPath $d -Recurse -Filter java.exe -EA 0 | select -First 1 -Expand FullName; if($j){ return $j } } }
  $c=Get-Command java -EA 0; if($c){ $c.Source }
}
function Test-Busy($mc){ $f=Get-ChildItem -LiteralPath "$mc\mods" -Filter 'superior_lib*.jar' | select -First 1; try{ $s=[IO.File]::Open($f.FullName,'Open','ReadWrite','None'); $s.Close(); $false }catch{ $true } }
function Test-Space($at,$need){ $free=(New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($at))).AvailableFreeSpace; if($free -lt $need+2GB){ throw ('Мало места на диске: нужно {0:N0} ГБ, есть {1:N0} ГБ.' -f (($need+2GB)/1GB),($free/1GB)) } }
function Get-Size($p){ $s=(Get-ChildItem -LiteralPath $p -Recurse -File -Force -EA 0 | measure Length -Sum).Sum; if($s){ $s }else{ 0 } }
function Get-Doubles($mods){
  Add-Type -A System.IO.Compression.FileSystem; $ids=@{}
  foreach($j in Get-ChildItem -LiteralPath $mods -Filter *.jar){ try{ $z=[IO.Compression.ZipFile]::OpenRead($j.FullName); try{ $e=$z.GetEntry('META-INF/mods.toml'); if($e){ $r=New-Object IO.StreamReader $e.Open(); $x=$r.ReadToEnd(); $r.Close()
    $m=[regex]::Match($x,'(?s)\[\[mods\]\].*?modId\s*=\s*["'']([^"'']+)'); if($m.Success){ $id=$m.Groups[1].Value; if(-not $ids[$id]){ $ids[$id]=@() }; $ids[$id]+=$j.Name } } } finally { $z.Dispose() } } catch {} }
  $ids.GetEnumerator() | ? { $_.Value.Count -gt 1 }
}
try {
  Say '=== Superior с автообновлением ===' Cyan
  if(-not $T){ while(Get-Process -Name freesmlauncher,prismlauncher,polymc,multimc,ATLauncher -EA 0){ Say 'Закрой лаунчер и игру, потом нажми Enter.' Yellow; [void](Read-Host) } }
  Say 'Ищу сборку в лаунчерах.'
  $all=@(Get-Known)
  if(-not $all.Count){ Say 'В обычных местах нет, ищу по всем дискам. Это может занять пару минут.' Yellow; $all=@(Get-Scan) }
  $all=@($all | sort Mc -Unique)
  while(-not $all.Count){
    if($T){ throw 'Не нашёл Superior.' }
    $p=(Read-Host 'Не нашёл Superior 2.0.2. Перетащи сюда папку сборки (где лежит mods) и нажми Enter, или просто Enter для выхода').Trim(' "'); if(-not $p){ throw 'Сначала поставь Superior 2.0.2 в своём лаунчере и запусти её один раз.' }
    $all=@(foreach($s in '','\minecraft','\.minecraft','\instance'){ Get-Entry ($p+$s) 'указано вручную' })
  }
  # где автообновление уже стоит, исходную сборку того же лаунчера не предлагаем
  $done=@($all | ? Git | % Launcher); $all=@($all | ? { $_.Git -or $done -notcontains $_.Launcher })
  $e=$all[0]
  if($all.Count -gt 1){ Say 'Нашёл несколько сборок. С какой работаем?'; for($i=0;$i -lt $all.Count;$i++){ Say ("  {0}. {1}  [{2}]{3}  {4}" -f ($i+1),$all[$i].Name,$all[$i].Launcher,$(if($all[$i].Git){' уже с обновлением'}),$all[$i].Path) }; $n=0; while($n -lt 1 -or $n -gt $all.Count){ [void][int]::TryParse((Read-Host 'Номер'),[ref]$n) }; $e=$all[$n-1] }
  Say "Сборка: $($e.Name) [$($e.Launcher)]" Green
  while(Test-Busy $e.Mc){ if($T){ throw 'Игра открыта.' }; Say 'Игра ещё открыта. Закрой её и нажми Enter.' Yellow; [void](Read-Host) }
  $ready=$e.Git; $mc=$e.Mc; $dst=$e.Path; $show=$e.Name
  if($ready){ Say 'Автообновление тут уже есть, ничего не копирую, только проверяю.' Green }
  elseif($e.Kind -eq 'prism'){
    $dst="$($e.Dir)\$newName"; $show=$newName
    if(Test-Path -LiteralPath $dst){ throw "Папка $dst уже есть, но она не доделана. Переименуй или удали её в лаунчере и запусти снова." }
    $skip='logs','crash-reports','.mixin.out' | % { "$mc\$_" }
    $size=Get-Size $e.Path; Test-Space $dst $size
    Say ("[1/3] Копирую «{0}» в «{1}», {2:N1} ГБ. Старая сборка остаётся как есть." -f $e.Name,$newName,($size/1GB))
    robocopy $e.Path $dst /E /MT:16 /R:1 /W:1 /XD $skip /NFL /NDL /NJH /NJS /NP | Out-Null
    if($LASTEXITCODE -ge 8){ throw "Копирование не удалось, код robocopy $LASTEXITCODE." }
    $mc="$dst\$(Split-Path $mc -Leaf)"
  } else {
    $bak="$mc\bekap-do-git"; $what=@('mods','config','kubejs','resourcepacks' | ? { Test-Path -LiteralPath "$mc\$_" }); $size=0; $what | % { $size+=Get-Size "$mc\$_" }; Test-Space $mc $size
    Say ("[1/3] Этот лаунчер не видит скопированные сборки, поэтому обновляю на месте. Сначала запасная копия, {0:N1} ГБ: {1}" -f ($size/1GB),$bak)
    foreach($w in $what){ robocopy "$mc\$w" "$bak\$w" /E /MT:16 /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null; if($LASTEXITCODE -ge 8){ throw "Запасная копия не удалась, код robocopy $LASTEXITCODE. Сборку не трогал." } }
    if(Test-Path -LiteralPath "$mc\options.txt"){ Copy-Item -LiteralPath "$mc\options.txt" "$bak\options.txt" -Force }
  }
  Say '[2/3] Качаю файлы обновления и настраиваю запуск.'
  $w=New-Object Net.WebClient; foreach($f in 'packwiz-installer-bootstrap.jar','obnovit.bat'){ $w.DownloadFile("$repo/client/$f","$mc\$f") }
  $auto=$false
  if($e.Kind -eq 'prism'){ $set=[ordered]@{ PreLaunchCommand=$hook; OverrideCommands='true' }; if(-not $ready){ $set['name']=$newName }; Set-Cfg "$dst\instance.cfg" $set; $auto=$true }
  elseif($e.Kind -eq 'atl'){ $auto=Set-Atl "$mc\instance.json" }
  $e.Path=$dst; $java=Find-Java $e
  if(-not $java){ Say 'Java для проверки не нашлась. Запусти игру один раз, закрой её и запусти этот батник снова.' Yellow }
  else {
    Say '[3/3] Первое обновление и проверка, около минуты.'
    $env:INST_JAVA=$java; $log="$mc\obnovlenie.log"; $ErrorActionPreference='Continue'; $out=& "$mc\obnovit.bat" 2>&1 | % { "$_" }; $ErrorActionPreference='Stop'; [IO.File]::WriteAllLines($log,[string[]]$out)
    $ok=[bool]($out -match 'Finished successfully'); $new=@($out -match '\) Downloaded ')
    $ru=$ok -and (Test-Path -LiteralPath "$mc\resourcepacks\Superior-RU-2.0.2.zip") -and [bool](Select-String -LiteralPath "$mc\options.txt" -Pattern "^lang:ru_ru" -Quiet -EA 0)
    $dbl=@(Get-Doubles "$mc\mods")
    Say ''
    if($ok){ Say "РАБОТАЕТ. Скачано файлов: $($new.Count), модов в сборке: $(@(Get-ChildItem -LiteralPath "$mc\mods" -Filter *.jar).Count)." Green } else { Say "ОБНОВЛЕНИЕ НЕ ПРОШЛО. Скинь файл $log" Red }
    if($dbl.Count){ Say 'Один и тот же мод лежит в двух версиях, игра может не запуститься. Скинь этот список:' Red; $dbl | % { Say "  $($_.Name): $($_.Value -join ' и ')" Red } }
    if($ru){ Say "Перевод на русский включён." Green } elseif($ok){ Say "Перевод не нашёлся, игра будет на английском." Yellow }
  }
  Say ''
  if($auto){ Say 'Дальше сборка обновляется сама при каждом запуске.' Green }
  elseif($e.Launcher -eq 'Modrinth'){
    if(-not $T){ try{ Set-Clipboard $hook }catch{} }
    Say 'Чтобы Modrinth обновлял сборку сам, сделай один раз:' Yellow
    Say '  1. Открой сборку, шестерёнка (настройки), раздел Launch hooks.'; Say '  2. Включи Custom launch hooks.'; Say "  3. В поле Pre-launch вставь (Ctrl+V, уже скопировано): $hook"
  } else { Say 'Этот лаунчер не умеет обновлять сборку сам. Когда выйдет обновление, закрой игру и запусти этот батник снова.' Yellow }
  Say "Открой лаунчер и запускай «$show»." Cyan
} catch { Say "НЕ ВЫШЛО: $($_.Exception.Message)" Red }
