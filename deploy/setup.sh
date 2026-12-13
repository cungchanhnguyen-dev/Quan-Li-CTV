#!/bin/sh
# Chạy Studio CTV trên máy chủ: không cần file .env, không cần Supabase, không cần build lại bản web.
#
#   sh deploy/setup.sh                                  # Nginx nghe cổng 80 cho mọi tên miền / IP trỏ về máy này
#   sh deploy/setup.sh https://ctv.cong-ty.vn           # hoặc http://IP:CỔNG - điền sẵn tên miền và cổng cho Nginx
#
# Chạy ở máy chủ, bằng user có quyền Docker (root hoặc thuộc nhóm docker) và quyền ghi vào thư mục project. Kịch bản:
#   1. docker compose up -d --build         PostgreSQL + backend Python (mật khẩu PostgreSQL tự sinh ở lần chạy đầu)
#   2. ghi server-data/nginx-sstudio.conf   cấu hình Nginx đã điền sẵn tên miền, cổng và đường dẫn dist/web
# Chạy lại bao nhiêu lần cũng được; dữ liệu trong server-data/ không bị đụng tới.
set -e
cd "$(dirname "$0")/.."

URL="${1%/}"
HOST="_"
PORT=80
if [ -n "$URL" ]; then
    case "$URL" in
        http://?*|https://?*) ;;
        *) echo "Dung: sh deploy/setup.sh [http://IP-HOAC-TEN-MIEN[:CONG]]"; exit 1 ;;
    esac
    HOSTPORT="${URL#*://}"
    HOST="${HOSTPORT%%:*}"
    case "$HOSTPORT" in *:*) PORT="${HOSTPORT##*:}" ;; esac
fi

mkdir -p server-data
echo "1. Chay PostgreSQL + backend bang Docker ..."
docker compose up -d --build
READY=""
for i in $(seq 1 40); do
    if curl -fs http://127.0.0.1:54321/app/respond-config.js 2>/dev/null | grep -q supabaseAnonKey; then READY=1; break; fi
    sleep 3
done
[ -n "$READY" ] || { echo "Backend chua tra loi sau 2 phut. Xem: docker compose logs backend"; exit 1; }
echo "   Backend da chay o 127.0.0.1:54321."

# Docker tạo server-data bằng root; ghi file cấu hình Nginx ra đó, không được thì ghi vào thư mục tạm.
OUT="server-data/nginx-sstudio.conf"
sed -e "s|server_name _;|server_name $HOST;|" -e "s|listen 80;|listen $PORT;|" \
    -e "s|alias /www/wwwroot/Chanh/dist/web/;|alias $(pwd)/dist/web/;|" \
    deploy/nginx-sstudio.conf > "$OUT" 2>/dev/null || {
        OUT="${TMPDIR:-/tmp}/nginx-sstudio.conf"
        sed -e "s|server_name _;|server_name $HOST;|" -e "s|listen 80;|listen $PORT;|" \
            -e "s|alias /www/wwwroot/Chanh/dist/web/;|alias $(pwd)/dist/web/;|" \
            deploy/nginx-sstudio.conf > "$OUT"
    }
echo "2. Da ghi $OUT (server_name $HOST, cong $PORT, web: $(pwd)/dist/web)."

cat <<EOF

CON MOT BUOC (can quyen root): dua cau hinh Nginx vao va nap lai.
  aaPanel / BT Panel:  cp $OUT /www/server/panel/vhost/nginx/sstudio.conf
  Nginx cai thuong:    cp $OUT /etc/nginx/conf.d/sstudio.conf
  roi:                 nginx -t && nginx -s reload

Kiem tra:  curl -s ${URL:-http://DIA-CHI-MAY-CHU}/app/respond-config.js      (phai thay "supabaseUrl": "")
Mo trang:  ${URL:-http://DIA-CHI-MAY-CHU}
Dua du lieu vao: xem muc 4 trong DEPLOY.md.
EOF
