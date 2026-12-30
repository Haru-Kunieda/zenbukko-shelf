param([string]$Root = $PSScriptRoot)
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
$Root=[IO.Path]::GetFullPath($Root)
$Base='https://raw.githubusercontent.com/Haru-Kunieda/zenbukko-shelf/main/downloads'
$Origin='http://127.0.0.1:18787'
$manifestText=& curl.exe -fsSL --connect-timeout 8 --max-time 30 "$Base/latest-windows.json"
if($LASTEXITCODE -ne 0){throw 'Could not retrieve GitHub update information.'}
$manifest=($manifestText -join "`n") | ConvertFrom-Json
if($manifest.version -notmatch '^\d+\.\d+\.\d+$' -or $manifest.sha256 -notmatch '^[a-fA-F0-9]{64}$' -or $manifest.backendSha256 -notmatch '^[a-fA-F0-9]{64}$'){throw 'Invalid release manifest.'}
$current=Get-Content -Raw -LiteralPath (Join-Path $Root 'version.json') | ConvertFrom-Json
if([version]$manifest.version -le [version]$current.version){Write-Host "Already up to date: $($current.version)"; Start-Sleep 3; exit 0}
$backend=Join-Path $Root 'backend-source.zip'
if((Get-FileHash -Algorithm SHA256 -LiteralPath $backend).Hash -ne $manifest.backendSha256){throw 'This release changes the backend. See the GitHub README for migration instructions.'}
$cache=Join-Path $Root ('update-cache\'+[Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $cache -Force|Out-Null
$zip=Join-Path $cache 'release.zip'
$filename='Zenbukko-Shelf-Windows-v'+$manifest.version+'.zip'
Write-Host "Downloading version $($manifest.version)..."
& curl.exe -fsSL --connect-timeout 8 --max-time 120 "$Base/$filename" -o $zip
if($LASTEXITCODE -ne 0){throw 'Could not download GitHub release.'}
if((Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash -ne $manifest.sha256){throw 'Release checksum mismatch. No files were changed.'}
$files=@('ui\app.js','ui\icon.svg','ui\index.html','ui\style.css','auth.cjs','icon.ico','Launch.vbs','Login.cmd','Login.vbs','README-Windows.txt','server.cjs','Setup-CUDA.cmd','Setup.cmd','Setup.ps1','ocr-constraints.txt','Update.cmd','Update.ps1','version.json')
Add-Type -AssemblyName System.IO.Compression.FileSystem
$z=[IO.Compression.ZipFile]::OpenRead($zip)
try{
 $expected=@($files)+@('backend-source.zip')
 $actual=@($z.Entries|Where-Object {$_.Name}|ForEach-Object {$_.FullName.Replace('/','\')})
 if($actual.Count -ne $expected.Count -or @($actual|Where-Object {$_ -notin $expected}).Count -ne 0 -or @($actual|Select-Object -Unique).Count -ne $actual.Count){throw 'Unexpected release files.'}
}finally{$z.Dispose()}
$stage=Join-Path $cache 'stage'
Expand-Archive -LiteralPath $zip -DestinationPath $stage
if((Get-Content -Raw -LiteralPath (Join-Path $stage 'version.json')|ConvertFrom-Json).version -ne $manifest.version){throw 'Version mismatch.'}
if((Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $stage 'backend-source.zip')).Hash -ne $manifest.backendSha256){throw 'Backend checksum mismatch.'}
$backup=Join-Path $cache 'backup'
New-Item -ItemType Directory -Path $backup|Out-Null
foreach($f in $files){
 $old=Join-Path $Root $f
 if(Test-Path -LiteralPath $old){$dest=Join-Path $backup $f; New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest)|Out-Null; Copy-Item -LiteralPath $old -Destination $dest}
}
# The app checks queued/running jobs and stops only its own server and child processes.
$state=$null
try{$state=Invoke-RestMethod -Uri "$Origin/shelf/status" -TimeoutSec 10}catch{}
if($state){
 if($state.app -ne 'zenbukko-shelf-win'){throw 'Unexpected local app. Close it before updating.'}
 $stop=Invoke-RestMethod -Uri "$Origin/shelf/shutdown" -Method POST -Headers @{Origin=$Origin} -ContentType 'application/json' -Body '{}' -TimeoutSec 15
 if(-not $stop.ok){throw 'Finish any active work before updating.'}
 Start-Sleep -Milliseconds 1200
 try{$probe=Invoke-RestMethod -Uri "$Origin/shelf/status" -TimeoutSec 2}catch{$probe=$null}
 if($probe){throw 'Server is still running. No app files were changed.'}
}
$copied=@()
try{
 foreach($f in $files){$dest=Join-Path $Root $f; $copied+=@($f); New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest)|Out-Null; Copy-Item -LiteralPath (Join-Path $stage $f) -Destination $dest -Force}
}catch{
 foreach($f in $copied){$dest=Join-Path $Root $f;$old=Join-Path $backup $f; if(Test-Path -LiteralPath $old){Copy-Item -LiteralPath $old -Destination $dest -Force}else{if(Test-Path -LiteralPath $dest){Remove-Item -LiteralPath $dest -Force}}}
 throw
}
Write-Host "Updated to $($manifest.version). Your data was not modified."
Start-Process -FilePath (Join-Path $env:WINDIR 'System32\wscript.exe') -ArgumentList ('"'+(Join-Path $Root 'Launch.vbs')+'"') -WindowStyle Hidden
Start-Sleep 3

exit 0
