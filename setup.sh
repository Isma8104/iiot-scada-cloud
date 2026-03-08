#!/bin/bash

# Docker Multi-Service Setup Script
# This script helps you set up the Docker environment

set -e

echo "🚀 Setting up Docker Multi-Service Environment..."
echo ""

# Create necessary directories
echo "📁 Creating directory structure..."
mkdir -p nginx/sites-enabled
mkdir -p mysql
mkdir -p ssl
mkdir -p data/mysql
mkdir -p data/redis
mkdir -p data/n8n
mkdir -p data/n8n-files
mkdir -p data/nodered
mkdir -p data/evolution/instances
mkdir -p data/evolution/store
mkdir -p data/influxdb
mkdir -p data/grafana
mkdir -p grafana/provisioning/datasources
mkdir -p grafana/provisioning/dashboards

# Check if frontend directory exists
if [ ! -d "/opt/viajeroMorlaco" ]; then
    echo "⚠️  Warning: Frontend directory /opt/viajeroMorlaco not found"
    echo "   Make sure your frontend files are at /opt/viajeroMorlaco"
else
    echo "✅ Frontend directory found at /opt/viajeroMorlaco"
fi

echo "✅ Directories created"
echo ""

# Check if .env exists
if [ ! -f .env ]; then
    echo "📝 Creating .env file from env.example..."
    cp env.example .env
    echo "⚠️  IMPORTANT: Please edit .env file and set secure passwords!"
    echo "   Run: nano .env (or use your preferred editor)"
    echo ""
    read -p "Press Enter after you've updated .env file..."
else
    echo "✅ .env file already exists"
    echo ""
fi

# Check if Docker is installed
if ! command -v docker &> /dev/null; then
    echo "❌ Docker is not installed. Please install Docker first."
    exit 1
fi

# Check if Docker Compose is installed
if ! command -v docker-compose &> /dev/null && ! docker compose version &> /dev/null; then
    echo "❌ Docker Compose is not installed. Please install Docker Compose first."
    exit 1
fi

echo "🐳 Starting Docker services..."
echo ""

# Start services
if docker compose version &> /dev/null; then
    docker compose up -d
else
    docker-compose up -d
fi

echo ""
echo "✅ Setup complete!"
echo ""
echo "📋 Service URLs (replace YOUR_HOST with your IP or domain):"
echo "   Frontend:      http://${HOST:-localhost}"
echo "   Evolution API: http://${HOST:-localhost}/evolution/"
echo "   n8n:           http://${HOST:-localhost}/n8n/"
echo "   Node-RED:      http://${HOST:-localhost}/nodered/"
echo ""
echo "📊 Check service status:"
if docker compose version &> /dev/null; then
    echo "   docker compose ps"
    echo ""
    echo "📝 View logs:"
    echo "   docker compose logs -f"
else
    echo "   docker-compose ps"
    echo ""
    echo "📝 View logs:"
    echo "   docker-compose logs -f"
fi
echo ""
echo "⚠️  Don't forget to:"
echo "   1. Verify frontend files are at /opt/viajeroMorlaco"
echo "   2. Configure SSL certificates in ./ssl directory (optional)"
echo ""
