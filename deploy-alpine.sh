#!/bin/sh
set -eu

APP_USER="partage"
APP_DIR="/opt/partage"
DATA_DIR="/var/lib/partage"
UPLOAD_DIR="$DATA_DIR/uploads"
SERVICE_FILE="/etc/init.d/partage"
SOURCE_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

fail() {
    printf 'Erreur : %s\n' "$1" >&2
    exit 1
}

[ "$(id -u)" -eq 0 ] || fail "lancez ce script en root."
[ -r /etc/alpine-release ] || fail "ce script doit être exécuté sur Alpine Linux 3.24."
ALPINE_VERSION=$(cut -d. -f1,2 /etc/alpine-release)
[ "$ALPINE_VERSION" = "3.24" ] || fail "version Alpine détectée : $ALPINE_VERSION (attendu : 3.24)."
[ -f "$SOURCE_DIR/app.py" ] || fail "app.py est introuvable à côté du script."
[ -f "$SOURCE_DIR/index.html" ] || fail "index.html est introuvable à côté du script."

apk add --no-cache openrc python3 py3-flask

if ! grep -q "^${APP_USER}:" /etc/group; then
    addgroup -S "$APP_USER"
fi
if ! id "$APP_USER" >/dev/null 2>&1; then
    adduser -S -D -H -h "$DATA_DIR" -s /sbin/nologin -G "$APP_USER" "$APP_USER"
fi

mkdir -p "$APP_DIR" "$UPLOAD_DIR"
cp "$SOURCE_DIR/app.py" "$APP_DIR/app.py"
cp "$SOURCE_DIR/index.html" "$APP_DIR/index.html"
chmod 0644 "$APP_DIR/app.py" "$APP_DIR/index.html"
chown -R "$APP_USER:$APP_USER" "$APP_DIR" "$DATA_DIR"
chmod 0750 "$APP_DIR" "$DATA_DIR" "$UPLOAD_DIR"

cat > "$SERVICE_FILE" <<'EOF'
#!/sbin/openrc-run

name="Partage"
description="Partage local de fichiers"
command="/usr/bin/env"
command_args="HOST=0.0.0.0 PORT=8000 UPLOAD_DIR=/var/lib/partage/uploads /usr/bin/python3 /opt/partage/app.py"
command_user="partage:partage"
directory="/opt/partage"
command_background="yes"
pidfile="/run/${RC_SVCNAME}.pid"
output_log="/var/log/partage.log"
error_log="/var/log/partage.log"
EOF
chmod 0755 "$SERVICE_FILE"
touch /var/log/partage.log
chown "$APP_USER:$APP_USER" /var/log/partage.log

rc-update add partage default
if rc-service partage status >/dev/null 2>&1; then
    rc-service partage restart
else
    rc-service partage start
fi

attempt=0
while [ "$attempt" -lt 10 ]; do
    if /usr/bin/python3 -c 'from urllib.request import urlopen; urlopen("http://127.0.0.1:8000/", timeout=1).close()' >/dev/null 2>&1; then
        break
    fi
    attempt=$((attempt + 1))
    sleep 1
done
[ "$attempt" -lt 10 ] || fail "le service ne répond pas ; consultez /var/log/partage.log."

printf '\nPartage est déployé. Ouvrez http://ADRESSE_DU_CONTENEUR:8000\n'
printf 'Fichiers persistants : %s\n' "$UPLOAD_DIR"
