#!/usr/bin/env bash
# Reset the MariaDB demo database and rebuild the exact state used by the
# screenshots and report:
#   * Alice has one pending order for the Vintage Film Camera (product 530)
#   * Alice has the Coursera UX Specialization (product 527) in her cart
#
# Run on the Ubuntu VM:  bash scripts/prepare_demo.sh
# Requires: mysql client, curl, php-cli, the exported dump, and Apache running.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DUMP="${DUMP:-$ROOT/database/online_marketplace_export.sql}"
DB_NAME="${DB_NAME:-online_marketplace}"
DB_USER="${DB_USER:-root}"
DB_PASSWORD="${DB_PASSWORD:-123456}"
API_BASE="${API_BASE:-http://127.0.0.1/api/250718221-250220258/v1}"
ALICE_EMAIL="alice@example.com"
ALICE_PASSWORD="alice1234"

mysql_run() {
  MYSQL_PWD="$DB_PASSWORD" mysql --default-character-set=utf8mb4 -u"$DB_USER" "$@"
}
mysql_query() {
  MYSQL_PWD="$DB_PASSWORD" mysql -N -B --default-character-set=utf8mb4 -u"$DB_USER" $DB_NAME -e "$1"
}

if [ ! -f "$DUMP" ]; then
  echo "Dump not found: $DUMP" >&2
  exit 1
fi

echo "[1/5] Recreating database $DB_NAME from the export..."
mysql_run -e "DROP DATABASE IF EXISTS \`$DB_NAME\`; CREATE DATABASE \`$DB_NAME\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
mysql_run "$DB_NAME" < "$DUMP"

echo "[2/5] Clearing tokens and cart/order rows, and resetting the two demo listings..."
mysql_run "$DB_NAME" -e "
  DELETE FROM auth_tokens;
  DELETE FROM reviews;
  DELETE FROM orders;
  DELETE FROM cart;
  UPDATE products SET is_sold = 0 WHERE id IN (527, 530);
"

found="$(mysql_query "SELECT COUNT(*) FROM products WHERE id IN (527, 530);")"
if [ "$found" != "2" ]; then
  echo "Expected products 527 and 530 in the dump, found $found" >&2
  exit 1
fi
alice_id="$(mysql_query "SELECT id FROM users WHERE email = '$ALICE_EMAIL' LIMIT 1;")"
if [ -z "$alice_id" ]; then
  echo "Alice account not found in the dump" >&2
  exit 1
fi

echo "[3/5] Logging in as Alice..."
login_json="$(curl -fsS -X POST "$API_BASE/auth/login" \
  -H 'Accept: application/json' \
  -H 'Content-Type: application/json' \
  --data-binary "{\"email\":\"$ALICE_EMAIL\",\"password\":\"$ALICE_PASSWORD\"}")"
token="$(printf '%s' "$login_json" | php -r '$j = json_decode(stream_get_contents(STDIN), true); echo $j["data"]["token"] ?? "";')"
if [ -z "$token" ]; then
  echo "Login did not return a bearer token: $login_json" >&2
  exit 1
fi

echo "[4/5] Creating the pending order for product 530, then adding 527 to the cart..."
# Buy the Vintage Film Camera (product 530) through checkout.
curl -fsS -X POST "$API_BASE/cart" \
  -H "Authorization: Bearer $token" -H 'Accept: application/json' -H 'Content-Type: application/json' \
  --data-binary '{"product_id":530}' >/dev/null
curl -fsS -X POST "$API_BASE/orders" \
  -H "Authorization: Bearer $token" -H 'Accept: application/json' -H 'Content-Type: application/json' \
  --data-binary '{}' >/dev/null

# Put the Coursera UX Specialization (product 527) into the cart.
curl -fsS -X POST "$API_BASE/cart" \
  -H "Authorization: Bearer $token" -H 'Accept: application/json' -H 'Content-Type: application/json' \
  --data-binary '{"product_id":527}' >/dev/null

# Revoke the setup token; the presenter will log in from the browser.
curl -fsS -X POST "$API_BASE/auth/logout" \
  -H "Authorization: Bearer $token" -H 'Accept: application/json' -o /dev/null

echo "[5/5] Verifying the resulting state..."
cart_count="$(mysql_query "SELECT COUNT(*) FROM cart WHERE user_id = $alice_id;")"
pending_count="$(mysql_query "SELECT COUNT(*) FROM orders WHERE buyer_id = $alice_id AND status = 'pending';")"
camera_sold="$(mysql_query "SELECT is_sold FROM products WHERE id = 530;")"
course_sold="$(mysql_query "SELECT is_sold FROM products WHERE id = 527;")"

if [ "$cart_count" != "1" ] || [ "$pending_count" != "1" ] || [ "$camera_sold" != "1" ] || [ "$course_sold" != "0" ]; then
  echo "Demo state verification failed: cart=$cart_count pending_orders=$pending_count camera_sold=$camera_sold course_sold=$course_sold" >&2
  exit 1
fi

echo "Ready. Alice (id $alice_id) has 1 cart item and 1 pending order."
echo "Demo URL: http://192.168.125.128/  ·  API: $API_BASE"
