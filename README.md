# Arquitectura IIoT – Control y Monitorización Remota de Procesos Industriales

Sistema SCADA en la nube que integra procesos industriales heterogéneos mediante un **Gateway multiprotocolo** y el estándar **OPC UA**, desplegado en un VPS con Docker.

---

## Tabla de contenidos

- [Arquitectura del sistema](#arquitectura-del-sistema)
- [Procesos industriales](#procesos-industriales-simulados)
- [Servicios en la nube](#servicios-en-la-nube)
- [Flujo de datos](#flujo-de-datos)
- [Guía de desarrollo (OPC UA Backend)](#guía-de-desarrollo-opc-ua-backend)
- [Información del servidor](#información-del-servidor)

---

## Arquitectura del sistema

El sistema tiene **tres niveles**: campo (dispositivos), borde (Gateway) y nube (servicios).

```mermaid
flowchart TB
    subgraph CAMPO["Nivel de campo (OT)"]
        M[Motor industrial<br/>Modbus TCP · PLC Controllino]
        B[Banda transportadora<br/>CoAP · ESP32]
        T[Tanque de procesos<br/>MQTT · ESP32]
    end

    subgraph GATEWAY["Gateway multiprotocolo (Python)"]
        GW[Cliente Modbus · CoAP · MQTT<br/>→ Cliente OPC UA]
    end

    subgraph NUBE["Nivel nube (VPS · Docker)"]
        OPC[Servidor OPC UA<br/>opcua-backend :4840]
        INF[(InfluxDB :8086)]
        MY[(MySQL :3306)]
        GRAF[Grafana :3000]
        NR[Node-RED :1880]
        N8N[n8n :5678]
        EVO[Evolution API<br/>WhatsApp :8080]
    end

    M --> GW
    B --> GW
    T --> GW
    GW -->|OPC UA| OPC
    OPC --> INF
    OPC --> MY
    INF --> GRAF
    NR --> OPC
    EVO --> N8N
    N8N --> INF
    N8N --> MY
```

---

### Procesos industriales simulados

| Proceso | Protocolo | Dispositivo | Descripción |
| :--- | :--- | :--- | :--- |
| **Motor industrial** | Modbus TCP | PLC Controllino MAXI | Arranque estrella-triángulo, control de velocidad (RPM), comandos Inicio/Paro |
| **Banda transportadora** | CoAP | ESP32 | Sensores inicio/fin, actuador, velocidad; recursos REST `banda/estado`, `banda/cmd` |
| **Tanque de procesos** | MQTT | ESP32 | Nivel y temperatura; tópicos `planta/tanque/datos` y `planta/tanque/limites` |

---

### Servicios en la nube

| Servicio | Puerto | Función |
| :--- | :--- | :--- |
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

---

### Flujo de datos

1. **Campo → Nube:** El Gateway lee Modbus, CoAP y MQTT, traduce a OPC UA y escribe en el servidor OPC UA (`opcua-backend`). El backend detecta cambios en los nodos y persiste en **InfluxDB** (series temporales) y **MySQL** (estado actual, p. ej. tabla `tanque_estado`).
2. **Visualización:** Node-RED y Grafana consumen datos de InfluxDB (y MySQL si aplica) para HMI y dashboards.
3. **Consultas por WhatsApp:** El operador envía un mensaje con prefijo `OPC:` (ej. `OPC: temperatura`). Evolution API recibe el mensaje, n8n procesa la consulta contra InfluxDB/MySQL en **solo lectura** y devuelve la respuesta por WhatsApp.

---

## Guía de desarrollo (OPC UA Backend)

### Modificar server.py

**Ubicación:** `opcua-backend/server.py`

**Estructura del código:**

| Sección | Líneas | Descripción |
| :--- | :--- | :--- |
| Configuración | 18-33 | Variables de entorno |
| Inicialización | 48-95 | `init_influxdb()`, `init_mysql()` |
| Guardado | 98-145 | `save_to_influxdb()`, `save_to_mysql()` |
| Monitoreo | 163-200 | `check_and_save()` – detecta cambios en nodos OPC UA |
| Main | 203-310 | `main()` – inicia el servidor OPC UA |

**Ejemplo: agregar un nuevo nodo OPC UA**

1. Variable global (después de línea 151):

   ```python
   var_nuevo_nodo = None
   ```

2. Crear el nodo en `main()` (después de línea 249):

   ```python
   var_nuevo_nodo = await tanque_obj.add_variable(f"ns={ns2_idx};s=Tanque.NuevoNodo", "NuevoNodo", 0.0)
   await var_nuevo_nodo.set_writable()
   ```

3. Agregar a `check_and_save()` y a `last_values`, y guardar en `save_to_influxdb` y `save_to_mysql`.

**Modificar frecuencia de monitoreo:** en la línea 280 cambiar `await asyncio.sleep(0.5)` al valor deseado (ej. `1.0` para 1 segundo).

---

### Subir cambios al servidor

Desde tu máquina local (PowerShell), sustituye `YOUR_SERVER_IP` por tu IP o dominio:

```powershell
# Solo server.py
scp opcua-backend/server.py root@YOUR_SERVER_IP:/opt/docker-services/opcua-backend/

# Todo opcua-backend
scp -r opcua-backend root@YOUR_SERVER_IP:/opt/docker-services/

# docker-compose.yml
scp docker-compose.yml root@YOUR_SERVER_IP:/opt/docker-services/
```

---

### Actualizar el servicio

En el servidor:

```bash
ssh root@YOUR_SERVER_IP
cd /opt/docker-services

# Reconstruir (si cambiaste server.py o requirements.txt)
docker compose build opcua-backend

# Reiniciar
docker compose restart opcua-backend

# O recrear contenedor (si cambiaste .env)
docker compose stop opcua-backend && docker compose rm -f opcua-backend && docker compose up -d opcua-backend
```

Comprobar:

```bash
docker compose ps opcua-backend
docker compose logs -f opcua-backend
```

---

### Verificar cambios

```bash
# Variables de entorno
docker exec opcua-backend env | grep -E "INFLUXDB|MYSQL|OPCUA"

# Conexión OPC UA desde el gateway
# OPC_SERVER_URL = "opc.tcp://YOUR_SERVER_IP:4840"
```

---

### Troubleshooting

| Problema | Solución |
| :--- | :--- |
| Container reiniciando | `docker compose logs opcua-backend --tail 100` y `docker exec opcua-backend python -m py_compile /app/server.py` |
| Module not found | Añadir dependencia en `requirements.txt`, subir archivo, `docker compose build opcua-backend` |
| Variables de entorno no encontradas | Revisar `.env` (ej. `INFLUXDB_ADMIN_TOKEN`), reiniciar servicio |
| Cambios no se reflejan | `docker compose build --no-cache opcua-backend` y recrear contenedor |

---

### Comandos rápidos

```bash
docker compose ps
docker compose logs -f opcua-backend
docker compose build opcua-backend
docker compose restart opcua-backend
docker exec -it opcua-backend bash
```

---

## Información del servidor

Sustituye `YOUR_SERVER_IP` por la IP o dominio de tu servidor. **No subas tu archivo `.env`** (está en `.gitignore`); usa `env.example` como plantilla.

| Dato | Valor |
| :--- | :--- |
| IP/Host | YOUR_SERVER_IP (configurar en `.env` y en comandos de esta guía) |
| Usuario | root |
| Ruta del proyecto | `/opt/docker-services` |
| Ruta del backend | `/opt/docker-services/opcua-backend` |
| Puerto OPC UA | 4840 |
| Endpoint OPC UA | `opc.tcp://YOUR_SERVER_IP:4840` |

**Notas:** Verifica los logs tras cada cambio; haz backup de `server.py` antes de cambios grandes; reconstruye la imagen si modificas `requirements.txt` o `Dockerfile`.

---

*Última actualización: 2026-01-18*
