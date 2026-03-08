#!/usr/bin/env python3
"""
OPC UA Server Backend
Recibe datos del gateway y los guarda en InfluxDB (series de tiempo) y MySQL (estado)
"""

import asyncio
import logging
import os
from datetime import datetime
from asyncua import Server, ua, uamethod
from influxdb_client import InfluxDBClient, Point
from influxdb_client.client.write_api import SYNCHRONOUS
import pymysql
# Las variables de entorno se pasan desde docker-compose.yml
# No necesitamos cargar .env manualmente

# Configuración
OPCUA_PORT = int(os.getenv("OPCUA_PORT", "4840"))
OPCUA_ENDPOINT = f"opc.tcp://0.0.0.0:{OPCUA_PORT}/tanque/server"

# InfluxDB
INFLUXDB_URL = os.getenv("INFLUXDB_URL", "http://influxdb:8086")
INFLUXDB_TOKEN = os.getenv("INFLUXDB_ADMIN_TOKEN", "").strip()
INFLUXDB_ORG = os.getenv("INFLUXDB_ORG", "myorg")
INFLUXDB_BUCKET = os.getenv("INFLUXDB_BUCKET", "mybucket")

# MySQL
MYSQL_HOST = os.getenv("MYSQL_HOST", "mysql-db")
MYSQL_PORT = int(os.getenv("MYSQL_PORT", "3306"))
MYSQL_USER = os.getenv("MYSQL_USER", "evolution")
MYSQL_PASSWORD = os.getenv("MYSQL_PASSWORD", "")
MYSQL_DATABASE = os.getenv("MYSQL_DATABASE", "evolution_api")

# Configurar logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

# Clientes globales
influx_client = None
influx_write_api = None
mysql_conn = None


async def init_influxdb():
    """Inicializar conexión a InfluxDB"""
    global influx_client, influx_write_api
    try:
        if not INFLUXDB_TOKEN:
            logger.warning("⚠️  INFLUXDB_ADMIN_TOKEN no configurado. InfluxDB no estará disponible.")
            logger.warning("   Ejecuta: ./get-influxdb-token.sh para obtener un token")
            return False
        
        influx_client = InfluxDBClient(
            url=INFLUXDB_URL,
            token=INFLUXDB_TOKEN,
            org=INFLUXDB_ORG
        )
        influx_write_api = influx_client.write_api(write_options=SYNCHRONOUS)
        
        # Verificar conexión intentando leer buckets
        try:
            buckets_api = influx_client.buckets_api()
            buckets_api.find_bucket_by_name(INFLUXDB_BUCKET)
            logger.info(f"✅ Conectado a InfluxDB: {INFLUXDB_URL}")
            logger.info(f"   Org: {INFLUXDB_ORG}, Bucket: {INFLUXDB_BUCKET}")
            return True
        except Exception as e:
            logger.error(f"❌ Error verificando conexión a InfluxDB: {e}")
            logger.error(f"   Verifica que el token sea válido y tenga permisos")
            return False
    except Exception as e:
        logger.error(f"❌ Error conectando a InfluxDB: {e}")
        return False


def init_mysql():
    """Inicializar conexión a MySQL"""
    global mysql_conn
    try:
        mysql_conn = pymysql.connect(
            host=MYSQL_HOST,
            port=MYSQL_PORT,
            user=MYSQL_USER,
            password=MYSQL_PASSWORD,
            database=MYSQL_DATABASE,
            charset='utf8mb4',
            cursorclass=pymysql.cursors.DictCursor
        )
        logger.info(f"✅ Conectado a MySQL: {MYSQL_HOST}:{MYSQL_PORT}/{MYSQL_DATABASE}")
        
        # Crear tabla si no existe
        with mysql_conn.cursor() as cursor:
            cursor.execute("""
                CREATE TABLE IF NOT EXISTS tanque_estado (
                    id INT AUTO_INCREMENT PRIMARY KEY,
                    timestamp DATETIME DEFAULT CURRENT_TIMESTAMP,
                    nivel DECIMAL(10, 2),
                    temperatura DECIMAL(10, 2),
                    motor BOOLEAN,
                    niquelina BOOLEAN,
                    alarma VARCHAR(255),
                    INDEX idx_timestamp (timestamp)
                ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
            """)
            mysql_conn.commit()
        return True
    except Exception as e:
        logger.error(f"❌ Error conectando a MySQL: {e}")
        return False


def save_to_influxdb(nivel, temperatura, motor, niquelina, alarma):
    """Guardar datos en InfluxDB (series de tiempo)"""
    if not influx_write_api:
        return False
    
    try:
        point = Point("tanque_mediciones") \
            .tag("equipo", "tanque") \
            .field("nivel", float(nivel)) \
            .field("temperatura", float(temperatura)) \
            .field("motor", 1 if motor else 0) \
            .field("niquelina", 1 if niquelina else 0) \
            .field("alarma", str(alarma)) \
            .time(datetime.utcnow())
        
        influx_write_api.write(
            bucket=INFLUXDB_BUCKET,
            org=INFLUXDB_ORG,
            record=point
        )
        return True
    except Exception as e:
        logger.error(f"❌ Error guardando en InfluxDB: {e}")
        return False


def save_to_mysql(nivel, temperatura, motor, niquelina, alarma):
    """Guardar estado actual en MySQL"""
    if not mysql_conn:
        return False
    
    try:
        with mysql_conn.cursor() as cursor:
            # Insertar nuevo registro
            cursor.execute("""
                INSERT INTO tanque_estado (nivel, temperatura, motor, niquelina, alarma)
                VALUES (%s, %s, %s, %s, %s)
            """, (nivel, temperatura, motor, niquelina, alarma))
            mysql_conn.commit()
        return True
    except Exception as e:
        logger.error(f"❌ Error guardando en MySQL: {e}")
        return False


# Variables globales para los nodos
var_nivel = None
var_temp = None
var_motor = None
var_niquelina = None
var_alarma = None

# Valores anteriores para detectar cambios
last_values = {
    "nivel": None,
    "temperatura": None,
    "motor": None,
    "niquelina": None,
    "alarma": None
}


async def check_and_save():
    """Verifica cambios en los nodos y guarda en BD"""
    global last_values, var_nivel, var_temp, var_motor, var_niquelina, var_alarma
    
    try:
        # Leer valores actuales
        nivel = await var_nivel.read_value()
        temperatura = await var_temp.read_value()
        motor = await var_motor.read_value()
        niquelina = await var_niquelina.read_value()
        alarma = await var_alarma.read_value()
        
        # Detectar si hubo cambios
        changed = False
        if (last_values["nivel"] != nivel or 
            last_values["temperatura"] != temperatura or
            last_values["motor"] != motor or
            last_values["niquelina"] != niquelina or
            last_values["alarma"] != alarma):
            changed = True
        
        # Si hubo cambios, guardar
        if changed:
            logger.info(f"📝 Cambio detectado: Nivel={nivel}%, Temp={temperatura}°C, Motor={motor}, Niquelina={niquelina}, Alarma={alarma}")
            
            # Guardar en InfluxDB (series de tiempo - cada cambio)
            save_to_influxdb(nivel, temperatura, motor, niquelina, alarma)
            
            # Guardar en MySQL
            save_to_mysql(nivel, temperatura, motor, niquelina, alarma)
            
            logger.info(f"💾 Datos guardados en BD")
            
            # Actualizar valores anteriores
            last_values = {
                "nivel": nivel,
                "temperatura": temperatura,
                "motor": motor,
                "niquelina": niquelina,
                "alarma": alarma
            }
            
    except Exception as e:
        logger.error(f"❌ Error verificando cambios: {e}")


async def main():
    global server, var_nivel, var_temp, var_motor, var_niquelina, var_alarma
    
    # Inicializar conexiones
    logger.info("🚀 Iniciando servidor OPC UA...")
    
    if not init_mysql():
        logger.warning("⚠️ MySQL no disponible, continuando sin MySQL...")
    
    if not await init_influxdb():
        logger.warning("⚠️ InfluxDB no disponible, continuando sin InfluxDB...")
    
    # Crear servidor OPC UA
    server = Server()
    await server.init()
    server.set_endpoint(OPCUA_ENDPOINT)
    server.set_server_name("Tanque OPC UA Server")
    
    # Registrar namespace 2 (el que usa el gateway)
    # asyncua usa índices 0, 1, 2 para namespaces estándar
    # Necesitamos asegurarnos de que el namespace 2 existe
    ns2_uri = "http://tanque.opcua.server"
    try:
        # Intentar obtener el índice del namespace 2
        ns2_idx = await server.get_namespace_index(ns2_uri)
    except:
        # Si no existe, registrarlo (probablemente será índice 2)
        ns2_idx = await server.register_namespace(ns2_uri)
    
    # Si el índice no es 2, necesitamos usar el índice correcto
    # El gateway usa ns=2, así que debemos asegurarnos de que nuestros nodos estén en ese namespace
    # Crear estructura de objetos en el namespace correcto
    tanque_obj = await server.nodes.objects.add_object(ns2_idx, "Tanque")
    
    # Crear variables con los IDs exactos que espera el gateway (ns=2)
    # Usamos el índice que obtuvimos, pero el gateway espera ns=2
    var_nivel = await tanque_obj.add_variable(f"ns={ns2_idx};s=Tanque.Nivel", "Nivel", 0.0)
    var_temp = await tanque_obj.add_variable(f"ns={ns2_idx};s=Tanque.Temperatura", "Temperatura", 0.0)
    var_motor = await tanque_obj.add_variable(f"ns={ns2_idx};s=Tanque.Motor", "Motor", False)
    var_niquelina = await tanque_obj.add_variable(f"ns={ns2_idx};s=Tanque.Niquelina", "Niquelina", False)
    var_alarma = await tanque_obj.add_variable(f"ns={ns2_idx};s=Tanque.Alarma", "Alarma", "Iniciando")
    
    # Hacer las variables escribibles
    await var_nivel.set_writable()
    await var_temp.set_writable()
    await var_motor.set_writable()
    await var_niquelina.set_writable()
    await var_alarma.set_writable()
    
    # Las variables ya están en el scope global (declaradas al inicio de main())
    logger.info(f"📦 Namespace usado: {ns2_idx} (URI: {ns2_uri})")
    
    # Iniciar servidor
    async with server:
        logger.info(f"✅ Servidor OPC UA iniciado en: {OPCUA_ENDPOINT}")
        logger.info(f"📡 Esperando conexiones del gateway...")
        logger.info(f"📊 Nodos disponibles (namespace {ns2_idx}):")
        logger.info(f"   - ns={ns2_idx};s=Tanque.Nivel")
        logger.info(f"   - ns={ns2_idx};s=Tanque.Temperatura")
        logger.info(f"   - ns={ns2_idx};s=Tanque.Motor")
        logger.info(f"   - ns={ns2_idx};s=Tanque.Niquelina")
        logger.info(f"   - ns={ns2_idx};s=Tanque.Alarma")
        logger.info(f"⚠️  NOTA: Si el gateway usa ns=2, asegúrate de que el namespace {ns2_idx} coincida")
        
        # Bucle para verificar cambios periódicamente
        async def monitor_loop():
            while True:
                await check_and_save()
                await asyncio.sleep(0.5)  # Verificar cada 500ms
        
        # Iniciar bucle de monitoreo en background
        asyncio.create_task(monitor_loop())
        
        # Mantener el servidor corriendo
        await asyncio.Event().wait()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        logger.info("\n🛑 Deteniendo servidor...")
        if influx_client:
            influx_client.close()
        if mysql_conn:
            mysql_conn.close()
