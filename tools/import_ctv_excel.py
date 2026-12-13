"""Nhập hồ sơ CTV từ file Excel "Thông tin đối tác" (mỗi sheet là một người) vào backend của Studio.

Mỗi người trong file thành một tài khoản CTV + một dòng hồ sơ chi tiết (bảng ctv_details) + hai ảnh CCCD
trong bucket riêng tư ctv-documents. Chạy lại nhiều lần được: người đã có thì chỉ cập nhật hồ sơ.

  # Backend thử nghiệm cục bộ (dev/local-backend đang chạy):
  python tools/import_ctv_excel.py --local "Thông tin CTV.xlsx"

  # Supabase thật: khóa service_role chỉ truyền qua biến môi trường, không ghi vào file nào của dự án.
  $env:SUPABASE_URL = "https://<project>.supabase.co"; $env:SUPABASE_SERVICE_ROLE_KEY = "<khóa>"
  python tools/import_ctv_excel.py "Thông tin CTV.xlsx"

  --dry-run            chỉ đọc file và in báo cáo, không ghi gì
  --passwords-out F    nơi ghi mật khẩu tạm của các tài khoản mới có email thật (mặc định: cạnh file Excel)

Cần Python 3.10+ và Pillow (pip install pillow). File Excel chứa dữ liệu cá nhân: đừng đưa lên nơi công khai.
"""
import argparse
import csv
import io
import json
import os
import pathlib
import re
import secrets
import sys
import unicodedata
import urllib.error
import urllib.request
import xml.etree.ElementTree as ET
import zipfile
from decimal import Decimal, InvalidOperation

ROOT = pathlib.Path(__file__).resolve().parent.parent
NS = {"m": "http://schemas.openxmlformats.org/spreadsheetml/2006/main",
      "r": "http://schemas.openxmlformats.org/officeDocument/2006/relationships",
      "xdr": "http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing",
      "a": "http://schemas.openxmlformats.org/drawingml/2006/main"}
REL = "{http://schemas.openxmlformats.org/package/2006/relationships}Relationship"
EMAIL = re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}")
# Tên đăng nhập giữ chỗ cho người chưa có email trong hồ sơ. Tên miền .invalid không bao giờ nhận được thư.
PLACEHOLDER_DOMAIN = "chua-co-email.invalid"
BUCKET = "ctv-documents"
# Nhãn trong file (cột A hoặc C, giá trị ở ô bên phải) -> tên trường.
LABELS = {
    "loại": "partner_type", "họ và tên": "full_name", "tên tiếng anh": "english_name", "số cccd": "id_raw",
    "link gigi": "vendor_link", "mã số thuế": "tax_code", "địa chỉ": "address", "tên tài khoản": "bank_account_name",
    "số tài khoản": "bank_account_number", "tên ngân hàng": "bank_name", "chi nhánh": "bank_branch",
    "địa chỉ nhận thư": "mailing_address",
}


# ----------------------------------------------------------------------------
# Đọc file xlsx bằng thư viện chuẩn (xlsx là file zip chứa XML)
# ----------------------------------------------------------------------------
def col_index(ref):
    n = 0
    for ch in re.match(r"[A-Z]+", ref).group(0):
        n = n * 26 + ord(ch) - 64
    return n


def relationships(z, path):
    folder, name = path.rsplit("/", 1)
    rel_path = f"{folder}/_rels/{name}.rels"
    out = {}
    if rel_path not in z.namelist():
        return out
    for rel in ET.fromstring(z.read(rel_path)).iter(REL):
        target = rel.get("Target")
        if not target.startswith("/"):
            stack = []
            for part in (folder + "/" + target).split("/"):
                if part == "..":
                    stack.pop()
                elif part != ".":
                    stack.append(part)
            target = "/".join(stack)
        out[rel.get("Id")] = target.lstrip("/")
    return out


def number_text(raw):
    """Excel lưu số dạng 8.353829597E9: đổi lại thành dãy chữ số nguyên vẹn."""
    try:
        value = Decimal(raw)
    except InvalidOperation:
        return raw
    return str(int(value)) if value == value.to_integral_value() else format(value, "f")


def read_workbook(path):
    """Trả về danh sách sheet: {name, hidden, cells {(dòng, cột): (chuỗi, là_số)}, images [(dòng, cột, tên file trong zip)]}."""
    z = zipfile.ZipFile(path)
    shared = []
    if "xl/sharedStrings.xml" in z.namelist():
        for si in ET.fromstring(z.read("xl/sharedStrings.xml")).findall("m:si", NS):
            shared.append("".join(t.text or "" for t in si.iter("{%s}t" % NS["m"])))
    workbook_rels = relationships(z, "xl/workbook.xml")
    sheets = []
    for entry in ET.fromstring(z.read("xl/workbook.xml")).find("m:sheets", NS):
        sheet_path = workbook_rels[entry.get("{%s}id" % NS["r"])]
        cells = {}
        for c in ET.fromstring(z.read(sheet_path)).iter("{%s}c" % NS["m"]):
            kind, v = c.get("t"), c.find("m:v", NS)
            if kind == "s" and v is not None:
                value, numeric = shared[int(v.text)], False
            elif kind == "inlineStr":
                value, numeric = "".join(t.text or "" for t in c.iter("{%s}t" % NS["m"])), False
            elif v is not None and kind in (None, "n"):
                value, numeric = number_text(v.text), True
            else:
                value, numeric = (v.text if v is not None else ""), False
            value = value.strip()
            if value:
                ref = c.get("r")
                cells[(int(re.search(r"\d+", ref).group(0)), col_index(ref))] = (value, numeric)
        images = []
        for target in relationships(z, sheet_path).values():
            if "/drawings/drawing" not in target:
                continue
            drawing_rels = relationships(z, target)
            for anchor in ET.fromstring(z.read(target)):
                start, blip = anchor.find("xdr:from", NS), anchor.find(".//a:blip", NS)
                if start is None or blip is None:
                    continue
                media = drawing_rels.get(blip.get("{%s}embed" % NS["r"]))
                if media in z.namelist():
                    images.append((int(start.find("xdr:row", NS).text) + 1, int(start.find("xdr:col", NS).text) + 1, media))
        sheets.append({"name": entry.get("name").strip(), "hidden": entry.get("state", "visible") != "visible",
                       "cells": cells, "images": images})
    return z, sheets


# ----------------------------------------------------------------------------
# Từ sheet -> hồ sơ
# ----------------------------------------------------------------------------
def ascii_slug(text):
    text = unicodedata.normalize("NFD", text.replace("đ", "d").replace("Đ", "D"))
    text = "".join(ch for ch in text if not unicodedata.combining(ch)).lower()
    return re.sub(r"[^a-z0-9]+", ".", text).strip(".")


def parse_sheet(sheet):
    cells = sheet["cells"]
    record = {"sheet": sheet["name"], "hidden": sheet["hidden"], "numeric_fields": []}
    for (row, col), (label, _) in cells.items():
        field = LABELS.get(label.lower().rstrip(":").strip())
        if field is None or col not in (1, 3):
            continue
        value, numeric = cells.get((row, col + 1), ("", False))
        if value.upper() in ("N/A", "NA", "-"):
            value = ""
        record[field] = value
        if numeric and value:
            record["numeric_fields"].append(field)
    record["full_name"] = record.get("full_name") or sheet["name"]
    if record.get("partner_type", "").lower() == "công tác viên":  # lỗi gõ trong file
        record["partner_type"] = "Cộng tác viên"
    # Ô "Số CCCD" đôi khi ghi kèm ngày cấp và nơi cấp.
    match = re.match(r"\s*(\d{9,12})\s*[-,]?\s*(.*)", record.pop("id_raw", ""), re.S)
    record["id_number"] = match.group(1) if match else ""
    record["id_issue_info"] = re.sub(r"\s+", " ", match.group(2)).strip(" -,") if match else ""
    emails = [m.group(0).lower() for value, _ in cells.values() for m in EMAIL.finditer(value)]
    record["email"] = emails[0] if emails else ""
    # Ảnh: nhãn "CCCD mặt trước" ở cột A, "CCCD mặt sau" ở cột C => ảnh nằm bên trái là mặt trước.
    ordered = sorted(sheet["images"], key=lambda image: (image[1], image[0]))
    record["front"] = ordered[0][2] if ordered else None
    back = [image for image in ordered[1:] if image[1] > ordered[0][1]] if ordered else []
    record["back"] = back[0][2] if back else (ordered[1][2] if len(ordered) > 1 else None)
    record["image_count"] = len(ordered)
    return record


def collect(sheets):
    """Gộp các sheet trùng người (cùng số CCCD, hoặc cùng tên nếu thiếu CCCD); ưu tiên sheet đang hiện."""
    people, duplicates = {}, []
    for record in sorted((parse_sheet(s) for s in sheets), key=lambda r: r["hidden"]):
        key = record["id_number"] or record["full_name"].lower()
        if key in people:
            duplicates.append(record["sheet"])
            continue
        people[key] = record
    used = set()
    for record in people.values():
        if record["email"] and record["email"] in used:
            record["email_note"] = f"email {record['email']} đã dùng cho người khác trong file"
            record["email"] = ""
        if record["email"]:
            record["login"] = record["email"]
        else:
            base, n = ascii_slug(record["full_name"]) or "ctv", 1
            record["login"] = f"{base}@{PLACEHOLDER_DOMAIN}"
            while record["login"] in used:
                n += 1
                record["login"] = f"{base}.{n}@{PLACEHOLDER_DOMAIN}"
        used.add(record["login"])
    return list(people.values()), duplicates


def to_jpeg(data):
    from PIL import Image, ImageOps  # import muộn để --dry-run chạy được khi chưa cài Pillow

    image = ImageOps.exif_transpose(Image.open(io.BytesIO(data)))
    if image.mode in ("RGBA", "LA", "P"):
        image = image.convert("RGBA")
        background = Image.new("RGB", image.size, (255, 255, 255))
        background.paste(image, mask=image.split()[-1])
        image = background
    image = image.convert("RGB")
    image.thumbnail((1800, 1800))
    out = io.BytesIO()
    image.save(out, "JPEG", quality=85)
    return out.getvalue()


# ----------------------------------------------------------------------------
# Gọi API Supabase (Auth admin, PostgREST, Storage) bằng khóa service_role
# ----------------------------------------------------------------------------
class Api:
    def __init__(self, url, key):
        self.url, self.key = url.rstrip("/"), key

    def call(self, method, path, body=None, headers=None, raw=None):
        request = urllib.request.Request(self.url + path, method=method,
                                         data=raw if raw is not None else (json.dumps(body).encode() if body is not None else None))
        request.add_header("apikey", self.key)
        request.add_header("Authorization", f"Bearer {self.key}")
        if raw is None and body is not None:
            request.add_header("Content-Type", "application/json")
        for name, value in (headers or {}).items():
            request.add_header(name, value)
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                text = response.read().decode("utf-8")
                return response.status, json.loads(text) if text else None
        except urllib.error.HTTPError as error:
            text = error.read().decode("utf-8", "replace")
            try:
                return error.code, json.loads(text)
            except ValueError:
                return error.code, {"message": text}


def import_person(api, archive, record):
    """Trả về (trạng thái, mật khẩu tạm hoặc None). Ném RuntimeError kèm lý do nếu một bước thất bại."""
    password = secrets.token_urlsafe(9)
    status, data = api.call("POST", "/auth/v1/admin/users", {
        "email": record["login"], "password": password, "email_confirm": True,
        "user_metadata": {"full_name": record["full_name"]}})
    created = status in (200, 201)
    if created:
        profile_id = data["id"]
    else:
        status, rows = api.call("GET", "/rest/v1/profiles?select=id&email=eq." + urllib.request.quote(record["login"]))
        if status != 200 or not rows:
            raise RuntimeError(f"không tạo được tài khoản: {data}")
        profile_id = rows[0]["id"]

    profile = {"full_name": record["full_name"]}
    if created:  # tài khoản mới: sheet đang ẩn trong file => CTV ngưng hoạt động
        profile["is_active"] = not record["hidden"]
    status, data = api.call("PATCH", f"/rest/v1/profiles?id=eq.{profile_id}", profile)
    if status >= 300:
        raise RuntimeError(f"không cập nhật được hồ sơ: {data}")

    detail = {"profile_id": profile_id}
    for field in ("partner_type", "english_name", "id_number", "id_issue_info", "tax_code", "address", "mailing_address",
                  "bank_account_name", "bank_account_number", "bank_name", "bank_branch", "vendor_link"):
        detail[field] = record.get(field) or None
    for side in ("front", "back"):
        detail[f"id_{side}_path"] = None
        if record[side]:
            name = f"{profile_id}/cccd-{side}.jpg"
            status, data = api.call("POST", f"/storage/v1/object/{BUCKET}/{name}", raw=to_jpeg(archive.read(record[side])),
                                    headers={"Content-Type": "image/jpeg", "x-upsert": "true"})
            if status >= 300:
                raise RuntimeError(f"không tải được ảnh CCCD ({side}): {data}")
            detail[f"id_{side}_path"] = name
    status, data = api.call("POST", "/rest/v1/ctv_details?on_conflict=profile_id", detail,
                            headers={"Prefer": "resolution=merge-duplicates"})
    if status >= 300:
        raise RuntimeError(f"không lưu được hồ sơ chi tiết: {data}")
    return ("mới" if created else "cập nhật"), (password if created and record["email"] else None)


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("file", type=pathlib.Path)
    parser.add_argument("--local", action="store_true", help="dùng backend thử nghiệm cục bộ trong dev/local-backend/.data")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--passwords-out", type=pathlib.Path)
    args = parser.parse_args()

    archive, sheets = read_workbook(args.file)
    people, duplicates = collect(sheets)
    print(f"Đọc {len(sheets)} sheet -> {len(people)} người (bỏ {len(duplicates)} sheet trùng: {', '.join(duplicates) or 'không'})")
    no_email = [p["full_name"] for p in people if not p["email"]]
    print(f"Có email: {len(people) - len(no_email)}; chưa có email (dùng tên đăng nhập giữ chỗ @{PLACEHOLDER_DOMAIN}): {len(no_email)}")
    for name in no_email:
        print("   -", name)
    hidden = [p["full_name"] for p in people if p["hidden"]]
    print(f"Sheet đang ẩn (nhập ở trạng thái ngưng hoạt động): {', '.join(hidden) or 'không'}")
    numeric = [p["full_name"] for p in people if "bank_account_number" in p["numeric_fields"]]
    print(f"Số tài khoản lưu dạng SỐ trong Excel (nếu số gốc bắt đầu bằng 0 thì Excel đã bỏ mất số 0): {len(numeric)}")
    for name in numeric:
        print("   -", name)
    for person in people:
        if person["image_count"] != 2:
            print(f"Lưu ý: {person['full_name']} có {person['image_count']} ảnh trong sheet (cần 2)")
        if person.get("email_note"):
            print(f"Lưu ý: {person['full_name']}: {person['email_note']}")
    if args.dry_run:
        return

    if args.local:
        data = ROOT / "dev" / "local-backend" / ".data"
        url = json.loads((data / "app-config.json").read_text())["supabaseUrl"]
        key = (data / "service-role-key.txt").read_text().strip()
    else:
        url, key = os.environ.get("SUPABASE_URL", ""), os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "")
        if not url or not key:
            sys.exit("Thiếu SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY trong biến môi trường (hoặc dùng --local).")
    api = Api(url, key)

    passwords, failures, counts = [], [], {"mới": 0, "cập nhật": 0}
    for person in people:
        try:
            state, password = import_person(api, archive, person)
            counts[state] += 1
            if password:
                passwords.append((person["full_name"], person["login"], password))
        except (RuntimeError, OSError) as error:
            failures.append((person["full_name"], str(error)))
    print(f"Kết quả trên {url}: tạo mới {counts['mới']}, cập nhật {counts['cập nhật']}, lỗi {len(failures)}")
    for name, reason in failures:
        print(f"   LỖI {name}: {reason}")
    if passwords:
        out = args.passwords_out or args.file.with_name(args.file.stem + " - mật khẩu tạm.csv")
        with open(out, "w", encoding="utf-8-sig", newline="") as handle:
            writer = csv.writer(handle)
            writer.writerow(["Họ và tên", "Email đăng nhập", "Mật khẩu tạm"])
            writer.writerows(passwords)
        print(f"Mật khẩu tạm của {len(passwords)} tài khoản mới có email: {out}")
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
