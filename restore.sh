#!/bin/bash

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

source "$SCRIPT_DIR/backup.conf"

RESTORE_DATE=$1

if [ -z "$RESTORE_DATE" ]; then
    echo "Usage:"
    echo "./restore.sh 2026-06-01"
    exit 1
fi

TMP_DIR="/tmp/wp-restore"

mkdir -p "$TMP_DIR"

#################################
# INSTALL PACKAGE
#################################

install_if_missing() {

    if ! command -v "$1" >/dev/null 2>&1
    then
        apt update
        apt install -y "${@:2}"
    fi
}

#################################
# NGINX
#################################

if ! command -v nginx >/dev/null 2>&1
then
    apt update
    apt install -y nginx
fi

#################################
# MYSQL
#################################

if ! command -v mysql >/dev/null 2>&1
then
    apt update
    apt install -y mariadb-server mariadb-client
fi

#################################
# PHP
#################################

if ! command -v php >/dev/null 2>&1
then
    apt update
    apt install -y \
      php-fpm \
      php-mysql \
      php-cli \
      php-curl \
      php-xml \
      php-gd \
      php-mbstring \
      php-zip
fi

#################################
# DOWNLOAD BACKUP
#################################

echo "Downloading backup..."

rclone copy \
"${RCLONE_REMOTE}:${RCLONE_FOLDER}/${RESTORE_DATE}" \
"$TMP_DIR"

#################################
# WORDPRESS FILE
#################################

mkdir -p "$WP_PATH"

rm -rf "${WP_PATH:?}/"*

tar -xzf \
"$TMP_DIR/wp-files.tar.gz" \
-C "$WP_PATH"

#################################
# MYSQL DATABASE
#################################

systemctl enable mariadb || true
systemctl start mariadb || true

mysql -u root <<EOF

CREATE DATABASE IF NOT EXISTS ${DB_NAME};

CREATE USER IF NOT EXISTS '${DB_USER}'@'localhost'
IDENTIFIED BY '${DB_PASS}';

GRANT ALL PRIVILEGES
ON ${DB_NAME}.*
TO '${DB_USER}'@'localhost';

FLUSH PRIVILEGES;

EOF

gunzip -c \
"$TMP_DIR/db.sql.gz" \
| mysql -u root "$DB_NAME"

#################################
# NGINX CONFIG
#################################

cp \
"$SCRIPT_DIR/wordpress.conf" \
/etc/nginx/sites-available/wordpress

ln -sf \
/etc/nginx/sites-available/wordpress \
/etc/nginx/sites-enabled/wordpress

rm -f /etc/nginx/sites-enabled/default

#################################
# PERMISSION
#################################

chown -R www-data:www-data "$WP_PATH"

#################################
# RESTART
#################################

systemctl enable nginx
systemctl enable mariadb

systemctl restart mariadb
systemctl restart php*-fpm || true
systemctl restart nginx

#################################
# TEST
#################################

nginx -t

echo ""
echo "==================================="
echo "RESTORE COMPLETED"
echo "DATE : $RESTORE_DATE"
echo "PATH : $WP_PATH"
echo "==================================="