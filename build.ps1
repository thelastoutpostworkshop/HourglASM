# Build with GNU binutils for ESP32-S3. Only -Port connects to hardware.
[CmdletBinding()]
param(
    [string] $Port,
    [string] $ToolchainBin = $env:XTENSA_BIN,
    [string] $EspTool = "esptool"
)
$ErrorActionPreference = "Stop"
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
    foreach ($file in (Get-ChildItem src -Filter *.s -File | Sort-Object Name)) {
        $object = "build/$($file.BaseName).o"
        Invoke-CheckedTool "$($tools)as" @("--text-section-literals", "--fatal-warnings",
            "-I", "src", "-o", $object, "src/$($file.Name)")
        $objects += $object
    }
    $elf = "build/hourglasm.elf"
    $image = "build/hourglasm.bin"
    Invoke-CheckedTool "$($tools)ld" (@("-T", "ram.ld", "-Map=build/hourglasm.map",
        "-o", $elf) + $objects)
    Invoke-CheckedTool "$($tools)size" @($elf)
    Invoke-CheckedTool $EspTool @("--chip", "esp32s3", "elf2image", "-o", $image, $elf)
    if ($Port) {
        Invoke-CheckedTool $EspTool @("--chip", "esp32s3", "--port", $Port, "--no-stub",
            "load-ram", $image)
    }
} finally {
    Pop-Location
}
