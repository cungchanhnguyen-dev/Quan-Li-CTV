"""Xuất toàn bộ dữ liệu của backend trên máy này ra một file .zip để đưa lên máy chủ (xem DEPLOY.md).

    .venv\\Scripts\\python export_data.py        # ghi vào backup\\sstudio-data-<ngày giờ>.zip ở thư mục project

File zip gồm db.sql (toàn bộ cơ sở dữ liệu, kể cả tài khoản đăng nhập) và storage/ (ảnh đã tải lên).
Chạy được cả khi server thử đang mở; lệnh này chỉ đọc, không đổi gì trong dữ liệu.

File zip chứa dữ liệu cá nhân của CTV: chép thẳng lên máy chủ (scp hoặc trình quản lý file của panel),
KHÔNG đưa lên git và xóa bản trên máy khi không còn cần.
"""
import pathlib
import subprocess
import sys
import tempfile
import time
import zipfile

import pixeltable_pgserver as pgserver

HERE = pathlib.Path(__file__).resolve().parent
DATA = HERE / ".data"


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    if not (DATA / "pgdata").exists():
        sys.exit("Chưa có dữ liệu cục bộ (dev/local-backend/.data/pgdata).")
    out_dir = HERE.parent.parent / "backup"
    out_dir.mkdir(exist_ok=True)
    target = out_dir / f"sstudio-data-{time.strftime('%Y%m%d-%H%M%S')}.zip"

    server = pgserver.get_server(DATA / "pgdata")
    pg_dump = pathlib.Path(pgserver.__file__).parent / "pginstall" / "bin" / "pg_dump"
    with tempfile.TemporaryDirectory() as tmp:
        dump = pathlib.Path(tmp) / "db.sql"
        # --clean --if-exists: file tự dọn chỗ trước khi tạo lại, nên nạp được vào cơ sở dữ liệu trống trên máy chủ.
        subprocess.run([str(pg_dump), "--clean", "--if-exists", "--encoding", "UTF8", "-f", str(dump), server.get_uri()],
                       check=True)
        files = [p for p in sorted((DATA / "storage").rglob("*")) if p.is_file()] if (DATA / "storage").exists() else []
        with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as archive:
            archive.write(dump, "db.sql")
            for path in files:
                archive.write(path, "storage/" + path.relative_to(DATA / "storage").as_posix())

    print(f"Đã ghi: {target}  ({target.stat().st_size / 1024 / 1024:.1f} MB, {len(files)} ảnh)")
    print("Chép file này lên máy chủ rồi chạy:  sh deploy/restore.sh <file .zip>")
    print("File chứa dữ liệu cá nhân của CTV - không đưa lên git.")


if __name__ == "__main__":
    main()
