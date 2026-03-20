param(
    [switch]$Help
)

if ($Help) {
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "    Computer Info Collector v1.0" -ForegroundColor Yellow
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Usage:" -ForegroundColor Green
    Write-Host "  .\Get-SystemInfo.ps1          # Run info collection"
    Write-Host "  .\Get-SystemInfo.ps1 -Help    # Show help"
    Write-Host ""
    exit
}

function Write-SectionHeader {
    param([string]$Title)
    $line = "=" * 60
    return "`r`n$line`r`n  $Title`r`n$line`r`n"
}

function Write-SubHeader {
    param([string]$Title)
    $line = "-" * 50
    return "`r`n$Title`r`n$line`r`n"
}

function Format-Size {
    param([long]$Bytes)
    if ($Bytes -ge 1GB) {
        return "{0:N2} GB" -f ($Bytes / 1GB)
    } elseif ($Bytes -ge 1MB) {
        return "{0:N2} MB" -f ($Bytes / 1MB)
    } elseif ($Bytes -ge 1KB) {
        return "{0:N2} KB" -f ($Bytes / 1KB)
    } else {
        return "$Bytes Bytes"
    }
}

function Get-ComputerInfo {
    $info = @{}
    
    $os = Get-CimInstance Win32_OperatingSystem
    $cs = Get-CimInstance Win32_ComputerSystem
    $cpu = Get-CimInstance Win32_Processor
    $bios = Get-CimInstance Win32_BIOS
    
    $info.OSName = $os.Caption
    $info.OSVersion = $os.Version
    $info.OSBuild = $os.BuildNumber
    $info.OSArchitecture = $os.OSArchitecture
    $info.ComputerName = $env:COMPUTERNAME
    $info.UserName = $env:USERNAME
    $info.Domain = $cs.Domain
    $info.Manufacturer = $cs.Manufacturer
    $info.Model = $cs.Model
    $info.SerialNumber = $bios.SerialNumber
    $info.CPUName = $cpu.Name
    $info.CPUCores = $cpu.NumberOfCores
    $info.CPULogical = $cpu.NumberOfLogicalProcessors
    $info.TotalMemory = Format-Size $cs.TotalPhysicalMemory
    $info.FreeMemory = Format-Size ($os.FreePhysicalMemory * 1KB)
    $info.UsedMemory = Format-Size ($cs.TotalPhysicalMemory - $os.FreePhysicalMemory * 1KB)
    $info.BootTime = $os.LastBootUpTime.ToString("yyyy-MM-dd HH:mm:ss")
    $info.InstallDate = $os.InstallDate.ToString("yyyy-MM-dd HH:mm:ss")
    
    return $info
}

function Get-DiskInfo {
    $disks = Get-CimInstance Win32_LogicalDisk | Where-Object { $_.DriveType -eq 3 }
    $diskInfo = @()
    
    foreach ($disk in $disks) {
        $info = @{
            Drive = $disk.DeviceID
            Label = $disk.VolumeName
            FileSystem = $disk.FileSystem
            TotalSize = Format-Size $disk.Size
            FreeSpace = Format-Size $disk.FreeSpace
            UsedSpace = Format-Size ($disk.Size - $disk.FreeSpace)
            UsedPercent = if ($disk.Size -gt 0) { "{0:N1}%" -f (($disk.Size - $disk.FreeSpace) / $disk.Size * 100) } else { "N/A" }
        }
        $diskInfo += $info
    }
    
    return $diskInfo
}

function Get-NetworkInfo {
    $adapters = Get-CimInstance Win32_NetworkAdapterConfiguration | Where-Object { $_.IPAddress -ne $null }
    $netInfo = @()
    
    foreach ($adapter in $adapters) {
        $info = @{
            Description = $adapter.Description
            IPAddress = $adapter.IPAddress -join ", "
            SubnetMask = $adapter.IPSubnet -join ", "
            DefaultGateway = $adapter.DefaultIPGateway -join ", "
            DNSServer = $adapter.DNSServerSearchOrder -join ", "
            MACAddress = $adapter.MACAddress
            DHCPEnabled = $adapter.DHCPEnabled
        }
        $netInfo += $info
    }
    
    return $netInfo
}

function Get-InstalledApps {
    $apps = @()
    
    $paths = @(
        "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )
    
    foreach ($path in $paths) {
        if (Test-Path $path) {
            $items = Get-ItemProperty $path -ErrorAction SilentlyContinue | 
                     Where-Object { $_.DisplayName -ne $null } |
                     Select-Object DisplayName, DisplayVersion, Publisher, InstallDate
            $apps += $items
        }
    }
    
    $apps = $apps | Sort-Object DisplayName | ForEach-Object {
        @{
            Name = $_.DisplayName
            Version = if ($_.DisplayVersion) { $_.DisplayVersion } else { "N/A" }
            Publisher = if ($_.Publisher) { $_.Publisher } else { "N/A" }
            InstallDate = if ($_.InstallDate) { $_.InstallDate } else { "N/A" }
        }
    }
    
    return $apps
}

Write-Host "Collecting computer information..." -ForegroundColor Yellow

$computerInfo = Get-ComputerInfo
Write-Host "  [OK] Basic system info" -ForegroundColor Green

$diskInfo = Get-DiskInfo
Write-Host "  [OK] Disk info" -ForegroundColor Green

$networkInfo = Get-NetworkInfo
Write-Host "  [OK] Network info" -ForegroundColor Green

$installedApps = Get-InstalledApps
Write-Host "  [OK] Installed apps ($($installedApps.Count))" -ForegroundColor Green

$currentTime = Get-Date -Format "yyyyMMdd_HHmmss"
$fileName = "${currentTime}_$($computerInfo.ComputerName)_SystemInfo.txt"
$desktopPath = [Environment]::GetFolderPath("Desktop")
$outputPath = Join-Path $desktopPath $fileName

$output = [System.Collections.ArrayList]::new()

[void]$output.Add("")
[void]$output.Add("  " + "*" * 56)
[void]$output.Add("  *           Computer System Information Report           *")
[void]$output.Add("  " + "*" * 56)
[void]$output.Add("")
[void]$output.Add("  Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
[void]$output.Add("  Computer: $($computerInfo.ComputerName)")
[void]$output.Add("")

[void]$output.Add((Write-SectionHeader "1. Basic System Information"))
[void]$output.Add("  Computer Name : $($computerInfo.ComputerName)")
[void]$output.Add("  User Name     : $($computerInfo.UserName)")
[void]$output.Add("  Domain        : $($computerInfo.Domain)")
[void]$output.Add("  Manufacturer  : $($computerInfo.Manufacturer)")
[void]$output.Add("  Model         : $($computerInfo.Model)")
[void]$output.Add("  Serial Number : $($computerInfo.SerialNumber)")
[void]$output.Add("")
[void]$output.Add((Write-SubHeader "  [Operating System]"))
[void]$output.Add("  OS Name       : $($computerInfo.OSName)")
[void]$output.Add("  OS Version    : $($computerInfo.OSVersion)")
[void]$output.Add("  Build Number  : $($computerInfo.OSBuild)")
[void]$output.Add("  Architecture  : $($computerInfo.OSArchitecture)")
[void]$output.Add("  Install Date  : $($computerInfo.InstallDate)")
[void]$output.Add("  Last Boot     : $($computerInfo.BootTime)")
[void]$output.Add("")
[void]$output.Add((Write-SubHeader "  [Processor]"))
[void]$output.Add("  CPU Name      : $($computerInfo.CPUName)")
[void]$output.Add("  Cores         : $($computerInfo.CPUCores)")
[void]$output.Add("  Logical CPUs  : $($computerInfo.CPULogical)")
[void]$output.Add("")
[void]$output.Add((Write-SubHeader "  [Memory]"))
[void]$output.Add("  Total Memory  : $($computerInfo.TotalMemory)")
[void]$output.Add("  Used Memory   : $($computerInfo.UsedMemory)")
[void]$output.Add("  Free Memory   : $($computerInfo.FreeMemory)")

[void]$output.Add((Write-SectionHeader "2. Disk Information"))
foreach ($disk in $diskInfo) {
    [void]$output.Add("")
    [void]$output.Add("  Drive         : $($disk.Drive) $($disk.Label)")
    [void]$output.Add("  File System   : $($disk.FileSystem)")
    [void]$output.Add("  Total Size    : $($disk.TotalSize)")
    [void]$output.Add("  Used Space    : $($disk.UsedSpace)")
    [void]$output.Add("  Free Space    : $($disk.FreeSpace)")
    [void]$output.Add("  Used Percent  : $($disk.UsedPercent)")
    [void]$output.Add("  " + ("-" * 40))
}

[void]$output.Add((Write-SectionHeader "3. Network Information"))
foreach ($net in $networkInfo) {
    [void]$output.Add("")
    [void]$output.Add("  Adapter       : $($net.Description)")
    [void]$output.Add("  IP Address    : $($net.IPAddress)")
    [void]$output.Add("  Subnet Mask   : $($net.SubnetMask)")
    [void]$output.Add("  Gateway       : $($net.DefaultGateway)")
    [void]$output.Add("  DNS Server    : $($net.DNSServer)")
    [void]$output.Add("  MAC Address   : $($net.MACAddress)")
    [void]$output.Add("  DHCP Enabled  : $($net.DHCPEnabled)")
    [void]$output.Add("  " + ("-" * 40))
}

[void]$output.Add((Write-SectionHeader "4. Installed Applications"))
[void]$output.Add("")
[void]$output.Add("  Total: $($installedApps.Count) applications")
[void]$output.Add("")
[void]$output.Add("  No.   Name                                    Version            Publisher")
[void]$output.Add("  " + ("-" * 80))

$index = 1
foreach ($app in $installedApps) {
    $name = $app.Name
    if ($name.Length -gt 38) { $name = $name.Substring(0, 38) }
    $name = $name.PadRight(38)
    
    $version = $app.Version
    if ($version.Length -gt 16) { $version = $version.Substring(0, 16) }
    $version = $version.PadRight(16)
    
    $publisher = $app.Publisher
    if ($publisher.Length -gt 20) { $publisher = $publisher.Substring(0, 20) }
    
    $line = "  {0,3}   {1}  {2}  {3}" -f $index, $name, $version, $publisher
    [void]$output.Add($line)
    $index++
}

[void]$output.Add("")
[void]$output.Add("=" * 60)
[void]$output.Add("  Report Complete")
[void]$output.Add("=" * 60)

$output -join "`r`n" | Out-File -FilePath $outputPath -Encoding UTF8

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Collection Complete!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Output: $outputPath" -ForegroundColor Yellow
Write-Host ""
