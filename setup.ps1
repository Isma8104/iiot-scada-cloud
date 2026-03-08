# Docker Multi-Service Setup Script for Windows PowerShell
# This script helps you set up the Docker environment

Write-Host "🚀 Setting up Docker Multi-Service Environment..." -ForegroundColor Cyan
Write-Host ""

# Create necessary directories
Write-Host "📁 Creating directory structure..." -ForegroundColor Yellow
New-Item -ItemType Directory -Force -Path "nginx\sites-enabled" | Out-Null
New-Item -ItemType Directory -Force -Path "mysql" | Out-Null
New-Item -ItemType Directory -Force -Path "frontend" | Out-Null
New-Item -ItemType Directory -Force -Path "ssl" | Out-Null
New-Item -ItemType Directory -Force -Path "data\mysql" | Out-Null
New-Item -ItemType Directory -Force -Path "data\redis" | Out-Null
New-Item -ItemType Directory -Force -Path "data\n8n" | Out-Null
New-Item -ItemType Directory -Force -Path "data\n8n-files" | Out-Null
New-Item -ItemType Directory -Force -Path "data\nodered" | Out-Null
New-Item -ItemType Directory -Force -Path "data\evolution\instances" | Out-Null
New-Item -ItemType Directory -Force -Path "data\evolution\store" | Out-Null

Write-Host "✅ Directories created" -ForegroundColor Green
Write-Host ""

# Check if .env exists
if (-Not (Test-Path ".env")) {
    Write-Host "📝 Creating .env file from env.example..." -ForegroundColor Yellow
    Copy-Item "env.example" ".env"
    Write-Host "⚠️  IMPORTANT: Please edit .env file and set secure passwords!" -ForegroundColor Red
    Write-Host "   Open .env in your text editor and update all passwords"
    Write-Host ""
    $response = Read-Host "Press Enter after you've updated .env file"
} else {
    Write-Host "✅ .env file already exists" -ForegroundColor Green
    Write-Host ""
}

# Check if Docker is installed
try {
    docker --version | Out-Null
} catch {
    Write-Host "❌ Docker is not installed. Please install Docker Desktop first." -ForegroundColor Red
    exit 1
}

# Check if Docker Compose is available
try {
    docker compose version | Out-Null
    $composeCmd = "docker compose"
} catch {
    try {
        docker-compose --version | Out-Null
        $composeCmd = "docker-compose"
    } catch {
        Write-Host "❌ Docker Compose is not available. Please install Docker Compose first." -ForegroundColor Red
        exit 1
    }
}

Write-Host "🐳 Starting Docker services..." -ForegroundColor Yellow
Write-Host ""

# Start services
Invoke-Expression "$composeCmd up -d"

Write-Host ""
Write-Host "✅ Setup complete!" -ForegroundColor Green
Write-Host ""
$hostUrl = if ($env:HOST) { $env:HOST } else { 'localhost' }
Write-Host "📋 Service URLs (set `$env:HOST to your IP or domain if needed):" -ForegroundColor Cyan
Write-Host "   Frontend:      http://$hostUrl"
Write-Host "   Evolution API: http://$hostUrl/evolution/"
Write-Host "   n8n:           http://$hostUrl/n8n/"
Write-Host "   Node-RED:      http://$hostUrl/nodered/"
Write-Host ""
Write-Host "📊 Check service status:" -ForegroundColor Cyan
Write-Host "   $composeCmd ps"
Write-Host ""
Write-Host "📝 View logs:" -ForegroundColor Cyan
Write-Host "   $composeCmd logs -f"
Write-Host ""
Write-Host "⚠️  Don't forget to:" -ForegroundColor Yellow
Write-Host "   1. Place your frontend files in .\frontend directory"
Write-Host "   2. Configure SSL certificates in .\ssl directory (optional)"
Write-Host ""
