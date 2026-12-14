# compare_w4.ps1 - compares one launcher output with its expected file (W4, lot U3w).
#
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File compare_w4.ps1 -Actual <out.txt> -Expected <x.expected>
#
# Rules:
#   - in the expected file, lines starting with '#' and blank lines are comments;
#   - a run of consecutive 'ITER ' lines is compared as a SET (both sides sorted): the OS order of the
#     environment block is not part of the contract;
#   - an expected line ending with ' *' matches any actual line with the same text before the '*'
#     (a value that depends on the work directory, or a measured outcome recorded, not decided);
#   - every other line is compared exactly (case-sensitive), in order, and the counts must agree.
# Exit status: 0 when equal, 1 otherwise (the first mismatch is printed).

param(
    [Parameter(Mandatory = $true)][string]$Actual,
    [Parameter(Mandatory = $true)][string]$Expected
)

$ErrorActionPreference = 'Stop'

function Get-Normalized([string]$Path, [bool]$IsExpected) {
    $out = New-Object System.Collections.ArrayList
    $iter = New-Object System.Collections.ArrayList
    foreach ($raw in [System.IO.File]::ReadAllLines($Path)) {
        $line = $raw.TrimEnd("`r")
        if ($IsExpected -and ($line.Length -eq 0 -or $line.StartsWith('#'))) { continue }
        if ($line.StartsWith('ITER ')) { [void]$iter.Add($line); continue }
        if ($iter.Count -gt 0) {
            foreach ($item in ($iter | Sort-Object)) { [void]$out.Add($item) }
            $iter.Clear()
        }
        [void]$out.Add($line)
    }
    if ($iter.Count -gt 0) {
        foreach ($item in ($iter | Sort-Object)) { [void]$out.Add($item) }
    }
    return ,$out
}

$a = Get-Normalized $Actual $false
$e = Get-Normalized $Expected $true

if ($a.Count -ne $e.Count) {
    Write-Output ("FAIL count: actual {0} lines, expected {1} lines" -f $a.Count, $e.Count)
    $shared = [Math]::Min($a.Count, $e.Count)
} else {
    $shared = $a.Count
}

for ($i = 0; $i -lt $shared; $i++) {
    $x = [string]$a[$i]
    $y = [string]$e[$i]
    if ($y.EndsWith(' *')) {
        $prefix = $y.Substring(0, $y.Length - 1)
        $same = $x.StartsWith($prefix, [System.StringComparison]::Ordinal)
    } else {
        $same = ($x -ceq $y)
    }
    if (-not $same) {
        Write-Output ("FAIL line {0}" -f ($i + 1))
        Write-Output ("  expected: {0}" -f $y)
        Write-Output ("  actual:   {0}" -f $x)
        exit 1
    }
}

if ($a.Count -ne $e.Count) { exit 1 }
Write-Output ("PASS {0} lines" -f $a.Count)
exit 0
