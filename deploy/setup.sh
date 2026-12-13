#!/bin/sh
# Tạo CẤU HÌNH PRODUCTION ngay trên máy chủ rồi chạy backend. Không cần Supabase, không cần build lại bản web.
#
#   sh deploy/setup.sh http://IP-HOAC-TEN-MIEN[:CONG]        ví dụ: sh deploy/setup.sh https://ctv.cong-ty.vn
#
# Chạy ở máy chủ, bằng user có quyền Docker (root hoặc thuộc nhóm docker) và quyền ghi vào thư mục project. Kịch bản:
#   1. ghi .env                             mật khẩu PostgreSQL sinh ngẫu nhiên (giữ nguyên nếu đã có) + địa chỉ trang
#   2. ghi server-data/nginx-sstudio.conf   cấu hình Nginx đã điền sẵn tên miền, cổng và đường dẫn dist/web
#   3. docker compose up -d --build         PostgreSQL + backend Python, rồi chờ backend trả lời
# Chạy lại bao nhiêu lần cũng được; dữ liệu trong server-data/ không bị đụng tới.
set -e
cd "$(dirname "$0")/.."

URL="${1%/}"
case "$URL" in
    http://?*|https://?*) ;;
    *) echo "Dung: sh deploy/setup.sh http://IP-HOAC-TEN-MIEN[:CONG]"; exit 1 ;;
esac
HOSTPORT="${URL#*://}"
HOST="${HOSTPORT%%:*}"
PORT=80
case "$HOSTPORT" in *:*) PORT="${HOSTPORT##*:}" ;; esac

# 1. .env - mật khẩu PostgreSQL chỉ có hiệu lực ở lần tạo cơ sở dữ liệu đầu tiên, nên đã có thì phải giữ nguyên.
PASS=""
[ -f .env ] && PASS=$(sed -n 's/^POSTGRES_PASSWORD=//p' .env | head -n 1)
[ -n "$PASS" ] || PASS=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n')
(umask 077; printf 'POSTGRES_PASSWORD=%s\nPUBLIC_URL=%s\n' "$PASS" "$URL" > .env)
echo "1. Da ghi .env (mat khau PostgreSQL nam trong file nay, khong dua len git)."

# 2. Cấu hình Nginx cho đúng máy chủ này.
mkdir -p server-data
sed -e "s|server_name _;|server_name $HOST;|" -e "s|listen 80;|listen $PORT;|" \
    -e "s|alias /www/wwwroot/Chanh/dist/web/;|alias $(pwd)/dist/web/;|" \
    deploy/nginx-sstudio.conf > server-data/nginx-sstudio.conf
echo "2. Da ghi server-data/nginx-sstudio.conf (server_name $HOST, cong $PORT, web: $(pwd)/dist/web)."

# 3. Backend.
echo "3. Chay PostgreSQL + backend bang Docker ..."
docker compose up -d --build
READY=""
for i in $(seq 1 40); do
    if curl -fs http://127.0.0.1:54321/app/respond-config.js 2>/dev/null | grep -q supabaseAnonKey; then READY=1; break; fi
    sleep 3
done
[ -n "$READY" ] || { echo "Backend chua tra loi sau 2 phut. Xem: docker compose logs backend"; exit 1; }
echo "   Backend da chay o 127.0.0.1:54321."

cat <<EOF

CON MOT BUOC (can quyen root): dua cau hinh Nginx vao va nap lai.
  aaPanel / BT Panel:  cp server-data/nginx-sstudio.conf /www/server/panel/vhost/nginx/sstudio.conf
  Nginx cai thuong:    cp server-data/nginx-sstudio.conf /etc/nginx/conf.d/sstudio.conf
  roi:                 nginx -t && nginx -s reload

Kiem tra:  curl -s $URL/app/respond-config.js      (phai thay "supabaseUrl": "")
Mo trang:  $URL
Dua du lieu vao: xem muc 4 trong DEPLOY.md.
EOF
