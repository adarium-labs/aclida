# siblings_w4.ps1 - materialises the path-pinned sibling checkouts of the W4 tree (lot U3w).
#
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File siblings_w4.ps1 -Root <dir> -Pins <siblings.txt>
#        (optional -Git <git.exe>, default C:\Program Files\Git\cmd\git.exe)
#
# Each sibling is created as <Root>\<name> (the `../../../<name>` pins of libs/*/alire.toml resolve to
# <Root> when the tree is <Root>\src), fetched at its pinned commit from its public remote, and checked out
# detached. Nothing outside <Root> is written. Fails (exit 1) when a pin is not reached exactly.
# The CI job uses tools/ci/checkout-siblings.sh, which needs a .git directory in the tree; the W4 tree is an
# archive, so this script does the same fetch-and-pin without git metadata in the tree.

param(
    [Parameter(Mandatory = $true)][string]$Root,
    [Parameter(Mandatory = $true)][string]$Pins,
    [string]$Git = 'C:\Program Files\Git\cmd\git.exe'
)

$ErrorActionPreference = 'Stop'

foreach ($raw in [System.IO.File]::ReadAllLines($Pins)) {
    $line = $raw.Trim()
    if ($line.Length -eq 0 -or $line.StartsWith('#') -or $line.IndexOf('|') -lt 0) { continue }
    $fields = $line.Split('|') | ForEach-Object { $_.Trim() }
    $name = $fields[0]
    $remote = $fields[1]
    $commit = $fields[2]
    $dir = Join-Path $Root $name

    if (-not (Test-Path -LiteralPath (Join-Path $dir '.git'))) {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        & $Git -C $dir init -q
        if ($LASTEXITCODE -ne 0) { Write-Output "FAIL init $name"; exit 1 }
        & $Git -C $dir remote add origin $remote
        if ($LASTEXITCODE -ne 0) { Write-Output "FAIL remote $name"; exit 1 }
    }
    & $Git -C $dir fetch -q --depth 1 origin $commit
    if ($LASTEXITCODE -ne 0) { Write-Output "FAIL fetch $name $commit"; exit 1 }
    & $Git -C $dir checkout -q --detach FETCH_HEAD
    if ($LASTEXITCODE -ne 0) { Write-Output "FAIL checkout $name"; exit 1 }
    $head = (& $Git -C $dir rev-parse HEAD).Trim()
    if ($head -ne $commit) { Write-Output "FAIL pin $name head=$head expected=$commit"; exit 1 }
    Write-Output "OK $name $head"
}
exit 0
