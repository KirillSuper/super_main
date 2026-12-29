@echo off
title Superior GIT
powershell -NoProfile -ExecutionPolicy Bypass -Command "[Console]::OutputEncoding=[Text.Encoding]::UTF8; [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; $w=New-Object Net.WebClient; $w.Encoding=[Text.Encoding]::UTF8; $u=$env:SUP_URL; if(-not $u){$u='https://raw.githubusercontent.com/KirillSuper/super_main/main/client/ustanovka.ps1'}; try{ $s=$w.DownloadString($u) }catch{ Write-Host 'No connection to GitHub:' $_.Exception.Message; exit 1 }; iex $s"
if not defined SUP_TEST pause
