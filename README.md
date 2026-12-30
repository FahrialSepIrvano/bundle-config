# Capstone 2 | Runbook dinusfahrial

Ubuntu Server 26.04.1 LTS pada VM UTS. Semua perintah administrasi dijalankan melalui SSH. Jalur dalam etc/ dan usr/ mengikuti direktori absolut VM. Bandingkan dengan file aktif dan buat salinan sebelum perubahan. Berkas mail hanya berisi parameter terpilih.

```mermaid
flowchart TD
 W[Windows 192.168.49.1] --> H[Host-Only 192.168.49.0/24]
 H --> U[Ubuntu enp0s8 192.168.49.18 / UFW]
 U --> D[BIND ns1.fahrial.test]
 U --> A[Apache fahrial.test / www / admin]
 U --> F[vsftpd]
 U --> S[SSH key + Fail2ban]
 U --> M[mail.fahrial.test / Postfix + Dovecot]
 A --> L[Laravel] --> DB[MariaDB db_fahrial]
 A --> R[Roundcube] --> M
 R --> RC[MariaDB roundcube]
 C[Cron 19 UTC] --> B[mariadb-dump] --> G[Arsip lokal]
 DB --> B
```

## Pemeriksaan layanan

Gunakan systemctl status UNIT dan journalctl -u UNIT -n 30 untuk unit pada tabel. Setelah perubahan validasi konfigurasi sebelum reload. Pertahankan jaringan lab terisolasi karena HTTP dan FTP tidak terenkripsi.

|Unit dan fungsi|Lokasi|Uji|
|---|---|---|
|named, DNS|/etc/bind/named.conf.local, named.conf.options, db.fahrial.test|named-checkconf -z lalu dig @192.168.49.18 fahrial.test MX|
|apache2, web Laravel|/etc/apache2/sites-enabled/, /var/www/fahrial.test/public|apache2ctl configtest lalu curl -I http://fahrial.test|
|mariadb, data aplikasi|/etc/mysql/mariadb.conf.d/50-server.cnf|sudo mariadb-admin ping|
|vsftpd, transfer internal|/etc/vsftpd.conf|ss -ltn sport = :21|
|postfix, SMTP|/etc/postfix/main.cf|sudo postfix check|
|dovecot, IMAP dan POP3|/etc/dovecot/|sudo doveconf -n|
|apache2, webmail|/etc/roundcube/apache.conf|buka http://fahrial.test/roundcube/ hanya untuk akun internal|
|ssh, administrasi|/etc/ssh/sshd_config.d/|sudo sshd -t|
|fail2ban, pembatasan login|/etc/fail2ban/jail.d/90-capstone.local|sudo fail2ban-client status sshd|
|ufw, filter trafik|/etc/ufw/|sudo ufw status verbose|
|cron, pencadangan|/etc/cron.d/backup-fahrial|sudo journalctl -u cron|

## Penerapan tahap 11

1. Pastikan ip -br a dan ss -lntu sesuai VM. Periksa aturan lama dengan sudo ufw show added. Jalankan sudo bash firewall.sh dari jaringan Host-Only. Uji sesi SSH kedua.
2. Jalankan sudo apt-get install fail2ban. Pasang berkas jail sesuai jalur, lalu sudo systemctl enable --now fail2ban dan sudo systemctl restart fail2ban.
3. Buat kunci Ed25519 di host dengan ssh-keygen -t ed25519. Tambahkan hanya isi .pub ke ~/.ssh/authorized_keys di VM (direktori 700, file 600, pemilik akun tujuan). Uji ssh -o BatchMode=yes fahrial@192.168.49.18 whoami. Biarkan sesi lama terbuka. Pasang 00-capstone.conf lalu sudo sshd -t && sudo systemctl reload ssh. Uji sesi baru. Bila gagal, pindahkan snippet baru keluar dari direktori melalui sesi lama atau konsol VM, validasi dan reload kembali.
4. Salin skrip dan jadwal dari root repo pada VM dengan perintah berikut.

```sh
sudo install -d -m700 /var/backups/capstone
sudo install -m700 usr/local/sbin/backup-fahrial /usr/local/sbin/
sudo install -m644 etc/cron.d/backup-fahrial /etc/cron.d/
sudo systemctl enable --now cron
sudo /usr/local/sbin/backup-fahrial
sudo bash restore-test.sh
```

## Pemulihan

Cron berjalan pukul 19.00 UTC (02.00 WIB hari berikutnya). Periksa /var/log/backup-fahrial.log setelah jadwal harian. Arsip lokal khusus root disimpan 14 hari. Pastikan ruang cukup dengan df -h. Backup hanya mencakup db_fahrial. Simpan salinan terlindungi di luar VM untuk menghadapi kegagalan disk.

restore-test.sh memeriksa SHA-256 berkas terbaru, mengimpor ke skema sementara, membandingkan checksum tiap tabel dan menghapus skema uji saat keluar. Perubahan sesudah backup dapat menghasilkan selisih. Bila ada perbedaan, periksa waktu transaksi dan ulangi saat aplikasi tenang.

Untuk pemulihan nyata, hentikan penulisan aplikasi, simpan kondisi terkini, pilih arsip sehat dan jalankan sebagai root. Gunakan nama skema baru yang belum ada.

```sh
set -eo pipefail
cd /var/backups/capstone
read -r -p 'Nama arsip .sql.gz yang dipilih > ' f
sha256sum -c "$f.sha256"
mariadb -e 'CREATE DATABASE recovery_fahrial'
gzip -dc "$f" | mariadb recovery_fahrial
mariadb recovery_fahrial -e 'SHOW TABLES; SELECT COUNT(*) FROM mahasiswas'
```

Verifikasi data terhadap catatan saat pencadangan. Berikan hak aplikasi terbatas pada skema baru, sesuaikan DB_DATABASE di .env lokal, bersihkan cache konfigurasi Laravel dengan php artisan config:clear dari direktori aplikasi lalu uji web sebelum membuka akses tulis. Untuk rollback kembalikan nama skema sebelumnya dan bersihkan cache lagi. Jangan masukkan .env, dump, kunci atau log ke Git.
