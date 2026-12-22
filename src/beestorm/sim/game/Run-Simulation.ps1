[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$Rom,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [ValidateRange(1,1000000)][int]$Frames=30,
    [ValidateRange(0,1000000)][int[]]$CoinFrame=0,
    [ValidateRange(0,1000000)][int[]]$StartFrame=0,
    [ValidateRange(1,1000000)][int[]]$ActionFrames=@(),
    [ValidateRange(0,1000000)][int]$CheckpointFrame=0,
    [string]$ResumeCheckpoint,
    [switch]$LateRun,
    [switch]$FastSdramData,
    [switch]$FullSlot,
    [string]$Verilator='verilator'
)
$ErrorActionPreference='Stop'
$romPath=(Resolve-Path -LiteralPath $Rom).Path
if ($ResumeCheckpoint) { $ResumeCheckpoint=(Resolve-Path -LiteralPath $ResumeCheckpoint).Path }
$outputPath=(New-Item -ItemType Directory -Force -Path $OutputDirectory).FullName
$project=(Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$core=Join-Path $project 'src/fpga/core'
$rtl=Join-Path $project 'vendor/pgm/rtl'
$useMsvc=($env:OS -eq 'Windows_NT') -and (Get-Command cl.exe -ErrorAction SilentlyContinue)
if ($useMsvc -and !(Test-Path "$env:VERILATOR_ROOT/include/verilated.cpp")) {
    throw 'Set VERILATOR_ROOT to your Verilator installation before building with MSVC.'
}

function Build-Model([string]$Top,[string]$Prefix,[string]$Driver,[array]$Hdl) {
    $modelDir=(New-Item -ItemType Directory -Force -Path (Join-Path $outputPath $Prefix)).FullName
    $cpp=Join-Path $PSScriptRoot $Driver
    $options=@('--cc','--top-module',$Top,'--prefix',$Prefix,'--Mdir',$modelDir,
               '--output-split','15000','--no-assert','-Wno-fatal','-Wno-PINMISSING',
               '-Wno-WIDTH','-Wno-PINCONNECTEMPTY','-Wno-CASEINCOMPLETE',"-I$rtl","-I$rtl/fx68k/hdl")
    if ($Top -eq 'pocket_fixture') { $options+='--savable' }
    if ($useMsvc) { $options+=@('--compiler','msvc') }
    else { $options+=@('--exe','--build','-j','2',$cpp) }
    & $Verilator @options @Hdl
    if ($LASTEXITCODE -ne 0) { throw "Verilator failed for $Top" }
    if (!$useMsvc) {
        $suffix=if ($env:OS -eq 'Windows_NT') {'.exe'} else {''}
        $script:simulationProgram=Join-Path $modelDir ($Prefix+$suffix)
        return
    }

    # Read the generated source list. Old split C++ files can remain in a reused build directory.
    $generated=foreach($line in Get-Content (Join-Path $modelDir ($Prefix+'_classes.mk'))) {
        if ($line -match '^\s+(V\w+|verilated\w*)\s*\\\s*$') {
            $unit=$Matches[1]+'.cpp'
            if ($unit.StartsWith('verilated')) { Join-Path "$env:VERILATOR_ROOT/include" $unit }
            else { Join-Path $modelDir $unit }
        }
    }
    Push-Location $modelDir
    try {
        $exe=Join-Path $modelDir ($Prefix+'.exe')
        & cl.exe /nologo /std:c++20 /Zc:char8_t- /EHsc /O2 /MT /MP2 "/I$modelDir" "/I$env:VERILATOR_ROOT/include" "/I$env:VERILATOR_ROOT/include/vltstd" "/Fe$exe" @generated $cpp
        if ($LASTEXITCODE -ne 0) { throw "MSVC failed for $Top" }
        $script:simulationProgram=$exe
    } finally { Pop-Location }
}

Push-Location $outputPath
try {
    if (!$FullSlot -and !$ResumeCheckpoint) {
        $loaderSources=@("$rtl/system_consts.sv","$rtl/ddram.sv","$rtl/rom_decrypt.sv",
                         "$rtl/exrom_decrypt.sv","$rtl/rom_loader.sv","$PSScriptRoot/loader_fixture.sv")
        Build-Model loader_reference VFixedLoad prepare.cpp $loaderSources
        & $simulationProgram $romPath
        if ($LASTEXITCODE -ne 0) { throw 'Game image preparation failed' }
    }
    $sources=foreach($line in Get-Content "$core/pgm_sources.qip") {
        if($line -match 'VERILOG_FILE .*"([^"]+)"') {
            [IO.Path]::GetFullPath((Join-Path $core $Matches[1]))
        }
    }
    $sources+=@("$core/core_top.sv","$core/pgm_pocket_sdram.sv","$core/pgm_pocket_ddr.sv",
                "$core/pgm_work_sram.sv","$core/pgm_av.sv","$core/pgm_boot_video.sv","$core/pgm_slot_stream.sv",
                "$core/core_bridge_cmd.v","$core/../apf/common.v","$project/sim/memory/pgm_memory_test.sv",
                "$PSScriptRoot/pocket_fixture.sv")
    Build-Model pocket_fixture VPocket board.cpp $sources
    foreach($microcode in 'microrom.mem','nanorom.mem') {
        Copy-Item -LiteralPath "$rtl/fx68k/hdl/$microcode" -Destination (Join-Path $outputPath $microcode) -Force
    }
    $slot=if($FullSlot){$romPath}else{'fast'}
    $extra=@($ActionFrames)
    if ($LateRun) { $extra+="--late-run" }
    if ($FastSdramData) { $extra+="--fast-dq" }
    if ($CheckpointFrame) { $extra+="--save=$CheckpointFrame" }
    if ($ResumeCheckpoint) { $extra+="--resume=$ResumeCheckpoint" }
    & $simulationProgram $Frames ($CoinFrame -join ',') ($StartFrame -join ',') $slot @extra
    if ($LASTEXITCODE -ne 0) { throw 'Game simulation failed' }
} finally { Pop-Location }
