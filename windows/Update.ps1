param([string]$Root=$PSScriptRoot,[string]$ManifestBase='https://raw.githubusercontent.com/Haru-Kunieda/zenbukko-shelf/refs/heads/main/downloads',[int]$WaitSeconds=14400)
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
$Root=[IO.Path]::GetFullPath($Root)
if($ManifestBase -notmatch '^https://raw\.githubusercontent\.com/Haru-Kunieda/zenbukko-shelf/(?:refs/heads/main|main|[0-9a-f]{40})/downloads$'){throw 'Invalid update source'}
$data=Join-Path $Root 'data'
New-Item -ItemType Directory -Path $data -Force|Out-Null
$statusFile=Join-Path $data 'update-status.json'
$target=''
$lockName='Local\ZenbukkoShelfUpdate-'+[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($Root.ToLowerInvariant())).Replace('/','_').Replace('+','-').TrimEnd('=')
$mutex=[Threading.Mutex]::new($false,$lockName)
$owns=$false
function Get-FileHash([string]$Algorithm,[string]$LiteralPath){
 if($Algorithm -ne 'SHA256'){throw 'Unexpected hash algorithm'}
 $stream=[IO.File]::OpenRead($LiteralPath);$sha=[Security.Cryptography.SHA256]::Create()
 try{return @{Hash=([BitConverter]::ToString($sha.ComputeHash($stream))).Replace('-','')}}finally{$stream.Dispose();$sha.Dispose()}
}
function State($phase,$message){
 $obj=@{phase=$phase;message=$message;target=$target;updated=(Get-Date).ToUniversalTime().ToString('o')}
 $tmp="$statusFile.$PID.tmp";[IO.File]::WriteAllText($tmp,($obj|ConvertTo-Json -Compress),[Text.UTF8Encoding]::new($false));Move-Item -LiteralPath $tmp -Destination $statusFile -Force
 Write-Host "$phase : $message"
}
function Status($origin){try{Invoke-RestMethod -Uri "$origin/shelf/status" -TimeoutSec 5}catch{return $null}}
function Listening($port){$c=[Net.Sockets.TcpClient]::new();try{$t=$c.ConnectAsync('127.0.0.1',$port);return $t.Wait(750) -and $c.Connected}catch{return $false}finally{$c.Dispose()}}
function Busy(){
 foreach($port in @(18789,18787)){
  $origin="http://127.0.0.1:$port";$s=Status $origin
  if(-not $s){if(Listening $port){return $true};continue}
  if($s.app -ne 'zenbukko-shelf-win'){throw 'Unexpected service on Shelf port'}
  if($s.auth.phase -in 'opening','waiting','checking'){return $true}
  if(-not $s.connected){if(Listening 18788){return $true};continue}
  try{$j=Invoke-RestMethod "$origin/api/jobs" -TimeoutSec 10;if($null -eq $j.jobs){return $true};if(@($j.jobs|Where-Object {$_.status -in 'queued','running'}).Count -gt 0){return $true}}catch{return $true}
 }
 return $false
}
function StartShelf(){Remove-Item Env:SHELF_CLIENT_ONLY -ErrorAction SilentlyContinue;Start-Process -FilePath (Join-Path $env:WINDIR 'System32\wscript.exe') -ArgumentList ('"'+(Join-Path $Root 'Launch.vbs')+'"') -WindowStyle Hidden}
try{
 try{$owns=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$owns=$true}
 if(-not $owns){Write-Host 'Another update is running.';exit 0}
 State 'checking' 'Checking GitHub release'
 $manifestText=& curl.exe -fsSL --retry 2 --connect-timeout 8 --max-time 45 "$ManifestBase/latest-windows.json"
 if($LASTEXITCODE -ne 0){throw 'Could not retrieve GitHub update information.'}
 $manifest=($manifestText -join "`n")|ConvertFrom-Json
 if($manifest.version -notmatch '^\d+\.\d+\.\d+$' -or $manifest.sha256 -notmatch '^[a-fA-F0-9]{64}$' -or $manifest.backendSha256 -notmatch '^[a-fA-F0-9]{64}$'){throw 'Invalid release manifest.'}
 $target=$manifest.version
 $current=Get-Content -Raw -LiteralPath (Join-Path $Root 'version.json')|ConvertFrom-Json
 if([version]$target -le [version]$current.version){State 'current' 'Already up to date';exit 0}
 $backend=Join-Path $Root 'backend-source.zip'
 if((Get-FileHash -Algorithm SHA256 -LiteralPath $backend).Hash -ne $manifest.backendSha256){throw 'Backend migration is required. See README.'}
 $cache=Join-Path $Root ('update-cache\release-'+$target+'-'+$manifest.sha256.Substring(0,12))
 New-Item -ItemType Directory -Path $cache -Force|Out-Null
 $zip=Join-Path $cache 'release.zip'
 $filename='Zenbukko-Shelf-Windows-v'+$target+'.zip'
 State 'downloading' 'Preparing verified release'
 if(-not (Test-Path -LiteralPath $zip) -or (Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash -ne $manifest.sha256){
  $part=Join-Path $cache ('release-'+$PID+'.part')
  & curl.exe -fsSL --retry 2 --connect-timeout 8 --max-time 120 "$ManifestBase/$filename" -o $part
  if($LASTEXITCODE -ne 0){throw 'Could not download GitHub release.'}
  if((Get-FileHash -Algorithm SHA256 -LiteralPath $part).Hash -ne $manifest.sha256){throw 'Release checksum mismatch. No app files were changed.'}
  Move-Item -LiteralPath $part -Destination $zip -Force
 }
 $files=@('ui\app.js','ui\icon.svg','ui\index.html','ui\style.css','auth.cjs','icon.ico','Launch.vbs','Login.cmd','Login.vbs','README-Windows.txt','server.cjs','Setup-CUDA.cmd','Setup.cmd','Setup.ps1','ocr-constraints.txt','Update.cmd','Update.ps1','version.json')
 Add-Type -AssemblyName System.IO.Compression.FileSystem
 $z=[IO.Compression.ZipFile]::OpenRead($zip)
 try{$expected=@($files)+@('backend-source.zip');$actual=@($z.Entries|Where-Object {$_.Name}|ForEach-Object {$_.FullName.Replace('/','\')});if($actual.Count -ne $expected.Count -or @($actual|Where-Object {$_ -notin $expected}).Count -ne 0 -or @($actual|Select-Object -Unique).Count -ne $actual.Count){throw 'Unexpected release files.'}}finally{$z.Dispose()}
 $stage=Join-Path $cache ('stage-'+[Guid]::NewGuid().ToString('N'))
 [IO.Compression.ZipFile]::ExtractToDirectory($zip,$stage)
 if((Get-Content -Raw -LiteralPath (Join-Path $stage 'version.json')|ConvertFrom-Json).version -ne $target){throw 'Version mismatch.'}
 if((Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $stage 'backend-source.zip')).Hash -ne $manifest.backendSha256){throw 'Backend checksum mismatch.'}
 $until=(Get-Date).AddSeconds($WaitSeconds)
 while(Busy){State 'waiting' 'Waiting for active downloads or sign-in to finish';if((Get-Date) -ge $until){throw 'Still busy. The verified update is cached; try again later.'};Start-Sleep -Seconds 15}
 $installed=(Get-Content -Raw -LiteralPath (Join-Path $Root 'version.json')|ConvertFrom-Json).version
 if([version]$installed -ge [version]$target){State 'current' 'Already up to date';exit 0}
 $backup=Join-Path $cache ('backup-'+[Guid]::NewGuid().ToString('N'))
 New-Item -ItemType Directory -Path $backup|Out-Null
 foreach($f in $files){$old=Join-Path $Root $f;if(Test-Path -LiteralPath $old){$dest=Join-Path $backup $f;New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest)|Out-Null;Copy-Item -LiteralPath $old -Destination $dest}}
 State 'applying' 'Installing update; your data is preserved'
 $stopped=$false
 try{
  foreach($port in @(18789,18787)){
   $origin="http://127.0.0.1:$port";$s=Status $origin
   if($s){$stop=Invoke-RestMethod -Uri "$origin/shelf/shutdown" -Method POST -Headers @{Origin=$origin} -ContentType 'application/json' -Body '{}' -TimeoutSec 15;if(-not $stop.ok){throw 'Finish active work before updating'};$stopped=$true;Start-Sleep -Milliseconds 1300;if(Listening $port){throw 'Server is still running. No app files were changed.'}}
   elseif(Listening $port){throw 'Shelf service could not be verified'}
  }
  $copied=@()
  try{foreach($f in $files){$dest=Join-Path $Root $f;$copied+=@($f);New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest)|Out-Null;Copy-Item -LiteralPath (Join-Path $stage $f) -Destination $dest -Force}}
  catch{foreach($f in $copied){$dest=Join-Path $Root $f;$old=Join-Path $backup $f;if(Test-Path -LiteralPath $old){Copy-Item -LiteralPath $old -Destination $dest -Force}else{if(Test-Path -LiteralPath $dest){Remove-Item -LiteralPath $dest -Force}}};throw}
 }catch{if($stopped){StartShelf};throw}
 State 'completed' 'Update installed. Your bookshelf and materials are preserved.'
 StartShelf
 Start-Sleep 2
}catch{if($owns){State 'failed' $_.Exception.Message};exit 1}finally{if($owns){$mutex.ReleaseMutex()};$mutex.Dispose()}
exit 0

