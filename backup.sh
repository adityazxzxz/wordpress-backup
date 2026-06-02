#!/bin/bash

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

source "$SCRIPT_DIR/backup.conf"

DATE=$(date +"%Y-%m-%d")

TMP_DIR="${BACKUP_DIR}/${DATE}"

mkdir -p "$TMP_DIR"

echo "Backup started..."

#################################
# MYSQL
#################################

mysqldump \
    -h "$DB_HOST" \
    -P "$DB_PORT" \
    -u "$DB_USER" \
    -p"$DB_PASS" \
    --single-transaction \
    --quick \
    "$DB_NAME" \
    | gzip > "$TMP_DIR/db.sql.gz"

#################################
# WORDPRESS FILES
#################################

tar -czf \
    "$TMP_DIR/wp-files.tar.gz" \
    -C "$WP_PATH" .

#################################
# UPLOAD
#################################

rclone mkdir \
    "${RCLONE_REMOTE}:${RCLONE_FOLDER}/${DATE}"

rclone copy \
    "$TMP_DIR" \
    "${RCLONE_REMOTE}:${RCLONE_FOLDER}/${DATE}"

#################################
# RETENTION
#################################

BACKUPS=$(rclone lsf "${RCLONE_REMOTE}:${RCLONE_FOLDER}")

COUNT=$(echo "$BACKUPS" | grep "/" | wc -l)

if [ "$COUNT" -gt "$RETENTION_DAYS" ]; then

    DELETE_COUNT=$((COUNT - RETENTION_DAYS))

    echo "$BACKUPS" \
        | sort \
        | head -n "$DELETE_COUNT" \
        | while read OLD
    do
        OLD=$(echo "$OLD" | sed 's#/$##')

        echo "Delete old backup $OLD"

        rclone purge \
          "${RCLONE_REMOTE}:${RCLONE_FOLDER}/${OLD}"
    done
fi

rm -rf "$TMP_DIR"

echo "Backup completed"