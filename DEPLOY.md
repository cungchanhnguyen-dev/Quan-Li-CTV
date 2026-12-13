# Đưa Studio CTV lên máy chủ riêng (Docker + Nginx)

Dành cho người (hoặc trợ lý AI) cài đặt trên máy chủ Linux. Kiến trúc:

```
Trình duyệt ──> Nginx (cổng 80/443)
                 ├─ /app/…                 file tĩnh trong dist/web (bản web đã build sẵn, có trong repo)
                 └─ /auth /rest /storage /functions /realtime  ──> backend Python (Docker, 127.0.0.1:54321)
                                                                     └─> PostgreSQL 16 (Docker, không mở ra ngoài)
```

- **Không cần build lại bản web trên máy chủ.** `dist/web` trong repo chạy được ở mọi địa chỉ: lúc mở trang nó hỏi
  máy chủ `/app/respond-config.js` để lấy khóa, và gọi API ở chính địa chỉ đang mở.
- **Không cần Supabase.** Backend là `dev/local-backend/server.py` chạy trong Docker, nối tới PostgreSQL riêng.
- Dữ liệu của máy chủ nằm trong `server-data/` (cơ sở dữ liệu, ảnh tải lên, khóa ký phiên đăng nhập). Thư mục này,
  file `.env` và các file sao lưu **không được đưa lên git**.

## 1. Yêu cầu

- Docker Engine có `docker compose` (bản 2), và quyền chạy Docker (root, hoặc user thuộc nhóm `docker`).
- Nginx.
- Quyền ghi vào thư mục project (ví dụ `/www/wwwroot/Chanh`).
- Máy chủ tải được image `postgres:16`, `python:3.12-slim` và gói Python từ PyPI.

## 2. Tạo cấu hình production và chạy backend

**Cấu hình production được tạo ngay trên máy chủ bằng một lệnh**, không lấy từ Supabase và không nằm trong repo:

```sh
cd /www/wwwroot/Chanh              # thư mục project trên máy chủ
git pull                           # hoặc git clone https://github.com/cungchanhnguyen-dev/Quan-Li-CTV.git .
sh deploy/setup.sh https://ctv.cong-ty.vn        # địa chỉ người dùng sẽ gõ; chưa có tên miền thì http://IP[:CỔNG]
```

`deploy/setup.sh` làm ba việc (chạy lại bao nhiêu lần cũng được, dữ liệu không bị đụng tới):

1. Ghi `.env`: mật khẩu PostgreSQL sinh ngẫu nhiên (đã có thì giữ nguyên) và `PUBLIC_URL`.
2. Ghi `server-data/nginx-sstudio.conf`: cấu hình Nginx đã điền sẵn tên miền, cổng và đường dẫn `dist/web` của máy này.
3. Chạy `docker compose up -d --build` rồi chờ backend trả lời ở `127.0.0.1:54321`. Lần đầu backend tự tạo toàn bộ
   bảng từ `supabase/migrations`.

Những chỗ ghi `127.0.0.1:54321` trong `dist/`, `build/` là cấu hình dự phòng của bản thử trên máy lập trình, **không
cần sửa**: trên máy chủ, bản web lấy cấu hình thật từ backend tại `/app/respond-config.js` mỗi lần mở trang.

Muốn làm tay thay cho kịch bản: chép `.env.example` thành `.env`, điền `POSTGRES_PASSWORD` (ví dụ
`openssl rand -hex 24`) và `PUBLIC_URL`, rồi `docker compose up -d --build`.

## 3. Cấu hình Nginx

Bước này cần quyền root. Chép file kịch bản vừa tạo vào thư mục cấu hình của Nginx rồi nạp lại:

```sh
cp server-data/nginx-sstudio.conf /www/server/panel/vhost/nginx/sstudio.conf    # aaPanel / BT Panel
# hoặc: cp server-data/nginx-sstudio.conf /etc/nginx/conf.d/sstudio.conf        # Nginx cài thường
nginx -t && nginx -s reload
```

Nginx phải đọc được thư mục `dist/web` (user chạy Nginx, thường là `www` hoặc `www-data`, cần quyền đọc và quyền đi
qua các thư mục cha). Nếu tên miền này đã có site trong panel thì thay vì chép file, dán các khối `location` trong file
vào cấu hình của site đó (đầu file `deploy/nginx-sstudio.conf` có ghi cách làm).

Kiểm tra qua Nginx (thay địa chỉ của bạn):

```sh
curl -sI http://DIA-CHI/app/index.html | head -1              # HTTP/1.1 200 OK
curl -sI http://DIA-CHI/app/SStudioCTV.wasm | grep -i type     # Content-Type: application/wasm
curl -s  http://DIA-CHI/app/respond-config.js                  # "supabaseUrl": ""  (do backend trả, không phải file tĩnh)
curl -s -o /dev/null -w "%{http_code}\n" http://DIA-CHI/rest/v1/profiles   # 401 (chưa đăng nhập) = đã tới backend
```

Nếu dòng thứ ba ra địa chỉ `127.0.0.1` thì Nginx đang trả file tĩnh trong `dist/web`: khối
`location = /app/respond-config.js` chưa có hiệu lực (thường do một khối `location ~ \.js$` có sẵn của panel).

Mở ra Internet thì bật HTTPS cho site (panel hoặc certbot) và chạy lại `sh deploy/setup.sh https://...`.

## 4. Đưa dữ liệu vào

### Cách A - chuyển dữ liệu đang có trên máy Windows lên máy chủ

Trên máy Windows đang chứa dữ liệu (thư mục project):

```powershell
dev\local-backend\.venv\Scripts\python dev\local-backend\export_data.py
```

Lệnh ghi `backup\sstudio-data-<ngày giờ>.zip` (cơ sở dữ liệu + ảnh, **có dữ liệu cá nhân của CTV**). Chép file này
thẳng lên máy chủ bằng `scp` hoặc trình quản lý file của panel - không đưa lên git. Trên máy chủ:

```sh
cd /www/wwwroot/Chanh
sh deploy/restore.sh /duong/dan/sstudio-data-XXXX.zip
```

Kịch bản sao lưu dữ liệu đang có trên máy chủ vào `server-data/truoc-khi-nap-*.sql`, thay bằng dữ liệu trong file,
rồi in số tài khoản / hồ sơ / giải / ảnh để đối chiếu. Tài khoản và mật khẩu đăng nhập giữ nguyên như trên máy cũ.
Xong thì xóa file zip trên máy chủ.

### Cách B - bắt đầu trống

Mở trang, bấm **Đăng ký** để tạo tài khoản, rồi cấp quyền quản lý cho tài khoản đó:

```sh
docker compose exec -T db psql -U postgres -d sstudio -c \
  "update public.profiles set role = 'manager', is_active = true where email = 'email-cua-ban@cong-ty.vn'"
```

## 5. Cập nhật phiên bản

```sh
cd /www/wwwroot/Chanh
git pull
docker compose up -d --build       # backend tự chạy các file migration mới
```

Bản web mới nằm sẵn trong `dist/web` sau `git pull`; người dùng bấm F5.

## 6. Sao lưu

```sh
docker compose exec -T db pg_dump -U postgres --clean --if-exists sstudio > sstudio-$(date +%F).sql
tar czf sstudio-anh-$(date +%F).tar.gz -C server-data/backend storage
```

Giữ thêm `server-data/backend/jwt-secret.txt` nếu muốn phiên đăng nhập không bị đăng xuất khi dựng lại máy chủ.

## 7. Giới hạn cần biết

- Backend Python này ban đầu viết để thử nghiệm: phân quyền do PostgreSQL thực thi thật (RLS + trigger, 223 phép thử),
  nhưng nó chạy **một tiến trình, một kết nối cơ sở dữ liệu** và chưa được kiểm thử tải hay rà soát bảo mật độc lập.
  Phù hợp cho một nhóm nhỏ; nên đặt sau HTTPS, và nếu được thì giới hạn truy cập theo mạng nội bộ / VPN.
- Mật khẩu tạm mà quản lý đặt cho CTV khi **Thêm CTV** được băm bằng SHA-256 có salt (bản thế của pgcrypto), yếu hơn bcrypt
  của Supabase. Mật khẩu người dùng tự đặt (đăng ký, đổi mật khẩu) dùng PBKDF2.
- **Thư mời qua email chưa gửi thật.** Trên bản này thư chỉ được ghi vào `server-data/backend/outbox`, không có thư nào
  tới CTV. Trang xem hộp thư thử `/outbox` không mở qua Nginx.
- Ai cũng mở được trang **Đăng ký**; tài khoản tự đăng ký là CTV chưa kích hoạt và không đăng nhập được cho tới khi
  quản lý duyệt.
- Mật khẩu PostgreSQL chỉ có hiệu lực ở lần tạo cơ sở dữ liệu đầu tiên. Đổi `POSTGRES_PASSWORD` sau đó thì phải đổi cả
  trong PostgreSQL (`alter user postgres password '...'`).
