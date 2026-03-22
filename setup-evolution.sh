#!/bin/bash
# ============================================
# Script de instalacion - Evolution API v2.1.1
# Uso: ./setup-evolution.sh
# ============================================

set -e

# === CONFIGURACION (editar antes de ejecutar) ===
SERVER_IP="${SERVER_IP:-YOUR_SERVER_IP}"
API_KEY="${API_KEY:-$(openssl rand -hex 32)}"
DB_PASSWORD="${DB_PASSWORD:-YOUR_DB_PASSWORD}"
N8N_WEBHOOK_URL="${N8N_WEBHOOK_URL:-https://your-n8n-domain.com/webhook/wppconnect}"

echo "=========================================="
echo " INSTALACION EVOLUTION API v2.1.1"
echo "=========================================="
echo ""
echo " Server IP:   $SERVER_IP"
echo " API Key:     $API_KEY"
echo " Webhook URL: $N8N_WEBHOOK_URL"
echo ""

if [ "$SERVER_IP" = "YOUR_SERVER_IP" ]; then
    echo "ERROR: Configura SERVER_IP antes de ejecutar."
    echo "Ejemplo: SERVER_IP=1.2.3.4 API_KEY=xxx DB_PASSWORD=xxx N8N_WEBHOOK_URL=https://... ./setup-evolution.sh"
    exit 1
fi

# 1. Crear carpeta del proyecto
echo "[1/6] Creando estructura del proyecto..."
mkdir -p /opt/evolution-api
cd /opt/evolution-api

# 2. Crear archivo .env desde template
echo "[2/6] Creando archivo .env..."
sed \
  -e "s|YOUR_SERVER_IP|$SERVER_IP|g" \
  -e "s|your_api_key_here|$API_KEY|g" \
  -e "s|YOUR_DB_PASSWORD|$DB_PASSWORD|g" \
  -e "s|https://your-n8n-domain.com/webhook/wppconnect|$N8N_WEBHOOK_URL|g" \
  .env.example > .env 2>/dev/null || cat > .env << ENVFILE
SERVER_URL=http://${SERVER_IP}:8080
SERVER_TYPE=http
SERVER_PORT=8080
AUTHENTICATION_TYPE=apikey
AUTHENTICATION_API_KEY=${API_KEY}
DATABASE_ENABLED=true
DATABASE_PROVIDER=postgresql
DATABASE_CONNECTION_URI=postgresql://evolution_user:${DB_PASSWORD}@evolution-postgres:5432/evolution_db?schema=public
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
POSTGRES_PASSWORD=${DB_PASSWORD}
CACHE_REDIS_ENABLED=true
CACHE_REDIS_URI=redis://evolution-redis:6379
CACHE_REDIS_PREFIX_KEY=evolution
CACHE_REDIS_SAVE_INSTANCES=false
CACHE_LOCAL_ENABLED=false
WEBHOOK_GLOBAL_ENABLED=true
WEBHOOK_GLOBAL_URL=${N8N_WEBHOOK_URL}
WEBHOOK_EVENTS_MESSAGES_UPSERT=true
WEBHOOK_EVENTS_CONNECTION_UPDATE=true
WEBHOOK_EVENTS_APPLICATION_STARTUP=false
WEBHOOK_EVENTS_QRCODE_UPDATED=true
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
ENVFILE

echo "    .env creado correctamente"

# 3. Crear docker-compose.yml
echo "[3/6] Copiando docker-compose.yml..."
cp docker-compose.yml . 2>/dev/null || echo "    NOTA: Copia docker-compose.yml del repositorio a esta carpeta"

# 4. Limpiar contenedores anteriores (si existen)
echo "[4/6] Limpiando contenedores anteriores (si existen)..."
docker rm -f evolution_api evolution_redis evolution_postgres 2>/dev/null || true

# 5. Levantar servicios
echo "[5/6] Levantando servicios con Docker Compose..."
docker compose up -d

# 6. Esperar a que todo este listo
echo "[6/6] Esperando a que los servicios esten listos..."
echo ""

MAX_WAIT=60
WAITED=0
while [ $WAITED -lt $MAX_WAIT ]; do
    STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:8080 2>/dev/null || echo "000")
    if [ "$STATUS" != "000" ]; then
        echo "    Evolution API respondiendo (HTTP $STATUS)"
        break
    fi
    sleep 3
    WAITED=$((WAITED + 3))
    echo "    Esperando... ($WAITED seg)"
done

if [ $WAITED -ge $MAX_WAIT ]; then
    echo "    ADVERTENCIA: Evolution API no respondio en $MAX_WAIT segundos"
    echo "    Revisa los logs con: docker logs evolution_api"
    exit 1
fi

echo ""
echo "=========================================="
echo " INSTALACION COMPLETADA"
echo "=========================================="
echo ""
echo " Evolution API: http://${SERVER_IP}:8080"
echo " API Key:       ${API_KEY}"
echo ""
echo " Siguiente paso: crear instancia de WhatsApp"
echo " Ejecuta este comando:"
echo ""
echo "curl -X POST http://localhost:8080/instance/create \\"
echo "  -H 'Content-Type: application/json' \\"
echo "  -H 'apikey: ${API_KEY}' \\"
echo "  -d '{\"instanceName\":\"clinica\",\"integration\":\"WHATSAPP-BAILEYS\",\"qrcode\":true}'"
echo ""
