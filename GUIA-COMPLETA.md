# Guia Completa: Bot WhatsApp Clinica MISALUD

> Documentacion actualizada: 19 de marzo de 2026
> Proyecto: Clinica MISALUD - Bot de reservas dentales via WhatsApp

---

## Informacion del Servidor

| Recurso | Valor |
|---------|-------|
| VPS | Tu proveedor de VPS |
| IP | `YOUR_SERVER_IP` |
| SSH | `ssh root@YOUR_SERVER_IP` |
| n8n | `https://your-n8n-domain.com` |
| Evolution API | `http://YOUR_SERVER_IP:8080` |
| API Key | Generada con `openssl rand -hex 32` |
| Instancia WhatsApp | clinica |
| Numero clinica | Tu numero de WhatsApp |
| Supabase | `https://YOUR_PROJECT.supabase.co` |
| Google Calendar | OAuth2 configurado en n8n |

---

## PASO 1: Preparar maquina local (WSL)

```bash
sudo apt-get update && sudo apt-get install -y sshpass
```

Verificar conexion:
```bash
ssh root@YOUR_SERVER_IP "echo 'OK'"
```

---

## PASO 2: Generar API Key

```bash
openssl rand -hex 32
# Resultado: tu_clave_generada_aqui
```

---

## PASO 3: Crear .env de Evolution API

Archivo: `/opt/evolution-api/.env`

```env
SERVER_URL=http://YOUR_SERVER_IP:8080
SERVER_TYPE=http
SERVER_PORT=8080
AUTHENTICATION_TYPE=apikey
AUTHENTICATION_API_KEY=YOUR_API_KEY
DATABASE_ENABLED=true
DATABASE_PROVIDER=postgresql
DATABASE_CONNECTION_URI=postgresql://evolution_user:YOUR_DB_PASSWORD@127.0.0.1:5432/evolution_db?schema=public
DATABASE_CONNECTION_CLIENT_NAME=evolution_exchange
DATABASE_SAVE_DATA_INSTANCE=true
DATABASE_SAVE_DATA_NEW_MESSAGE=true
DATABASE_SAVE_MESSAGE_UPDATE=true
DATABASE_SAVE_DATA_CONTACTS=true
DATABASE_SAVE_DATA_CHATS=true
DATABASE_SAVE_DATA_LABELS=true
DATABASE_SAVE_DATA_HISTORIC=true
POSTGRES_DATABASE=evolution_db
POSTGRES_USERNAME=evolution_user
POSTGRES_PASSWORD=YOUR_DB_PASSWORD
CACHE_REDIS_ENABLED=true
CACHE_REDIS_URI=redis://127.0.0.1:6379
CACHE_REDIS_PREFIX_KEY=evolution
CACHE_REDIS_SAVE_INSTANCES=false
CACHE_LOCAL_ENABLED=false
WEBHOOK_GLOBAL_ENABLED=true
WEBHOOK_GLOBAL_URL=https://your-n8n-domain.com/webhook/wppconnect
WEBHOOK_EVENTS_MESSAGES_UPSERT=true
WEBHOOK_EVENTS_CONNECTION_UPDATE=true
WEBHOOK_EVENTS_APPLICATION_STARTUP=false
WEBHOOK_EVENTS_QRCODE_UPDATED=false
WEBHOOK_EVENTS_MESSAGES_SET=false
WEBHOOK_EVENTS_MESSAGES_EDITED=false
WEBHOOK_EVENTS_MESSAGES_UPDATE=false
WEBHOOK_EVENTS_MESSAGES_DELETE=false
WEBHOOK_EVENTS_SEND_MESSAGE=false
WEBHOOK_EVENTS_CONTACTS_SET=false
WEBHOOK_EVENTS_CONTACTS_UPSERT=false
WEBHOOK_EVENTS_CONTACTS_UPDATE=false
WEBHOOK_EVENTS_PRESENCE_UPDATE=false
WEBHOOK_EVENTS_CHATS_SET=false
WEBHOOK_EVENTS_CHATS_UPSERT=false
WEBHOOK_EVENTS_CHATS_UPDATE=false
WEBHOOK_EVENTS_CHATS_DELETE=false
WEBHOOK_EVENTS_GROUPS_UPSERT=false
WEBHOOK_EVENTS_GROUPS_UPDATE=false
WEBHOOK_EVENTS_GROUP_PARTICIPANTS_UPDATE=false
WEBHOOK_EVENTS_LABELS_EDIT=false
WEBHOOK_EVENTS_LABELS_ASSOCIATION=false
WEBHOOK_EVENTS_CALL=false
WEBHOOK_EVENTS_TYPEBOT_START=false
WEBHOOK_EVENTS_TYPEBOT_CHANGE_STATUS=false
WEBHOOK_EVENTS_ERRORS=false
WEBHOOK_EVENTS_ERRORS_WEBHOOK=false
LOG_LEVEL=ERROR,WARN,INFO
LOG_COLOR=true
LOG_BAILEYS=error
DEL_INSTANCE=false
DEL_TEMP_INSTANCES=true
PROVIDER_ENABLED=false
```

Solo 2 eventos webhook activos: `MESSAGES_UPSERT` y `CONNECTION_UPDATE`. Los demas generan ejecuciones inutiles en n8n.

---

## PASO 4: Crear docker-compose.yml de Evolution API

Archivo: `/opt/evolution-api/docker-compose.yml`

```yaml
services:
  evolution-api:
    container_name: evolution_api
    image: evoapicloud/evolution-api:latest
    restart: always
    network_mode: host
    env_file:
      - .env
    volumes:
      - evolution_instances:/evolution/instances
    depends_on:
      evolution-postgres:
        condition: service_healthy
      evolution-redis:
        condition: service_healthy

  evolution-redis:
    container_name: evolution_redis
    image: redis:7-alpine
    restart: always
    command: redis-server --port 6379 --appendonly yes
    volumes:
      - evolution_redis:/data
    ports:
      - "6379:6379"
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 5s
      retries: 5

  evolution-postgres:
    container_name: evolution_postgres
    image: postgres:15-alpine
    restart: always
    environment:
      - POSTGRES_DB=evolution_db
      - POSTGRES_USER=evolution_user
      - POSTGRES_PASSWORD=YOUR_DB_PASSWORD
    command: ["postgres", "-c", "max_connections=1000", "-c", "listen_addresses=*"]
    volumes:
      - postgres_data:/var/lib/postgresql/data
    ports:
      - "5432:5432"
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U evolution_user -d evolution_db"]
      interval: 10s
      timeout: 5s
      retries: 5

volumes:
  evolution_instances:
  evolution_redis:
  postgres_data:
```

**IMPORTANTE:** Usar `evoapicloud/evolution-api:latest` (NO `atendai/evolution-api`, Baileys incompatible).

---

## PASO 5: Levantar servicios

```bash
cd /opt/evolution-api
docker compose up -d
docker compose ps  # 3 contenedores UP
```

---

## PASO 6: Crear instancia de WhatsApp

```bash
curl -s -X POST http://localhost:8080/instance/create \
  -H 'Content-Type: application/json' \
  -H 'apikey: YOUR_API_KEY' \
  -d '{"instanceName":"clinica","integration":"WHATSAPP-BAILEYS","qrcode":true}'
```

---

## PASO 7: Vincular WhatsApp con QR

Desde maquina local:
```bash
sshpass -p 'YOUR_SSH_PASSWORD' ssh -o StrictHostKeyChecking=no root@YOUR_SERVER_IP \
  "curl -s http://localhost:8080/instance/connect/clinica \
  -H 'apikey: YOUR_API_KEY'" | \
  python3 -c "
import sys, json, base64
data = json.load(sys.stdin)
qr = data.get('base64', '')
if qr:
    img = qr.split(',')[1] if ',' in qr else qr
    with open('qr_whatsapp.png','wb') as f:
        f.write(base64.b64decode(img))
    print('QR guardado como qr_whatsapp.png')
"
```

Escanear con WhatsApp > Dispositivos vinculados > Vincular dispositivo.

Verificar:
```bash
curl -s http://localhost:8080/instance/connectionState/clinica \
  -H 'apikey: YOUR_API_KEY'
# {"instance":{"instanceName":"clinica","state":"open"}}
```

---

## PASO 8: Configurar Supabase

1. Crear cuenta en https://supabase.com
2. Crear proyecto: `clinica-misalud`, region South America
3. Obtener URL y anon key en Settings > API
4. Ejecutar en SQL Editor:

```sql
CREATE TABLE IF NOT EXISTS pacientes (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  telefono TEXT UNIQUE NOT NULL,
  nombre TEXT,
  estado TEXT DEFAULT 'activo',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS citas_log (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  telefono TEXT NOT NULL,
  nombre TEXT,
  servicio TEXT,
  fecha_cita TEXT,
  hora_cita TEXT,
  estado TEXT DEFAULT 'pendiente',
  notas TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE pacientes ENABLE ROW LEVEL SECURITY;
ALTER TABLE citas_log ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Permitir todo pacientes" ON pacientes FOR ALL USING (true) WITH CHECK (true);
CREATE POLICY "Permitir todo citas_log" ON citas_log FOR ALL USING (true) WITH CHECK (true);
```

---

## PASO 9: Configurar Google Calendar

1. Google Cloud Console > APIs & Services > Library > habilitar **Google Calendar API**
2. Usar mismo proyecto OAuth2 que Google Sheets
3. En Credentials > OAuth 2.0 Client ID, agregar redirect URI:
   ```
   https://your-n8n-domain.com/rest/oauth2-credential/callback
   ```
4. En n8n: Credentials > New > Google Calendar OAuth2 API
5. Pegar Client ID y Client Secret
6. Click "Sign in with Google" y autorizar

---

## PASO 10: Crear Workflow en n8n (desde la UI)

**IMPORTANTE:** Los nodos de AI (Agent, Model, Memory, Tools) deben crearse desde la UI de n8n, NO por CLI. Las credenciales quedan corruptas si se importan por CLI.

### Nodo 1: Webhook WhatsApp
- Tipo: Webhook
- Method: POST
- Path: `wppconnect`

### Nodo 2: Solo Mensajes Recibidos
- Tipo: IF
- Condicion 1: `{{ $json.body.event }}` equals `messages.upsert`
- Condicion 2: `{{ String($json.body.data.key.fromMe) }}` equals `false`
- Combinator: AND

### Nodo 3: Solo Texto
- Tipo: IF
- Condicion 1: `{{ $json.body.data.messageType }}` equals `conversation`
- Condicion 2: `{{ $json.body.data.messageType }}` equals `extendedTextMessage`
- Combinator: OR
- FALSE -> Nodo "Responder No Texto"

### Nodo 4: Extraer Datos
- Tipo: Set
- phone: `={{ $json.body.data.key.remoteJid.replace('@s.whatsapp.net', '').replace('+', '') }}`
- message: `={{ $json.body.data.message.conversation || $json.body.data.message.extendedTextMessage?.text || '' }}`
- name: `={{ $json.body.data.pushName || 'Paciente' }}`
- messageType: `={{ $json.body.data.messageType }}`

### Nodo 5: AI Agent MISALUD
- Tipo: AI Agent (Tools Agent)
- Prompt: Define below
- Text: `={{ 'Paciente ' + $json.name + ' (telefono: ' + $json.phone + ') dice: ' + $json.message }}`
- System Message: (ver CLAUDE.md seccion System Prompt)
- Max Iterations: 15

### Nodo 6: OpenAI Chat Model (conectar a Model del Agent)
- Model: gpt-4o-mini
- Max Tokens: 500
- Temperature: 0.7
- Credential: crear desde UI con API key de OpenAI

### Nodo 7: Simple Memory (conectar a Memory del Agent)
- Session ID: Define below
- Key: `={{ $('Extraer Datos').item.json.phone }}`
- Context Window Length: 12

### Nodo 8: Preparar Respuesta
- Tipo: Set
- responseForWhatsapp: `={{ $json.output.replaceAll('"', "'").replaceAll('\n', ' ') }}`
- phone: `={{ $('Extraer Datos').item.json.phone }}`

### Nodo 9: Enviar WhatsApp
- Tipo: HTTP Request
- Method: POST
- URL: `http://YOUR_SERVER_IP:8080/message/sendText/clinica`
- Headers: Content-Type: application/json, apikey: (API key)
- Body JSON: `={ "number": "{{ $json.phone }}@s.whatsapp.net", "text": "{{ $json.responseForWhatsapp }}" }`

### Nodo 10: Responder No Texto
- Tipo: HTTP Request
- Igual que Enviar WhatsApp pero texto fijo: "Solo puedo procesar mensajes de texto por ahora."

### Conexiones
```
Webhook -> Solo Mensajes Recibidos -> Solo Texto
  TRUE -> Extraer Datos -> AI Agent -> Preparar Respuesta -> Enviar WhatsApp
  FALSE (Solo Texto) -> Responder No Texto
```

---

## PASO 11: Crear Tools del AI Agent (desde la UI)

Todos los tools se crean desde el "+" en Tools del AI Agent > HTTP Request Tool.

### Tool: buscar_paciente
- Method: GET
- URL: `https://YOUR_PROJECT.supabase.co/rest/v1/pacientes`
- Send Query Parameters: ON
  - Name: `telefono`, Value: ✨ (Defined by model)
- Send Headers: ON
  - apikey: (supabase anon key)
  - Authorization: Bearer (supabase anon key)
- Description: `Busca un paciente en la base de datos. El valor del parametro telefono debe tener formato eq.NUMERO, ejemplo: eq.51936889160`

### Tool: registrar_paciente
- Method: POST
- URL: `https://YOUR_PROJECT.supabase.co/rest/v1/pacientes`
- Send Headers: apikey, Authorization, Content-Type: application/json, Prefer: resolution=merge-duplicates,return=representation
- Send Body: ON, JSON, ✨ (Defined by model)
- Description: `Registra un nuevo paciente. Envia JSON body con formato exacto: {"telefono":"NUMERO","nombre":"NOMBRE"}`

### Tool: registrar_cita
- Method: POST
- URL: `https://YOUR_PROJECT.supabase.co/rest/v1/citas_log`
- Send Headers: apikey, Authorization, Content-Type: application/json, Prefer: return=representation
- Send Body: ON, JSON, ✨ (Defined by model)
- Description: `Registra una cita confirmada. Envia JSON body con formato exacto: {"telefono":"NUMERO","nombre":"NOMBRE","servicio":"SERVICIO","fecha_cita":"YYYY-MM-DD","hora_cita":"HH:MM"}`

### Tool: escalar_a_humano
- Method: POST
- URL: `https://YOUR_PROJECT.supabase.co/rest/v1/citas_log`
- Send Headers: apikey, Authorization, Content-Type: application/json, Prefer: return=representation
- Send Body: ON, JSON, ✨ (Defined by model)
- Description: `Registra solicitud de atencion humana. Envia JSON body con formato exacto: {"telefono":"NUMERO","estado":"requiere_humano","notas":"Paciente solicito hablar con un agente humano"}`

### Tool: ver_disponibilidad
- Method: GET
- URL: `https://www.googleapis.com/calendar/v3/calendars/primary/events`
- Authentication: Predefined Credential Type > Google Calendar OAuth2 API > Google Calendar MISALUD
- Send Query Parameters: ON
  - timeMin: ✨ (Defined by model)
  - timeMax: ✨ (Defined by model)
  - singleEvents: `true` (fijo)
  - orderBy: `startTime` (fijo)
- Description: `Consulta eventos en Google Calendar. SIEMPRE usar antes de confirmar cita. El valor de timeMin debe ser FECHA con T00:00:00-05:00 y timeMax con T23:59:59-05:00. Ejemplo: timeMin=2026-03-20T00:00:00-05:00 y timeMax=2026-03-20T23:59:59-05:00`

### Tool: crear_cita_calendar
- Method: POST
- URL: `https://www.googleapis.com/calendar/v3/calendars/primary/events`
- Authentication: Predefined Credential Type > Google Calendar OAuth2 API > Google Calendar MISALUD
- Send Body: ON, JSON, ✨ (Defined by model)
- Description: `Crea evento en Google Calendar. Envia JSON body con formato exacto: {"summary":"NOMBRE - SERVICIO","start":{"dateTime":"YYYY-MM-DDThh:mm:00-05:00","timeZone":"America/Lima"},"end":{"dateTime":"YYYY-MM-DDThh:mm:00-05:00","timeZone":"America/Lima"},"description":"Cita via WhatsApp"}`

---

## PASO 12: Configurar y Activar

1. Workflow > Settings > Concurrency: 1
2. Ctrl + S para guardar
3. Activar workflow (toggle arriba a la derecha)

---

## Lecciones Aprendidas

### Evolution API
- `atendai/evolution-api` tiene Baileys desactualizado, NO genera QR
- Usar siempre `evoapicloud/evolution-api:latest`
- `network_mode: host` resuelve problemas de conectividad con WhatsApp

### n8n + AI Nodes
- NUNCA importar nodos langchain por CLI (credenciales corruptas)
- Siempre crear AI Agent, Model, Memory y Tools desde la UI
- HTTP Request Tool v4.4: usar Query Parameters con ✨ para valores dinamicos en URL
- HTTP Request Tool v4.4: usar ✨ en Body JSON para que el AI genere el body completo
- Describir formato esperado en la Description del tool

### Traefik
- Si n8n se conecta a mas de una red Docker, Traefik da Gateway Timeout
- Agregar label `traefik.docker.network=n8n_default` al docker-compose de n8n
- Si ocurre: `docker network disconnect evolution-api_default n8n-n8n-1`

### Webhook Events
- Solo activar MESSAGES_UPSERT y CONNECTION_UPDATE
- Los demas eventos generan ejecuciones inutiles en n8n

---

## Mejoras Futuras

### Cancelar cita
Tool que reciba telefono, busque la cita pendiente en citas_log, actualice estado a 'cancelada'
y elimine el evento de Google Calendar usando el eventId guardado.

### Reprogramar cita
Combinar cancelacion + creacion de nueva cita con fecha/hora actualizada.

### Recordatorios de citas
Workflow separado con trigger tipo Cron (diario a las 8am).
Consultar citas del dia siguiente en Supabase, enviar WhatsApp recordatorio via Evolution API.

### Notificacion al admin
Despues de escalar_a_humano, agregar nodo que envie WhatsApp al numero del administrador
con los datos del paciente que solicito atencion humana.

### Procesar audios
Integrar Whisper API (OpenAI) para transcribir audios a texto antes de pasar al Agente.
Filtrar messageType 'audioMessage', descargar media, enviar a Whisper, pasar transcripcion al Agent.

### Procesar imagenes
Integrar GPT-4o vision para interpretar fotos (ej: radiografias enviadas por pacientes).

### Enviar ubicacion
Usar endpoint `/message/sendLocation/clinica` de Evolution API para enviar coordenadas de la clinica.

### Mensaje de bienvenida
Nodo Switch antes del Agent para detectar primer mensaje de un numero nuevo.
Enviar saludo con menu de opciones como texto numerado.
