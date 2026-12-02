# Empacota o plugin (plugin.json + backend/ + public/) em plugin.zip na raiz do repo.
# Usa System.IO.Compression.ZipFile para garantir entradas com "/" (não "\"), exigido pelo loader.

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$zipPath = Join-Path $repoRoot "plugin.zip"

# Trava anti-drift: "version" de plugin.json deve ser igual a LT_PLUGIN_VERSION de public/luatools.js.
# Falha antes de tocar no zip existente.
$manifestVersion = (Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot "plugin.json") | ConvertFrom-Json).version
$jsText = Get-Content -Raw -Encoding UTF8 (Join-Path $repoRoot "public/luatools.js")
if ($jsText -notmatch 'const\s+LT_PLUGIN_VERSION\s*=\s*"([^"]+)"') {
    Write-Error "LT_PLUGIN_VERSION nao encontrada em public/luatools.js; plugin.zip nao gerado."
    exit 1
}
$jsVersion = $Matches[1]
if ($manifestVersion -ne $jsVersion) {
    Write-Error "Versao divergente: plugin.json=$manifestVersion, luatools.js LT_PLUGIN_VERSION=$jsVersion; plugin.zip nao gerado."
    exit 1
}
Write-Host "Versao OK: $manifestVersion"

if (Test-Path $zipPath) {
    Remove-Item $zipPath -Force
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$includePaths = @("plugin.json", "backend", "public")

$zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)

try {
    foreach ($item in $includePaths) {
        $fullItemPath = Join-Path $repoRoot $item

        if (Test-Path $fullItemPath -PathType Leaf) {
            $entryName = $item -replace '\\', '/'
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $zip, $fullItemPath, $entryName, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
        }
        else {
            Get-ChildItem -Path $fullItemPath -Recurse -File | ForEach-Object {
                $relative = $_.FullName.Substring($repoRoot.Length + 1) -replace '\\', '/'
                [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                    $zip, $_.FullName, $relative, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
            }
        }
    }
}
finally {
    $zip.Dispose()
}

$hash = (Get-FileHash -Path $zipPath -Algorithm SHA256).Hash
$size = (Get-Item $zipPath).Length

Write-Host "plugin.zip gerado em $zipPath"
Write-Host "Tamanho: $size bytes"
Write-Host "SHA-256: $hash"
