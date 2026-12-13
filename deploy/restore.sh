#!/bin/sh
# Nạp file sao lưu (tạo trên máy cũ bằng dev/local-backend/export_data.py) vào máy chủ.
# THAY TOÀN BỘ dữ liệu đang có trên máy chủ bằng dữ liệu trong file. Dữ liệu cũ được sao lưu trước vào server-data/.
#
#   sh deploy/restore.sh sstudio-data-20261213-101500.zip        # thêm -y để không hỏi lại
#
# Chạy sau khi đã "docker compose up -d --build" ít nhất một lần.
set -e

ZIP="$1"
[ -f "$ZIP" ] || { echo "Dung: sh deploy/restore.sh <file .zip> [-y]"; exit 1; }
ZIP="$(cd "$(dirname "$ZIP")" && pwd)/$(basename "$ZIP")"
cd "$(dirname "$0")/.."

psql_db() { docker compose exec -T db psql -U postgres -v ON_ERROR_STOP=1 "$@"; }

# Backend tạo các role anon / authenticated / service_role ở lần chạy đầu; file sao lưu cần chúng có sẵn.
ROLES=$(psql_db -d postgres -tAc "select count(*) from pg_roles where rolname in ('anon', 'authenticated', 'service_role')")
[ "$ROLES" = "3" ] || { echo "Backend chua khoi tao xong. Chay 'docker compose up -d --build', doi 1 phut roi thu lai."; exit 1; }

if [ "$2" != "-y" ]; then
    printf "Thao tac nay THAY TOAN BO du lieu tren may chu bang du lieu trong file. Go YES de tiep tuc: "
    read ANSWER
    [ "$ANSWER" = "YES" ] || { echo "Da huy."; exit 1; }
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
unzip -q "$ZIP" -d "$TMP" 2>/dev/null || python3 -m zipfile -e "$ZIP" "$TMP"
[ -f "$TMP/db.sql" ] || { echo "File zip khong co db.sql."; exit 1; }
chmod -R a+rX "$TMP"

BEFORE="server-data/truoc-khi-nap-$(date +%Y%m%d-%H%M%S).sql"
echo "Sao luu du lieu hien tai vao $BEFORE ..."
docker compose exec -T db pg_dump -U postgres --clean --if-exists sstudio > "$BEFORE"

echo "Dung backend, nap co so du lieu ..."
docker compose stop backend
psql_db -d postgres -q -c "drop database if exists sstudio with (force)" -c "create database sstudio"
psql_db -d sstudio -q < "$TMP/db.sql" > /dev/null

if [ -d "$TMP/storage" ]; then
    echo "Chep anh da tai len ..."
    docker compose run --rm --no-deps -T -v "$TMP:/in:ro" backend \
        sh -c 'rm -rf /data/storage && cp -r /in/storage /data/storage'
fi

docker compose start backend
echo "Xong. So ban ghi:"
psql_db -d sstudio -tAc "select 'tai khoan: ' || (select count(*) from auth.users) || ', ho so: ' || (select count(*) from public.profiles) || ', giai: ' || (select count(*) from public.events) || ', anh: ' || (select count(*) from storage.objects)"
