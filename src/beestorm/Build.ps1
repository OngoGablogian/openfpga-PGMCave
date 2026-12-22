param(
    [string]$QuartusBin = 'C:\intelFPGA_lite\23.1std\quartus\bin64',
    [switch]$AnalyzeOnly,
    [switch]$ExportExistingFit
)
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot 'src/fpga')
try {
    if ($AnalyzeOnly) {
        & (Join-Path $QuartusBin 'quartus_map.exe') ap_core --analysis_and_elaboration
        if ($LASTEXITCODE -ne 0) { throw "Quartus analysis failed ($LASTEXITCODE)" }
        return
    }
    if (!$ExportExistingFit) {
        foreach ($stage in 'quartus_map','quartus_fit','quartus_asm') {
            & (Join-Path $QuartusBin "$stage.exe") ap_core
            if ($LASTEXITCODE -ne 0) { throw "$stage failed ($LASTEXITCODE)" }
        }
        # Start a fresh STA process for each model to avoid a Quartus 23.1
        # internal error when it changes delay models on this design.
        foreach ($model in 'fast','slow') {
            foreach ($temperature in '0','85') {
                & (Join-Path $QuartusBin 'quartus_sta.exe') -t ../../tools/Check-Corner.tcl $model $temperature
                if ($LASTEXITCODE -ne 0) { throw "Timing failed at $model ${temperature} C ($LASTEXITCODE)" }
            }
        }
    }
    $reports = (Resolve-Path 'output_files').Path
    $fit = Get-Item -LiteralPath (Join-Path $reports 'ap_core.fit.summary')
    $rbf = Get-Item -LiteralPath (Join-Path $reports 'ap_core.rbf')
    $asm = Get-Content -Raw -LiteralPath (Join-Path $reports 'ap_core.asm.rpt')
    if ($rbf.LastWriteTimeUtc -lt $fit.LastWriteTimeUtc -or $asm -notmatch 'Assembler Status\s*;\s*Successful' -or (Get-Content -Raw -LiteralPath $fit.FullName) -notmatch '(?m)^Fitter Status\s*:\s*Successful') {
        throw 'A successful Pocket fit and a matching assembled bitstream are required.'
    }
    & (Join-Path $PSScriptRoot 'tools/Assert-PocketTiming.ps1') -Reports $reports
    $bitstream = [IO.File]::ReadAllBytes((Resolve-Path 'output_files/ap_core.rbf').Path)
} finally {
    Pop-Location
}
if ($bitstream.Length -eq 0) { throw 'Quartus produced an empty bitstream.' }
$reverse = [byte[]]::new(256)
for ($i = 0; $i -lt 256; $i++) {
    for ($j = 0; $j -lt 8; $j++) {
        $reverse[$i] = $reverse[$i] -bor ((($i -shr $j) -band 1) -shl (7 - $j))
    }
}
for ($i = 0; $i -lt $bitstream.Length; $i++) {
    $bitstream[$i] = $reverse[$bitstream[$i]]
}
$image = Join-Path $PSScriptRoot '../dist/Cores/Ongo.PGMCave/beestorm.rbf_r'
[IO.File]::WriteAllBytes($image, $bitstream)
Get-FileHash -LiteralPath $image
