#!/usr/bin/env bash
# ============================================================
# Campus Market — fresh Ubuntu Server + Apache deployment
#
# Tested on Ubuntu 24.04 LTS (Apache 2.4, PHP 8.3, MariaDB 10.11).
# Run from the project root:
#   sudo bash scripts/deploy_ubuntu_apache.sh
#   sudo bash scripts/deploy_ubuntu_apache.sh --reset-db
#
# Optional environment overrides:
#   APP_DIR=/var/www/campus-market
#   DB_NAME=online_marketplace
#   MYSQL_ROOT_PW=123456   (or DB_PASSWORD=...)
#   VHOST_NAME=campus-market
#   SERVER_NAME=localhost
# ============================================================
set -euo pipefail
trap 'printf "\nDeployment failed at line %s.\n" "$LINENO" >&2' ERR

usage() {
  cat <<'EOF'
Usage: sudo bash scripts/deploy_ubuntu_apache.sh [--reset-db]

Installs Apache 2, PHP 8.3, MariaDB and Composer on a fresh Ubuntu
Server, copies this checkout to /var/www/campus-market, imports the
database, configures an Apache vhost and checks /health.

  --reset-db   Drop and recreate the database (deletes existing data).
               Without this flag an existing non-empty database is kept.

Environment overrides:
  APP_DIR        target directory (default /var/www/campus-market)
  DB_NAME        database name (default online_marketplace)
  MYSQL_ROOT_PW  MariaDB root password (default 123456; DB_PASSWORD also accepted)
  VHOST_NAME     Apache site name (default campus-market)
  SERVER_NAME    Apache ServerName (default localhost)
EOF
}

if [[ "${EUID}" -ne 0 ]]; then
  echo "Root privileges are required; re-running with sudo..."
  exec sudo -E bash "$0" "$@"
fi

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DIR="${APP_DIR:-/var/www/campus-market}"
DB_NAME="${DB_NAME:-online_marketplace}"
MYSQL_ROOT_PW="${MYSQL_ROOT_PW:-${DB_PASSWORD:-123456}}"
VHOST_NAME="${VHOST_NAME:-campus-market}"
VHOST_NAME="${VHOST_NAME%.conf}"
SERVER_NAME="${SERVER_NAME:-localhost}"
APP_OWNER="${SUDO_USER:-root}"
RESET_DB=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --reset-db) RESET_DB=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done

# ---------- validation ----------
if [[ ! -f "${SRC}/composer.json" || ! -f "${SRC}/public/api/index.php" ]]; then
  echo "Run this script from the Campus Market project checkout." >&2
  exit 1
fi
if [[ "$APP_DIR" != /* ]]; then
  echo "APP_DIR must be an absolute path." >&2
  exit 1
fi
if [[ ! "$DB_NAME" =~ ^[A-Za-z0-9_]+$ ]]; then
  echo "DB_NAME may contain only letters, digits and underscores." >&2
  exit 1
fi
if [[ ! "$VHOST_NAME" =~ ^[A-Za-z0-9._-]+$ ]]; then
  echo "VHOST_NAME contains unsupported characters." >&2
  exit 1
fi
if [[ "$MYSQL_ROOT_PW" == *"'"* || "$MYSQL_ROOT_PW" == *"\\"* || "$MYSQL_ROOT_PW" == *$'\n'* ]]; then
  echo "MYSQL_ROOT_PW may not contain single quotes, backslashes or newlines." >&2
  exit 1
fi
if ! id -u "$APP_OWNER" >/dev/null 2>&1; then
  APP_OWNER=root
fi

say() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
ok()  { printf '    \033[1;32m✓\033[0m %s\n' "$*"; }
warn(){ printf '    \033[1;33m!\033[0m %s\n' "$*"; }

export DEBIAN_FRONTEND=noninteractive

say "1/8 Installing Apache, PHP, MariaDB and Composer"
apt-get -o DPkg::Lock::Timeout=120 update -qq
apt-get -o DPkg::Lock::Timeout=120 install -y -qq \
  apache2 libapache2-mod-php php php-cli \
  php-mysql php-mbstring php-xml php-curl php-gd php-zip \
  mariadb-server mariadb-client composer unzip rsync curl ca-certificates
ok "system packages installed"

systemctl enable --now mariadb >/dev/null 2>&1 || service mariadb start
systemctl enable --now apache2 >/dev/null 2>&1 || service apache2 start
for _ in {1..30}; do
  [[ -S /run/mysqld/mysqld.sock ]] && break
  sleep 1
done

MYSQL_CLIENT="$(command -v mariadb || command -v mysql || true)"
[[ -n "$MYSQL_CLIENT" ]] || { echo "MariaDB client not found." >&2; exit 1; }

say "2/8 Configuring MariaDB"
if "$MYSQL_CLIENT" --protocol=socket -uroot -e 'SELECT 1' >/dev/null 2>&1; then
  "$MYSQL_CLIENT" --protocol=socket -uroot <<SQL
ALTER USER 'root'@'localhost' IDENTIFIED BY '${MYSQL_ROOT_PW}';
CREATE USER IF NOT EXISTS 'root'@'127.0.0.1' IDENTIFIED BY '${MYSQL_ROOT_PW}';
ALTER USER 'root'@'127.0.0.1' IDENTIFIED BY '${MYSQL_ROOT_PW}';
GRANT ALL PRIVILEGES ON *.* TO 'root'@'127.0.0.1' WITH GRANT OPTION;
FLUSH PRIVILEGES;
SQL
  ok "MariaDB root password configured"
else
  ok "MariaDB root already has a password"
fi

export MYSQL_PWD="$MYSQL_ROOT_PW"
if ! "$MYSQL_CLIENT" -h 127.0.0.1 -uroot -e 'SELECT 1' >/dev/null 2>&1; then
  echo "Cannot connect to MariaDB over TCP with MYSQL_ROOT_PW." >&2
  exit 1
fi
ok "MariaDB TCP connection OK"

say "3/8 Copying the project to ${APP_DIR}"
mkdir -p "$APP_DIR"
if [[ "$SRC" != "$APP_DIR" ]]; then
  rsync -a \
    --exclude='.git/' \
    --exclude='config/config.local.php' \
    --exclude='public/uploads/' \
    "$SRC/" "$APP_DIR/"
  ok "project files copied"
else
  ok "already running from ${APP_DIR}"
fi
mkdir -p "$APP_DIR/public/uploads"

say "4/8 Writing config/config.local.php"
php -r '
$file = $argv[1];
$name = $argv[2];
$password = $argv[3];
$config = is_file($file) ? require $file : [];
if (!is_array($config)) { $config = []; }
if (!isset($config["db"]) || !is_array($config["db"])) { $config["db"] = []; }
$config["db"]["host"] = "127.0.0.1";
$config["db"]["port"] = 3306;
$config["db"]["name"] = $name;
$config["db"]["user"] = "root";
$config["db"]["password"] = $password;
$config["debug"] = false;
file_put_contents($file, "<?php\n\ndeclare(strict_types=1);\n\nreturn " . var_export($config, true) . ";\n");
' "$APP_DIR/config/config.local.php" "$DB_NAME" "$MYSQL_ROOT_PW"
ok "database password and database name saved"

say "5/8 Installing PHP dependencies"
composer install --no-dev --no-interaction --no-progress --working-dir="$APP_DIR"
ok "Composer dependencies installed"

say "6/8 Preparing database ${DB_NAME}"
DB_READY=0
EXISTS="$("$MYSQL_CLIENT" -h 127.0.0.1 -uroot -N -B \
  -e "SELECT COUNT(*) FROM INFORMATION_SCHEMA.SCHEMATA WHERE SCHEMA_NAME='${DB_NAME}'")"
if [[ "$EXISTS" == "1" ]]; then
  TABLES="$("$MYSQL_CLIENT" -h 127.0.0.1 -uroot -N -B \
    -e "SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='${DB_NAME}'")"
  if [[ "$RESET_DB" -eq 1 ]]; then
    "$MYSQL_CLIENT" -h 127.0.0.1 -uroot -e "DROP DATABASE \`${DB_NAME}\`;"
    ok "existing database dropped (--reset-db)"
  elif [[ "$TABLES" -gt 0 ]]; then
    DB_READY=1
    ok "existing database kept (use --reset-db to replace it)"
  fi
fi
if [[ "$DB_READY" -eq 0 ]]; then
  "$MYSQL_CLIENT" -h 127.0.0.1 -uroot \
    -e "CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
  DUMP="$APP_DIR/database/online_marketplace_export.sql"
  if [[ ! -f "$DUMP" ]]; then
    echo "Missing database export: $DUMP" >&2
    exit 1
  fi
  "$MYSQL_CLIENT" -h 127.0.0.1 -uroot --default-character-set=utf8mb4 "$DB_NAME" < "$DUMP"
  ok "imported $(basename "$DUMP")"
fi
if [[ -f "$APP_DIR/migrations/024_auth_tokens.sql" ]]; then
  "$MYSQL_CLIENT" -h 127.0.0.1 -uroot "$DB_NAME" < "$APP_DIR/migrations/024_auth_tokens.sql"
  ok "auth_tokens table ensured"
fi

say "7/8 Configuring Apache"
a2enmod rewrite headers expires deflate >/dev/null
cat > "/etc/apache2/sites-available/${VHOST_NAME}.conf" <<EOF
<VirtualHost *:80>
    ServerName ${SERVER_NAME}
    DocumentRoot ${APP_DIR}/public
    SetEnv APP_DEBUG 0
    php_value upload_max_filesize 6M
    php_value post_max_size 8M

    <Directory ${APP_DIR}/public>
        Options -Indexes +FollowSymLinks
        AllowOverride All
        Require all granted
    </Directory>

    ErrorLog \${APACHE_LOG_DIR}/campus-market-error.log
    CustomLog \${APACHE_LOG_DIR}/campus-market-access.log combined
</VirtualHost>
EOF
if [[ -L /etc/apache2/sites-enabled/000-default.conf ]]; then
  a2dissite 000-default >/dev/null
fi
a2ensite "${VHOST_NAME}" >/dev/null
if ! grep -Eq '^[[:space:]]*ServerName[[:space:]]' /etc/apache2/apache2.conf /etc/apache2/conf-enabled/*.conf 2>/dev/null; then
  echo "ServerName ${SERVER_NAME}" > /etc/apache2/conf-available/campus-market-server-name.conf
  a2enconf campus-market-server-name >/dev/null
  ok "global Apache ServerName set to ${SERVER_NAME}"
fi
apache2ctl configtest
chown -R "${APP_OWNER}:www-data" "$APP_DIR"
find "$APP_DIR" -type d -exec chmod 755 {} +
find "$APP_DIR" -type f -exec chmod 644 {} +
chown root:www-data "$APP_DIR/config/config.local.php"
chmod 640 "$APP_DIR/config/config.local.php"
chown -R www-data:www-data "$APP_DIR/public/uploads"
find "$APP_DIR/public/uploads" -type d -exec chmod 775 {} +
find "$APP_DIR/public/uploads" -type f -exec chmod 664 {} +
systemctl restart apache2
ok "vhost ${VHOST_NAME}.conf enabled; Apache restarted"

say "8/8 Verifying deployment"
HEALTH="$(curl -fsS "http://127.0.0.1/api/250718221-250220258/v1/health" || true)"
if printf '%s' "$HEALTH" | grep -q '"status":"ok"'; then
  ok "API health check passed"
else
  echo "API health check failed:" >&2
  printf '%s\n' "$HEALTH" >&2
  tail -n 30 /var/log/apache2/campus-market-error.log 2>/dev/null || true
  exit 1
fi
PORTAL="$(curl -fsS http://127.0.0.1/ || true)"
if printf '%s' "$PORTAL" | grep -q '250718221'; then
  ok "front end responds and shows the student IDs"
else
  warn "front end responded but the student-ID marker was not found"
fi

IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
cat <<EOF

============================================================
 Campus Market is deployed
------------------------------------------------------------
  Front end     http://${IP:-<server-ip>}/
  Market SPA    http://${IP:-<server-ip>}/market
  API health    http://${IP:-<server-ip>}/api/250718221-250220258/v1/health
  Database      ${DB_NAME} (MariaDB; credentials in config/config.local.php)
  Code          ${APP_DIR}
  Logs          /var/log/apache2/campus-market-error.log
                /var/log/apache2/campus-market-access.log

  Demo accounts
      admin@example.com / admin1234
      alice@example.com / alice1234
      bob@example.com   / bob1234
============================================================
EOF
