# WhatsApp AI Booking Agent

Agente inteligente de WhatsApp para automatizar la gestion de citas en clinicas dentales. Utiliza un AI Agent en **n8n** con memoria conversacional, integrado con **Google Calendar** para disponibilidad en tiempo real y **Supabase** como base de datos de pacientes.

## Arquitectura

```
WhatsApp
   │
Evolution API (Baileys)
   │
Webhook n8n
   │
┌──────────────────────────────────────┐
│         AI Agent (GPT-4o-mini)       │
│                                      │
│  ┌─────────┐  ┌───────────────────┐  │
│  │ Memory  │  │      Tools        │  │
│  │ (sesion │  │  - buscar_paciente│  │
│  │  x tel) │  │  - registrar_pac. │  │
│  └─────────┘  │  - registrar_cita │  │
│               │  - ver_disponib.  │  │
│               │  - crear_cita_cal │  │
│               │  - escalar_humano │  │
│               └───────────────────┘  │
└──────────────────────────────────────┘
   │                    │
Supabase          Google Calendar
(pacientes,       (disponibilidad,
 citas_log)        eventos)
```

## Stack Tecnologico

| Componente | Tecnologia |
|---|---|
| Mensajeria | Evolution API (WhatsApp via Baileys) |
| Orquestacion | n8n (AI Agent - Tools Agent) |
| Modelo IA | GPT-4o-mini (OpenAI) |
| Base de datos | Supabase (PostgreSQL) |
| Calendario | Google Calendar API |
| Infraestructura | Docker Compose en VPS |
| Reverse Proxy | Traefik (SSL automatico) |
| Cache | Redis 7 |

## Funcionalidades

- **Conversacion natural** con memoria por sesion (mantiene contexto de 12 mensajes)
- **Agendar citas** verificando disponibilidad real en Google Calendar
- **Registro de pacientes** automatico en Supabase
- **Catalogo de servicios** con precios (limpieza, blanqueamiento, ortodoncia, etc.)
- **Escalamiento a humano** cuando el paciente lo solicita
- **Filtro inteligente** de mensajes (solo procesa texto, rechaza audios/imagenes con aviso)
- **Fecha contextual** - interpreta "manana", "el lunes", etc. con zona horaria Lima/Peru

## Requisitos Previos

- VPS con Docker y Docker Compose
- Cuenta de OpenAI (API key)
- Proyecto en Supabase
- Google Cloud con Calendar API habilitada y OAuth2 configurado
- Numero de WhatsApp dedicado para la clinica

## Instalacion

### 1. Clonar el repositorio

```bash
git clone https://github.com/joakinalvaws/whatsapp-ai-booking-agent.git
cd whatsapp-ai-booking-agent
```

### 2. Configurar variables de entorno

```bash
cp .env.example .env
# Editar .env con tus credenciales
```

### 3. Levantar Evolution API

```bash
docker compose up -d
```

### 4. Crear instancia de WhatsApp

```bash
curl -X POST http://localhost:8080/instance/create \
  -H 'Content-Type: application/json' \
  -H 'apikey: TU_API_KEY' \
  -d '{"instanceName":"clinica","integration":"WHATSAPP-BAILEYS","qrcode":true}'
```

### 5. Vincular WhatsApp

Obtener QR y escanear con WhatsApp > Dispositivos vinculados.

### 6. Configurar n8n

Crear el workflow desde la UI de n8n siguiendo la guia en `GUIA-COMPLETA.md`.

> **Importante:** Los nodos de AI (Agent, Model, Memory, Tools) deben crearse desde la UI de n8n, NO por CLI. Las credenciales quedan corruptas si se importan por CLI.

### 7. Configurar Supabase

Ejecutar el SQL de creacion de tablas que se encuentra en `GUIA-COMPLETA.md` (Paso 8).

## Estructura de la Base de Datos

### Tabla `pacientes`
| Columna | Tipo | Descripcion |
|---|---|---|
| id | BIGINT | PK auto-incremental |
| telefono | TEXT UNIQUE | Numero sin formato |
| nombre | TEXT | Nombre del paciente |
| estado | TEXT | 'activo' por defecto |
| created_at | TIMESTAMPTZ | Fecha de registro |

### Tabla `citas_log`
| Columna | Tipo | Descripcion |
|---|---|---|
| id | BIGINT | PK auto-incremental |
| telefono | TEXT | Numero del paciente |
| nombre | TEXT | Nombre del paciente |
| servicio | TEXT | Servicio solicitado |
| fecha_cita | TEXT | Fecha YYYY-MM-DD |
| hora_cita | TEXT | Hora HH:MM |
| estado | TEXT | 'pendiente' por defecto |
| notas | TEXT | Observaciones |

## Lecciones Aprendidas

- Usar `evoapicloud/evolution-api:latest` (no `atendai`, Baileys incompatible)
- `network_mode: host` en Evolution API resuelve problemas de conectividad WhatsApp
- Solo activar webhooks `MESSAGES_UPSERT` y `CONNECTION_UPDATE` (los demas generan ejecuciones inutiles)
- Concurrencia del workflow en 1 para evitar corrupcion de memoria
- Normalizar telefono: quitar `@s.whatsapp.net` y `+` antes de procesar
- En HTTP Request Tool v4.4: usar Query Parameters con "Defined by model" para valores dinamicos

## Roadmap

- [ ] Cancelar y reprogramar citas
- [ ] Recordatorios automaticos (cron diario)
- [ ] Notificacion al admin al escalar a humano
- [ ] Transcripcion de audios (Whisper API)
- [ ] Interpretacion de imagenes (GPT-4o Vision)
- [ ] Envio de ubicacion de la clinica
- [ ] Mensaje de bienvenida con menu de opciones

## Licencia

MIT
