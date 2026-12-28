# Build with GNU binutils for ESP32-S3. Only -Port connects to hardware.
[CmdletBinding()]
param(
    [string] $Port,
    [switch] $Flash,
    [switch] $Check,
    [switch] $InstallImage,
    [string] $ToolchainBin = $env:XTENSA_BIN,
    [string] $EspTool = "esptool"
)
$ErrorActionPreference = "Stop"
if ($Flash -and (!$Port -or $Check)) { throw "Use -Flash with -Port only. Checks run in RAM." }
if ($InstallImage -and ($Port -or $Check -or $Flash)) { throw "Use -InstallImage alone." }
$prefix = "xtensa-esp32s3-elf-"
if (!$ToolchainBin) {
    $as = Get-Command "$($prefix)as" -ErrorAction SilentlyContinue
    if ($as) {
        $ToolchainBin = Split-Path $as.Source
    } else {
        $candidates = @(
            "$HOME/.espressif/tools/xtensa-esp-elf/*/xtensa-esp-elf/bin"
            "$HOME/.platformio/packages/toolchain-xtensa-esp-elf/bin"
            "$HOME/.platformio/packages/toolchain-xtensa-esp32s3/bin"
        )
        foreach ($candidate in $candidates) {
            $ToolchainBin = Get-Item -Path $candidate -ErrorAction SilentlyContinue |
                Where-Object { Test-Path "$($_.FullName)/$($prefix)as*" } |
                Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName
            if ($ToolchainBin) { break }
        }
    }
}
if (!$ToolchainBin) { throw "Set XTENSA_BIN to the ESP32-S3 toolchain bin directory." }

function Invoke-CheckedTool {
    param([string] $Program, [string[]] $Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program exited with code $LASTEXITCODE" }
}

Push-Location $PSScriptRoot
try {
    New-Item -ItemType Directory -Path build -Force | Out-Null
    $tools = Join-Path $ToolchainBin $prefix
    $objects = @()
    $files = @(Get-ChildItem src -Filter *.s -File | Sort-Object Name)
    $options = @("--text-section-literals", "--fatal-warnings", "-I", "src")
    $target = "hourglasm"
    if ($InstallImage -or $Flash) {
        $target = "hourglasm-flash"
        $options += @("--defsym", "PERSIST=1")
    }
    if ($Check) {
        $files += Get-Item tests/scenarios.s
        $options += @("--defsym", "CHECK=1")
        $target = "checks"
    }
    foreach ($file in $files) {
        $object = "build/$($file.BaseName).o"
        Invoke-CheckedTool "$($tools)as" ($options + @("-o", $object, $file.FullName))
        $objects += $object
    }
    $elf = "build/$target.elf"
    $image = "build/$target.bin"
    Invoke-CheckedTool "$($tools)ld" (@("-T", "ram.ld", "-Map=build/$target.map",
        "-o", $elf) + $objects)
    Invoke-CheckedTool "$($tools)size" @($elf)
    Invoke-CheckedTool $EspTool @("--chip", "esp32s3", "elf2image",
        "--flash-mode", "dio", "--flash-freq", "40m", "--flash-size", "16MB", "-o", $image, $elf)
    $bytes = (Get-Item $image).Length
    Write-Output "$image is $bytes bytes"
    if ($bytes -gt 0x10000) { throw "Image exceeds the reserved 64 KiB boot area." }
    if ($Flash) {
        Invoke-CheckedTool $EspTool @("--chip", "esp32s3", "--port", $Port,
            "write-flash", "0x0", $image)
    } elseif ($Port) {
        Invoke-CheckedTool $EspTool @("--chip", "esp32s3", "--port", $Port, "--no-stub",
            "load-ram", $image)
        if ($Check) {
            $serial = [System.IO.Ports.SerialPort]::new($Port, 115200)
            try {
                $serial.ReadTimeout = 14000
                $serial.Open()
                $deadline = [DateTime]::UtcNow.AddSeconds(18)
                do {
                    $line = $serial.ReadLine().Trim()
                    if ([DateTime]::UtcNow -gt $deadline) { throw "No test result from $Port" }
                } until ($line -match '^CHECK id=([0-9A-F]{4}) page_us=([0-9A-F]{4})$')
                $id = [Convert]::ToInt32($Matches[1], 16)
                $pageUs = [Convert]::ToInt32($Matches[2], 16)
                Write-Output "Slowest menu copy took $pageUs microseconds."
                if ($id -ne 0) { throw "HourglASM check $id failed. See tests/scenarios.s." }
                Write-Output "Checks passed on $Port. Press RST to boot from flash."
            } finally {
                $serial.Dispose()
            }
        }
    }
} finally {
    Pop-Location
}
