# Studio CTV

Ứng dụng **web** quản lý cộng tác viên (CTV) cho sự kiện esports, thương hiệu **Studio**. Mọi người dùng chung một
địa chỉ web, không cần cài đặt:

- **Quản lý** (mở trên máy tính): quản lý CTV, tạo giải, chọn người, gửi lời mời, theo dõi phản hồi, phân quyền tài khoản.
- **CTV** (mở trên điện thoại): nhận lời mời, xem chi tiết, bấm **Đồng ý** / **Từ chối**.
- Ứng dụng tự chọn giao diện theo vai trò của tài khoản đăng nhập. Backend là PostgreSQL: trên Supabase (mục 3), hoặc
  **tự đặt trên máy chủ riêng bằng Docker + Nginx** - xem [DEPLOY.md](DEPLOY.md).

Luồng chính: quản lý tạo giải → chọn CTV và vị trí → gửi lời mời → CTV phản hồi trên điện thoại →
dashboard của quản lý cập nhật ngay (Realtime). Mọi con số trên màn hình đều đếm từ dữ liệu trong cơ sở dữ liệu.

Tài khoản: người dùng tự **đăng ký** trong app, quản lý **kích hoạt và phân quyền** (quản lý / CTV), ai cũng tự
**đổi mật khẩu** được. Chi tiết ở mục 3.

Bản web được build từ mã Qt 6 / C++17 / Qt Quick sang WebAssembly. Bản Windows và Android của cùng mã nguồn không còn
là kênh phát hành; xem phụ lục cuối file.

## 1. Cấu trúc thư mục

| Đường dẫn | Nội dung |
|---|---|
| `build-web.ps1` | **Lệnh build bản web**: build rồi gom kết quả vào `dist\web` |
| `web/index.html` | Trang vỏ của bản web (màn chờ trong lúc tải ứng dụng) |
| `src/` | C++: `Backend` (trạng thái, nghiệp vụ, singleton cho QML), `core/` (cấu hình, Supabase REST/Auth, Realtime), `models/` |
| `qml/components/` | Thành phần dùng chung: `Sidebar`, `StatCard`, `EventCard`, `CtvTable`, `InvitationCard`, `StatusBadge`, `BottomNavigation`... |
| `qml/desktop/` | Giao diện quản lý (màn hình rộng) |
| `qml/mobile/` | Giao diện CTV (màn hình điện thoại) |
| `supabase/migrations/0001_init.sql` | Bảng `profiles`, `events`, `invitations`, `notifications`, trigger và Row Level Security |
| `supabase/migrations/0002_accounts.sql` | Tự đăng ký tài khoản (thông báo chờ duyệt cho quản lý) và luật phân quyền |
| `supabase/migrations/0003_event_covers.sql` | Kho ảnh bìa giải trên Supabase Storage và quyền tải ảnh lên |
| `supabase/migrations/0004_ctv_details.sql` | Hồ sơ chi tiết của CTV (CCCD, thuế, ngân hàng) và kho ảnh giấy tờ **riêng tư** |
| `supabase/migrations/0005_delete_ctv.sql` | Hàm `delete_ctv` để quản lý xóa hẳn một CTV |
| `supabase/migrations/0006_ctv_login.sql` | Hàm `set_ctv_login` để quản lý đổi email đăng nhập / đặt mật khẩu tạm cho CTV |
| `supabase/migrations/0007_remove_ctv_login.sql` | Hàm `remove_ctv_login` để quản lý xóa tài khoản đăng nhập của CTV mà vẫn giữ thông tin CTV |
| `supabase/migrations/0008_ctv_contact_email.sql` | Cột `profiles.contact_email`: email thông tin của CTV, tách khỏi tài khoản đăng nhập |
| `supabase/migrations/0009_invitation_emails.sql` | Thư mời qua email: mã phản hồi riêng cho từng lời mời, soạn thư, phản hồi bằng liên kết trong thư |
| `supabase/migrations/0010_ctv_avatars.sql` | Kho ảnh đại diện của CTV trên Supabase Storage và quyền tải lên / xóa |
| `supabase/migrations/0011_studio_equipment.sql` | Thiết bị Studio: danh mục tài sản, sự kiện thiết bị, giữ thiết bị, phiếu xuất – nhập, kiểm kê – bảo trì |
| `web/respond.html` | Trang phản hồi lời mời mà CTV mở từ thư (trang tĩnh, không cần đăng nhập, không tải ứng dụng) |
| `supabase/seed_demo.sql` | **Dữ liệu DEMO** (không chạy trên production) |
| `config/app-config.example.json` | File cấu hình mẫu, không chứa secret |
| `dev/local-backend/` | Backend Python (PostgreSQL thật + lớp API giả lập Supabase): chạy thử trên máy, và chạy trên máy chủ riêng qua Docker |
| `dev/local-backend/export_data.py` | Xuất toàn bộ dữ liệu trên máy ra một file .zip để đưa lên máy chủ |
| `docker-compose.yml`, `dev/local-backend/Dockerfile` | Chạy backend + PostgreSQL trên máy chủ riêng (không cần file `.env`) |
| `deploy/setup.sh` | **Một lệnh chạy trên máy chủ**: chạy Docker rồi ghi cấu hình Nginx đã điền sẵn |
| `deploy/nginx-sstudio.conf`, `deploy/restore.sh` | Cấu hình Nginx mẫu; kịch bản nạp file sao lưu trên máy chủ |
| `DEPLOY.md` | **Hướng dẫn đưa lên máy chủ riêng** |
| `tools/gen_icons.py` | Sinh `qml/components/Icons.qml` từ bộ icon Lucide |
| `tools/import_ctv_excel.py` | Nhập hồ sơ CTV từ file Excel "thông tin đối tác" (mỗi sheet một người) |
| `android/` | `AndroidManifest.xml` của bản Android (không còn dùng) |

## 2. Yêu cầu cài đặt

| Thành phần | Phiên bản đã dùng |
|---|---|
| Qt | 6.8.3: bộ `wasm_singlethread` (đích build) và `mingw_64` (công cụ chạy trên máy build) |
| Emscripten | **3.1.56** (đúng phiên bản Qt 6.8 yêu cầu), ví dụ cài ở `C:\Qt\emsdk` |
| CMake, Ninja, MinGW 13.1 | Lấy từ `C:\Qt\Tools` |
| Python 3.10 - 3.13 | Chỉ cần cho backend thử nghiệm cục bộ |

## 3. Cấu hình backend (Supabase)

> Mục này chỉ dành cho lựa chọn dùng Supabase. Nếu đặt trên **máy chủ riêng** (Docker + Nginx) thì bỏ qua mục 3 và mục 4,
> làm theo [DEPLOY.md](DEPLOY.md): không cần Supabase, không cần `config/app-config.json`, không cần build lại.

1. Tạo project tại <https://supabase.com>.
2. **SQL Editor** → dán và chạy lần lượt, mỗi file một lần, các file trong `supabase/migrations`:
   `0001_init.sql`, `0002_accounts.sql`, `0003_event_covers.sql`, `0004_ctv_details.sql`, `0005_delete_ctv.sql`, `0006_ctv_login.sql`, `0007_remove_ctv_login.sql`, `0008_ctv_contact_email.sql`, `0009_invitation_emails.sql`, `0010_ctv_avatars.sql`, `0011_studio_equipment.sql`.
   (Đã cài bản trước thì chỉ chạy thêm những file chưa chạy.)
3. **Authentication → Sign In / Providers → Email**: tắt *Confirm email* nếu muốn tài khoản dùng được ngay sau khi
   quản lý tạo hoặc kích hoạt. Nếu để bật, người dùng (kể cả người tự đăng ký) phải bấm link xác nhận trong email trước;
   khi đó đặt **Authentication → URL Configuration → Site URL** là địa chỉ trang web của bạn để link xác nhận dẫn về đúng nơi.
4. Tạo tài khoản quản lý đầu tiên: **Authentication → Users → Add user** (bật *Auto Confirm User*), rồi chạy trong SQL Editor:

   ```sql
   update public.profiles
   set role = 'manager', is_active = true, full_name = 'Tên quản lý'
   where email = 'email-quan-ly@cong-ty.vn';
   ```

   Tài khoản mới luôn được tạo với vai trò `ctv` và `is_active = false`; chỉ quản lý (hoặc SQL Editor) mới kích hoạt
   và đổi vai trò được. Sau bước này, quản lý thêm CTV ngay trong app (nút **Thêm CTV**).
5. **Project Settings → API**: lấy *Project URL* và khóa *anon public*.
6. Chép `config/app-config.example.json` thành `config/app-config.json` rồi điền hai giá trị trên:

   ```json
   {
       "supabaseUrl": "https://xxxxxxxx.supabase.co",
       "supabaseAnonKey": "eyJ..."
   }
   ```

Cấu hình này được **nhúng vào bản web lúc build** và ghi ra `dist\web\respond-config.js`, nên phải có
`config/app-config.json` trước khi chạy `build-web.ps1`. Lúc mở trang, bản web đọc `respond-config.js` nằm cạnh nó trước
(địa chỉ để trống = cùng địa chỉ với trang), không có mới dùng cấu hình nhúng; vì vậy đổi backend chỉ cần sửa file đó,
không phải build lại. Trên máy chủ riêng, backend tự phát file này (xem DEPLOY.md). Bản web là công khai: ai mở trang cũng
đọc được khóa bên trong, vì vậy chỉ được dùng khóa *anon*. `build-web.ps1` từ chối build nếu thấy khóa `service_role` / secret.

### Đăng ký, phân quyền, đổi mật khẩu

- **Đăng ký**: ở màn đăng nhập bấm **Đăng ký**, nhập họ tên, email, mật khẩu (tối thiểu 6 ký tự), tùy chọn số điện
  thoại và chuyên môn. Tài khoản tự đăng ký luôn là **CTV chưa kích hoạt** và chưa đăng nhập được; mọi quản lý đang
  hoạt động nhận thông báo "Tài khoản mới chờ duyệt".
- **Phân quyền** (chỉ quản lý): **Cài đặt → Tài khoản và phân quyền**. Bấm dấu ba chấm ở từng tài khoản để
  *Kích hoạt tài khoản*, *Cấp quyền quản lý*, *Chuyển thành cộng tác viên*, *Ngưng hoạt động* hoặc *Xóa tài khoản*.
  Danh sách này chỉ gồm những người **có tài khoản đăng nhập**; CTV chưa có tài khoản đăng nhập không nằm ở đây.
- **Xóa tài khoản** (cùng menu, chỉ có ở tài khoản CTV): chỉ bỏ quyền đăng nhập. Người đó không đăng nhập được nữa và
  biến khỏi danh sách tài khoản, nhưng **thông tin CTV giữ nguyên** trong tab Quản lý CTV (hồ sơ, hồ sơ chi tiết, ảnh CCCD,
  lời mời); email cũ ở lại làm email thông tin của CTV. App chưa có nút cấp lại tài khoản cho CTV đã có trong danh sách.
  Muốn xóa hẳn cả thông tin CTV thì dùng **Xóa khỏi danh sách** ở tab Quản lý CTV. Muốn xóa tài khoản của một quản lý thì
  *Chuyển thành cộng tác viên* trước. Cần `0007_remove_ctv_login.sql`.
  Không ai tự đổi vai trò hay tự ngưng tài khoản của chính mình (cơ sở dữ liệu chặn), nên hệ thống luôn còn ít nhất một quản lý.
- **Đổi mật khẩu**: quản lý vào **Cài đặt → Đổi mật khẩu**, CTV vào tab **Tài khoản → Đổi mật khẩu**. Phải nhập đúng mật khẩu hiện tại.
- **Email của CTV** (chỉ quản lý sửa): **Quản lý CTV** → dấu ba chấm → **Sửa thông tin** → ô *Email*, không cần mật khẩu.
  Với CTV **chưa có tài khoản đăng nhập**, email chỉ là thông tin liên hệ (cột `profiles.contact_email`), không dùng để
  đăng nhập; để trống là xóa email. Với CTV **đang có tài khoản**, email này cũng là email đăng nhập nên đổi ở đây là đổi
  luôn email đăng nhập (mật khẩu giữ nguyên) và không để trống được. Hồ sơ CTV hiện rõ *Tài khoản đăng nhập: Có / Chưa có*.
  Cần `0006_ctv_login.sql` và `0008_ctv_contact_email.sql`.
- **Ảnh đại diện của CTV** (chỉ quản lý đổi): **Quản lý CTV** → dấu ba chấm → **Sửa thông tin** → **Chọn ảnh / Đổi ảnh**
  (JPG hoặc PNG, tối đa 25 MB). App cắt ảnh thành hình vuông (ảnh ngang lấy phần giữa, ảnh dọc lấy lệch lên trên),
  thu về 320 px và tải lên ngay để xem trước; hồ sơ chỉ đổi khi bấm **Lưu thay đổi**. **Bỏ ảnh** đưa về chữ cái đầu
  của tên. Ảnh cũ bị xóa khỏi kho khi đổi / bỏ ảnh và khi xóa CTV; ảnh đã chọn nhưng không lưu thì nằm lại trong kho
  (không hồ sơ nào trỏ tới), dọn trong Supabase Dashboard (Storage) nếu cần. Cần `0010_ctv_avatars.sql`.
- **Tài khoản đăng nhập cho CTV** chỉ được tạo khi **Thêm CTV** (email + mật khẩu tạm) hoặc khi người đó tự **Đăng ký**.
- **Quên mật khẩu**: app không đặt lại mật khẩu cho người khác. Quản trị viên đặt lại trong
  Supabase Dashboard: **Authentication → Users**.

### Thời gian của giải

Form **Tạo lịch giải** / **Sửa** có bốn ô: *Ngày bắt đầu*, *Ngày kết thúc*, *Giờ bắt đầu*, *Giờ kết thúc*.
Giải tính từ giờ bắt đầu của ngày bắt đầu đến giờ kết thúc của ngày kết thúc (lưu ở `events.starts_at` / `ends_at`).
Để trống *Ngày kết thúc* là giải trong một ngày. Giải nhiều ngày hiện dạng `24 – 26.12.2026` (khác tháng: `28.11 – 02.12.2026`).
Kiểm tra trùng lịch của CTV tính trên cả khoảng thời gian đó.

### Ảnh bìa giải

Quản lý đổi ảnh bìa ngay trong form **Tạo lịch giải** / **Sửa**: bấm **Chọn ảnh từ máy**,
chọn file JPG hoặc PNG (tối đa 25 MB), xem ảnh xem trước rồi bấm lưu. **Dùng ảnh mặc định** để bỏ ảnh riêng.

- App thu nhỏ ảnh (cạnh dài nhất 1280 px), chuyển sang JPEG rồi mới tải lên, nên mỗi ảnh chỉ vài chục đến vài trăm KB
  và không mang theo thông tin EXIF (vị trí chụp, máy chụp) của ảnh gốc.
- Ảnh nằm trong bucket `event-covers` của Supabase Storage (tạo bởi `0003_event_covers.sql`). Bucket này **công khai**:
  ai có đường link ảnh đều xem được, không cần đăng nhập. Chỉ quản lý đang hoạt động mới tải ảnh lên được.
- Ảnh cũ không tự xóa khi đổi ảnh hoặc khi đóng form mà không lưu. Khi cần dọn, xóa trong Supabase Dashboard → **Storage**.

### Vai trò của CTV, xóa CTV, xóa giải

- **Vai trò**: trong **Thêm CTV** / **Sửa thông tin**, gõ vai trò rồi bấm **Thêm** (hoặc Enter); gõ nhiều vai trò cách nhau
  bằng dấu phẩy cũng được. Một CTV có thể có nhiều vai trò hoặc không có; bấm dấu **x** trên từng vai trò để xóa.
  Dòng *Gợi ý* liệt kê các vai trò đang có CTV khác dùng; vai trò không còn ai dùng tự biến mất khỏi gợi ý và bộ lọc.
  Vai trò lưu trong cột `profiles.specialty` dạng `A, B`.
- **Xóa CTV**: dấu ba chấm ở dòng CTV → **Xóa khỏi danh sách**. Xóa hẳn tài khoản đăng nhập, hồ sơ, hồ sơ chi tiết,
  ảnh CCCD và mọi lời mời của người đó; **không khôi phục được**. Chỉ muốn tạm dừng thì dùng **Ngưng hoạt động**.
- **Xóa giải**: trang **Lịch giải** → nút **Xóa** ở từng dòng, hoặc **Xóa giải** trong hộp thoại chi tiết giải.
  Xóa hẳn giải cùng mọi lời mời; CTV đã được mời **không** nhận thông báo (khác với **Hủy giải**: giải vẫn còn trong
  danh sách ở trạng thái đã hủy và CTV được báo). Ảnh bìa đã tải lên không tự xóa.

### Vị trí công việc (trang Công việc)

Trang **Công việc** liệt kê từng vị trí của các giải sắp diễn ra, và sửa được ngay tại đó (không cần mở form giải):

- **Thêm vị trí** (nút góc trên phải): chọn giải, chọn hoặc gõ tên vị trí và số CTV cần.
  Ô tên vị trí (ở đây và trong form **Tạo lịch giải**) thả xuống danh sách các vai trò đang có của CTV để chọn;
  gõ chữ thì danh sách lọc theo, và vẫn gõ được một vị trí chưa có trong danh sách.
- **Sửa** ở từng dòng: đổi tên hoặc số lượng. Đổi tên thì các lời mời đã gửi cho vị trí đó đổi theo (CTV không nhận thông báo).
- **Xóa** ở từng dòng: bỏ vị trí khỏi giải; lời mời đã gửi cho vị trí đó bị thu hồi (CTV không nhận thông báo).
  Mỗi giải phải còn ít nhất một vị trí.

### Thư mời qua email (mới chạy trên máy thử)

Khi quản lý bấm **Gửi lời mời**, ngoài lời mời trong ứng dụng, hệ thống gửi thêm một thư tới email của từng CTV
(email đăng nhập, hoặc email nhập trong **Sửa thông tin CTV** nếu CTV chưa có tài khoản). Thư có hai nút
**Đồng ý tham gia** / **Từ chối**; CTV bấm nút, trang `respond.html` mở ra, CTV bấm xác nhận (từ chối thì ghi thêm được
lý do) là xong, **không cần đăng nhập**. Phản hồi được ghi vào đúng lời mời đó, nên quản lý thấy trạng thái đổi và nhận
thông báo y như khi CTV phản hồi trong ứng dụng.

- Sau khi gửi, ứng dụng báo số thư đã gửi và số CTV chưa có email. Trong chi tiết giải, mỗi lời mời ghi
  "đã gửi email", "chưa có email để gửi thư mời" hoặc "chưa gửi được email".
- CTV chưa có email thì không nhận được thư. Thêm email cho CTV rồi thu hồi lời mời và mời lại để thư được gửi.
- Mời lại một CTV đã từ chối thì thư được gửi lại (liên kết giữ nguyên).
- Liên kết hết tác dụng khi: đã phản hồi, quá hạn phản hồi, giải bị hủy, CTV bị ngưng hoạt động hoặc lời mời bị thu hồi.
  Muốn đổi phản hồi, CTV liên hệ quản lý.
- Giờ trong thư và trên trang phản hồi tính theo giờ Việt Nam.

**Hiện trạng:** toàn bộ luồng đã chạy trên backend cục bộ (mục 5), ở đó thư **không được gửi ra ngoài** mà nằm trong
hộp thư thử <http://127.0.0.1:54321/outbox>. Để gửi thư thật cần thêm ba thứ **chưa làm**:

1. Supabase thật đã chạy `0009_invitation_emails.sql`, và bản web đặt trên hosting HTTPS (liên kết trong thư trỏ về
   `https://<tên miền>/respond.html`).
2. Một dịch vụ gửi thư (hoặc hộp thư SMTP của công ty) và khóa của dịch vụ đó.
3. Một Supabase Edge Function tên `send-invitation-emails` làm đúng việc mà `dev/local-backend/server.py` đang làm thay:
   nhận `{"invitation_ids": [...]}` kèm phiên của quản lý, gọi `prepare_invitation_emails(ids, link_base)` để lấy thư đã
   soạn sẵn (`to`, `subject`, `html`, `text`), gửi qua dịch vụ thư, gọi `mark_invitation_email(invitation, 'sent' | 'failed')`,
   rồi trả về `{"sent": n, "no_email": n, "failed": n}`. Khóa của dịch vụ thư đặt trong secret của Edge Function,
   không đưa vào ứng dụng hay kho mã.

Khi chưa có Edge Function, lời mời trong ứng dụng vẫn gửi bình thường; ứng dụng chỉ báo thêm là chưa gửi được email.

### Hồ sơ chi tiết của CTV

Tab **Quản lý CTV** gồm bộ đếm và danh sách CTV có cột **STT**. Ô đếm **CTV** là tổng số người trong danh sách (kể cả
người đang ngưng hoạt động), nên bằng STT của dòng cuối khi không tìm kiếm / lọc; ô **Trạng thái theo giải** trên thanh công cụ của danh sách chọn giải
dùng để tính cột *Lịch giải* / *Trạng thái* và để mời hoặc thu hồi lời mời (chi tiết giải xem ở tab **Lịch giải**).

Trong **Quản lý CTV**, bấm vào một dòng (hoặc dấu ba chấm → **Xem hồ sơ**) để xem toàn bộ thông tin của CTV đó:
liên hệ, số CCCD, mã số thuế, địa chỉ, tài khoản ngân hàng và ảnh CCCD hai mặt (bấm vào ảnh để xem lớn).

- Đây là dữ liệu cá nhân nhạy cảm nên nằm ở bảng riêng `ctv_details` và bucket **không công khai** `ctv-documents`
  (tạo bởi `0004_ctv_details.sql`). Chỉ quản lý đang hoạt động và chính CTV đó đọc được; chỉ quản lý ghi được.
  Ảnh chỉ xem được qua đường link tạm (signed URL, hết hạn sau 10 phút) do app xin bằng phiên đang đăng nhập.
- App chỉ tải hồ sơ chi tiết khi quản lý mở xem, không tải sẵn cùng danh sách.
- **Sửa thông tin** (nút ở cuối hộp thoại hồ sơ): mọi ô chữ thành ô nhập, gồm họ tên, số điện thoại, email, vai trò,
  tên tiếng Anh, số CCCD, mã số thuế, ngày / nơi cấp, địa chỉ, địa chỉ nhận thư, link Gigi và tài khoản ngân hàng.
  Bấm **Lưu thay đổi** để ghi (để trống một ô = xóa giá trị đó); CTV chưa có hồ sơ chi tiết thì hồ sơ được tạo lúc lưu.
  Ảnh CCCD chưa thay được trong app: nhập ảnh bằng công cụ dưới đây.
- Chạy lại công cụ nhập Excel sẽ ghi đè hồ sơ chi tiết của những người có trong file bằng dữ liệu trong file,
  kể cả những chỗ đã sửa tay trong app.

**Nhập từ Excel** (`tools/import_ctv_excel.py`, cần Python 3.10+ và `pip install pillow`). File Excel có mỗi sheet là
một người, với các nhãn *Loại, Họ và tên, Tên Tiếng Anh, Số CCCD, Link Gigi, Mã số thuế, Địa chỉ, Tên tài khoản,
Số tài khoản, Tên ngân hàng, Chi nhánh, Địa chỉ nhận thư* và hai ảnh CCCD (ảnh bên trái là mặt trước).

```powershell
python tools\import_ctv_excel.py --dry-run "Thông tin CTV.xlsx"     # chỉ đọc file và in báo cáo
python tools\import_ctv_excel.py --local "Thông tin CTV.xlsx"       # nhập vào backend thử nghiệm cục bộ

# Supabase thật: khóa service_role chỉ đặt trong biến môi trường của phiên PowerShell này
$env:SUPABASE_URL = "https://xxxxxxxx.supabase.co"; $env:SUPABASE_SERVICE_ROLE_KEY = "<khóa service_role>"
python tools\import_ctv_excel.py "Thông tin CTV.xlsx"
```

- Mỗi người thành một tài khoản CTV. Chạy lại nhiều lần được: người đã có thì chỉ cập nhật hồ sơ, không đổi mật khẩu
  và không đổi trạng thái hoạt động.
- Người có email trong file dùng email đó để đăng nhập; mật khẩu tạm được ghi ra một file CSV (in đường dẫn khi chạy xong).
  Hãy gửi cho từng người rồi **xóa file đó**.
- Người chưa có email được tạo với tên đăng nhập giữ chỗ `...@chua-co-email.invalid`: có hồ sơ, mời vào giải được,
  nhưng **chưa đăng nhập được**. App hiện "Chưa có email". Muốn họ đăng nhập thì đổi email trong Supabase Dashboard →
  **Authentication → Users** và cập nhật cột `email` của bảng `profiles` cho khớp.
- Sheet đang **ẩn** trong file được nhập ở trạng thái *ngưng hoạt động*.
- Số tài khoản / mã số thuế mà Excel lưu dạng số sẽ mất số 0 ở đầu ngay trong file; công cụ liệt kê các trường hợp
  cần đối chiếu lại.
- File Excel và file mật khẩu tạm chứa dữ liệu cá nhân: không đưa lên Git hay nơi công khai (`.gitignore` đã chặn `*.xlsx`).

### Thiết bị Studio

Nhóm **Thiết bị Studio** trên thanh bên trái (chỉ quản lý thấy, cần `0011_studio_equipment.sql`) gồm bốn mục:

- **Danh mục tài sản**: mỗi thiết bị có serial một dòng (số lượng 1); thiết bị không serial (dây cáp, chân máy...) nhập
  một dòng theo nhóm với số lượng lớn hơn 1. Mã tài sản là duy nhất và luôn được viết hoa. Cột *Đang đi* và trạng thái
  *Trong kho / Đang mang đi / Đang sửa* **không nhập tay**: chúng do phiếu xuất – nhập tự cập nhật. *Đã giữ cho sự kiện*
  hiện khi thiết bị đang trong kho và được giữ cho một sự kiện chưa kết thúc; *Thất lạc* do quản lý đánh dấu trong form.
- **Sự kiện thiết bị**: mỗi sự kiện một mã (để trống khi tạo thì tự sinh `EVT-<năm>-<số>`). Nút **Thiết bị** trên mỗi dòng
  mở danh sách thiết bị giữ trước cho sự kiện; máy chủ từ chối nếu thiết bị đã được giữ hết cho sự kiện khác **trùng ngày**
  (không tính sự kiện *Đã trả đủ* / *Đã hủy*). Danh sách này tách khỏi tab **Lịch giải** (lịch mời CTV).
- **Phiếu xuất – nhập**: nhật ký bàn giao, mỗi lần *Xuất / Trả / Chuyển kho / Đưa sửa* là một dòng mới, mã phiếu tự sinh
  `PX-<năm>-<số>`. Phiếu đã lập **không sửa, không xóa được**; chỉ tích được *Xác nhận bàn giao* (một lần). Ghi nhầm thì
  lập phiếu mới để điều chỉnh. Phiếu *Xuất / Đưa sửa* bị từ chối khi không còn đủ trong kho; phiếu *Trả* đưa thiết bị về
  kho và ghi tình trạng lúc nhận lại vào danh mục (số lượng của phiếu trả là số đã kiểm nhận, *thiếu / hỏng* là phần
  trong số đó; nếu mất hẳn thì quản lý tự giảm số lượng hoặc đánh dấu thất lạc trong danh mục); phiếu *Chuyển kho* đổi
  vị trí lưu.
- **Kiểm kê – bảo trì**: mỗi lần kiểm kê / sửa chữa một dòng (sửa, xóa được). Lần kiểm kê mới nhất của một thiết bị cập
  nhật *Tình trạng* của nó trong danh mục; ngày kiểm tra tiếp theo đã tới hạn được tô vàng.

Thiết bị hoặc sự kiện đã có phiếu thì không xóa được (để giữ lịch sử): đổi tình trạng thiết bị sang *Thanh lý*, hoặc trạng
thái sự kiện sang *Đã hủy* / *Đã trả đủ*. Người giao, người nhận, người phụ trách... là ô chữ tự do, chưa nối với danh sách
CTV. Chưa có: nhập danh mục từ Excel, in phiếu / mã QR, lập một phiếu cho nhiều thiết bị cùng lúc.

### Tài khoản và dữ liệu mẫu (DEMO)

Chỉ dùng cho môi trường thử. Trong **Authentication → Users → Add user** (bật *Auto Confirm User*), tạo lần lượt:

- `manager@sstudio.demo`
- `ctv01@sstudio.demo`, `ctv02@sstudio.demo`, ... (tối thiểu đến `ctv03`, đầy đủ là đến `ctv24`)

Mật khẩu do bạn tự đặt lúc tạo. Sau đó chạy `supabase/seed_demo.sql` trong SQL Editor. File này đặt vai trò và hồ sơ
cho các tài khoản trên, tạo 5 giải mẫu và lời mời cho giải "Chung kết Liên Quân Mobile" (16 đồng ý, 4 từ chối,
4 chờ phản hồi khi có đủ 24 CTV). Chạy lại nhiều lần không tạo trùng.

Lưu ý: giải mẫu diễn ra ngày 12.12.2026. Sau ngày đó các giải mẫu chuyển thành "đã diễn ra"; hãy sửa ngày trong
`seed_demo.sql` nếu cần demo về sau.

## 4. Build và phát hành bản web

Một lệnh, chạy ở thư mục project:

```powershell
.\build-web.ps1            # dùng config\app-config.json (Supabase thật)
.\build-web.ps1 -Local     # bản thử, dùng backend cục bộ ở mục 5
```

Nếu PowerShell chặn chạy script: `powershell -ExecutionPolicy Bypass -File .\build-web.ps1`.
Qt hoặc Emscripten cài ở chỗ khác thì thêm `-Qt <thư mục>`, `-QtTools <thư mục>`, `-Emsdk <thư mục>`.

Kết quả nằm trong `dist\web`, gồm 6 file: `index.html`, `SStudioCTV.js`, `SStudioCTV.wasm` (khoảng 22 MB, còn khoảng
8 MB khi máy chủ nén gzip), `qtloader.js`, và trang phản hồi lời mời `respond.html` cùng `respond-config.js`
(địa chỉ máy chủ + anon key cho trang đó, lấy từ cùng file cấu hình).
**Phát hành = chép cả thư mục `dist\web` lên một hosting web tĩnh.**

- Trang phải được phục vụ qua **HTTPS**: người dùng nhập mật khẩu ngay trên trang này.
- Hosting cần trả file `.wasm` với kiểu `application/wasm` và nên bật nén. Kiểm tra giới hạn dung lượng mỗi file của
  dịch vụ hosting, vì file `.wasm` nặng khoảng 22 MB.
- Cập nhật phiên bản: build lại rồi chép đè. Người dùng tải lại trang (F5) để nhận bản mới. Mỗi lần build,
  `index.html` gọi các file ứng dụng kèm mã bản build (`SStudioCTV.wasm?v=<thời điểm build>`) nên trình duyệt không dùng
  lại bản cũ đã lưu; hosting chỉ cần không cho lưu `index.html` lâu (đặt `Cache-Control: no-cache` cho file này nếu được).
- Phiên đăng nhập được lưu trong `localStorage` của trình duyệt; **Đăng xuất** sẽ xóa.
- Cùng một địa chỉ cho mọi người: quản lý mở trên máy tính, CTV mở trên điện thoại (màn hình dọc sẽ ra giao diện điện thoại).

Hạn chế đã biết của Qt trên trình duyệt:

- Giao diện vẽ trên canvas nên trình quản lý mật khẩu / tự điền của trình duyệt không hoạt động.
- Gõ tiếng Việt có dấu đã chạy đúng khi thử tự động trên Chrome máy tính. Bộ gõ thật (Unikey, Telex của Windows) và
  bàn phím ảo trên điện thoại **chưa được thử trên thiết bị thật**: hãy thử trước khi cho CTV dùng chính thức.

## 5. Chạy thử trên máy (backend cục bộ, không cần Supabase)

Dùng để chạy thử và kiểm thử. Đây là PostgreSQL thật chạy đúng file migration, kèm một lớp Python giả lập
phần API Supabase mà app dùng (Auth, REST, Realtime, Storage). RLS và trigger do PostgreSQL thực thi thật;
ảnh tải lên được lưu trong `dev\local-backend\.data\storage`.
Cùng backend này chạy được trên máy chủ riêng bằng Docker; cách làm và các giới hạn của nó nằm trong [DEPLOY.md](DEPLOY.md).

```powershell
cd dev\local-backend
python -m venv .venv
.\.venv\Scripts\pip install -r requirements.txt
.\.venv\Scripts\python server.py --reset --seed-demo      # http://127.0.0.1:54321
```

`--reset` **xóa toàn bộ dữ liệu** của backend cục bộ rồi tạo lại. Những lần sau chạy `server.py` không kèm tham số
để giữ dữ liệu; file migration mới trong `supabase/migrations` được tự áp dụng khi khởi động.

Sau đó build bản thử (`.\build-web.ps1 -Local` ở thư mục project) và mở <http://127.0.0.1:54321/app/index.html>.
Backend cục bộ tự phục vụ thư mục `dist\web` tại địa chỉ đó. Build lại thì chỉ cần tải lại trang.

Thư mời gửi cho CTV không rời khỏi máy: backend cục bộ lưu chúng vào `dev\local-backend\.data\outbox` và cho xem tại
<http://127.0.0.1:54321/outbox> (chỉ mở được trên chính máy đang chạy backend). Bấm nút trong thư ở đó để thử trang phản hồi.

Tài khoản DEMO của backend cục bộ (mật khẩu chung `sstudio-demo`, chỉ tồn tại trên máy bạn):

| Vai trò | Email |
|---|---|
| Quản lý | `manager@sstudio.demo` |
| CTV | `ctv01@sstudio.demo` ... `ctv24@sstudio.demo` |

Kiểm thử quyền và luật nghiệp vụ (223 phép thử qua đúng các lời gọi API của app, gồm đăng ký, phân quyền, đổi mật khẩu,
ảnh bìa, hồ sơ chi tiết và ảnh giấy tờ của CTV, xóa giải, xóa CTV, đổi email / mật khẩu tạm của CTV,
xóa tài khoản đăng nhập mà giữ thông tin CTV, thư mời và phản hồi bằng liên kết trong thư, ảnh đại diện, thiết bị Studio):

```powershell
.\.venv\Scripts\python test_rules.py
```

Bộ kiểm thử tạo thêm vài tài khoản và giải tên "ZZ Test", cùng thiết bị mã `ZZ-...` và sự kiện thiết bị tên "ZZ Test"
(phiếu của chúng không xóa được qua app), trong backend cục bộ. `--reset` dọn được nhưng cũng xóa cả
hồ sơ CTV đã nhập từ Excel (nhập lại bằng `tools\import_ctv_excel.py --local`).

## 6. Bảo mật và phân quyền

- Mã nguồn không chứa mật khẩu, `service_role` key hay secret. App chỉ dùng **anon key** (khóa công khai của Supabase);
  quyền truy cập do Row Level Security quyết định theo tài khoản đăng nhập. Không bao giờ đưa `service_role` key vào app.
- Mật khẩu duy nhất có trong kho mã là `sstudio-demo` của backend thử nghiệm cục bộ (`dev/local-backend/server.py`);
  nó chỉ áp dụng cho các tài khoản demo tạo trên máy bạn, không liên quan tới Supabase.
- `config/app-config.json` nằm trong `.gitignore`.
- CTV chỉ đọc được hồ sơ, lời mời, thông báo của chính mình và các giải mình được mời.
- CTV chỉ sửa được đúng một thứ: phản hồi (`pending` → `accepted`/`declined` kèm lý do) của lời mời gửi cho mình,
  khi còn trong hạn phản hồi, giải chưa hủy và tài khoản còn hoạt động. Trigger `guard_invitation` chặn mọi thay đổi khác.
- Chỉ quản lý được tạo/sửa/hủy/xóa giải, gửi/thu hồi lời mời, sửa hồ sơ, kích hoạt/ngưng, đổi vai trò tài khoản khác và xóa CTV.
  Xóa CTV đi qua hàm `delete_ctv` (tự kiểm tra người gọi là quản lý đang hoạt động, chỉ xóa được tài khoản vai trò CTV).
  Xóa tài khoản đăng nhập đi qua hàm `remove_ctv_login` (cùng cách kiểm tra): phiên đăng nhập bị thu hồi, nhưng token truy cập
  đã cấp còn hiệu lực tới khi hết hạn (Supabase mặc định tối đa 1 giờ).
- Vai trò và trạng thái kích hoạt không bao giờ lấy từ dữ liệu người đăng ký gửi lên: tài khoản mới luôn là CTV chưa kích hoạt.
  Trigger `guard_profile` chặn việc tự đổi vai trò / tự ngưng tài khoản của chính mình.
- Một quản lý có thể thu quyền của quản lý khác. Chỉ cấp quyền quản lý cho người bạn tin tưởng.
- Tự đổi mật khẩu yêu cầu mật khẩu hiện tại. Quản lý đổi được email đăng nhập của tài khoản **CTV** qua hàm `set_ctv_login`
  (tự kiểm tra người gọi là quản lý đang hoạt động; không đổi được tài khoản quản lý). Hàm này cũng nhận mật khẩu mới;
  app không dùng phần đó, nhưng một quản lý gọi thẳng API vẫn đặt được mật khẩu rồi đăng nhập thay một CTV:
  chỉ cấp quyền quản lý cho người tin tưởng.
- Email liên hệ (`profiles.contact_email`) chỉ quản lý sửa được và không có giá trị đăng nhập.
- Thư mời: mỗi lời mời có một mã bí mật ngẫu nhiên nằm trong liên kết của thư. **Ai có liên kết thì phản hồi được
  đúng lời mời đó** (không đọc hay sửa được gì khác) mà không cần đăng nhập, nên thư ghi rõ không chuyển tiếp.
  Qua mã, trang phản hồi chỉ đọc được tên CTV, tên giải, thời gian, địa điểm, vị trí, hạn và trạng thái của lời mời.
  Mở liên kết chưa ghi gì; phản hồi chỉ được ghi khi bấm nút xác nhận, và chỉ một lần, theo cùng luật với phản hồi
  trong ứng dụng (hàm `respond_by_token`). Bảng `invitation_emails` chứa mã chỉ quản lý đọc được, không ai ghi trực tiếp;
  chỉ quản lý gọi được hàm soạn thư. Quản lý vì thế xem được mã và có thể phản hồi thay CTV (quản lý vốn sửa được lời mời).
- Ảnh bìa giải: chỉ quản lý đang hoạt động tải lên được (policy trên `storage.objects`), kho chỉ nhận JPEG tối đa 2 MB,
  file đã tải lên không ghi đè được. Ảnh là công khai với ai có đường link, nên không dùng kho này cho tài liệu riêng tư.
- Ảnh đại diện của CTV: chỉ quản lý đang hoạt động tải lên và xóa được, kho chỉ nhận JPEG tối đa 1 MB. Ảnh là **công khai
  với ai có đường link** (tên file ngẫu nhiên, không đoán được); app tạo lại ảnh thành JPEG mới nên không mang theo
  EXIF (vị trí chụp...) của ảnh gốc. Không dùng ảnh giấy tờ làm ảnh đại diện.
- Thiết bị Studio (5 bảng của `0011_studio_equipment.sql`): chỉ quản lý đang hoạt động đọc và ghi được; CTV và người
  chưa đăng nhập không đọc được gì. Phiếu xuất – nhập chỉ thêm được: quyền sửa chỉ mở đúng cột *xác nhận bàn giao*,
  không có quyền xóa. Số đang mang đi và trạng thái kho của thiết bị do trigger tính từ phiếu, client không ghi thẳng được.
- Hồ sơ chi tiết của CTV (CCCD, thuế, ngân hàng) và ảnh giấy tờ: chỉ quản lý đang hoạt động và chính CTV đó đọc được,
  chỉ quản lý ghi được. Ảnh nằm trong bucket riêng tư, chỉ xem qua đường link tạm có chữ ký và thời hạn.
  Mọi quản lý đang hoạt động đều xem được dữ liệu này, nên chỉ cấp quyền quản lý cho người được phép xem.
- Công cụ `tools/import_ctv_excel.py` cần `service_role` key (bỏ qua RLS). Chỉ truyền khóa qua biến môi trường trên máy
  quản trị, không ghi vào file nào của dự án.
- Phiên đăng nhập: refresh token được lưu trong `localStorage` của trình duyệt để tự đăng nhập lại; **Đăng xuất** sẽ xóa.
  Trên máy dùng chung, hãy đăng xuất khi dùng xong.

## 7. Dữ liệu demo và dữ liệu production

- Dữ liệu demo chỉ đến từ `supabase/seed_demo.sql` và các tài khoản `@sstudio.demo`. App không có dữ liệu giả cài sẵn:
  khi cơ sở dữ liệu trống, các màn hình hiển thị trạng thái "chưa có dữ liệu".
- Production: chỉ chạy các file trong `supabase/migrations` (`0001_init.sql` ... `0011_studio_equipment.sql`), tạo tài khoản quản lý thật (mục 3), **không** chạy `seed_demo.sql`.
- Ảnh bìa mặc định của giải (`assets/images/default-cover.png`) được cắt từ ảnh thiết kế tham chiếu. Nên thay bằng ảnh
  của bạn, hoặc chọn ảnh riêng cho từng giải trong form giải (xem "Ảnh bìa giải" ở mục 3).

## 8. Giấy phép thành phần bên thứ ba

- **Qt for WebAssembly**: theo tài liệu của Qt (<https://doc.qt.io/qt-6/wasm.html>, mục License), bản này có giấy phép
  thương mại của The Qt Company và GNU GPL phiên bản 3; trang đó không nhắc tới LGPL. Bản web liên kết tĩnh với Qt.
  Trước khi đưa trang web ra cho người ngoài dùng, hãy xác định bạn phát hành theo GPLv3 (kèm nghĩa vụ công bố mã nguồn)
  hay mua giấy phép thương mại; nên hỏi người phụ trách pháp lý.
- Phông chữ Lexend (SIL Open Font License), xem `assets/fonts/OFL.txt`.
- Icon Lucide (ISC License).
- Hình bàn tay vẫy `assets/images/wave.png` lấy từ Noto Emoji (Apache License 2.0).

## Phụ lục: bản máy tính và bản Android (không phát hành)

Cùng mã nguồn vẫn build được thành chương trình Windows. Bản này **chỉ dùng để kiểm thử tự động giao diện** trong lúc
phát triển (chạy kịch bản, chụp màn hình), không phải kênh phát hành:

```powershell
$env:Path = "C:\Qt\Tools\CMake_64\bin;C:\Qt\Tools\Ninja;C:\Qt\Tools\mingw1310_64\bin;$env:Path"
cmake -S . -B build\windows -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH=C:\Qt\6.8.3\mingw_64
cmake --build build\windows

$env:Path = "C:\Qt\6.8.3\mingw_64\bin;$env:Path"
$env:SSTUDIO_CONFIG = "<thư mục project>\dev\local-backend\.data\app-config.json"
.\build\windows\SStudioCTV.exe
```

Bản máy tính tìm cấu hình theo thứ tự: biến môi trường `SSTUDIO_CONFIG` → `app-config.json` cạnh file `.exe` →
cấu hình nhúng lúc build.

Bản Android (APK cho CTV) chưa từng được build xong và không còn nằm trong kế hoạch: CTV dùng bản web trên điện thoại.
Phần mã riêng cho Android (`android/`, khối `if(ANDROID)` trong `CMakeLists.txt`) vẫn còn trong kho mã nhưng không được bảo trì.
