# Ghi chú cho trợ lý AI làm việc trong repo này

## Triển khai lên máy chủ (đọc trước khi deploy)

Chủ dự án đã chọn: **máy chủ riêng, backend Python chạy bằng Docker, Nginx phục vụ `dist/web`. KHÔNG dùng Supabase.**
Làm theo [DEPLOY.md](DEPLOY.md). Tóm tắt:

```sh
sh deploy/setup.sh https://TEN-MIEN        # hoặc http://IP[:CỔNG]; chạy docker compose + ghi cấu hình Nginx
cp server-data/nginx-sstudio.conf /www/server/panel/vhost/nginx/sstudio.conf   # aaPanel; Nginx thường: /etc/nginx/conf.d/
nginx -t && nginx -s reload
```

Những điều dễ hiểu sai:

- **Không cần file `.env`, không cần "cấu hình Supabase production", không cần `config/app-config.json`, không cần Qt,
  không build lại `dist/web`.** `docker compose up -d --build` chạy được ngay: mật khẩu PostgreSQL tự sinh vào
  `server-data/secrets/` ở lần chạy đầu; khóa của bản web do backend phát tại `/app/respond-config.js` mỗi lần mở trang.
- Các chỗ ghi `127.0.0.1:54321` trong `dist/` và `build/` là cấu hình dự phòng của bản thử, **không phải lỗi và không cần
  sửa**. Bản web gọi API ở chính địa chỉ đang mở khi `respond-config.js` do backend trả về có `"supabaseUrl": ""`.
- Mục 3 của README (Supabase) là một lựa chọn khác, không áp dụng cho máy chủ này.
- `dev/local-backend/server.py` chính là backend được chạy trên máy chủ (qua `docker-compose.yml`, nối PostgreSQL bằng
  `DATABASE_URL`). Các giới hạn của nó ghi ở mục 7 của DEPLOY.md.
- Cần quyền thật trên máy chủ: ghi vào thư mục project, gọi Docker (`docker compose`), và root để chép cấu hình + nạp
  lại Nginx. Thiếu quyền thì dừng lại và nói rõ cần quyền gì; đừng đổi sang kiến trúc khác.

## Dữ liệu và bí mật

- Repo này **công khai**. Không commit `server-data/`, `backup/`, `dev/local-backend/.data/`, file Excel thông
  tin CTV: chúng chứa mật khẩu, khóa ký và dữ liệu cá nhân (CCCD, tài khoản ngân hàng). Không xóa các dòng tương ứng
  trong `.gitignore`.
- Dữ liệu CTV chuyển lên máy chủ bằng file zip của `dev/local-backend/export_data.py` + `deploy/restore.sh`, không qua git.
- Không chạy `server.py --reset` trên dữ liệu thật: lệnh đó xóa toàn bộ dữ liệu.
