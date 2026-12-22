[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Reports)
$ErrorActionPreference = 'Stop'
$culture = [Globalization.CultureInfo]::InvariantCulture
$fitTime = (Get-Item -LiteralPath (Join-Path $Reports 'ap_core.fit.summary')).LastWriteTimeUtc
# A native STA process can crash when changing corners. Check the reports
# created by independent TimeQuest runs against this fitted netlist instead.
$kinds = @('setup','hold','recovery','removal','mpw')
$header = "model`ttemperature_c`tvoltage_mv`tcheck`tclock`tslack_ns`tendpoint_tns_ns"
foreach ($model in 'slow','fast') {
    foreach ($temperature in '85','0') {
        $path = Join-Path $Reports "ap_core.$model.${temperature}C.tsv"
        $file = Get-Item -LiteralPath $path
        if ($file.LastWriteTimeUtc -lt $fitTime) { throw "Stale timing report $path." }
        $lines = [IO.File]::ReadAllLines($file.FullName)
        if ($lines.Length -lt 6 -or $lines[0] -cne $header) { throw "Incomplete timing report $path." }
        $seen = @{}
        $domains = @{}
        foreach ($line in $lines[1..($lines.Length-1)]) {
            $row = $line.Split([char]9)
            if ($row.Count -ne 7 -or $row[0] -cne $model -or $row[1] -cne $temperature -or $row[2] -cne '1100' -or $kinds -cnotcontains $row[3] -or !$row[4]) {
                throw "Unexpected timing row in $path."
            }
            $key = "$($row[3]) $($row[4])"
            if ($domains.ContainsKey($key)) { throw "Duplicate timing row $key in $path." }
            $domains[$key] = $true
            foreach ($value in $row[5..6]) {
                if ($value -notmatch '^[-+]?\d+(?:\.\d+)?$') { throw "Invalid timing result in $path." }
                if ([double]::Parse($value,$culture) -lt 0) { throw "Timing failed: $model $temperature C $key." }
            }
            $seen[$row[3]] = $true
        }
        if ($seen.Count -ne $kinds.Count) { throw "Missing timing checks in $path." }
    }
}
