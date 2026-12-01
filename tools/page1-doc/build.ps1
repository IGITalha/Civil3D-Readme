# Rebuilds "Page 1 Automation - Standards and Scenarios.docx" in the repo root.
#   1. draws the diagrams (diagrams.js -> img\d*.html) and renders them to PNG with Edge
#   2. builds the Word file (build.js), using img\d*.png and the client screenshots img\s_*.png
#   3. opens it in Word to fill in the contents list, then saves it to the repo root
# Client screenshots (img\s_*.png) are NOT in git (public repo): keep them on your PC.
# Close the .docx in Word before running.

$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$img  = Join-Path $here 'img'
$out  = Join-Path (Split-Path (Split-Path $here)) 'Page 1 Automation - Standards and Scenarios.docx'
$tmp  = Join-Path $env:TEMP 'page1-doc.docx'

Push-Location $here
try {
    if (-not (Test-Path 'node_modules\docx')) { npm install --silent }

    node diagrams.js $img
    $edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
    foreach ($line in Get-Content (Join-Path $img 'list.txt')) {
        $name, $w, $h = $line -split ' '
        $url = 'file:///' + ($img -replace '\\', '/') + "/$name.html"
        & $edge --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=2 "--window-size=$w,$h" "--screenshot=$img\$name.png" $url 2>$null | Out-Null
    }

    $missing = Get-ChildItem $img -Filter 's_*.png' | Measure-Object
    if ($missing.Count -eq 0) { Write-Warning 'No client screenshots (img\s_*.png) found; build.js will stop. See README.md.' }

    node build.js $tmp

    $word = New-Object -ComObject Word.Application
    $word.Visible = $false
    try {
        $doc = $word.Documents.Open($tmp, $false, $false)
        $doc.TablesOfContents | ForEach-Object { $_.Update() }
        $doc.SaveAs2($out, 16)
        $doc.Close($false)
    } finally { try { $word.Quit() } catch {} }
    Write-Host "Written: $out"
} finally { Pop-Location }
