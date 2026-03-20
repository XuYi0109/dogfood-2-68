# System Information Collection Script
# Function: Collect computer comprehensive info and installed apps, output formatted text report

# Set output encoding to UTF-8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# Get desktop path
$DesktopPath = [Environment]::GetFolderPath("Desktop")

# Get computer name and current time
$ComputerName = $env:COMPUTERNAME
$CurrentTime = Get-Date -Format "yyyyMMdd_HHmmss"
$outputFile = Join-Path $DesktopPath "${ComputerName}_${CurrentTime}_SystemInfoReport.txt"

# Create output content array
$output = @()

# Helper function: Add separator line
function Add-Separator {
    param([string]$char = "=", [int]$length = 80)
    return $char * $length
}

# Helper function: Add title
function Add-Title {
    param([string]$title, [int]$level = 1)
    $prefix = if ($level -eq 1) { "[" } else { "  |- " }
    $suffix = if ($level -eq 1) { "]" } else { "" }
    return "$prefix$title$suffix"
}

# Helper function: Add info line
function Add-InfoLine {
    param([string]$label, [string]$value)
    $labelFormatted = $label.PadRight(25, ' ')
    return "  |  $labelFormatted : $value"
}

# ==================== Report Header ====================
$output += Add-Separator
$output += ""
$output += "          COMPUTER SYSTEM INFORMATION REPORT"
$output += ""
$output += Add-Separator
$output += ""
$output += Add-InfoLine "Report Generated" (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
$output += Add-InfoLine "Computer Name" $ComputerName
$output += Add-InfoLine "Username" $env:USERNAME
$output += Add-InfoLine "Domain" $env:USERDOMAIN
$output += ""

# ==================== 1. Operating System Info ====================
$output += Add-Separator "-"
$output += Add-Title "OPERATING SYSTEM INFORMATION"
$output += Add-Separator "-"
$output += ""

try {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $output += Add-InfoLine "OS Name" $os.Caption
    $output += Add-InfoLine "Version" $os.Version
    $output += Add-InfoLine "Architecture" $os.OSArchitecture
    $output += Add-InfoLine "Install Date" $os.InstallDate.ToString("yyyy-MM-dd HH:mm:ss")
    $output += Add-InfoLine "Last Boot Time" $os.LastBootUpTime.ToString("yyyy-MM-dd HH:mm:ss")
    $output += Add-InfoLine "System Directory" $os.WindowsDirectory
    $output += Add-InfoLine "Serial Number" $os.SerialNumber
    
    # Calculate system uptime
    $uptime = (Get-Date) - $os.LastBootUpTime
    $uptimeStr = "$($uptime.Days) days $($uptime.Hours) hours $($uptime.Minutes) minutes"
    $output += Add-InfoLine "System Uptime" $uptimeStr
} catch {
    $output += "  |  Failed to get OS info: $_"
}
$output += ""

# ==================== 2. Hardware Information ====================
$output += Add-Separator "-"
$output += Add-Title "HARDWARE INFORMATION"
$output += Add-Separator "-"
$output += ""

# CPU Info
try {
    $cpu = Get-CimInstance -ClassName Win32_Processor
    $output += "  |- PROCESSOR INFORMATION"
    $output += ""
    foreach ($c in $cpu) {
        $output += Add-InfoLine "  Processor Model" $c.Name
        $output += Add-InfoLine "  Cores" $c.NumberOfCores
        $output += Add-InfoLine "  Logical Processors" $c.NumberOfLogicalProcessors
        $output += Add-InfoLine "  Base Frequency" "$([math]::Round($c.MaxClockSpeed / 1000, 2)) GHz"
        $output += ""
    }
} catch {
    $output += "  |  Failed to get CPU info: $_"
}

# Memory Info
try {
    $memory = Get-CimInstance -ClassName Win32_PhysicalMemory
    $totalMemory = ($memory | Measure-Object -Property Capacity -Sum).Sum / 1GB
    $output += "  |- MEMORY INFORMATION"
    $output += ""
    $output += Add-InfoLine "  Total Physical Memory" "$([math]::Round($totalMemory, 2)) GB"
    $output += Add-InfoLine "  Memory Modules Count" $memory.Count
    
    $slot = 1
    foreach ($mem in $memory) {
        $sizeGB = [math]::Round($mem.Capacity / 1GB, 2)
        $output += Add-InfoLine "  Slot $slot" "$sizeGB GB ($($mem.Speed) MHz)"
        $slot++
    }
    $output += ""
} catch {
    $output += "  |  Failed to get memory info: $_"
}

# Disk Info
try {
    $disks = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DriveType=3"
    $output += "  |- DISK INFORMATION"
    $output += ""
    foreach ($disk in $disks) {
        $drive = $disk.DeviceID
        $totalGB = [math]::Round($disk.Size / 1GB, 2)
        $freeGB = [math]::Round($disk.FreeSpace / 1GB, 2)
        $usedGB = [math]::Round(($disk.Size - $disk.FreeSpace) / 1GB, 2)
        $percentFree = [math]::Round(($disk.FreeSpace / $disk.Size) * 100, 1)
        
        $output += Add-InfoLine "  Drive $drive" "Total: $totalGB GB"
        $output += Add-InfoLine "  " "Used: $usedGB GB | Free: $freeGB GB ($percentFree%)"
        $output += ""
    }
} catch {
    $output += "  |  Failed to get disk info: $_"
}

# GPU Info
try {
    $gpu = Get-CimInstance -ClassName Win32_VideoController
    $output += "  |- GRAPHICS CARD INFORMATION"
    $output += ""
    foreach ($g in $gpu) {
        $output += Add-InfoLine "  GPU Name" $g.Name
        $vramMB = [math]::Round($g.AdapterRAM / 1MB, 0)
        $output += Add-InfoLine "  VRAM Size" "$vramMB MB"
        $output += Add-InfoLine "  Resolution" "$($g.CurrentHorizontalResolution) x $($g.CurrentVerticalResolution)"
        $output += ""
    }
} catch {
    $output += "  |  Failed to get GPU info: $_"
}

# Motherboard Info
try {
    $board = Get-CimInstance -ClassName Win32_BaseBoard
    $output += "  |- MOTHERBOARD INFORMATION"
    $output += ""
    $output += Add-InfoLine "  Manufacturer" $board.Manufacturer
    $output += Add-InfoLine "  Product Model" $board.Product
    $output += Add-InfoLine "  Version" $board.Version
    $output += ""
} catch {
    $output += "  |  Failed to get motherboard info: $_"
}

# BIOS Info
try {
    $bios = Get-CimInstance -ClassName Win32_BIOS
    $output += "  |- BIOS INFORMATION"
    $output += ""
    $output += Add-InfoLine "  Manufacturer" $bios.Manufacturer
    $output += Add-InfoLine "  Version" $bios.SMBIOSBIOSVersion
    $output += Add-InfoLine "  Release Date" $bios.ReleaseDate.ToString("yyyy-MM-dd")
    $output += ""
} catch {
    $output += "  |  Failed to get BIOS info: $_"
}

# Network Adapter Info
try {
    $networkAdapters = Get-CimInstance -ClassName Win32_NetworkAdapterConfiguration | Where-Object { $_.IPEnabled -eq $true }
    $output += "  |- NETWORK CONFIGURATION"
    $output += ""
    foreach ($adapter in $networkAdapters) {
        $output += Add-InfoLine "  Adapter Name" $adapter.Description
        $output += Add-InfoLine "  MAC Address" $adapter.MACAddress
        $output += Add-InfoLine "  IP Address" ($adapter.IPAddress -join ", ")
        $output += Add-InfoLine "  Subnet Mask" ($adapter.IPSubnet -join ", ")
        $output += Add-InfoLine "  Default Gateway" ($adapter.DefaultIPGateway -join ", ")
        $output += Add-InfoLine "  DNS Servers" ($adapter.DNSServerSearchOrder -join ", ")
        $output += ""
    }
} catch {
    $output += "  |  Failed to get network info: $_"
}

# ==================== 3. Installed Applications ====================
$output += Add-Separator "-"
$output += Add-Title "INSTALLED APPLICATIONS LIST"
$output += Add-Separator "-"
$output += ""

$installedApps = @()
try {
    # Get installed programs from registry (64-bit and 32-bit)
    
    # 64-bit programs
    $regPath64 = "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*"
    $apps64 = Get-ItemProperty $regPath64 | Where-Object { $_.DisplayName -ne $null } | 
        Select-Object DisplayName, DisplayVersion, Publisher, InstallDate, InstallLocation
    
    # 32-bit programs
    $regPath32 = "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
    $apps32 = Get-ItemProperty $regPath32 | Where-Object { $_.DisplayName -ne $null } | 
        Select-Object DisplayName, DisplayVersion, Publisher, InstallDate, InstallLocation
    
    # Current user programs
    $regPathUser = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*"
    $appsUser = Get-ItemProperty $regPathUser -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -ne $null } | 
        Select-Object DisplayName, DisplayVersion, Publisher, InstallDate, InstallLocation
    
    $installedApps = $apps64 + $apps32 + $appsUser | Sort-Object DisplayName -Unique
    
    $output += Add-InfoLine "Total Applications" $installedApps.Count
    $output += ""
    $output += Add-Separator "." 60
    $output += ""
    
    $appNumber = 1
    foreach ($app in $installedApps) {
        $name = $app.DisplayName
        $version = if ($app.DisplayVersion) { $app.DisplayVersion } else { "Unknown Version" }
        $publisher = if ($app.Publisher) { $app.Publisher } else { "Unknown Publisher" }
        $installDate = if ($app.InstallDate) { 
            try { [datetime]::ParseExact($app.InstallDate, "yyyyMMdd", $null).ToString("yyyy-MM-dd") } 
            catch { $app.InstallDate } 
        } else { "Unknown Date" }
        
        $output += "  [$appNumber] $name"
        $output += "      Version: $version"
        $output += "      Publisher: $publisher"
        $output += "      Install Date: $installDate"
        $output += ""
        
        $appNumber++
    }
} catch {
    $output += "  |  Failed to get installed applications: $_"
}

# ==================== 4. System Environment Info ====================
$output += Add-Separator "-"
$output += Add-Title "SYSTEM ENVIRONMENT INFORMATION"
$output += Add-Separator "-"
$output += ""

try {
    $output += Add-InfoLine "PowerShell Version" $PSVersionTable.PSVersion
    $output += Add-InfoLine "CLR Version" $PSVersionTable.CLRVersion
    $output += Add-InfoLine ".NET Framework Version" ([System.Environment]::Version)
    $output += Add-InfoLine "System Locale" ([System.Globalization.CultureInfo]::CurrentCulture.Name)
    $output += Add-InfoLine "Time Zone" ([System.TimeZone]::CurrentTimeZone.StandardName)
    $output += ""
    
    # Environment Variables
    $output += "  |- IMPORTANT ENVIRONMENT VARIABLES"
    $output += ""
    $output += Add-InfoLine "  TEMP" $env:TEMP
    $output += Add-InfoLine "  SystemRoot" $env:SystemRoot
    $output += Add-InfoLine "  ProgramFiles" $env:ProgramFiles
    $output += Add-InfoLine "  ProgramData" $env:ProgramData
    $output += Add-InfoLine "  Path Length" "$($env:Path.Length) characters"
    $output += ""
} catch {
    $output += "  |  Failed to get environment info: $_"
}

# ==================== Report Footer ====================
$output += Add-Separator
$output += ""
$output += "                    END OF REPORT"
$output += "           Generated: $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")"
$output += ""
$output += Add-Separator

# Write to file
$output | Out-File -FilePath $outputFile -Encoding UTF8

# Display completion message
Write-Host "System information collection completed!" -ForegroundColor Green
Write-Host "Report saved to: $outputFile" -ForegroundColor Cyan
Write-Host ""
Write-Host "Report includes:" -ForegroundColor Yellow
Write-Host "  - Operating System Information" -ForegroundColor White
Write-Host "  - Hardware Details (CPU, Memory, Disk, GPU, Motherboard, BIOS)" -ForegroundColor White
Write-Host "  - Network Configuration" -ForegroundColor White
Write-Host "  - Installed Applications List (Total: $($installedApps.Count))" -ForegroundColor White
Write-Host "  - System Environment Information" -ForegroundColor White
