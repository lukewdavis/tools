if (-not ([Security.Principal.WindowsPrincipal] `
    [Security.Principal.WindowsIdentity]::GetCurrent()
).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {

    Start-Process PowerShell.exe `
        -ArgumentList "-ExecutionPolicy Bypass -File `"$PSCommandPath`"" `
        -Verb RunAs
    exit
}

$programName = "Global VPN Client"
$publisher   = "SonicWall"

$installed = $false

$uninstallPaths = @(
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
)

foreach ($path in $uninstallPaths) {
    $apps = Get-ItemProperty $path -ErrorAction SilentlyContinue | Where-Object {
        $_.DisplayName -like "*$programName*" -and
        $_.Publisher   -like "*$publisher*"
    }

    if ($apps) {
        $installed = $true
        break
    }
}

if ($installed) {
    Write-Output "Global VPN Client by SonicWall is already installed."
    exit 0
} else {
	
	$ErrorActionPreference = 'Stop'
	
	$Url = "https://github.com/PSAppDeployToolkit/PSAppDeployToolkit/releases/download/3.8.4/PSAppDeployToolkit_v3.8.4.zip"
	$shctURL = "https://tools.thelukedavis.com/BeachyArehart/Beachy%20Arehart%20VPN.lnk"
	$deployURL = "https://tools.thelukedavis.com/BeachyArehart/Deploy-SonicWallGVC.ps1"
	$installerURL = "https://tools.thelukedavis.com/BeachyArehart/GVCInstall64.msi"
	$configURL = "https://tools.thelukedavis.com/BeachyArehart/default.rcf"

	$Dest = "C:\temp\SonicWallGVC\PSAppDeployToolkit_v3.8.4.zip"
	$shctDest = "C:\temp\SonicWallGVC\Beachy Arehart VPN.lnk"
	$installerDest = "C:\temp\SonicWallGVC\GVCInstall64.msi"
	$deployDest = "C:\temp\SonicWallGVC\Deploy-SonicWallGVC.ps1"
	$configDest = "C:\temp\SonicWallGVC\default.rcf"
	
	$programFilesDest = "C:\Program Files\SonicWall\Global VPN Client"
	$publicDesktop = "C:\Users\Public\Desktop"

	try {

		New-Item -ItemType Directory -Path "C:\temp\SonicWallGVC" -Force | Out-Null

		Invoke-WebRequest -Uri $Url -OutFile $Dest -UseBasicParsing
		Invoke-WebRequest -Uri $shctURL -OutFile $shctDest -UseBasicParsing
		Invoke-WebRequest -Uri $deployURL -OutFile $deployDest -UseBasicParsing
		Invoke-WebRequest -Uri $installerURL -OutFile $installerDest -UseBasicParsing
		Invoke-WebRequest -Uri $configURL -OutFile $configDest -UseBasicParsing

		# Verify downloads exist before continuing
		if (!(Test-Path $Dest)) { throw "Toolkit ZIP missing." }
		if (!(Test-Path $installerDest)) { throw "Installer missing." }

		Unblock-File -Path $Dest

		Expand-Archive -Path $Dest -DestinationPath "C:\temp\PADT" -Force

		Copy-Item -Path "C:\temp\PADT\Toolkit\AppDeployToolkit" -Destination "C:\temp\SonicWallGVC\AppDeployToolkit" -Recurse -Force
		Copy-Item -Path "C:\temp\PADT\Toolkit\Files" -Destination "C:\temp\SonicWallGVC\Files" -Recurse -Force
		Copy-Item -Path $installerDest -Destination "C:\temp\SonicWallGVC\Files" -Force

		Write-Output "Deployment preparation completed successfully."
		
		& "C:\temp\SonicWallGVC\Deploy-SonicWallGVC.ps1" -DeploymentType Install -DeployMode NonInteractive
		
		Copy-Item -Path $configDest -Destination $programFilesDest
		Copy-Item -Path $shctDest -Destination $publicDesktop
		
		# Verify downloads exist before continuing
		if (!(Test-Path "C:\Program Files\SonicWall\Global VPN Client\default.rcf")) { throw "Default config missing from Program Files" }
		if (!(Test-Path "C:\Users\Public\Desktop\Beachy Arehart VPN.lnk")) { throw "Public desktop link missing." }

		# Cleanup temporary folders
		if (Test-Path "C:\temp\SonicWallGVC") { Remove-Item -Path "C:\temp\SonicWallGVC" -Recurse -Force -ErrorAction SilentlyContinue }
		if (Test-Path "C:\temp\PADT") { Remove-Item -Path "C:\temp\PADT" -Recurse -Force -ErrorAction SilentlyContinue }
		
		$adapter = Get-NetAdapter -Name "Wi-Fi" -ErrorAction SilentlyContinue

		if ($adapter) {
			Disable-NetAdapterRsc -Name "Wi-Fi" -Confirm:$false
			Write-Host "RSC disabled on Wi-Fi adapter."
		} else {
			Write-Host "Wi-Fi adapter not found. No changes made."
		}
	}
	catch {
		Write-Error "Script failed: $_"
		exit 1
	}
}
