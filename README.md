# Arquitectura IIoT – Control y Monitorización Remota de Procesos Industriales

Sistema SCADA en la nube que integra procesos industriales heterogéneos mediante un **Gateway multiprotocolo** y el estándar **OPC UA**, desplegado en un VPS con Docker.

---

## 🏗️ Arquitectura del sistema

El sistema tiene **tres niveles**: campo (dispositivos), borde (Gateway) y nube (servicios).

```
┌─────────────────────────────────────────────────────────────────────────────────────────┐
│                              NIVEL DE CAMPO (OT)                                         │
├─────────────────┬─────────────────────────────┬─────────────────────────────────────────┤
│  Motor industrial│   Banda transportadora      │         Tanque de procesos              │
│  (Modbus TCP)    │   (CoAP)                    │         (MQTT)                          │
│  PLC Controllino │   ESP32                     │         ESP32                           │
│  Estrella-Triángulo│ Sensores, actuador, PWM  │         Nivel, temperatura              │
└────────┬─────────┴──────────────┬─────────────┴──────────────────┬──────────────────────┘
         │                        │                                 │
         ▼                        ▼                                 ▼
┌─────────────────────────────────────────────────────────────────────────────────────────┐
│                         GATEWAY MULTIPROTOCOLO (Python)                                   │
│  Cliente Modbus │ Cliente CoAP │ Cliente MQTT  →  Cliente OPC UA (sincroniza con nube)   │
└────────────────────────────────────────────┬────────────────────────────────────────────┘
                                             │ OPC UA (TCP :4840)
                                             ▼
┌─────────────────────────────────────────────────────────────────────────────────────────┐
│                              NIVEL NUBE (VPS – Docker)                                    │
│                                                                                           │
│  ┌──────────────────┐     ┌─────────────┐     ┌─────────────┐     ┌──────────────────┐  │
│  │ Servidor OPC UA   │────▶│  InfluxDB   │◀────│   Grafana   │     │     Node-RED     │  │
│  │ (opcua-backend)   │     │ (series     │     │ (dashboards │     │ (SCADA / HMI     │  │
│  │ Python/AsyncUA    │     │ temporales) │     │  :3000)     │     │  :1880)           │  │
│  │ :4840             │     │ :8086       │     └──────┬──────┘     └────────┬─────────┘  │
│  └────────┬──────────┘     └─────────────┘            │                     │            │
│           │                        ▲                   │                     │            │
│           │                        │                   │                     │            │
│           ▼                        │                   │                     ▼            │
│  ┌──────────────────┐             │             ┌─────┴─────┐     ┌──────────────────┐  │
│  │      MySQL        │─────────────┘             │   n8n     │────▶│  Evolution API   │  │
│  │ (estado, eventos, │  (consulta solo lectura)  │ (workflows│     │  (WhatsApp)      │  │
│  │  configuraciones) │◀──────────────────────────│   :5678)  │     │  :8080           │  │
│  │ :3306             │                           └───────────┘     └──────────────────┘  │
│  └──────────────────┘                                 ▲                    │            │
│                                                        │ "OPC: temperatura"  │            │
│  ┌──────────┐  ┌──────────┐                            │                    │            │
│  │ PostgreSQL│  │  Redis   │  (Evolution API)           └────────────────────┘            │
│  │  :5432   │  │  :6379   │                                                                 │
│  └──────────┘  └──────────┘                                                                 │
│                                                                                           │
│  Entrada: Nginx (:80 / :443)                                                              │
└─────────────────────────────────────────────────────────────────────────────────────────┘
```

### Procesos industriales simulados

| Proceso | Protocolo | Dispositivo | Descripción |
|--------|------------|-------------|-------------|
| **Motor industrial** | Modbus TCP | PLC Controllino MAXI | Arranque estrella-triángulo, control de velocidad (RPM), comandos Inicio/Paro |
| **Banda transportadora** | CoAP | ESP32 | Sensores inicio/fin, actuador, velocidad; recursos REST `banda/estado`, `banda/cmd` |
| **Tanque de procesos** | MQTT | ESP32 | Nivel y temperatura; tópicos `planta/tanque/datos` y `planta/tanque/limites` |

### Servicios en la nube (Docker Compose)

| Servicio | Puerto | Función |
|----------|--------|---------|
| **opcua-backend** | 4840 | Servidor OPC UA; recibe datos del Gateway y escribe en InfluxDB y MySQL |
| **Node-RED** | 1880 | Lógica SCADA, HMI web, orquestación de flujos |
| **InfluxDB** | 8086 | Series temporales (temperatura, nivel, RPM, velocidad) |
| **MySQL** | 3306 | Datos relacionales: estado del tanque, eventos, configuraciones |
| **Grafana** | 3000 | Dashboards y análisis histórico (datasource: InfluxDB) |
| **n8n** | 5678 | Automatización; flujo de consultas vía WhatsApp (solo lectura) |
| **Evolution API** | 8080 | Puente con WhatsApp; recibe mensajes y envía respuestas del agente n8n |
| **PostgreSQL** | 5432 | Base de datos de Evolution API |
| **Redis** | 6379 | Sesiones de Evolution API |
| **Nginx** | 80, 443 | Reverse proxy / frontend estático |

### Flujo de datos

1. **Campo → Nube:** El Gateway lee Modbus, CoAP y MQTT, traduce a OPC UA y escribe en el servidor OPC UA (`opcua-backend`). El backend detecta cambios en los nodos y persiste en **InfluxDB** (series temporales) y **MySQL** (estado actual, p. ej. tabla `tanque_estado`).
2. **Visualización:** Node-RED y Grafana consumen datos de InfluxDB (y MySQL si aplica) para HMI y dashboards.
3. **Consultas por WhatsApp:** El operador envía un mensaje con prefijo `OPC:` (ej. `OPC: temperatura`). Evolution API recibe el mensaje, n8n procesa la consulta contra InfluxDB/MySQL en **solo lectura** y devuelve la respuesta por WhatsApp.

---

## 📋 Índice (Guía de desarrollo)

1. [Arquitectura del sistema](#-arquitectura-del-sistema)
2. [Modificar server.py](#-modificar-serverpy)
3. [Subir cambios al servidor](#-subir-cambios-al-servidor)
4. [Actualizar el servicio](#-actualizar-el-servicio)
5. [Verificar cambios](#-verificar-cambios)
6. [Troubleshooting](#-troubleshooting)

---

## 🔧 Modificar server.py

### Ubicación del archivo

El archivo principal del backend está en:
```
opcua-backend/server.py
```

### Estructura del código

El archivo `server.py` contiene:

- **Configuración** (líneas 18-33): Variables de entorno y configuración
- **Funciones de inicialización** (líneas 48-95): `init_influxdb()` y `init_mysql()`
- **Funciones de guardado** (líneas 98-145): `save_to_influxdb()` y `save_to_mysql()`
- **Monitoreo de cambios** (líneas 163-200): `check_and_save()` - detecta cambios en nodos OPC UA
- **Función principal** (líneas 203-310): `main()` - inicializa el servidor OPC UA

### Ejemplo: Agregar un nuevo nodo OPC UA

1. **Agregar variable global** (después de línea 151):
```python
var_nuevo_nodo = None
```

2. **Crear el nodo en main()** (después de línea 249):
```python
var_nuevo_nodo = await tanque_obj.add_variable(f"ns={ns2_idx};s=Tanque.NuevoNodo", "NuevoNodo", 0.0)
await var_nuevo_nodo.set_writable()
```

3. **Agregar a check_and_save()** (después de línea 173):
```python
nuevo_valor = await var_nuevo_nodo.read_value()
```

4. **Agregar a last_values** (después de línea 160):
```python
"nuevo_nodo": None,
```

5. **Guardar en las funciones de BD** (modificar `save_to_influxdb` y `save_to_mysql`)

### Ejemplo: Modificar frecuencia de monitoreo

Cambiar la línea 280:
```python
await asyncio.sleep(0.5)  # Cambiar 0.5 a 1.0 para verificar cada 1 segundo
```

---

## 📤 Subir cambios al servidor

### Método 1: SCP (Recomendado para cambios rápidos)

Desde tu máquina local (Windows PowerShell):

```powershell
# Navegar al directorio del proyecto
cd "C:\Users\cicriollo\Documents\Ismael\Proyecto Docker"

# Subir solo server.py (más rápido)
scp opcua-backend/server.py root@YOUR_SERVER_IP:/opt/docker-services/opcua-backend/

# O subir todo el directorio opcua-backend (si modificaste otros archivos)
scp -r opcua-backend root@YOUR_SERVER_IP:/opt/docker-services/
```

### Método 2: Si modificaste docker-compose.yml

```powershell
scp docker-compose.yml root@YOUR_SERVER_IP:/opt/docker-services/
```

### Método 3: Subir múltiples archivos

```powershell
scp opcua-backend/server.py opcua-backend/requirements.txt docker-compose.yml root@YOUR_SERVER_IP:/opt/docker-services/
```

---

## 🔄 Actualizar el servicio

### Paso 1: Conectarse al servidor

```bash
ssh root@YOUR_SERVER_IP
cd /opt/docker-services
```

### Paso 2: Reconstruir la imagen (si modificaste server.py o requirements.txt)

```bash
# Reconstruir solo el servicio opcua-backend
docker compose build opcua-backend

# Esto tomará 1-2 minutos la primera vez, luego será más rápido (usa caché)
```

### Paso 3: Reiniciar el servicio

```bash
# Opción A: Reinicio simple (mantiene contenedor)
docker compose restart opcua-backend

# Opción B: Recrear contenedor (recomendado si cambiaste variables de entorno)
docker compose stop opcua-backend
docker compose rm -f opcua-backend
docker compose up -d opcua-backend
```

### Paso 4: Verificar que está corriendo

```bash
docker compose ps opcua-backend
```

Deberías ver algo como:
```
NAME              STATUS
opcua-backend     Up X seconds
```

---

## ✅ Verificar cambios

### Ver logs en tiempo real

```bash
docker compose logs -f opcua-backend
```

Presiona `Ctrl+C` para salir.

### Ver últimos logs

```bash
docker compose logs opcua-backend --tail 50
```

### Verificar que los cambios se aplicaron

```bash
# Ver variables de entorno
docker exec opcua-backend env | grep -E "INFLUXDB|MYSQL|OPCUA"

# Verificar que el código se actualizó (si agregaste logs)
docker compose logs opcua-backend | grep "tu_mensaje_de_log"
```

### Probar conexión OPC UA

Desde tu gateway Python, verifica que se conecta correctamente:
```python
# El gateway debería conectarse sin problemas
OPC_SERVER_URL = "opc.tcp://YOUR_SERVER_IP:4840"
```

---

## 🔍 Troubleshooting

### Error: "Container is restarting"

```bash
# Ver logs de error
docker compose logs opcua-backend --tail 100

# Verificar sintaxis de Python
docker exec opcua-backend python -m py_compile /app/server.py
```

### Error: "Module not found"

Si agregaste nuevas dependencias:

1. **Agregar a `opcua-backend/requirements.txt`**:
```
nueva-dependencia==1.0.0
```

2. **Subir requirements.txt**:
```powershell
scp opcua-backend/requirements.txt root@YOUR_SERVER_IP:/opt/docker-services/opcua-backend/
```

3. **Reconstruir imagen**:
```bash
docker compose build opcua-backend
docker compose up -d opcua-backend
```

### Error: "Variables de entorno no encontradas"

Verificar que las variables estén en `.env`:
```bash
cat .env | grep INFLUXDB_ADMIN_TOKEN
```

Si falta, agregarla:
```bash
nano .env
# Agregar: INFLUXDB_ADMIN_TOKEN=tu_token
```

Reiniciar servicio:
```bash
docker compose restart opcua-backend
```

### El servicio no inicia después de cambios

```bash
# 1. Ver logs detallados
docker compose logs opcua-backend

# 2. Verificar sintaxis
docker exec opcua-backend python -c "import sys; sys.path.insert(0, '/app'); import server"

# 3. Si hay errores, volver a la versión anterior
# (tienes que tener backup o revertir cambios)
```

### Cambios no se reflejan

```bash
# Asegúrate de haber reconstruido la imagen
docker compose build --no-cache opcua-backend

# Eliminar contenedor y volver a crear
docker compose stop opcua-backend
docker compose rm -f opcua-backend
docker compose up -d opcua-backend
```

---

## 📝 Flujo de trabajo recomendado

### Para cambios pequeños (solo server.py)

```powershell
# 1. Modificar server.py localmente
# 2. Subir al servidor
scp opcua-backend/server.py root@YOUR_SERVER_IP:/opt/docker-services/opcua-backend/

# 3. En el servidor
ssh root@YOUR_SERVER_IP
cd /opt/docker-services
docker compose build opcua-backend
docker compose restart opcua-backend
docker compose logs -f opcua-backend
```

### Para cambios grandes (múltiples archivos)

```powershell
# 1. Modificar archivos localmente
# 2. Subir todo el directorio
scp -r opcua-backend root@YOUR_SERVER_IP:/opt/docker-services/

# 3. En el servidor
ssh root@YOUR_SERVER_IP
cd /opt/docker-services
docker compose build opcua-backend
docker compose stop opcua-backend
docker compose rm -f opcua-backend
docker compose up -d opcua-backend
docker compose logs -f opcua-backend
```

---

## 🚀 Comandos rápidos de referencia

```bash
# Ver estado
docker compose ps

# Ver logs
docker compose logs -f opcua-backend

# Reconstruir
docker compose build opcua-backend

# Reiniciar
docker compose restart opcua-backend

# Recrear (limpio)
docker compose stop opcua-backend && docker compose rm -f opcua-backend && docker compose up -d opcua-backend

# Ver variables de entorno
docker exec opcua-backend env | grep -E "INFLUXDB|MYSQL"

# Entrar al contenedor (debug)
docker exec -it opcua-backend bash
```

---

## 📞 Información del servidor

Sustituye `YOUR_SERVER_IP` por la IP o dominio de tu servidor. **No subas tu archivo `.env`** (está en `.gitignore`); usa `env.example` como plantilla y configura allí tu IP, contraseñas y tokens.

- **IP/Host**: YOUR_SERVER_IP (configurar en `.env` y en los comandos `ssh`/`scp` de esta guía)
- **Usuario**: root
- **Ruta del proyecto**: `/opt/docker-services`
- **Ruta del backend**: `/opt/docker-services/opcua-backend`
- **Puerto OPC UA**: 4840
- **Endpoint OPC UA**: `opc.tcp://YOUR_SERVER_IP:4840`

---

## ⚠️ Notas importantes

1. **Siempre verifica los logs** después de hacer cambios
2. **Haz backup** de `server.py` antes de cambios grandes
3. **Prueba localmente** si es posible antes de subir al servidor
4. **Reconstruye la imagen** si cambias `requirements.txt` o `Dockerfile`
5. **Reinicia el servicio** si solo cambias `server.py`

---

**Última actualización**: 2026-01-18
#   i i o t - s c a d a - c l o u d  
 