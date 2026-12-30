param([switch]$Cuda)
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
$Root=Split-Path -Parent $MyInvocation.MyCommand.Path
$Tools=Join-Path $Root 'tools'
$Backend=Join-Path $Root 'backend'
$Data=Join-Path $Root 'data'
$Cache=Join-Path $Tools 'downloads'
New-Item -ItemType Directory -Force -Path $Tools,$Cache,$Data | Out-Null
function Download-Checked($Url,$Sha,$Name) {
 $File=Join-Path $Cache $Name
 if(-not (Test-Path -LiteralPath $File)){
  Write-Host "Downloading $Name ..."
  $Part="$File.part"
  Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $Part
  if((Get-FileHash -Algorithm SHA256 -LiteralPath $Part).Hash.ToLower() -ne $Sha){throw "Invalid checksum: $Name"}
  Move-Item -LiteralPath $Part -Destination $File
 }
 if((Get-FileHash -Algorithm SHA256 -LiteralPath $File).Hash.ToLower() -ne $Sha){throw "Invalid checksum: $Name"}
 return $File
}
function Extract-Checked($Url,$Sha,$Name,$Dest){
 $Zip=Download-Checked $Url $Sha $Name
 if(-not (Test-Path -LiteralPath $Dest)){Expand-Archive -LiteralPath $Zip -DestinationPath $Dest}
}
function Check-Exit($Action){if($LASTEXITCODE -ne 0){throw "$Action failed (code $LASTEXITCODE)"}}
if(-not [Environment]::Is64BitOperatingSystem){throw 'Windows x64 is required.'}
Write-Host 'Zenbukko Shelf / Zenbukko Windows setup. No administrator privileges required.'
Write-Host 'Download size: approximately 2.5 GB. Allow several GB of extra disk space for materials.'
$NodeDir=Join-Path $Tools 'node'
$Node=Join-Path $NodeDir 'node.exe'
if(-not (Test-Path -LiteralPath $Node)){
 $Nd=Join-Path $Tools 'node-unpack'
 Extract-Checked 'https://nodejs.org/dist/v24.14.0/node-v24.14.0-win-x64.zip' '313fa40c0d7b18575821de8cb17483031fe07d95de5994f6f435f3b345f85c66' 'node-v24.14.0-win-x64.zip' $Nd
 New-Item -ItemType Directory -Force -Path $NodeDir | Out-Null
 Copy-Item -Path (Join-Path $Nd 'node-v24.14.0-win-x64\*') -Destination $NodeDir -Recurse -Force
}
& $Node -v; Check-Exit 'Node'
$env:PATH=$NodeDir+';'+$env:PATH
$Npm=Join-Path $NodeDir 'npm.cmd'
if(-not (Test-Path (Join-Path $Backend 'package.json'))){
 $source=Join-Path $Root 'backend-source.zip'
 if(-not (Test-Path $source)){throw 'backend-source.zip missing'}
 Expand-Archive -LiteralPath $source -DestinationPath $Backend
}
if(-not (Test-Path (Join-Path $Backend 'dist\index.js'))){
 $env:PUPPETEER_SKIP_DOWNLOAD='true'
 Push-Location $Backend
 try{
 & $Npm ci --no-audit --no-fund; Check-Exit 'Backend dependencies'
 & $Npm --prefix web-ui ci --no-audit --no-fund; Check-Exit 'Web UI dependencies'
 & $Npm run build; Check-Exit 'Build'
 }finally{Pop-Location}
}
$Whisper=Join-Path $Tools 'whisper-cpu'
Extract-Checked 'https://github.com/ggml-org/whisper.cpp/releases/download/b5907/whisper-bin-x64.zip' 'ecca07b277d943e9b9f4712856a144b857271a6b333104e511e1988e80db582b' 'whisper-bin-x64.zip' $Whisper
$Exe=Get-ChildItem -LiteralPath $Whisper -Recurse -Filter whisper-cli.exe | Select-Object -First 1
if(-not $Exe){throw 'Whisper executable not found'}
$Bin=Join-Path $Backend 'whisper.cpp\build-cpu\bin'
New-Item -ItemType Directory -Force -Path $Bin | Out-Null
Copy-Item -Path (Join-Path $Exe.DirectoryName '*') -Destination $Bin -Recurse -Force
if($Cuda){
 $Wc=Join-Path $Tools 'whisper-cuda'
 Extract-Checked 'https://github.com/ggml-org/whisper.cpp/releases/download/b5907/whisper-bin-win-cuda-12.4.0-x64.zip' '34f872ce724ca1ff0a4afca481853e5ee74250f8cb22153e499f953562846039' 'whisper-cuda.zip' $Wc
 $ce=Get-ChildItem -LiteralPath $Wc -Recurse -Filter whisper-cli.exe | Select-Object -First 1
 if(-not $ce){throw 'CUDA executable not found'}
 $cb=Join-Path $Backend 'whisper.cpp\build-cuda\bin'
 New-Item -ItemType Directory -Force -Path $cb|Out-Null
 Copy-Item -Path (Join-Path $ce.DirectoryName '*') -Destination $cb -Recurse -Force
}
$Pop=Join-Path $Tools 'poppler'
Extract-Checked 'https://github.com/oschwartz10612/poppler-windows/releases/download/v26.09.0-0/Release-26.09.0-0.zip' '7a6f256a0ddf7536182246a5733331bf4677cbcc34f4663774947ad34556c8d0' 'poppler.zip' $Pop
$pp=Get-ChildItem -LiteralPath $Pop -Recurse -Filter pdftoppm.exe | Select-Object -First 1
if(-not $pp){throw 'Poppler not found'}
$env:PATH=$pp.DirectoryName+';'+$env:PATH
$uvdir=Join-Path $Tools 'uv'
Extract-Checked 'https://github.com/astral-sh/uv/releases/download/0.8.12/uv-x86_64-pc-windows-msvc.zip' '3fb92ce0860db7cb094ddeeb1ac521532fdd3e61d0a130f7bbc6be54caca7c2e' 'uv.zip' $uvdir
$uv=(Get-ChildItem -LiteralPath $uvdir -Recurse -Filter uv.exe | Select-Object -First 1).FullName
$env:UV_PYTHON_INSTALL_DIR=Join-Path $Tools 'python'
$env:UV_CACHE_DIR=Join-Path $Tools 'uv-cache'
$srcdir=Join-Path $Tools 'ndlocr-source'
Extract-Checked 'https://codeload.github.com/ndl-lab/ndlocr-lite/zip/7c50c338a5324edfb3e441e7b2310878f5e0b494' '454123f2a02aa5e973e175ab468fca73ba63206b2c6c950eee4a178cb3bf8a46' 'ndlocr-source.zip' $srcdir
$src=Join-Path $srcdir 'ndlocr-lite-7c50c338a5324edfb3e441e7b2310878f5e0b494'
$venv=Join-Path $Tools 'ocr-venv'; $ocr=Join-Path $venv 'Scripts\ndlocr-lite.exe'
if(-not (Test-Path $ocr)){
 & $uv venv --python 3.12.11 $venv; Check-Exit 'Python environment'
 & $uv pip install --python (Join-Path $venv 'Scripts\python.exe') --constraint (Join-Path $Root 'ocr-constraints.txt') $src; Check-Exit 'OCR packages'
}
$env:ZENBUKKO_NDLOCR_CMD=$ocr
$env:ZENBUKKO_WHISPER_BACKEND=if($Cuda){'auto'}else{'cpu'}
$env:ZENBUKKO_SESSION_PATH=Join-Path $Data 'session.json'
$env:OUTPUT_DIR=Join-Path $Data 'downloads'
Push-Location $Backend
try{
 & $Node --input-type=module -e "import {downloadWhisperModel} from './dist/whisper/models.js'; await downloadWhisperModel('large-v3-turbo-q5_0'); await downloadWhisperModel('large-v3-turbo')"; Check-Exit 'Whisper models'
 & $Node dist/index.js doctor --model large-v3-turbo-q5_0 --json; Check-Exit 'Diagnostic'
}finally{Pop-Location}
$Shell=New-Object -ComObject WScript.Shell
$Desktop=[Environment]::GetFolderPath('Desktop')
$Shortcut=$Shell.CreateShortcut((Join-Path $Desktop 'Zenbukko Shelf.lnk'))
$Shortcut.TargetPath=Join-Path $env:WINDIR 'System32\wscript.exe'
$Shortcut.Arguments='"'+(Join-Path $Root 'Launch.vbs')+'"'
$Shortcut.WorkingDirectory=$Root
$Icon=Join-Path $Root 'icon.ico'
if(Test-Path $Icon){$Shortcut.IconLocation=$Icon}
$Shortcut.Save()
$Menu=Join-Path ([Environment]::GetFolderPath('StartMenu')) 'Programs\Zenbukko Shelf'
New-Item -ItemType Directory -Force -Path $Menu | Out-Null
$MenuLink=$Shell.CreateShortcut((Join-Path $Menu 'Zenbukko Shelf.lnk'))
$MenuLink.TargetPath=$Shortcut.TargetPath
$MenuLink.Arguments=$Shortcut.Arguments
$MenuLink.WorkingDirectory=$Root
$MenuLink.IconLocation=$Shortcut.IconLocation
$MenuLink.Save()
Write-Host 'Setup completed. Open Zenbukko Shelf from Desktop. Log in yourself.'
