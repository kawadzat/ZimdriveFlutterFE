# Run Flutter web with HTTPS so geolocation works.
# Requires mkcert: https://github.com/FiloSottile/mkcert#installation
# On Windows: choco install mkcert
# Then: mkcert -install

$certDir = Join-Path $PSScriptRoot ".." "certs"
$certPath = Join-Path $certDir "localhost.pem"
$keyPath = Join-Path $certDir "localhost-key.pem"

if (-not (Test-Path $certPath) -or -not (Test-Path $keyPath)) {
    Write-Host "Creating certificates..."
    New-Item -ItemType Directory -Force -Path $certDir | Out-Null
    $mkcert = Get-Command mkcert -ErrorAction SilentlyContinue
    if (-not $mkcert) {
        Write-Host "mkcert not found. Install it first:"
        Write-Host "  Windows: choco install mkcert"
        Write-Host "  Then run: mkcert -install"
        Write-Host ""
        Write-Host "Or run without HTTPS: flutter run -d chrome"
        exit 1
    }
    Push-Location $certDir
    mkcert -install 2>$null
    mkcert localhost
    Pop-Location
}

if (Test-Path $certPath) {
    Write-Host "Running with HTTPS - geolocation will work at https://localhost:8080"
    flutter run -d chrome --web-port 8080 --web-hostname localhost --web-tls-cert-path $certPath --web-tls-cert-key-path $keyPath @args
} else {
    Write-Host "Certificates not found. Run: flutter run -d chrome"
    exit 1
}
