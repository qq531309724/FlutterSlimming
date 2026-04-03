<#
.SYNOPSIS
Windows PowerShell compatible Flutter Slimming script.
Reads pubspec.yaml assets, scans Dart for image references, finds unused assets,
optionally deletes them, converts large images to WebP via cwebp, and writes a report
plus a build commands draft.

.PARAMETERS
ProjectPath - Root path of the Flutter project
ConfigPath - Path to a JSON configuration file
ThresholdKB - WebP conversion threshold in KB (default: 40)
DeleteUnused - Switch to delete unused assets
OutputDir - Directory to write the report and build commands
DryRun - If true, simulate all actions (no deletions or conversions)
#>

param(
[Parameter(Mandatory=$true)][string]$ProjectPath,
[Parameter(Mandatory=$true)][string]$ConfigPath,
[int]$ThresholdKB = 40,
[bool]$DeleteUnused = $true,
[string]$OutputDir = ".\output",
[string]$ImageDir = "\assets\images\",
[bool]$DryRun = $false,
[string[]]$ValidExtensions = @('.png', '.jpg', '.jpeg')
)

# Helpers
function Load-JsonFile([string]$path) {
if (-not (Test-Path $path)) {
Write-Error "Config file not found: $path"
exit 1
}
$content = Get-Content -Raw $path
return $content | ConvertFrom-Json
}

function Ensure-Directory([string]$dir) {
if (-not (Test-Path $dir)) {
New-Item -ItemType Directory -Path $dir | Out-Null
}
}

# 1) Load config
$config = Load-JsonFile -path $ConfigPath
$platforms = if ($config.platforms -and $config.platforms.Count -gt 0) { $config.platforms } else { @() }
$macosHostReq = if ($config.macos_host_required) { @($config.macos_host_required) } else { @() }
$windowsReq = if ($config.windows_installer_required) { @($config.windows_installer_required) } else { @() }
$ipaReq = if ($config.ipa_required) { @($config.ipa_required) } else { @() }

# 2) Gather assets from pubspec.yaml (basic parsing)
Push-Location $ProjectPath
dart run flutter_assets_cleaner


# 获取所有符合条件的文件（递归）
Write-Host "image path $ImageDir"
$fullPath = Join-Path $ProjectPath "$ImageDir"
$filesToConvert = Get-ChildItem -Path $fullPath -Recurse -File |
    Where-Object { $_.Length -gt $SizeThresholdBytes }

if (-not $filesToConvert) {
    Write-Host "not found over $ThresholdKB KB files."
    return
}


foreach ($file in $filesToConvert) {
    # 目标 .webp 文件路径（同目录、同基名）
	    $fileSizeKB = [math]::Round($file.Length / 1KB, 2)
    
    # 检查文件大小
    if ($fileSizeKB -le $ThresholdKB) {
        
        $skippedCount++
        continue
    }
	
	$extension = $file.Extension.ToLower()
	if ($ValidExtensions -contains $extension) {
		$webpPath = [System.IO.Path]::ChangeExtension($file, ".webp")
		Write-Host "$($webpPath)"
		cwebp -q 70 "$($file.FullName)" -o ".$($ImageDir)$($webpPath)"
		Remove-Item -Path $file.FullName -Force
        Write-Host "  delete origin file"
    }


    # 执行 cwebp
    
}

Write-Host "all files done complete"



foreach ($p in $platforms) {
    switch ($p) {
        'apk' {
            # Android APK
            flutter build apk `
                --release `
                --obfuscate `
                --split-debug-info=./debug-info `
                --tree-shake-icons
        }
        'ipa' {
            # iOS IPA
            flutter build ios `
                --release `
                --obfuscate `
                --split-debug-info=./debug-info `
                --tree-shake-icons
        }
        'windows' {
            # Windows exe
            flutter build windows --release
        }
        'macos' {
            # macOS app
            flutter build macos --release
        }
       
    }
}
