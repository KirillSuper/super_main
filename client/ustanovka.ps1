$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$repo='https://raw.githubusercontent.com/KirillSuper/super_main/main'; $newName='Superior GIT'; $hook='cmd /c obnovit.bat'
$T=$env:SUP_TEST; $app=$env:APPDATA; $loc=$env:LOCALAPPDATA; $usr=$env:USERPROFILE; if($T){ $app=$loc=$usr=$T }
# папка загрузок может быть перенесена на другой диск
$dl="$usr\Downloads"; if(-not $T){ try{ $x=(Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders")."{374DE290-123F-4565-9164-39C4925E467B}"; if($x -and (Test-Path -LiteralPath $x)){ $dl=$x } }catch{} }
Add-Type -A System.IO.Compression; Add-Type -A System.IO.Compression.FileSystem
# Сам обновлятор берём по прямой ссылке: GitHub API отвечает 403, если с одного адреса много запросов.
function Add-Installer($mc){
  $j="$mc\packwiz-installer.jar"; if(Test-Path -LiteralPath $j){ return }
  try{ (New-Object Net.WebClient).DownloadFile('https://github.com/packwiz/packwiz-installer/releases/download/v0.5.14/packwiz-installer.jar',"$j.tmp"); if((Get-FileHash -LiteralPath "$j.tmp").Hash -eq 'c9f646908d340d84773948a9a7d98bc1dae250d35e1016dc6e2b8459760b5598'){ [IO.File]::Move("$j.tmp",$j) } } catch {}
  if(Test-Path -LiteralPath "$j.tmp"){ [IO.File]::Delete("$j.tmp") }
}
function Say($s,$c='Gray'){ Write-Host $s -ForegroundColor $c }
function Get-Entry($mc,$launcher,$base,$dir){
  if(-not (Test-Path -LiteralPath "$mc\mods") -or (Test-Path -LiteralPath "$mc\server.properties")){ return }
  if(-not (Get-ChildItem -LiteralPath "$mc\mods" -Filter 'superior_lib*.jar' -EA 0)){ return }
  $mc=(Get-Item -LiteralPath $mc -Force).FullName; $up=Split-Path $mc; if(Test-Path -LiteralPath "$up\.sup-novaya"){ return }; $leaf=Split-Path $mc -Leaf; $kind='plain'; $path=$mc
  if($leaf -in 'minecraft','.minecraft' -and (Test-Path -LiteralPath "$up\instance.cfg")){ $kind='prism'; $path=$up; if(-not $dir){ $dir=Split-Path $up; $base=Split-Path $dir } }
  elseif((Test-Path -LiteralPath "$mc\instance.json") -and [regex]::IsMatch([IO.File]::ReadAllText("$mc\instance.json"),'"launcher"\s*:\s*\{')){ $kind='atl'; $launcher='ATLauncher' }
  elseif($leaf -eq 'instance' -or $leaf -in 'minecraft','.minecraft' -and (Test-Path -LiteralPath "$up\instance.json")){ $path=$up }
  if($mc -match '\\(ModrinthApp|com\.modrinth\.theseus)\\'){ $launcher='Modrinth' }
  [pscustomobject]@{Name=(Split-Path $path -Leaf);Path=$path;Mc=$mc;Base=$base;Dir=$dir;Kind=$kind;Launcher=$launcher;Git=(Test-Path -LiteralPath "$mc\obnovit.bat")}
}
function Get-Under($dir,$launcher,$base){
  if(Test-Path -LiteralPath $dir){ foreach($d in Get-ChildItem -LiteralPath $dir -Directory -EA 0){ foreach($s in '','\minecraft','\.minecraft','\instance'){ Get-Entry ($d.FullName+$s) $launcher $base $dir } } }
}
function Get-InstDir($b){
    $dir="$b\instances"
    foreach($c in 'freesmlauncher.cfg','prismlauncher.cfg','polymc.cfg','multimc.cfg'){ if(Test-Path -LiteralPath "$b\$c"){ $m=[regex]::Match([IO.File]::ReadAllText("$b\$c"),'(?m)^InstanceDir=(.+?)\r?$'); if($m.Success){ $v=$m.Groups[1].Value.Trim('"').Replace('\\','\').Replace('/','\'); if([IO.Path]::IsPathRooted($v)){ $dir=$v } else { $dir="$b\$v" } } } }
    $dir
}
function Get-Known {
  $prism=@(if($T){ $T } else { foreach($n in 'FreesmLauncher','PrismLauncher','PolyMC','MultiMC'){ "$app\$n" } })
  foreach($b in $prism){ if(Test-Path -LiteralPath $b){
    Get-Under (Get-InstDir $b) (Split-Path $b -Leaf) $b } }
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
function Get-Zip {
  # если рядом или в Загрузках уже лежит архив 2.0.2, берём его, иначе качаем
  $here=(Get-Location).Path; $dirs=@($env:SUP_ZIP,$here,(Split-Path $here),$dl,"$usr\Desktop","$usr\OneDrive\Desktop") | ? { $_ }
  foreach($d in $dirs){ foreach($q in $d,"$d\Telegram Desktop"){ foreach($f in @(Get-ChildItem -LiteralPath $q -Filter "*uperior*.zip" -File -EA 0)){ if(Test-Zip $f.FullName){ return $f.FullName } } } }
  # 2.0.2 автор с CurseForge убрал: берём официальную 2.0.3 и доводим до 2.0.2 файлом do-2.0.2.zip
  $o="$loc\Superior-v2.0.3.zip"; $sha='D309F36B2CB04AA8273E2A6486ADD67DB3F92484'; $u='https://edge.forgecdn.net/files/10427/329/Superior-v2.0.3.zip'
  for($i=1;$i -le 4;$i++){
    if((Test-Path -LiteralPath $o) -and (Get-Item -LiteralPath $o).Length -ge 183830558){ if((Get-FileHash -LiteralPath $o -Algorithm SHA1).Hash -eq $sha){ return $o }; [IO.File]::Delete($o) }
    Say 'Качаю основу сборки с CurseForge, 175 МБ.'
    $ErrorActionPreference='Continue'
    try{ if(Get-Command curl.exe -EA 0){ & curl.exe -fL -C - --retry 3 --connect-timeout 20 -# -o $o $u | Out-Null } else { (New-Object Net.WebClient).DownloadFile($u,$o) } }catch{ Say "  $($_.Exception.Message)" Yellow } finally { $ErrorActionPreference='Stop' }
  }
  throw 'Основа с CurseForge не скачалась. Проверь интернет (или включи VPN) и запусти батник снова, он продолжит.'
}
function Test-Zip($f){
  Add-Type -A System.IO.Compression.FileSystem
  try{ $z=[IO.Compression.ZipFile]::OpenRead($f); try{ $e=$z.GetEntry('manifest.json'); if(-not $e){ return $false }; $r=New-Object IO.StreamReader $e.Open(); $m=$r.ReadToEnd() | ConvertFrom-Json; $r.Close(); return ($m.name -eq 'Superior' -and $m.version -match '2\.0\.2') } finally { $z.Dispose() } }catch{ return $false }
}
function Expand-Base($zip,$mc){
  $z=[IO.Compression.ZipFile]::OpenRead($zip); $root=[IO.Path]::GetFullPath($mc)
  try{ foreach($e in $z.Entries){ if(-not $e.Name -or -not $e.FullName.StartsWith('overrides/')){ continue }
    $o=[IO.Path]::GetFullPath("$root\"+$e.FullName.Substring(10).Replace('/','\')); if(-not $o.StartsWith("$root\")){ continue }
    [void][IO.Directory]::CreateDirectory((Split-Path $o)); [IO.Compression.ZipFileExtensions]::ExtractToFile($e,$o,$true) } } finally { $z.Dispose() }
}
function Set-202($mc){
  $f="$mc\do-2.0.2.zip"; (New-Object Net.WebClient).DownloadFile("$repo/client/baza/do-2.0.2.zip",$f); Expand-Base $f $mc
  $z=[IO.Compression.ZipFile]::OpenRead($f); try{ $r=New-Object IO.StreamReader $z.GetEntry('udalit.txt').Open(); $l=$r.ReadToEnd() -split "`n"; $r.Close() } finally { $z.Dispose() }
  foreach($n in $l){ if($n.Trim()){ $p="$mc\"+$n.Trim().Replace('/','\'); if(Test-Path -LiteralPath $p){ [IO.File]::Delete($p) } } }; [IO.File]::Delete($f)
}
function Get-Java17($to){
  if(Test-Path -LiteralPath $to){ $j=Get-ChildItem -LiteralPath $to -Recurse -Filter java.exe -EA 0 | select -First 1 -Expand FullName; if($j){ return $j } }
  Say 'Качаю Java 17 (около 45 МБ, официальная сборка Eclipse Temurin).'; [void][IO.Directory]::CreateDirectory($to)
  (New-Object Net.WebClient).DownloadFile('https://api.adoptium.net/v3/binary/latest/17/ga/windows/x64/jre/hotspot/normal/eclipse',"$to\java.zip")
  [IO.Compression.ZipFile]::ExtractToDirectory("$to\java.zip",$to); [IO.File]::Delete("$to\java.zip")
  Get-ChildItem -LiteralPath $to -Recurse -Filter java.exe | select -First 1 -Expand FullName
}
# Эти моды авторы разрешают качать только со своей страницы: берём из уже стоящей сборки или из Загрузок
function Get-Manual($mc){
  $wc=New-Object Net.WebClient; $wc.Encoding=[Text.Encoding]::UTF8
  $all=@($wc.DownloadString("$repo/client/baza/ruchnye.txt") -split "`n" | ? { $_.Trim() } | % { $a=$_.Trim() -split "`t"; [pscustomobject]@{Dir=$a[0];Name=$a[1];Sha=$a[2];Size=[long]$a[3];Url=$a[4]} })
  $from=@(@(Get-Known) | % { "$($_.Mc)\mods"; "$($_.Mc)\resourcepacks" }) + @((Get-Location).Path,"$((Get-Location).Path)\mody",$dl)
  $look={ foreach($d in $from){ if(-not (Test-Path -LiteralPath $d)){ continue }; foreach($f in Get-ChildItem -LiteralPath $d -File -EA 0){ foreach($m in @($left | ? Size -eq $f.Length)){ try{ if((Get-FileHash -LiteralPath $f.FullName -Algorithm SHA1).Hash -eq $m.Sha){ [void][IO.Directory]::CreateDirectory("$mc\$($m.Dir)"); Copy-Item -LiteralPath $f.FullName "$mc\$($m.Dir)\$($m.Name)" -Force } }catch{} } } } }
  $miss={ @($all | ? { $p="$mc\$($_.Dir)\$($_.Name)"; -not (Test-Path -LiteralPath $p) -or (Get-Item -LiteralPath $p).Length -ne $_.Size }) }
  $left=@(& $miss); if($left.Count){ & $look; $left=@(& $miss) }
  if(-not $left.Count){ return }
  if($T){ throw "Не хватает $($left.Count) модов." }
  Say "Осталось $($left.Count) модов, которые авторы отдают только со своих страниц CurseForge." Yellow
  Say 'Сейчас будут открываться страницы в браузере, скачивание там начинается само. Файлы заберу из Загрузок. Если браузер спросит, разреши скачивать несколько файлов.' Yellow
  [void](Read-Host 'Нажми Enter, чтобы открыть первые')
  while($left.Count){
    $part=@($left | select -First 6); $part | % { Start-Process $_.Url; Start-Sleep -Milliseconds 700 }; $end=(Get-Date).AddMinutes(3)
    do{ Start-Sleep 3; & $look; $left=@(& $miss); Write-Host "`r  осталось $($left.Count)   " -NoNewline }while((Get-Date) -lt $end -and @($part | ? { $left -contains $_ }).Count)
    Write-Host ''; $bad=@($part | ? { $left -contains $_ })
    if($bad.Count){ Say 'Эти ещё не скачались:' Yellow; $bad | % { Say "  $($_.Name)  $($_.Url)" }; if((Read-Host 'Enter: открыть их снова, 0: выйти (при следующем запуске продолжу)') -eq '0'){ throw 'Остановлено. Запусти батник снова, скачанное не потеряется.' } }
  }
}
function New-Superior {
  $can=@()
  foreach($n in 'FreesmLauncher','PrismLauncher','PolyMC','MultiMC'){ if(Test-Path -LiteralPath "$app\$n"){ $can+=[pscustomobject]@{Name=$n;Kind='prism';Base="$app\$n"} } }
  foreach($n in 'ModrinthApp','com.modrinth.theseus'){ if((Test-Path -LiteralPath "$app\$n") -and -not ($can | ? Name -eq 'Modrinth')){ $can+=[pscustomobject]@{Name='Modrinth';Kind='mrpack';Base="$app\$n"} } }
  if(Test-Path -LiteralPath "$app\ATLauncher"){ $can+=[pscustomobject]@{Name='ATLauncher';Kind='mrpack';Base="$app\ATLauncher"} }
  if(Test-Path -LiteralPath "$usr\curseforge"){ $can+=[pscustomobject]@{Name='CurseForge';Kind='mrpack';Base="$usr\curseforge"} }
  if(-not $can.Count){ throw 'Не нашёл лаунчер, в который можно поставить сборку. Поставь Prism Launcher (prismlauncher.org), открой его один раз, войди в аккаунт и запусти этот батник снова.' }
  $l=$can[0]
  if($env:SUP_LAUNCH){ $l=@($can | ? Name -eq $env:SUP_LAUNCH)[0] }
  elseif($can.Count -gt 1){ Say 'В какой лаунчер ставить?'; for($i=0;$i -lt $can.Count;$i++){ Say "  $($i+1). $($can[$i].Name)" }; $n=0; while($n -lt 1 -or $n -gt $can.Count){ [void][int]::TryParse((Read-Host 'Номер'),[ref]$n) }; $l=$can[$n-1] }
  Say "Ставлю с нуля: $($l.Name)" Green
  $zip=Get-Zip; Say "Основа: $zip"
  if($l.Kind -eq 'prism'){
    $dir=Get-InstDir $l.Base; $path="$dir\$newName"; $mc="$path\minecraft"; $jdir="$($l.Base)\java\superior-17"
  } else { $path="$usr\Superior-ustanovka"; $mc="$path\sborka"; $jdir="$path\java" }
  if((Test-Path -LiteralPath $path) -and -not (Test-Path -LiteralPath "$path\.sup-novaya")){ throw "Папка $path уже есть. Переименуй её и запусти снова." }
  [void][IO.Directory]::CreateDirectory($mc); Test-Space $path 5GB; [IO.File]::WriteAllText("$path\.sup-novaya",'')
  Say '[1/4] Распаковываю основу.'; Expand-Base $zip $mc; if($zip -like '*-v2.0.3.zip'){ Set-202 $mc }; [IO.File]::Delete("$mc\.superior-git")
  $java=Get-Java17 $jdir
  Say '[2/4] Качаю моды основы, это несколько минут.'
  $boot="$mc\packwiz-installer-bootstrap.jar"; (New-Object Net.WebClient).DownloadFile("$repo/client/packwiz-installer-bootstrap.jar",$boot); Add-Installer $mc; $nu=@(if(Test-Path -LiteralPath "$mc\packwiz-installer.jar"){'--bootstrap-no-update'})
  $good=$false; $log="$mc\ustanovka.log"
  for($try=1;$try -le 4 -and -not $good;$try++){
    if($try -gt 1){ Say "  сеть подвела, пробую ещё раз ($try из 4)" Yellow }
    Push-Location -LiteralPath $mc; $ErrorActionPreference='Continue'
    try{ & $java -jar packwiz-installer-bootstrap.jar @nu -g -s client --meta-file packwiz-baza.json "$repo/client/baza/pack.toml" 2>&1 | % { $s="$_"; [IO.File]::AppendAllText($log,"$s`r`n"); if($s -match '^\((\d+)/(\d+)\)'){ Write-Host "`r  $($Matches[1]) из $($Matches[2])   " -NoNewline }; if($s -match 'Finished successfully'){ $good=$true } } } finally { $ErrorActionPreference='Stop'; Pop-Location }
    Write-Host ''
  }
  if(-not $good){ throw "Основа не докачалась. Запусти батник снова, он продолжит. Если повторится, скинь файл $log" }
  Say '[3/4] Проверяю моды, которые качаются отдельно.'; Get-Manual $mc
  if($l.Kind -eq 'prism'){
    $ram=[int]((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory/1GB); $max=$(if($ram -ge 23){10240}elseif($ram -ge 15){8192}else{6144})
    $utf=New-Object Text.UTF8Encoding $false
    [IO.File]::WriteAllText("$path\mmc-pack.json",'{"components":[{"important":true,"uid":"net.minecraft","version":"1.20.1"},{"uid":"net.minecraftforge","version":"47.4.29"}],"formatVersion":1}',$utf)
    [IO.File]::WriteAllLines("$path\instance.cfg",[string[]]@('[General]','ConfigVersion=1.2','InstanceType=OneSix','iconKey=default',"name=$newName",'OverrideMemory=true','MinMemAlloc=4096',"MaxMemAlloc=$max",'OverrideJavaLocation=true','AutomaticJava=false','IgnoreJavaCompatibility=true',"JavaPath=$($java.Replace('\','/') -replace 'java\.exe$','javaw.exe')"),$utf)
  }
  [pscustomobject]@{Name=$newName;Path=$path;Mc=$mc;Base=$l.Base;Dir=(Split-Path $path);Kind=$(if($l.Kind -eq 'prism'){'prism'}else{'mrpack'});Launcher=$l.Name;Git=$false;New=$true;Java=$java}
}
function New-Mrpack($e){
  # Modrinth и ATLauncher берут mrpack, приложение CurseForge: zip со своим manifest.json
  $cf=$e.Launcher -eq 'CurseForge'; $o="$($e.Path)\Superior GIT.$(if($cf){'zip'}else{'mrpack'})"; if(Test-Path -LiteralPath $o){ [IO.File]::Delete($o) }
  Add-Type -A System.IO.Compression; $z=[IO.Compression.ZipFile]::Open($o,'Create')
  try{ $w=New-Object IO.StreamWriter $z.CreateEntry($(if($cf){'manifest.json'}else{'modrinth.index.json'})).Open(); $w.Write($(if($cf){'{"minecraft":{"version":"1.20.1","modLoaders":[{"id":"forge-47.4.29","primary":true}]},"manifestType":"minecraftModpack","manifestVersion":1,"name":"Superior GIT","version":"2.0.2","author":"","files":[],"overrides":"overrides"}'}else{'{"formatVersion":1,"game":"minecraft","versionId":"2.0.2","name":"Superior GIT","files":[],"dependencies":{"minecraft":"1.20.1","forge":"47.4.29"}}'})); $w.Close()
    $n=$e.Mc.Length+1; foreach($f in Get-ChildItem -LiteralPath $e.Mc -Recurse -File -Force){ $lv=$(if($f.Extension -in '.jar','.zip'){'NoCompression'}else{'Fastest'}); [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z,$f.FullName,'overrides/'+$f.FullName.Substring($n).Replace('\','/'),$lv) } } finally { $z.Dispose() }
  $o
}

try {
  Say '=== Superior с автообновлением ===' Cyan
  if(-not $T){ while(Get-Process -Name freesmlauncher,prismlauncher,polymc,multimc,ATLauncher -EA 0){ Say 'Закрой лаунчер и игру, потом нажми Enter.' Yellow; [void](Read-Host) } }
  Say 'Ищу сборку в лаунчерах.'
  $all=@(Get-Known)
  $fresh=[bool]$env:SUP_NEW
  if(-not $all.Count -and -not $fresh){ Say 'В обычных местах нет, ищу по всем дискам. Это может занять пару минут.' Yellow; $all=@(Get-Scan) }
  $all=@($all | sort Mc -Unique)
  if(-not $all.Count -and -not $fresh){
    if($T){ throw 'Не нашёл Superior.' }
    $p=(Read-Host 'Superior не нашёл. Enter: поставить с нуля. Или перетащи сюда папку сборки (где лежит mods) и нажми Enter').Trim(' "')
    if(-not $p){ $fresh=$true } else { $all=@(foreach($s in '','\minecraft','\.minecraft','\instance'){ Get-Entry ($p+$s) 'указано вручную' }); if(-not $all.Count){ throw 'В этой папке нет Superior.' } }
  }
  # где автообновление уже стоит, исходную сборку того же лаунчера не предлагаем
  $done=@($all | ? Git | % Launcher); $all=@($all | ? { $_.Git -or $done -notcontains $_.Launcher })
  $e=$null; if($all.Count){ $e=$all[0] }
  if(-not $fresh -and ($all.Count -gt 1 -or (-not $T -and -not $all[0].Git))){ Say 'Нашёл сборку. С какой работаем?'; for($i=0;$i -lt $all.Count;$i++){ Say ("  {0}. {1}  [{2}]{3}  {4}" -f ($i+1),$all[$i].Name,$all[$i].Launcher,$(if($all[$i].Git){' уже с обновлением'}),$all[$i].Path) }; Say '  0. Поставить новую с нуля'; $n=-1; while($n -lt 0 -or $n -gt $all.Count){ if(-not [int]::TryParse((Read-Host 'Номер'),[ref]$n)){ $n=-1 } }; if($n){ $e=$all[$n-1] }else{ $fresh=$true } }
  if($fresh){ $e=New-Superior; if(-not $e){ return } }
  Say "Сборка: $($e.Name) [$($e.Launcher)]" Green
  while(Test-Busy $e.Mc){ if($T){ throw 'Игра открыта.' }; Say 'Игра ещё открыта. Закрой её и нажми Enter.' Yellow; [void](Read-Host) }
  $ready=$e.Git; $mc=$e.Mc; $dst=$e.Path; $show=$e.Name
  if($e.New){ Say '[4/4] Наши моды, перевод и графика.' }
  elseif($ready){ Say 'Автообновление тут уже есть, ничего не копирую, только проверяю.' Green }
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
  if(-not $e.New){ Say '[2/3] Качаю файлы обновления и настраиваю запуск.' }
  $w=New-Object Net.WebClient; foreach($f in 'packwiz-installer-bootstrap.jar','obnovit.bat'){ $w.DownloadFile("$repo/client/$f","$mc\$f") }; Add-Installer $mc
  $auto=$false
  if($e.Kind -eq 'prism'){ $set=[ordered]@{ PreLaunchCommand=$hook; OverrideCommands='true' }; if(-not $ready -and -not $e.New){ $set['name']=$newName }; Set-Cfg "$dst\instance.cfg" $set; $auto=$true }
  elseif($e.Kind -eq 'atl'){ $auto=Set-Atl "$mc\instance.json" }
  $e.Path=$dst; $java=$(if($e.New){ $e.Java }else{ Find-Java $e })
  if(-not $java){ Say 'Java для проверки не нашлась. Запусти игру один раз, закрой её и запусти этот батник снова.' Yellow }
  else {
    if(-not $e.New){ Say '[3/3] Первое обновление и проверка, около минуты.' }
    $env:INST_JAVA=$java; $log="$mc\obnovlenie.log"; $ErrorActionPreference='Continue'; $out=& "$mc\obnovit.bat" 2>&1 | % { "$_" }; $ErrorActionPreference='Stop'; [IO.File]::WriteAllLines($log,[string[]]$out)
    $ok=[bool]($out -match 'Finished successfully'); $new=@($out -match '\) Downloaded ')
    $ru=$ok -and (Test-Path -LiteralPath "$mc\resourcepacks\Superior-RU-2.0.2.zip") -and [bool](Select-String -LiteralPath "$mc\options.txt" -Pattern "^lang:ru_ru" -Quiet -EA 0)
    $dbl=@(Get-Doubles "$mc\mods")
    Say ''
    if($ok){ Say "РАБОТАЕТ. Скачано файлов: $($new.Count), модов в сборке: $(@(Get-ChildItem -LiteralPath "$mc\mods" -Filter *.jar).Count)." Green } else { Say "ОБНОВЛЕНИЕ НЕ ПРОШЛО. Скинь файл $log" Red }
    if($dbl.Count){ Say 'Один и тот же мод лежит в двух версиях, игра может не запуститься. Скинь этот список:' Red; $dbl | % { Say "  $($_.Name): $($_.Value -join ' и ')" Red } }
    if($ru){ Say "Перевод на русский включён." Green } elseif($ok){ Say "Перевод не нашёлся, игра будет на английском." Yellow }
  }
  if($e.New){
    if(-not $ok){ return }
    $q="$loc\Superior-v2.0.3.zip"; if(Test-Path -LiteralPath $q){ [IO.File]::Delete($q) }
    [IO.File]::Delete("$mc\packwiz-baza.json"); [IO.File]::Delete("$mc\ustanovka.log")
    if($e.Kind -eq 'mrpack'){
      Say 'Собираю файл для лаунчера, пара минут.'; $pk=New-Mrpack $e
      Say "Готово: $pk" Green
      if($e.Launcher -eq 'Modrinth'){ Say '  1. Сейчас откроется Modrinth, нажми Install (если нет: плюс, From file, и выбери этот файл).'; if(-not $T){ try{ Start-Process $pk }catch{} } }
      else { if($e.Launcher -eq 'CurseForge'){ Say '  1. CurseForge: Minecraft, Create Custom Profile, внизу Import, выбери этот файл.' }else{ Say '  1. ATLauncher: Instances, Import, выбери этот файл.' }; if(-not $T){ Start-Process explorer.exe "/select,`"$pk`"" } }
      Say '  2. Когда поставится, закрой лаунчер и запусти этот батник ещё раз: он включит автообновление.'; Say "  3. Потом папку $($e.Path) можно удалить."; return
    }
    [IO.File]::Delete("$dst\.sup-novaya")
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
