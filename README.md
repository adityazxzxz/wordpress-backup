# WordPress Backup & Restore

Script untuk melakukan backup WordPress (database MySQL/MariaDB dan file WordPress) ke Google Drive menggunakan rclone.

Fitur:

* Backup database MySQL/MariaDB.
* Backup seluruh file WordPress.
* Upload otomatis ke Google Drive.
* Retensi maksimal 5 backup terakhir.
* Restore otomatis dari Google Drive.
* Install dependency otomatis saat restore.
* Deploy konfigurasi Nginx otomatis.
* Cocok untuk migrasi server atau disaster recovery.

## Struktur File

```text
.
├── backup.conf
├── wordpress.conf
├── backup.sh
├── restore.sh
└── README.md
```

## Dependency

Server backup membutuhkan:

* mysqldump
* tar
* gzip
* rclone
* jq

Install pada Ubuntu/Debian:

```bash
sudo apt update

sudo apt install -y \
    mariadb-client \
    gzip \
    tar \
    jq

curl https://rclone.org/install.sh | sudo bash
```

## Konfigurasi Google Drive

Jalankan:

```bash
rclone config
```

Buat remote baru, misalnya:

```text
gdrive
```

Verifikasi:

```bash
rclone lsd gdrive:
```

## Konfigurasi Backup

Edit file `backup.conf`.

Contoh:

```bash
DB_HOST="127.0.0.1"
DB_PORT="3306"
DB_NAME="wordpress"
DB_USER="wpuser"
DB_PASS="password"

WP_PATH="/var/www/wordpress"
BACKUP_DIR="/backup"

RCLONE_REMOTE="gdrive"
RCLONE_FOLDER="wordpress-backup"

RETENTION_DAYS=5
```

## Konfigurasi Nginx

Edit file `wordpress.conf`.

Ubah:

```nginx
server_name example.com www.example.com;
```

menjadi domain yang digunakan.

Pastikan bagian PHP-FPM sesuai versi PHP server:

```nginx
fastcgi_pass unix:/run/php/php8.2-fpm.sock;
```

Contoh:

```nginx
fastcgi_pass unix:/run/php/php8.3-fpm.sock;
```

## Menjalankan Backup

Berikan permission:

```bash
chmod +x backup.sh
```

Jalankan:

```bash
./backup.sh
```

Backup akan:

1. Dump database MySQL.
2. Compress database menjadi `.sql.gz`.
3. Compress file WordPress menjadi `.tar.gz`.
4. Upload ke Google Drive.
5. Menghapus backup lama jika jumlah backup melebihi retensi.

## Struktur Backup di Google Drive

Contoh:

```text
wordpress-backup/
├── 2026-06-01/
│   ├── db.sql.gz
│   └── wp-files.tar.gz
├── 2026-06-02/
│   ├── db.sql.gz
│   └── wp-files.tar.gz
└── 2026-06-03/
```

## Retention Policy

Jika retensi diatur:

```bash
RETENTION_DAYS=5
```

Maka hanya 5 backup terbaru yang akan dipertahankan.

Contoh:

Sebelum backup:

```text
2026-06-01
2026-06-02
2026-06-03
2026-06-04
2026-06-05
```

Setelah backup tanggal 2026-06-06:

```text
2026-06-02
2026-06-03
2026-06-04
2026-06-05
2026-06-06
```

Folder `2026-06-01` akan dihapus otomatis.

## Menjalankan Restore

Berikan permission:

```bash
chmod +x restore.sh
```

Restore berdasarkan tanggal backup:

```bash
./restore.sh 2026-06-05
```

## Proses Restore

Script restore akan:

1. Install Nginx jika belum ada.
2. Install MariaDB jika belum ada.
3. Install PHP-FPM jika belum ada.
4. Download backup dari Google Drive.
5. Restore file WordPress.
6. Membuat database jika belum ada.
7. Restore database.
8. Deploy konfigurasi Nginx.
9. Restart service.

## Restore ke VPS Baru

Langkah:

1. Install Ubuntu/Debian baru.
2. Install rclone.
3. Jalankan `rclone config`.
4. Download file:

```text
backup.conf
wordpress.conf
restore.sh
```

5. Jalankan:

```bash
chmod +x restore.sh

./restore.sh 2026-06-05
```

Setelah selesai:

* WordPress tersedia pada document root.
* Database telah dipulihkan.
* Nginx aktif.
* PHP-FPM aktif.
* Website siap digunakan.

## Menjalankan Backup Otomatis

Edit crontab:

```bash
crontab -e
```

Tambahkan:

```cron
0 1 * * * /opt/wp-backup/backup.sh >> /var/log/wp-backup.log 2>&1
```

Backup akan berjalan setiap hari pukul 01:00.

## Troubleshooting

### Melihat daftar backup

```bash
rclone lsf gdrive:wordpress-backup
```

### Download manual

```bash
rclone copy \
gdrive:wordpress-backup/2026-06-05 \
/tmp/restore
```

### Test konfigurasi Nginx

```bash
nginx -t
```

### Restart service

```bash
systemctl restart nginx
systemctl restart mariadb
systemctl restart php8.2-fpm
```

## Catatan

Disarankan menyimpan file berikut ke repository yang sama:

```text
backup.conf
wordpress.conf
backup.sh
restore.sh
README.md
```

Dengan konfigurasi tersebut, proses recovery dapat dilakukan hanya dengan:

```bash
./restore.sh YYYY-MM-DD
```

pada server baru yang telah dikonfigurasi rclone.
