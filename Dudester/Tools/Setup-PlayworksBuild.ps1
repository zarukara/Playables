$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$packageRoot = Join-Path $PSScriptRoot 'ReferenceAssemblies/net47/1.0.3'
$archive = Join-Path $projectRoot '.utmp/microsoft.netframework.referenceassemblies.net47.1.0.3.zip'
$expectedHash = 'B1E7F2EA457EE84FDACAA67D0B37445B31606E4F75C8939A57BF4A6836001D45'
New-Item -ItemType Directory -Path (Split-Path -Parent $archive) -Force | Out-Null
Invoke-WebRequest -Uri 'https://api.nuget.org/v3-flatcontainer/microsoft.netframework.referenceassemblies.net47/1.0.3/microsoft.netframework.referenceassemblies.net47.1.0.3.nupkg' -OutFile $archive
if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $expectedHash) {
    throw 'The Microsoft reference assembly package checksum does not match.'
}
Expand-Archive -LiteralPath $archive -DestinationPath $packageRoot -Force
Write-Host 'Official .NET 4.7 reference assemblies are ready locally. Refocus/restart Unity before building.'
