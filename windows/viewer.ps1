# Simple Windows test viewer for Markdown Viewer.
# Launches the built-in viewer in an Edge app window (no install needed).
# Usage: drag a .md file onto "Markdown Viewer.cmd" (or run it with the path).
param([string]$Path = "")

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$html = [IO.File]::ReadAllText((Join-Path $root "..\viewer.html"))

if ($Path -and (Test-Path -LiteralPath $Path)) {
    $md = [IO.File]::ReadAllText((Resolve-Path -LiteralPath $Path))
    $mdJson = ($md | ConvertTo-Json -Compress) -replace '<', '\u003c'
    $dir = (Get-Item -LiteralPath $Path).DirectoryName -replace '\\', '/'
    $base = '<base href="file:///' + $dir + '/">'
} else {
    $mdJson = "null"
    $base = ""
}

$html = $html -replace '<head>', ('<head>' + $base)
$inject = '<script>window.__md = ' + $mdJson + ';</script>'
$html = $html -replace '</body>', ($inject + '</body>')

$out = Join-Path $env:TEMP "MarkdownViewer.html"
[IO.File]::WriteAllText($out, $html, (New-Object System.Text.UTF8Encoding($false)))
$fileUrl = "file:///" + ($out -replace '\\', '/')

$edge = @(
    "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
    "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
    "$env:LOCALAPPDATA\Microsoft\Edge\Application\msedge.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1

if ($edge) {
    Start-Process -FilePath $edge -ArgumentList ('--app=' + $fileUrl)
} else {
    Start-Process $out
}
