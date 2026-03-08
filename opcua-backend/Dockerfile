FROM python:3.11-slim

WORKDIR /app

# Instalar dependencias del sistema
RUN apt-get update && apt-get install -y \
    gcc \
    && rm -rf /var/lib/apt/lists/*

# Copiar requirements e instalar dependencias Python
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copiar código de la aplicación
COPY server.py .

# Exponer puerto OPC UA
EXPOSE 4840

# Nota: Las variables de entorno se pasan desde docker-compose.yml
# No necesitamos copiar .env al contenedor

# Comando para iniciar el servidor
CMD ["python", "server.py"]
