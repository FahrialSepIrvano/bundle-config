#!/bin/bash
set -euo pipefail
cd /var/backups/capstone
f=$(ls -1t db_fahrial_*.sql.gz | head -1)
sha256sum -c "$f.sha256"
db=restore_test_$(date +%s)
mariadb -e "CREATE DATABASE $db"
trap 'mariadb -e "DROP DATABASE $db"' EXIT
gzip -dc "$f" | mariadb "$db"
echo "Restore: $db"
for d in db_fahrial "$db"; do
 echo "$d | tables: $(mariadb -N "$d" -e 'SHOW TABLES' | wc -l)"
 mariadb -N "$d" -e "SELECT 'mahasiswas',COUNT(*) FROM mahasiswas"
done
for t in $(mariadb -N db_fahrial -e 'SHOW TABLES'); do
 a=$(mariadb -N -e "CHECKSUM TABLE db_fahrial.$t EXTENDED"|cut -f2)
 b=$(mariadb -N -e "CHECKSUM TABLE $db.$t EXTENDED"|cut -f2)
 [[ "$a" != NULL && "$a" == "$b" ]] || { echo "DIFF $t"; exit 1; }
 echo "$t $a OK"
done
