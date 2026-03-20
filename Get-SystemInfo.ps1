<#
.SYNOPSIS
System Information Collector - Gather system info and generate beautified report

.DESCRIPTION
This script collects comprehensive system information and installed applications,
then outputs a beautified text report to the desktop.
#>

# Check admin privileges
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
$isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host "`n[!] Recommended to run as Administrator for complete information" -ForegroundColor Yellow
    Write-Host "[*] Continuing execution...`n" -ForegroundColor Cyan
    Start-Sleep -Seconds 2
}

#region Helper Functions
function Get-Separator {
    param([int]$Length = 80)
    return "=" * $Length
}

function Get-SubSeparator {
    param([int]$Length = 80)
    return "-" * $Length
}

function Write-SectionHeader {
    param([string]$Title, [int]$Length = 80)
    $padding = [math]::Floor(($Length - $Title.Length) / 2)
    return "`n" + (Get-Separator $Length) + "`n" + (" " * $padding) + $Title + "`n" + (Get-Separator $Length)
}

function Write-SubSectionHeader {
    param([string]$Title, [int]$Length = 80)
    return "`n[ " + $Title + " ]`n" + (Get-SubSeparator $Length)
}

function Format-TableOutput {
    param([array]$Data, [string[]]$Headers, [int]$Padding = 2)
    if (-not $Data -or $Data.Count -eq 0) {
        return "  (No data available)"
    }
    
    $maxWidths = @()
    foreach ($header in $Headers) {
        $maxWidths += $header.Length
    }
    
    foreach ($item in $Data) {
        for ($i = 0; $i -lt $Headers.Count; $i++) {
            $propName = $Headers[$i]
            $value = if ($item.$propName -ne $null) { $item.$propName.ToString() } else { "" }
            if ($value.Length -gt $maxWidths[$i]) {
                $maxWidths[$i] = $value.Length
            }
        }
    }
    
    $output = @()
    $headerLine = "  "
    for ($i = 0; $i -lt $Headers.Count; $i++) {
        $headerLine += $Headers[$i].PadRight($maxWidths[$i] + $Padding)
    }
    $output += $headerLine
    $output += "  " + (Get-SubSeparator ($headerLine.Length - 2))
    
    foreach ($item in $Data) {
        $line = "  "
        for ($i = 0; $i -lt $Headers.Count; $i++) {
            $propName = $Headers[$i]
            $value = if ($item.$propName -ne $null) { $item.$propName.ToString() } else { "" }
            if ($value.Length -gt 50) { $value = $value.Substring(0, 47) + "..." }
            $line += $value.PadRight($maxWidths[$i] + $Padding)
        }
        $output += $line
    }
    
    return $output -join "`n"
}
#endregion

#region System Information Collection
Write-Host "[*] Collecting system information..." -ForegroundColor Cyan

$report = @()
$report += "`n"
$report += "                    SYSTEM INFORMATION REPORT"
$report += "`n"
$report += Get-Separator

$report += Write-SectionHeader "1. BASIC SYSTEM INFORMATION"

$osInfo = Get-CimInstance Win32_OperatingSystem
$compInfo = Get-CimInstance Win32_ComputerSystem
$cpuInfo = Get-CimInstance Win32_Processor
$biosInfo = Get-CimInstance Win32_BIOS

$basicInfo = @(
    [PSCustomObject]@{
        Item = "Computer Name"
        Value = $env:COMPUTERNAME
    },
    [PSCustomObject]@{
        Item = "Operating System"
        Value = $osInfo.Caption + " " + $osInfo.Version
    },
    [PSCustomObject]@{
        Item = "OS Architecture"
        Value = $osInfo.OSArchitecture
    },
    [PSCustomObject]@{
        Item = "Manufacturer"
        Value = $compInfo.Manufacturer
    },
    [PSCustomObject]@{
        Item = "Model"
        Value = $compInfo.Model
    },
    [PSCustomObject]@{
        Item = "BIOS Version"
        Value = $biosInfo.SMBIOSBIOSVersion
    },
    [PSCustomObject]@{
        Item = "BIOS Manufacturer"
        Value = $biosInfo.Manufacturer
    },
    [PSCustomObject]@{
        Item = "System Directory"
        Value = $osInfo.SystemDirectory
    },
    [PSCustomObject]@{
        Item = "Windows Directory"
        Value = $osInfo.WindowsDirectory
    },
    [PSCustomObject]@{
        Item = "Install Date"
        Value = $osInfo.InstallDate.ToString("yyyy-MM-dd HH:mm:ss")
    },
    [PSCustomObject]@{
        Item = "Last Boot Time"
        Value = $osInfo.LastBootUpTime.ToString("yyyy-MM-dd HH:mm:ss")
    },
    [PSCustomObject]@{
        Item = "Uptime"
        Value = "$([math]::Round(((Get-Date) - $osInfo.LastBootUpTime).TotalDays)) days $([math]::Round(((Get-Date) - $osInfo.LastBootUpTime).TotalHours % 24)) hours"
    }
)

$report += Format-TableOutput $basicInfo @("Item", "Value")
#endregion

#region CPU Information
$report += Write-SectionHeader "2. PROCESSOR INFORMATION"

$cpuDetails = @()
foreach ($cpu in $cpuInfo) {
    $cpuDetails += [PSCustomObject]@{
        Name = $cpu.Name
        Cores = $cpu.NumberOfCores
        Threads = $cpu.NumberOfLogicalProcessors
        MaxClock = "$([math]::Round($cpu.MaxClockSpeed / 1000, 2)) GHz"
        Manufacturer = $cpu.Manufacturer
    }
}

$report += Format-TableOutput $cpuDetails @("Name", "Cores", "Threads", "MaxClock", "Manufacturer")
#endregion

#region Memory Information
$report += Write-SectionHeader "3. MEMORY INFORMATION"

$memInfo = Get-CimInstance Win32_PhysicalMemory
$totalMem = 0
$memDetails = @()

foreach ($mem in $memInfo) {
    $sizeGB = [math]::Round($mem.Capacity / 1GB, 2)
    $totalMem += $mem.Capacity
    $memDetails += [PSCustomObject]@{
        Location = $mem.DeviceLocator
        Capacity = "$sizeGB GB"
        Speed = "$($mem.Speed) MHz"
        Manufacturer = $mem.Manufacturer
        PartNumber = $mem.PartNumber.Trim()
    }
}

$report += "  Total Physical Memory: $([math]::Round($totalMem / 1GB, 2)) GB`n"
$report += Format-TableOutput $memDetails @("Location", "Capacity", "Speed", "Manufacturer", "PartNumber")
#endregion

#region Disk Information
$report += Write-SectionHeader "4. DISK INFORMATION"

$diskInfo = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3"
$diskDetails = @()

foreach ($disk in $diskInfo) {
    if ($disk.Size -gt 0) {
        $sizeGB = [math]::Round($disk.Size / 1GB, 2)
        $freeGB = [math]::Round($disk.FreeSpace / 1GB, 2)
        $usedGB = [math]::Round(($disk.Size - $disk.FreeSpace) / 1GB, 2)
        $usage = [math]::Round((($disk.Size - $disk.FreeSpace) / $disk.Size) * 100, 1)
    } else {
        $sizeGB = 0
        $freeGB = 0
        $usedGB = 0
        $usage = 0
    }
    
    $diskDetails += [PSCustomObject]@{
        Drive = $disk.DeviceID
        Volume = if ($disk.VolumeName) { $disk.VolumeName } else { "(None)" }
        Total = if ($sizeGB -gt 0) { "$sizeGB GB" } else { "(Unknown)" }
        Used = if ($sizeGB -gt 0) { "$usedGB GB" } else { "(Unknown)" }
        Free = if ($sizeGB -gt 0) { "$freeGB GB" } else { "(Unknown)" }
        Usage = if ($sizeGB -gt 0) { "$usage %" } else { "(Unknown)" }
    }
}

$report += Format-TableOutput $diskDetails @("Drive", "Volume", "Total", "Used", "Free", "Usage")
#endregion

#region Network Information
$report += Write-SectionHeader "5. NETWORK INFORMATION"

$netAdapters = Get-CimInstance Win32_NetworkAdapterConfiguration | Where-Object { $_.IPEnabled -eq $true }
$netDetails = @()

foreach ($adapter in $netAdapters) {
    $ipAddress = if ($adapter.IPAddress) { $adapter.IPAddress -join ", " } else { "(None)" }
    $gateway = if ($adapter.DefaultIPGateway) { $adapter.DefaultIPGateway -join ", " } else { "(None)" }
    $dns = if ($adapter.DNSServerSearchOrder) { $adapter.DNSServerSearchOrder -join ", " } else { "(None)" }
    
    $netDetails += [PSCustomObject]@{
        Description = $adapter.Description
        IPAddress = $ipAddress
        Gateway = $gateway
        DNS = $dns
    }
}

$report += Format-TableOutput $netDetails @("Description", "IPAddress", "Gateway", "DNS")
#endregion

#region Installed Applications
$report += Write-SectionHeader "6. INSTALLED APPLICATIONS"

Write-Host "[*] Collecting installed applications..." -ForegroundColor Cyan

$apps = @()
$regPaths = @(
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\Software\Wow6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*"
)

foreach ($path in $regPaths) {
    try {
        $items = Get-ItemProperty -Path $path -ErrorAction SilentlyContinue | 
                 Where-Object { $_.DisplayName -and (-not $_.SystemComponent -or $_.SystemComponent -eq 0) }
        foreach ($item in $items) {
            if ($apps.DisplayName -notcontains $item.DisplayName) {
                $apps += [PSCustomObject]@{
                    No = $apps.Count + 1
                    DisplayName = $item.DisplayName
                    Version = if ($item.DisplayVersion) { $item.DisplayVersion } else { "(Unknown)" }
                    Publisher = if ($item.Publisher) { $item.Publisher } else { "(Unknown)" }
                    InstallDate = if ($item.InstallDate) { 
                        try { [DateTime]::ParseExact($item.InstallDate, "yyyyMMdd", $null).ToString("yyyy-MM-dd") } 
                        catch { $item.InstallDate } 
                    } else { "(Unknown)" }
                }
            }
        }
    }
    catch { }
}

$apps = $apps | Sort-Object DisplayName
$report += "  Total Installed Applications: $($apps.Count)`n"
$report += Format-TableOutput $apps @("No", "DisplayName", "Version", "Publisher", "InstallDate")
#endregion

#region User Information
$report += Write-SectionHeader "7. USER & ENVIRONMENT"

$users = Get-CimInstance Win32_UserAccount -Filter "LocalAccount='True'" | Select-Object Name, FullName, Status
$userDetails = @()

foreach ($user in $users) {
    $userDetails += [PSCustomObject]@{
        Username = $user.Name
        FullName = if ($user.FullName) { $user.FullName } else { "(Not set)" }
        Status = $user.Status
    }
}

$report += Write-SubSectionHeader "Local User Accounts"
$report += Format-TableOutput $userDetails @("Username", "FullName", "Status")

$report += Write-SubSectionHeader "Current User"
$report += "  Username: $env:USERNAME"
$report += "`n  User Domain: $env:USERDOMAIN"
$report += "`n  User Profile: $env:USERPROFILE"
#endregion

#region Report Footer
$report += "`n"
$report += Get-Separator
$report += "  Report Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
$report += "`n" + (Get-Separator)
$report += "`n"
#endregion

#region Output File
Write-Host "[*] Generating report file..." -ForegroundColor Cyan

$desktopPath = [Environment]::GetFolderPath("Desktop")
$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$fileName = "SystemInfo_${timestamp}_$env:COMPUTERNAME.txt"
$filePath = Join-Path $desktopPath $fileName

try {
    $report | Out-File -FilePath $filePath -Encoding utf8
    Write-Host "`n[+] Report generated successfully!" -ForegroundColor Green
    Write-Host "[+] File Path: " -ForegroundColor Green -NoNewline
    Write-Host $filePath -ForegroundColor White
    Write-Host "[+] File Size: " -ForegroundColor Green -NoNewline
    Write-Host "$([math]::Round((Get-Item $filePath).Length / 1KB, 2)) KB" -ForegroundColor White
    
    Write-Host "`n[*] Open report file? (Y/N): " -ForegroundColor Cyan -NoNewline
    $choice = Read-Host
    if ($choice -eq 'Y' -or $choice -eq 'y') {
        Invoke-Item -Path $filePath
    }
}
catch {
    Write-Host "`n[-] Failed to generate report: " -ForegroundColor Red -NoNewline
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
#endregion

Write-Host "`n[*] Task completed!" -ForegroundColor Cyan