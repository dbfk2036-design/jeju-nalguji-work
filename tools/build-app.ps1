param([string]$AppDir, [string]$SrcFile = 'index.src.html', [string]$OutFile = 'index.html')
$utf8 = New-Object Text.UTF8Encoding($false)
function Min-Json([string]$s) {
  $sb = New-Object Text.StringBuilder; $in = $false; $esc = $false
  foreach ($ch in $s.ToCharArray()) {
    if ($in) { [void]$sb.Append($ch); if ($esc) { $esc = $false } elseif ($ch -eq '\') { $esc = $true } elseif ($ch -eq '"') { $in = $false } }
    elseif ($ch -eq '"') { $in = $true; [void]$sb.Append($ch) }
    elseif (-not [char]::IsWhiteSpace($ch)) { [void]$sb.Append($ch) }
  }
  $sb.ToString()
}
$map = [ordered]@{ FALLBACK_P='places.json'; FALLBACK_O='oreums.json'; FALLBACK_A='partners.json'; FALLBACK_PH='photos.json'; FALLBACK_X='experiences.json' }
$html = [IO.File]::ReadAllText((Join-Path $AppDir $SrcFile), $utf8)
foreach ($k in $map.Keys) {
  $j = Min-Json ([IO.File]::ReadAllText((Join-Path $AppDir $map[$k]), $utf8).TrimStart([char]0xFEFF))
  $html = $html.Replace("/*$k*/null", $j)
}
[IO.File]::WriteAllText((Join-Path $AppDir $OutFile), $html, $utf8)
