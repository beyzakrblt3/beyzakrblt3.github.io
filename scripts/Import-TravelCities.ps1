param([string]$ArchivePath = '')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('bk-cities-' + [Guid]::NewGuid())
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
  if (!$ArchivePath) {
    $ArchivePath = Join-Path $tmp 'cities5000.zip'
    Invoke-WebRequest -UseBasicParsing -Uri 'https://download.geonames.org/export/dump/cities5000.zip' -OutFile $ArchivePath
  }
  Expand-Archive -LiteralPath $ArchivePath -DestinationPath $tmp -Force
  $groups = @{}
  foreach ($line in [IO.File]::ReadLines((Join-Path $tmp 'cities5000.txt'), [Text.Encoding]::UTF8)) {
    $p = $line.Split("`t")
    if ($p.Length -ne 19 -or $p[8] -notmatch '^[A-Z]{2}$' -or $p[6] -ne 'P' -or !$p[1] -or $p[1].Length -gt 120 -or $p[1].Contains(',')) { continue }
    if (!$groups.ContainsKey($p[8])) { $groups[$p[8]] = New-Object 'System.Collections.Generic.HashSet[string]' }
    [void]$groups[$p[8]].Add($p[1])
  }
  if ($groups.Count -lt 150 -or !$groups.ContainsKey('AZ') -or !$groups.ContainsKey('DE')) { throw 'GeoNames dataset validation failed.' }
  $out = Join-Path $root 'data/travel-cities'
  New-Item -ItemType Directory -Path $out -Force | Out-Null
  $utf8 = New-Object System.Text.UTF8Encoding($false)
  $total = 0
  foreach ($code in $groups.Keys) {
    $names = @($groups[$code] | Sort-Object)
    $json = ConvertTo-Json -InputObject $names -Compress
    [IO.File]::WriteAllText((Join-Path $out ($code + '.json')), $json, $utf8)
    $total += $names.Count
  }
  [IO.File]::WriteAllText((Join-Path $out 'manifest.json'), (ConvertTo-Json -InputObject @($groups.Keys | Sort-Object) -Compress), $utf8)
  Write-Host "GeoNames: $($groups.Count) country codes, $total city names. Import complete."
} finally { Remove-Item -LiteralPath $tmp -Recurse -Force }
