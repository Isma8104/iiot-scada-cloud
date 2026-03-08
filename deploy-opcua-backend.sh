#!/bin/bash
# Script para desplegar el backend OPC UA

set -e

echo "🚀 Desplegando OPC UA Backend..."

cd /opt/docker-services

# 1. Verificar que existe el directorio opcua-backend
if [ ! -d "opcua-backend" ]; then
    echo "❌ Error: Directorio opcua-backend no encontrado"
    echo "   Asegúrate de haber subido todos los archivos al servidor"
    exit 1
fi

# 2. Verificar que existe .env
if [ ! -f ".env" ]; then
    echo "⚠️  Archivo .env no encontrado. Copiando desde env.example..."
    cp env.example .env
    echo "   Por favor, edita .env con tus contraseñas antes de continuar"
    exit 1
fi

# 3. Verificar variables requeridas en .env
echo "📋 Verificando variables de entorno..."

if ! grep -q "INFLUXDB_ADMIN_TOKEN=" .env || [ -z "$(grep '^INFLUXDB_ADMIN_TOKEN=' .env | cut -d'=' -f2)" ]; then
    echo "⚠️  INFLUXDB_ADMIN_TOKEN no configurado en .env"
    echo "   Ejecuta esto para obtener el token:"
    echo "   docker exec influxdb influx auth list"
    echo "   O crea uno nuevo en la interfaz web de InfluxDB"
fi

if ! grep -q "MYSQL_PASSWORD=" .env || [ -z "$(grep '^MYSQL_PASSWORD=' .env | cut -d'=' -f2)" ]; then
    echo "⚠️  MYSQL_PASSWORD no configurado en .env"
fi

# 4. Construir y levantar el servicio
echo "🔨 Construyendo imagen Docker..."
docker compose build opcua-backend

echo "🚀 Iniciando servicio OPC UA Backend..."
docker compose up -d opcua-backend

# 5. Esperar a que el servicio esté listo
echo "⏳ Esperando a que el servicio esté listo..."
sleep 10

# 6. Verificar estado
echo "📊 Estado del servicio:"
docker compose ps opcua-backend

# 7. Mostrar logs
echo ""
echo "📝 Últimos logs (Ctrl+C para salir):"
echo "   Para ver más logs: docker compose logs -f opcua-backend"
echo ""
docker compose logs --tail 30 opcua-backend

echo ""
echo "✅ OPC UA Backend desplegado!"
echo ""
echo "📡 Endpoint OPC UA: opc.tcp://${HOST:-localhost}:4840"
echo "📊 Nodos disponibles:"
echo "   - ns=2;s=Tanque.Nivel"
echo "   - ns=2;s=Tanque.Temperatura"
echo "   - ns=2;s=Tanque.Motor"
echo "   - ns=2;s=Tanque.Niquelina"
echo "   - ns=2;s=Tanque.Alarma"
echo ""
echo "💡 Actualiza tu gateway Python con:"
echo "   OPC_SERVER_URL = \"opc.tcp://YOUR_SERVER_IP:4840\""
