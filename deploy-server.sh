#!/bin/bash

# Quick deployment script for your server
# Run this script on your server after uploading the Docker files
# Set HOST to your server IP/domain for the printed URLs, e.g. HOST=192.168.1.10 ./deploy-server.sh

set -e

echo "🚀 Deploying Docker Services to Server..."
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then 
    echo "⚠️  Please run as root or with sudo"
    exit 1
fi

# Verify frontend exists
if [ ! -d "/opt/viajeroMorlaco" ]; then
    echo "❌ Frontend directory /opt/viajeroMorlaco not found!"
    exit 1
fi

echo "✅ Frontend found at /opt/viajeroMorlaco"
echo ""

# Create data directories
echo "📁 Creating data directories..."
mkdir -p data/{mysql,redis,n8n,n8n-files,nodered,evolution/{instances,store}}
mkdir -p ssl
echo "✅ Directories created"
echo ""

# Check if .env exists
if [ ! -f .env ]; then
    echo "📝 Creating .env file..."
    if [ -f env.example ]; then
        cp env.example .env
        echo "⚠️  IMPORTANT: Edit .env file and set secure passwords!"
        echo ""
        echo "Quick key generation:"
        echo "  JWT_SECRET=$(openssl rand -base64 32)"
        echo "  N8N_ENCRYPTION_KEY=$(openssl rand -hex 16)"
        echo ""
        read -p "Press Enter to edit .env file (Ctrl+X to save in nano)..."
        nano .env
    else
        echo "❌ env.example not found!"
        exit 1
    fi
else
    echo "✅ .env file exists"
fi

# Check Docker
if ! command -v docker &> /dev/null; then
    echo "❌ Docker not installed. Installing..."
    apt update
    apt install -y docker.io docker-compose
    systemctl enable docker
    systemctl start docker
fi

# Check Docker Compose
if ! docker compose version &> /dev/null 2>&1 && ! command -v docker-compose &> /dev/null; then
    echo "❌ Docker Compose not found. Installing..."
    apt install -y docker-compose
fi

# Stop any existing nginx
if systemctl is-active --quiet nginx; then
    echo "🛑 Stopping existing nginx service..."
    systemctl stop nginx
    systemctl disable nginx
fi

# Check for port conflicts
echo "🔍 Checking for port conflicts..."
for port in 80 443 8080 5678 1880; do
    if netstat -tuln | grep -q ":$port "; then
        echo "⚠️  Port $port is in use. You may need to stop the service using it."
    fi
done

echo ""
echo "🐳 Starting Docker services..."
echo ""

# Start services
if docker compose version &> /dev/null 2>&1; then
    docker compose up -d
else
    docker-compose up -d
fi

echo ""
echo "⏳ Waiting for services to start..."
sleep 10

# Check status
echo ""
echo "📊 Service Status:"
if docker compose version &> /dev/null 2>&1; then
    docker compose ps
else
    docker-compose ps
fi

echo ""
echo "✅ Deployment complete!"
echo ""
echo "📋 Access your services (set HOST to your server IP for correct URLs):"
echo "   Frontend:      http://${HOST:-localhost}"
echo "   Evolution API: http://${HOST:-localhost}/evolution/"
echo "   n8n:           http://${HOST:-localhost}/n8n/"
echo "   Node-RED:      http://${HOST:-localhost}/nodered/"
echo ""
echo "📝 View logs:"
if docker compose version &> /dev/null 2>&1; then
    echo "   docker compose logs -f"
else
    echo "   docker-compose logs -f"
fi
echo ""
