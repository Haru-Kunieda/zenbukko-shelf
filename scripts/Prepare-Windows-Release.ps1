param([Parameter(Mandatory=$true)][ValidatePattern('^\d+\.\d+\.\d+$')][string]$Version)
$ErrorActionPreference='Stop'
$Root=Split-Path -Parent $PSScriptRoot
$Win=Join-Path $Root 'windows'
$Downloads=Join-Path $Root 'downloads'
$Manifest=Join-Path $Downloads 'latest-windows.json'
$Old=Get-Content -Raw -Encoding UTF8 -LiteralPath $Manifest|ConvertFrom-Json
if([version]$Version -le [version]$Old.version){throw 'Choose a newer version.'}
$Zip=Join-Path $Downloads ('Zenbukko-Shelf-Windows-v'+$Version+'.zip')
if(Test-Path -LiteralPath $Zip){throw 'Release already exists.'}
$Files=@('ui\app.js','ui\icon.svg','ui\index.html','ui\style.css','auth.cjs','backend-source.zip','icon.ico','Launch.vbs','Login.cmd','Login.vbs','README-Windows.txt','server.cjs','Setup-CUDA.cmd','Setup.cmd','Setup.ps1','ocr-constraints.txt','Update.cmd','Update.ps1','version.json')
$Read=Join-Path $Root 'README.md'
$ReadText=Get-Content -Raw -Encoding UTF8 -LiteralPath $Read
if($ReadText -notmatch [regex]::Escape($Old.sha256)){throw 'README has no previous release hash.'}
$Stage=Join-Path ([IO.Path]::GetTempPath()) ('zenbukko-release-'+[Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $Stage|Out-Null
foreach($File in $Files){
 $Source=Join-Path $Win $File
 if(-not (Test-Path -LiteralPath $Source -PathType Leaf)){throw "Missing: $File"}
 $Destination=Join-Path $Stage $File
 New-Item -ItemType Directory -Path (Split-Path -Parent $Destination) -Force|Out-Null
 Copy-Item -LiteralPath $Source -Destination $Destination
}
[IO.File]::WriteAllText((Join-Path $Stage 'version.json'),(@{version=$Version}|ConvertTo-Json),[Text.UTF8Encoding]::new($false))
foreach($File in @('server.cjs','auth.cjs','ui\app.js')){& node --check (Join-Path $Stage $File);if($LASTEXITCODE -ne 0){throw "Invalid JavaScript: $File"}}
foreach($File in @('Setup.ps1','Update.ps1')){$t=$null;$e=$null;[void][System.Management.Automation.Language.Parser]::ParseFile((Join-Path $Stage $File),[ref]$t,[ref]$e);if($e.Count){throw "Invalid PowerShell: $File"}}
Compress-Archive -Path (Join-Path $Stage '*') -DestinationPath $Zip
$Hash=(Get-FileHash -LiteralPath $Zip -Algorithm SHA256).Hash
$Backend=(Get-FileHash -LiteralPath (Join-Path $Stage 'backend-source.zip') -Algorithm SHA256).Hash
if($Backend -ne $Old.backendSha256){Write-Warning 'Backend changed. Existing installations require a separate migration path; the updater will refuse this release.'}
Copy-Item -LiteralPath (Join-Path $Stage 'version.json') -Destination (Join-Path $Win 'version.json') -Force
[IO.File]::WriteAllText($Manifest,(@{version=$Version;sha256=$Hash;backendSha256=$Backend}|ConvertTo-Json),[Text.UTF8Encoding]::new($false))
$ReadText=$ReadText.Replace('v'+$Old.version,'v'+$Version).Replace($Old.sha256,$Hash)
[IO.File]::WriteAllText($Read,$ReadText,[Text.UTF8Encoding]::new($false))
Write-Host "Release staged: $Zip"
Write-Host "SHA256: $Hash"
Write-Host 'Review the diff and test the package before committing and pushing it. Commit the manifest, ZIP, README and source together.'
