Add-Type -AssemblyName PresentationCore, PresentationFramework, WindowsBase
$tf = [System.Windows.Media.Typeface]::new([System.Windows.Media.FontFamily]::new('Bahnschrift'), [System.Windows.FontStyles]::Normal, [System.Windows.FontWeights]::Regular, [System.Windows.FontStretches]::Normal)
function Outline([string]$text) {
  $ft = [System.Windows.Media.FormattedText]::new($text, [Globalization.CultureInfo]::InvariantCulture, [System.Windows.FlowDirection]::LeftToRight, $tf, 200, [System.Windows.Media.Brushes]::Black, 1.0)
  $geo = $ft.BuildGeometry([System.Windows.Point]::new(0,0)).GetOutlinedPathGeometry()
  $d = $geo.ToString([Globalization.CultureInfo]::InvariantCulture)
  if ($d.StartsWith('F1')) { $d = $d.Substring(2) } elseif ($d.StartsWith('F0')) { $d = $d.Substring(2) }
  [pscustomobject]@{ d=$d; advance=[math]::Round($ft.WidthIncludingTrailingWhitespace,4); bounds=@([math]::Round($geo.Bounds.X,3),[math]::Round($geo.Bounds.Y,3),[math]::Round($geo.Bounds.Width,3),[math]::Round($geo.Bounds.Height,3)) }
}
$out = [ordered]@{}
$out.roxy = Outline 'roxy'
$out.P = Outline 'P'
$out.Proxy = Outline 'Proxy'
$out | ConvertTo-Json -Depth 6 -Compress | Set-Content -Encoding utf8 'brandbook\_build\roxy.json'
$out.roxy | Select-Object advance,bounds | Format-List
$out.P | Select-Object advance,bounds | Format-List
