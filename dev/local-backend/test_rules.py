"""Kiểm thử quyền (RLS) và luật nghiệp vụ của migration qua đúng các lời gọi API mà app sử dụng.

Cần backend cục bộ đang chạy với dữ liệu demo:   python server.py --seed-demo
Chạy:                                              python test_rules.py
Script tạo thêm tài khoản/giải đấu "ZZ Test". `python server.py --reset --seed-demo` dọn sạch nhưng XÓA TOÀN BỘ dữ liệu
cục bộ, kể cả hồ sơ CTV đã nhập từ Excel (nhập lại bằng tools/import_ctv_excel.py --local).
"""
import datetime
import json
import pathlib
import secrets
import sys
import urllib.error
import urllib.request

CONFIG = json.loads((pathlib.Path(__file__).resolve().parent / ".data" / "app-config.json").read_text())
URL, ANON = CONFIG["supabaseUrl"], CONFIG["supabaseAnonKey"]
PASSWORD = "sstudio-demo"
failures = []


def call(method, path, token=None, body=None, prefer="return=representation"):
    request = urllib.request.Request(URL + path, method=method, data=json.dumps(body).encode() if body is not None else None)
    request.add_header("apikey", ANON)
    request.add_header("Authorization", "Bearer " + (token or ANON))
    request.add_header("Content-Type", "application/json")
    if prefer:
        request.add_header("Prefer", prefer)
    try:
        with urllib.request.urlopen(request) as response:
            text = response.read().decode()
            return response.status, json.loads(text) if text else None
    except urllib.error.HTTPError as error:
        text = error.read().decode()
        return error.code, json.loads(text) if text else None


def upload(name, token, data, content_type="image/jpeg", bucket="event-covers"):
    """Tải file lên kho ảnh như app làm; trả về (HTTP status, JSON)."""
    request = urllib.request.Request(f"{URL}/storage/v1/object/{bucket}/{name}", method="POST", data=data)
    request.add_header("apikey", ANON)
    request.add_header("Authorization", "Bearer " + (token or ANON))
    request.add_header("Content-Type", content_type)
    try:
        with urllib.request.urlopen(request) as response:
            return response.status, json.loads(response.read().decode())
    except urllib.error.HTTPError as error:
        return error.code, json.loads(error.read().decode())


def login(email, password=PASSWORD):
    status, data = call("POST", "/auth/v1/token?grant_type=password", body={"email": email, "password": password}, prefer=None)
    assert status == 200, (email, status, data)
    return data["access_token"], data["user"]["id"]


def check(name, condition, detail=""):
    print(("  OK   " if condition else "  FAIL ") + name + ("" if condition else f"   -> {detail}"))
    if not condition:
        failures.append(name)


def iso(delta_minutes):
    return (datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(minutes=delta_minutes)).isoformat()


def main():
    tag = secrets.token_hex(3)
    manager, manager_id = login("manager@sstudio.demo")

    print("1. Truy cập ẩn danh")
    status, _ = call("GET", "/rest/v1/profiles?select=*")
    check("anon key không đọc được profiles", status in (401, 403), status)

    print("2. Quản lý thêm CTV (đăng ký + kích hoạt)")
    ids = {}
    for who in ("a", "b", "c"):
        status, data = call("POST", "/auth/v1/signup", prefer=None,
                            body={"email": f"zz-{tag}-{who}@sstudio.demo", "password": PASSWORD, "data": {"full_name": f"ZZ Test {who.upper()} {tag}", "role": "manager"}})
        ids[who] = (data.get("user") or data)["id"]
    status, rows = call("GET", f"/rest/v1/profiles?select=*&id=eq.{ids['c']}", manager)
    check("tài khoản tự đăng ký: vai trò ctv, chưa kích hoạt (bỏ qua metadata role=manager)",
          rows and rows[0]["role"] == "ctv" and rows[0]["is_active"] is False, rows)
    for who in ("a", "b"):
        status, rows = call("PATCH", f"/rest/v1/profiles?id=eq.{ids[who]}", manager, {"is_active": True, "specialty": "Quay phim"})
        check(f"quản lý kích hoạt CTV {who.upper()}", status == 200 and len(rows) == 1, (status, rows))
    ctv_a, _ = login(f"zz-{tag}-a@sstudio.demo")
    ctv_b, _ = login(f"zz-{tag}-b@sstudio.demo")
    ctv_c, _ = login(f"zz-{tag}-c@sstudio.demo")

    print("3. Phạm vi đọc của CTV")
    status, rows = call("GET", "/rest/v1/profiles?select=*", ctv_a)
    check("CTV chỉ đọc được hồ sơ của mình", status == 200 and [r["id"] for r in rows] == [ids["a"]], rows)
    status, rows = call("GET", "/rest/v1/events?select=*", ctv_a)
    check("CTV chưa được mời không thấy giải nào", status == 200 and rows == [], rows)
    status, rows = call("GET", "/rest/v1/invitations?select=*", ctv_a)
    check("CTV chưa được mời không thấy lời mời nào", status == 200 and rows == [], rows)

    print("4. CTV không leo thang quyền")
    status, rows = call("PATCH", f"/rest/v1/profiles?id=eq.{ids['a']}", ctv_a, {"role": "manager"})
    check("CTV không tự đổi vai trò", status in (401, 403) or rows == [], (status, rows))
    status, rows = call("PATCH", f"/rest/v1/profiles?id=eq.{ids['c']}", ctv_c, {"is_active": True})
    check("tài khoản chưa kích hoạt không tự kích hoạt", status in (401, 403) or rows == [], (status, rows))
    event_body = {"name": f"ZZ Test giải {tag}", "venue": "Phòng thử", "starts_at": iso(60 * 24), "ends_at": iso(60 * 26),
                  "response_deadline": iso(60 * 12), "positions": [{"name": "Quay phim", "quantity": 2}]}
    status, rows = call("POST", "/rest/v1/events", ctv_a, event_body)
    check("CTV không tạo được giải", status in (401, 403), (status, rows))

    print("5. Quản lý tạo giải và gửi lời mời")
    status, rows = call("POST", "/rest/v1/events", manager, event_body)
    check("quản lý tạo giải", status == 201 and len(rows) == 1, (status, rows))
    event_id = rows[0]["id"]
    invite = lambda ctv, ev=None: {"event_id": ev or event_id, "ctv_id": ids[ctv], "position": "Quay phim", "status": "pending", "invited_by": manager_id}
    status, rows = call("POST", "/rest/v1/invitations?on_conflict=event_id,ctv_id", manager, [invite("a"), invite("b")],
                        "resolution=merge-duplicates,return=representation")
    check("quản lý gửi 2 lời mời", status == 201 and len(rows) == 2, (status, rows))
    inv = {r["ctv_id"]: r["id"] for r in rows}
    status, rows = call("POST", "/rest/v1/invitations", manager, invite("c"))
    check("không mời được tài khoản chưa kích hoạt", status == 400, (status, rows))
    status, rows = call("POST", "/rest/v1/invitations", ctv_a, invite("b"))
    check("CTV không tự tạo lời mời", status in (401, 403), (status, rows))

    print("6. CTV chỉ thấy và chỉ phản hồi lời mời của mình")
    status, rows = call("GET", "/rest/v1/invitations?select=*", ctv_a)
    check("CTV A thấy đúng 1 lời mời (của mình)", status == 200 and [r["id"] for r in rows] == [inv[ids["a"]]], rows)
    status, rows = call("GET", "/rest/v1/events?select=*", ctv_a)
    check("CTV A thấy đúng giải được mời", status == 200 and [r["id"] for r in rows] == [event_id], rows)
    status, rows = call("GET", "/rest/v1/notifications?select=*", ctv_a)
    check("CTV A nhận thông báo lời mời", status == 200 and any(r["type"] == "invitation" for r in rows), rows)
    status, rows = call("PATCH", f"/rest/v1/invitations?id=eq.{inv[ids['b']]}", ctv_a, {"status": "accepted"})
    check("CTV A không phản hồi hộ CTV B", status in (401, 403) or rows == [], (status, rows))
    status, rows = call("PATCH", f"/rest/v1/invitations?id=eq.{inv[ids['a']]}", ctv_a, {"status": "accepted", "position": "Trưởng nhóm"})
    check("CTV không sửa được vị trí trong lời mời", status == 400, (status, rows))
    status, rows = call("PATCH", f"/rest/v1/invitations?id=eq.{inv[ids['a']]}", ctv_a, {"status": "accepted", "ctv_id": ids["b"]})
    check("CTV không chuyển lời mời sang người khác", status in (400, 403), (status, rows))
    status, rows = call("DELETE", f"/rest/v1/invitations?id=eq.{inv[ids['a']]}", ctv_a)
    check("CTV không xóa được lời mời", status in (401, 403) or rows == [], (status, rows))

    status, rows = call("PATCH", f"/rest/v1/invitations?id=eq.{inv[ids['a']]}&status=eq.pending", ctv_a, {"status": "accepted", "decline_reason": None})
    check("CTV A đồng ý", status == 200 and rows and rows[0]["status"] == "accepted" and rows[0]["responded_at"], (status, rows))
    status, rows = call("PATCH", f"/rest/v1/invitations?id=eq.{inv[ids['a']]}", ctv_a, {"status": "declined"})
    check("đã phản hồi thì không đổi lại được", status in (400, 403) or rows == [], (status, rows))
    status, rows = call("PATCH", f"/rest/v1/invitations?id=eq.{inv[ids['b']]}&status=eq.pending", ctv_b, {"status": "declined", "decline_reason": "  Bận thi  "})
    check("CTV B từ chối kèm lý do (đã cắt khoảng trắng)", status == 200 and rows and rows[0]["decline_reason"] == "Bận thi", (status, rows))

    print("7. Quản lý thấy phản hồi và nhận thông báo")
    status, rows = call("GET", f"/rest/v1/invitations?select=*&event_id=eq.{event_id}", manager)
    states = sorted(r["status"] for r in rows)
    check("quản lý thấy 1 đồng ý + 1 từ chối", states == ["accepted", "declined"], rows)
    status, rows = call("GET", "/rest/v1/notifications?select=*&order=created_at.desc&limit=10", manager)
    mine = [r for r in rows if r["event_id"] == event_id]
    check("quản lý nhận thông báo đồng ý và từ chối (có lý do)",
          {r["type"] for r in mine} == {"response_accepted", "response_declined"} and any("Bận thi" in r["body"] for r in mine), mine)

    print("8. Thông báo: chỉ đánh dấu đã đọc")
    status, rows = call("GET", "/rest/v1/notifications?select=*", ctv_a)
    note_id = rows[0]["id"]
    status, rows = call("PATCH", f"/rest/v1/notifications?id=eq.{note_id}", ctv_a, {"title": "sửa"})
    check("không sửa được nội dung thông báo", status in (401, 403), (status, rows))
    status, rows = call("PATCH", f"/rest/v1/notifications?id=eq.{note_id}", ctv_a, {"is_read": True})
    check("đánh dấu đã đọc thông báo của mình", status == 200 and rows and rows[0]["is_read"] is True, (status, rows))
    status, rows = call("POST", "/rest/v1/notifications", ctv_a, {"user_id": manager_id, "type": "x", "title": "giả mạo"})
    check("không tự chèn thông báo cho người khác", status in (401, 403), (status, rows))

    print("9. Mời lại, quá hạn, ngưng hoạt động, hủy giải")
    status, rows = call("POST", "/rest/v1/invitations?on_conflict=event_id,ctv_id", manager, [invite("b")],
                        "resolution=merge-duplicates,return=representation")
    check("mời lại người đã từ chối => về trạng thái chờ, xóa lý do",
          status == 201 and rows[0]["status"] == "pending" and rows[0]["decline_reason"] is None and rows[0]["responded_at"] is None, (status, rows))

    late = dict(event_body, name=f"ZZ Test quá hạn {tag}", starts_at=iso(120), ends_at=iso(180), response_deadline=iso(-5))
    status, rows = call("POST", "/rest/v1/events", manager, late)
    late_id = rows[0]["id"]
    status, rows = call("POST", "/rest/v1/invitations", manager, invite("a", late_id))
    late_inv = rows[0]["id"]
    status, rows = call("PATCH", f"/rest/v1/invitations?id=eq.{late_inv}&status=eq.pending", ctv_a, {"status": "accepted"})
    check("quá hạn phản hồi thì không đồng ý được", status == 400 and "quá hạn" in rows["message"], (status, rows))

    status, rows = call("PATCH", f"/rest/v1/profiles?id=eq.{ids['b']}", manager, {"is_active": False})
    status, rows = call("PATCH", f"/rest/v1/invitations?id=eq.{inv[ids['b']]}&status=eq.pending", ctv_b, {"status": "accepted"})
    check("CTV đã ngưng hoạt động không phản hồi được", status == 400, (status, rows))

    status, rows = call("PATCH", f"/rest/v1/events?id=eq.{event_id}", manager, {"status": "cancelled"})
    check("quản lý hủy giải", status == 200 and rows[0]["status"] == "cancelled", (status, rows))
    status, rows = call("GET", "/rest/v1/notifications?select=*", ctv_a)
    check("CTV A (đã đồng ý) nhận thông báo hủy giải", any(r["type"] == "event_cancelled" and r["event_id"] == event_id for r in rows), rows)
    status, rows = call("POST", "/rest/v1/invitations", manager, dict(invite("a"), ctv_id=ids["a"], event_id=event_id))
    check("không gửi lời mời cho giải đã hủy", status in (400, 409), (status, rows))

    print("10. Ràng buộc dữ liệu giải đấu")
    bad = dict(event_body, name=f"ZZ sai giờ {tag}", ends_at=event_body["starts_at"])
    status, rows = call("POST", "/rest/v1/events", manager, bad)
    check("giờ kết thúc phải sau giờ bắt đầu", status == 400, (status, rows))
    bad = dict(event_body, name=f"ZZ sai hạn {tag}", response_deadline=iso(60 * 25))
    status, rows = call("POST", "/rest/v1/events", manager, bad)
    check("hạn phản hồi phải trước giờ bắt đầu", status == 400, (status, rows))

    print("11. Tự đăng ký, phân quyền, đổi mật khẩu")
    reg_email = f"zz-{tag}-r@sstudio.demo"
    status, data = call("POST", "/auth/v1/signup", prefer=None, body={
        "email": reg_email, "password": PASSWORD,
        "data": {"full_name": f"ZZ Test R {tag}", "phone": "0900 000 000", "specialty": "Quay phim",
                 "self_registered": True, "role": "manager"}})
    reg_id = (data.get("user") or data)["id"]
    status, rows = call("GET", f"/rest/v1/profiles?select=*&id=eq.{reg_id}", manager)
    check("tự đăng ký: CTV chưa kích hoạt, lưu số điện thoại và chuyên môn đã khai",
          rows and rows[0]["role"] == "ctv" and rows[0]["is_active"] is False
          and rows[0]["phone"] == "0900 000 000" and rows[0]["specialty"] == "Quay phim", rows)
    status, rows = call("GET", "/rest/v1/notifications?select=*&type=eq.account_pending", manager)
    check("quản lý nhận thông báo tài khoản chờ duyệt", status == 200 and any(reg_email in r["body"] for r in rows), rows)
    reg_token, _ = login(reg_email)
    status, rows = call("GET", "/rest/v1/notifications?select=*&type=eq.account_pending", reg_token)
    check("người đăng ký không đọc được thông báo của quản lý", rows == [], rows)
    status, rows = call("PATCH", f"/rest/v1/profiles?id=eq.{reg_id}", manager, {"is_active": True, "role": "manager"})
    check("quản lý kích hoạt và cấp quyền quản lý", status == 200 and rows and rows[0]["role"] == "manager", (status, rows))
    status, rows = call("GET", "/rest/v1/profiles?select=id", reg_token)
    check("tài khoản vừa được cấp quyền đọc được mọi hồ sơ", status == 200 and len(rows) > 1, rows)
    status, rows = call("PATCH", f"/rest/v1/profiles?id=eq.{reg_id}", reg_token, {"role": "ctv"})
    check("quản lý không tự thu quyền của chính mình", status == 400, (status, rows))
    status, rows = call("PATCH", f"/rest/v1/profiles?id=eq.{reg_id}", reg_token, {"is_active": False})
    check("quản lý không tự ngưng tài khoản của chính mình", status == 400, (status, rows))
    status, rows = call("PATCH", f"/rest/v1/profiles?id=eq.{reg_id}", reg_token, {"phone": "0911 111 111"})
    check("quản lý vẫn sửa được thông tin khác của mình", status == 200 and len(rows) == 1, (status, rows))
    status, rows = call("PATCH", f"/rest/v1/profiles?id=eq.{reg_id}", manager, {"role": "ctv"})
    check("quản lý khác thu quyền được", status == 200 and rows and rows[0]["role"] == "ctv", (status, rows))
    status, rows = call("GET", "/rest/v1/profiles?select=id", reg_token)
    check("sau khi bị thu quyền chỉ còn đọc hồ sơ của mình", status == 200 and [r["id"] for r in rows] == [reg_id], rows)

    status, data = call("PUT", "/auth/v1/user", None, {"password": "matkhau-moi-1"}, prefer=None)
    check("đổi mật khẩu cần đăng nhập", status in (401, 403), (status, data))
    status, data = call("PUT", "/auth/v1/user", reg_token, {"password": "123"}, prefer=None)
    check("mật khẩu mới quá ngắn bị từ chối", status == 422, (status, data))
    status, data = call("PUT", "/auth/v1/user", reg_token, {"password": "matkhau-moi-1"}, prefer=None)
    check("đổi mật khẩu thành công", status == 200, (status, data))
    status, data = call("POST", "/auth/v1/token?grant_type=password", prefer=None, body={"email": reg_email, "password": PASSWORD})
    check("mật khẩu cũ không còn đăng nhập được", status == 400, (status, data))
    status, data = call("POST", "/auth/v1/token?grant_type=password", prefer=None, body={"email": reg_email, "password": "matkhau-moi-1"})
    check("mật khẩu mới đăng nhập được", status == 200, status)

    print("12. Ảnh bìa giải (kho ảnh)")
    picture = b"\xff\xd8\xff\xe0" + secrets.token_bytes(2000)
    cover = f"zz-{tag}.jpg"
    denied = lambda status, data: status in (401, 403) or str(data.get("statusCode")) == "403"
    status, data = upload(cover, None, picture)
    check("chưa đăng nhập không tải ảnh lên được", denied(status, data), (status, data))
    status, data = upload(cover, ctv_a, picture)
    check("CTV không tải ảnh lên được", denied(status, data), (status, data))
    status, data = upload(cover, manager, picture)
    check("quản lý tải ảnh lên được", status == 200 and data.get("Key") == "event-covers/" + cover, (status, data))
    status, data = upload(cover, manager, b"khac")
    check("không ghi đè được ảnh đã tải lên", status >= 400, (status, data))
    status, data = upload(f"zz-{tag}.png", manager, picture, "image/png")
    check("kho chỉ nhận ảnh JPEG", status >= 400, (status, data))
    status, data = upload(f"zz-{tag}-big.jpg", manager, picture + bytes(2 * 1024 * 1024))
    check("ảnh quá 2 MB bị từ chối", status >= 400, (status, data))
    cover_url = f"{URL}/storage/v1/object/public/event-covers/{cover}"
    with urllib.request.urlopen(cover_url) as response:
        check("ảnh bìa đọc được qua đường link công khai", response.read() == picture, response.status)
    status, rows = call("PATCH", f"/rest/v1/events?id=eq.{late_id}", ctv_a, {"cover_url": cover_url})
    check("CTV không đổi được ảnh bìa của giải", status in (401, 403) or rows == [], (status, rows))
    status, rows = call("PATCH", f"/rest/v1/events?id=eq.{late_id}", manager, {"cover_url": cover_url})
    check("quản lý gán ảnh bìa cho giải", status == 200 and rows and rows[0]["cover_url"] == cover_url, (status, rows))
    status, rows = call("GET", f"/rest/v1/events?select=*&id=eq.{late_id}", ctv_a)
    check("CTV được mời thấy ảnh bìa mới của giải", status == 200 and rows and rows[0]["cover_url"] == cover_url, rows)

    print("13. Hồ sơ chi tiết của CTV (dữ liệu nhạy cảm) và kho ảnh giấy tờ riêng tư")
    detail_of_a = f"/rest/v1/ctv_details?select=*&profile_id=eq.{ids['a']}"
    status, rows = call("POST", "/rest/v1/ctv_details", ctv_a, {"profile_id": ids["a"], "id_number": "000000000001"})
    check("CTV không tự tạo hồ sơ chi tiết", status in (401, 403), (status, rows))
    status, rows = call("POST", "/rest/v1/ctv_details", manager, {"profile_id": ids["a"], "id_number": "000000000001"})
    check("quản lý tạo hồ sơ chi tiết cho CTV A", status == 201 and len(rows) == 1, (status, rows))
    status, rows = call("GET", "/rest/v1/ctv_details?select=*", ctv_a)
    check("CTV A chỉ đọc được hồ sơ chi tiết của mình", status == 200 and [r["profile_id"] for r in rows] == [ids["a"]], rows)
    status, rows = call("GET", detail_of_a, ctv_b)
    check("CTV B không đọc được hồ sơ chi tiết của CTV A", status == 200 and rows == [], (status, rows))
    status, rows = call("GET", detail_of_a)
    check("chưa đăng nhập không đọc được hồ sơ chi tiết", status in (401, 403) or rows == [], (status, rows))
    status, rows = call("PATCH", detail_of_a, ctv_a, {"bank_account_number": "999"})
    check("CTV không sửa được hồ sơ chi tiết", status in (401, 403) or rows == [], (status, rows))
    status, rows = call("DELETE", detail_of_a, ctv_a)
    check("CTV không xóa được hồ sơ chi tiết", status in (401, 403) or rows == [], (status, rows))

    document = f"{ids['a']}/zz-{tag}.jpg"
    status, data = upload(document, ctv_a, picture, bucket="ctv-documents")
    check("CTV không tải ảnh giấy tờ lên được", denied(status, data), (status, data))
    status, data = upload(document, manager, picture, bucket="ctv-documents")
    check("quản lý tải ảnh giấy tờ lên được", status == 200, (status, data))
    try:
        urllib.request.urlopen(f"{URL}/storage/v1/object/public/ctv-documents/{document}")
        check("ảnh giấy tờ KHÔNG đọc được qua đường link công khai", False, "đọc được")
    except urllib.error.HTTPError as error:
        check("ảnh giấy tờ KHÔNG đọc được qua đường link công khai", error.code >= 400, error.code)
    sign = f"/storage/v1/object/sign/ctv-documents/{document}"
    status, data = call("POST", sign, ctv_b, {"expiresIn": 60}, prefer=None)
    check("CTV B không xin được đường link tới ảnh giấy tờ của CTV A", status >= 400, (status, data))
    status, data = call("POST", sign, None, {"expiresIn": 60}, prefer=None)
    check("chưa đăng nhập không xin được đường link tới ảnh giấy tờ", status >= 400, (status, data))
    status, data = call("POST", sign, ctv_a, {"expiresIn": 60}, prefer=None)
    check("CTV A xin được đường link tạm tới ảnh giấy tờ của mình", status == 200 and "signedURL" in data, (status, data))
    status, data = call("POST", sign, manager, {"expiresIn": 60}, prefer=None)
    check("quản lý xin được đường link tạm tới ảnh giấy tờ", status == 200 and "signedURL" in data, (status, data))
    signed_url = URL + "/storage/v1" + data["signedURL"]
    with urllib.request.urlopen(signed_url) as response:
        check("đường link tạm trả về đúng ảnh", response.read() == picture, response.status)
    try:
        urllib.request.urlopen(signed_url[:-6] + "AAAAAA")
        check("đường link tạm bị sửa chữ ký thì không dùng được", False, "đọc được")
    except urllib.error.HTTPError as error:
        check("đường link tạm bị sửa chữ ký thì không dùng được", error.code >= 400, error.code)

    print("14. Xóa giải và xóa cộng tác viên")
    status, rows = call("DELETE", f"/rest/v1/events?id=eq.{late_id}", ctv_a)
    check("CTV không xóa được giải", status in (401, 403) or rows == [], (status, rows))
    status, rows = call("GET", f"/rest/v1/invitations?select=*&event_id=eq.{late_id}", manager)
    check("giải sắp xóa đang có lời mời", status == 200 and len(rows) > 0, (status, rows))
    status, rows = call("DELETE", f"/rest/v1/events?id=eq.{late_id}", manager)
    check("quản lý xóa được giải", status == 200 and len(rows) == 1, (status, rows))
    status, rows = call("GET", f"/rest/v1/invitations?select=*&event_id=eq.{late_id}", manager)
    check("lời mời của giải đã xóa cũng mất", status == 200 and rows == [], (status, rows))

    delete_ctv = "/rest/v1/rpc/delete_ctv"
    status, data = call("POST", delete_ctv, ctv_b, {"target": ids["a"]}, prefer=None)
    check("CTV không xóa được CTV khác", status == 403, (status, data))
    status, data = call("POST", delete_ctv, None, {"target": ids["a"]}, prefer=None)
    check("chưa đăng nhập không gọi được hàm xóa CTV", status in (401, 403), (status, data))
    status, data = call("POST", delete_ctv, manager, {"target": manager_id}, prefer=None)
    check("hàm xóa CTV không xóa được tài khoản quản lý", status == 400, (status, data))
    status, data = call("DELETE", "/storage/v1/object/ctv-documents", ctv_b, {"prefixes": [document]}, prefer=None)
    check("CTV không xóa được ảnh giấy tờ", status == 200 and data == [], (status, data))
    status, data = call("POST", sign, manager, {"expiresIn": 60}, prefer=None)
    check("ảnh giấy tờ vẫn còn sau khi CTV thử xóa", status == 200, (status, data))
    status, data = call("DELETE", "/storage/v1/object/ctv-documents", manager, {"prefixes": [document]}, prefer=None)
    check("quản lý xóa được ảnh giấy tờ", status == 200 and [o["name"] for o in data] == [document], (status, data))
    status, data = call("POST", sign, manager, {"expiresIn": 60}, prefer=None)
    check("ảnh đã xóa thì không xin được đường link nữa", status >= 400, (status, data))
    status, data = call("POST", delete_ctv, manager, {"target": ids["a"]}, prefer=None)
    check("quản lý xóa được CTV A", status in (200, 204), (status, data))
    status, rows = call("GET", f"/rest/v1/profiles?select=*&id=eq.{ids['a']}", manager)
    check("hồ sơ của CTV A không còn", status == 200 and rows == [], (status, rows))
    status, rows = call("GET", detail_of_a, manager)
    check("hồ sơ chi tiết của CTV A không còn", status == 200 and rows == [], (status, rows))
    status, data = call("POST", "/auth/v1/token?grant_type=password", prefer=None,
                        body={"email": f"zz-{tag}-a@sstudio.demo", "password": PASSWORD})
    check("CTV A đã xóa không đăng nhập được nữa", status == 400, (status, data))

    print("15. Quản lý đổi email đăng nhập / đặt mật khẩu tạm cho CTV")
    set_login = "/rest/v1/rpc/set_ctv_login"
    token_url = "/auth/v1/token?grant_type=password"
    old_email, new_email, newer_email = (f"zz-{tag}-{who}@sstudio.demo" for who in "bnm")
    status, data = call("POST", set_login, ctv_b, {"target": ids["c"], "new_email": new_email}, prefer=None)
    check("CTV không đổi được thông tin đăng nhập của CTV khác", status == 403, (status, data))
    status, data = call("POST", set_login, ctv_b, {"target": ids["b"], "new_email": new_email}, prefer=None)
    check("CTV không tự đổi email đăng nhập qua hàm này", status == 403, (status, data))
    status, data = call("POST", set_login, None, {"target": ids["b"], "new_email": new_email}, prefer=None)
    check("chưa đăng nhập không gọi được hàm đổi thông tin đăng nhập", status in (401, 403), (status, data))
    status, data = call("POST", set_login, manager, {"target": manager_id, "new_email": new_email}, prefer=None)
    check("không đổi được thông tin đăng nhập của tài khoản quản lý", status == 400, (status, data))
    status, data = call("POST", set_login, manager, {"target": ids["b"], "new_email": "khong-phai-email"}, prefer=None)
    check("email không hợp lệ bị từ chối", status == 400, (status, data))
    status, data = call("POST", set_login, manager, {"target": ids["b"], "new_email": "Manager@SStudio.demo"}, prefer=None)
    check("email đã có tài khoản khác dùng bị từ chối", status == 400, (status, data))
    status, data = call("POST", set_login, manager, {"target": ids["b"], "new_email": new_email, "new_password": "12345"}, prefer=None)
    check("mật khẩu tạm quá ngắn bị từ chối", status == 400, (status, data))
    status, data = call("POST", set_login, manager,
                        {"target": ids["b"], "new_email": new_email.upper(), "new_password": "mat-khau-tam-moi"}, prefer=None)
    check("quản lý đổi email và đặt mật khẩu tạm cho CTV B", status in (200, 204), (status, data))
    status, data = call("POST", token_url, prefer=None, body={"email": old_email, "password": PASSWORD})
    check("email cũ không còn đăng nhập được", status == 400, (status, data))
    status, data = call("POST", token_url, prefer=None, body={"email": new_email, "password": PASSWORD})
    check("mật khẩu cũ không còn dùng được", status == 400, (status, data))
    status, data = call("POST", token_url, prefer=None, body={"email": new_email, "password": "mat-khau-tam-moi"})
    check("CTV B đăng nhập được bằng email mới và mật khẩu tạm", status == 200 and data["user"]["id"] == ids["b"], (status, data))
    status, rows = call("GET", f"/rest/v1/profiles?select=*&id=eq.{ids['b']}", manager)
    check("hồ sơ của CTV B hiện email mới (đã đổi về chữ thường)", status == 200 and rows[0]["email"] == new_email, rows)
    status, data = call("POST", set_login, manager, {"target": ids["b"], "new_email": newer_email}, prefer=None)
    check("đổi riêng email, không gửi mật khẩu", status in (200, 204), (status, data))
    status, data = call("POST", token_url, prefer=None, body={"email": newer_email, "password": "mat-khau-tam-moi"})
    check("chỉ đổi email thì mật khẩu giữ nguyên", status == 200, (status, data))

    print("16. Quản lý xóa tài khoản đăng nhập của CTV, thông tin CTV giữ nguyên")
    remove_login = "/rest/v1/rpc/remove_ctv_login"
    detail_of_b = f"/rest/v1/ctv_details?select=*&profile_id=eq.{ids['b']}"
    status, rows = call("POST", "/rest/v1/ctv_details", manager, {"profile_id": ids["b"], "id_number": "000000000001"})
    check("quản lý tạo hồ sơ chi tiết cho CTV B", status == 201, (status, rows))
    upsert_detail, merge = "/rest/v1/ctv_details?on_conflict=profile_id", "resolution=merge-duplicates,return=representation"
    status, rows = call("POST", upsert_detail, manager, [{"profile_id": ids["b"], "tax_code": "0000000002", "bank_name": None}], merge)
    check("quản lý sửa hồ sơ chi tiết của CTV B, trường không gửi lên giữ nguyên", status == 201 and len(rows) == 1
          and rows[0]["tax_code"] == "0000000002" and rows[0]["id_number"] == "000000000001", (status, rows))
    status, rows = call("POST", upsert_detail, ctv_b, [{"profile_id": ids["b"], "tax_code": "9"}], merge)
    check("CTV không tự sửa được hồ sơ chi tiết của mình", status in (401, 403) or rows == [], (status, rows))
    status, before = call("GET", f"/rest/v1/invitations?select=id&ctv_id=eq.{ids['b']}", manager)
    refresh_b = data["refresh_token"]
    status, data = call("POST", remove_login, ctv_b, {"target": ids["c"]}, prefer=None)
    check("CTV không xóa được tài khoản đăng nhập của CTV khác", status == 403, (status, data))
    status, data = call("POST", remove_login, None, {"target": ids["b"]}, prefer=None)
    check("chưa đăng nhập không gọi được hàm xóa tài khoản đăng nhập", status in (401, 403), (status, data))
    status, data = call("POST", remove_login, manager, {"target": manager_id}, prefer=None)
    check("không xóa được tài khoản đăng nhập của quản lý", status == 400, (status, data))
    status, data = call("POST", remove_login, manager, {"target": ids["b"]}, prefer=None)
    check("quản lý xóa tài khoản đăng nhập của CTV B", status in (200, 204), (status, data))
    status, data = call("POST", token_url, prefer=None, body={"email": newer_email, "password": "mat-khau-tam-moi"})
    check("CTV B không đăng nhập được nữa", status == 400, (status, data))
    status, data = call("POST", "/auth/v1/token?grant_type=refresh_token", prefer=None, body={"refresh_token": refresh_b})
    check("phiên đăng nhập cũ của CTV B không gia hạn được", status == 400, (status, data))
    status, rows = call("GET", f"/rest/v1/profiles?select=*&id=eq.{ids['b']}", manager)
    check("hồ sơ CTV B vẫn còn, email đăng nhập thành tên giữ chỗ", status == 200 and len(rows) == 1
          and rows[0]["email"].endswith("@chua-co-email.invalid") and rows[0]["role"] == "ctv", rows)
    check("email cũ của CTV B được giữ lại làm email liên hệ", rows[0]["contact_email"] == newer_email, rows)
    contact = f"zz-{tag}-lienhe@example.com"
    status, rows = call("PATCH", f"/rest/v1/profiles?id=eq.{ids['b']}", manager, {"contact_email": contact})
    check("quản lý nhập email liên hệ cho CTV chưa có tài khoản, không cần mật khẩu",
          status == 200 and rows and rows[0]["contact_email"] == contact, (status, rows))
    status, data = call("POST", token_url, prefer=None, body={"email": contact, "password": "mat-khau-tam-moi"})
    check("email liên hệ không dùng để đăng nhập được", status == 400, (status, data))
    status, rows = call("PATCH", f"/rest/v1/profiles?id=eq.{ids['c']}", ctv_c, {"contact_email": contact})
    check("CTV không tự sửa được email liên hệ", status != 200 or rows == [], (status, rows))
    status, rows = call("GET", detail_of_b, manager)
    check("hồ sơ chi tiết của CTV B vẫn còn", status == 200 and len(rows) == 1 and rows[0]["id_number"] == "000000000001", rows)
    status, after = call("GET", f"/rest/v1/invitations?select=id&ctv_id=eq.{ids['b']}", manager)
    check("lời mời của CTV B giữ nguyên", status == 200 and after == before, (before, after))
    status, data = call("POST", set_login, manager,
                        {"target": ids["b"], "new_email": newer_email, "new_password": "cap-lai-tai-khoan"}, prefer=None)
    check("quản lý cấp lại tài khoản cho CTV B", status in (200, 204), (status, data))
    status, data = call("POST", token_url, prefer=None, body={"email": newer_email, "password": "cap-lai-tai-khoan"})
    check("CTV B đăng nhập lại được sau khi cấp lại", status == 200 and data["user"]["id"] == ids["b"], (status, data))
    status, rows = call("GET", f"/rest/v1/profiles?select=*&id=eq.{ids['b']}", manager)
    check("có tài khoản lại thì email đăng nhập là email của CTV, không còn email liên hệ riêng",
          status == 200 and rows[0]["email"] == newer_email and rows[0]["contact_email"] is None, rows)

    print("17. Thư mời qua email, CTV phản hồi bằng liên kết trong thư (không đăng nhập)")
    send = "/functions/v1/send-invitation-emails"
    by_token, respond = "/rest/v1/rpc/invitation_by_token", "/rest/v1/rpc/respond_by_token"
    mail_event_name = f"ZZ Test thư mời <b>&</b> {tag}"
    status, rows = call("POST", "/rest/v1/events", manager, dict(event_body, name=mail_event_name))
    mail_event = rows[0]["id"]
    call("PATCH", f"/rest/v1/profiles?id=eq.{ids['b']}", manager, {"is_active": True})  # các mục trước có thể đã ngưng CTV B
    status, rows = call("POST", "/rest/v1/invitations", manager, invite("b", mail_event))
    check("quản lý mời CTV B vào giải mới", status == 201 and len(rows) == 1, (status, rows))
    mail_inv = rows[0]["id"]
    ctv_b, _ = login(newer_email, "cap-lai-tai-khoan")
    status, data = call("POST", send, ctv_b, {"invitation_ids": [mail_inv]}, prefer=None)
    check("CTV không gửi được thư mời", status == 403, (status, data))
    status, data = call("POST", send, None, {"invitation_ids": [mail_inv]}, prefer=None)
    check("chưa đăng nhập không gửi được thư mời", status in (401, 403), (status, data))
    status, data = call("POST", send, manager, {"invitation_ids": [mail_inv]}, prefer=None)
    check("quản lý gửi thư mời: 1 thư đã gửi", status == 200 and data == {"sent": 1, "no_email": 0, "failed": 0}, (status, data))
    mail_rows = f"/rest/v1/invitation_emails?select=*&invitation_id=eq.{mail_inv}"
    status, rows = call("GET", mail_rows, manager)
    check("trạng thái thư: đã gửi tới email của CTV B", status == 200 and len(rows) == 1 and rows[0]["status"] == "sent"
          and rows[0]["to_email"] == newer_email, (status, rows))
    token = rows[0]["token"]
    status, rows = call("GET", "/rest/v1/invitation_emails?select=*", ctv_b)
    check("CTV không đọc được mã phản hồi trong bảng thư mời", status in (401, 403) or rows == [], (status, rows))
    status, rows = call("GET", "/rest/v1/invitation_emails?select=*")
    check("chưa đăng nhập không đọc được bảng thư mời", status in (401, 403), (status, rows))
    status, rows = call("PATCH", mail_rows, manager, {"status": "failed"})
    check("không ai sửa trực tiếp được bảng thư mời", status in (401, 403), (status, rows))
    outbox = pathlib.Path(__file__).resolve().parent / ".data" / "outbox"
    mails = [json.loads(p.read_text(encoding="utf-8")) for p in sorted(outbox.glob(f"*-{mail_inv[:8]}-*.json"))]
    check("thư nằm trong hộp thư thử, gửi tới đúng email, có liên kết đồng ý / từ chối kèm mã",
          len(mails) == 1 and mails[0]["to"] == newer_email and f"?t={token}&amp;a=accept" in mails[0]["html"]
          and f"?t={token}&amp;a=decline" in mails[0]["html"] and f"?t={token}&a=accept" in mails[0]["text"], mails)
    check("tên giải trong thư được mã hóa HTML", "&lt;b&gt;&amp;&lt;/b&gt;" in mails[0]["html"] and "<b>&</b>" not in mails[0]["html"],
          mails[0]["html"][:400])
    status, data = call("POST", by_token, None, {"mail_token": "00000000-0000-4000-8000-000000000000"}, prefer=None)
    check("mã sai: không có lời mời nào", status == 200 and data is None, (status, data))
    status, data = call("POST", by_token, None, {"mail_token": token}, prefer=None)
    check("trang phản hồi đọc được lời mời bằng mã (không đăng nhập)", status == 200 and data["state"] == "open"
          and data["event_name"] == mail_event_name and data["position"] == "Quay phim", (status, data))
    status, data = call("POST", respond, None, {"mail_token": token, "answer": "pending"}, prefer=None)
    check("phản hồi không hợp lệ bị từ chối", status == 400, (status, data))
    status, data = call("POST", respond, ctv_c, {"mail_token": token, "answer": "accepted"}, prefer=None)
    check("CTV khác đang đăng nhập không dùng mã này để trả lời thay được", status == 400, (status, data))
    status, data = call("POST", respond, None, {"mail_token": token, "answer": "declined", "reason": "  trùng lịch  "}, prefer=None)
    check("từ chối bằng liên kết trong thư", status == 200 and data["state"] == "answered" and data["status"] == "declined"
          and data["decline_reason"] == "trùng lịch", (status, data))
    status, rows = call("GET", f"/rest/v1/invitations?select=*&id=eq.{mail_inv}", manager)
    check("quản lý thấy lời mời đã bị từ chối kèm lý do và giờ phản hồi", rows[0]["status"] == "declined"
          and rows[0]["decline_reason"] == "trùng lịch" and rows[0]["responded_at"], rows)
    status, rows = call("GET", "/rest/v1/notifications?select=*", manager)
    check("quản lý nhận thông báo từ chối", any(r["type"] == "response_declined" and r["invitation_id"] == mail_inv for r in rows), rows[:3])
    status, data = call("POST", respond, None, {"mail_token": token, "answer": "accepted"}, prefer=None)
    check("đã phản hồi rồi thì không đổi được bằng liên kết", status == 400 and "đã được phản hồi" in data["message"], (status, data))
    status, rows = call("POST", "/rest/v1/invitations?on_conflict=event_id,ctv_id", manager, [invite("b", mail_event)],
                        "resolution=merge-duplicates,return=representation")
    status, data = call("POST", send, manager, {"invitation_ids": [mail_inv]}, prefer=None)
    check("mời lại thì gửi thư lại", status == 200 and data["sent"] == 1, (status, data))
    status, rows = call("GET", mail_rows, manager)
    check("mời lại vẫn dùng mã cũ của lời mời", rows[0]["token"] == token and rows[0]["status"] == "sent", rows)
    status, data = call("POST", respond, None, {"mail_token": token, "answer": "accepted"}, prefer=None)
    check("đồng ý bằng liên kết trong thư", status == 200 and data["status"] == "accepted" and data["decline_reason"] is None, (status, data))
    status, rows = call("GET", "/rest/v1/notifications?select=*", manager)
    check("quản lý nhận thông báo đồng ý", any(r["type"] == "response_accepted" and r["invitation_id"] == mail_inv for r in rows), rows[:3])
    status, data = call("POST", send, manager, {"invitation_ids": [mail_inv]}, prefer=None)
    check("lời mời đã có phản hồi thì không gửi thư nữa", status == 200 and data["sent"] == 0, (status, data))
    call("POST", "/rest/v1/invitations?on_conflict=event_id,ctv_id", manager, [invite("b", mail_event)],
         "resolution=merge-duplicates,return=representation")
    status, rows = call("PATCH", f"/rest/v1/events?id=eq.{mail_event}", manager, {"response_deadline": iso(-5)})
    status, data = call("POST", by_token, None, {"mail_token": token}, prefer=None)
    check("quá hạn: trang phản hồi báo hết hạn", status == 200 and data["state"] == "expired", (status, data))
    status, data = call("POST", respond, None, {"mail_token": token, "answer": "accepted"}, prefer=None)
    check("quá hạn thì không phản hồi được bằng liên kết", status == 400 and "quá hạn" in data["message"], (status, data))
    call("PATCH", f"/rest/v1/events?id=eq.{mail_event}", manager, {"response_deadline": iso(60 * 12)})
    status, rows = call("PATCH", f"/rest/v1/profiles?id=eq.{ids['b']}", manager, {"is_active": False})
    status, data = call("POST", respond, None, {"mail_token": token, "answer": "accepted"}, prefer=None)
    check("CTV đã ngưng hoạt động không phản hồi được bằng liên kết", status == 400, (status, data))
    call("PATCH", f"/rest/v1/profiles?id=eq.{ids['b']}", manager, {"is_active": True})
    status, rows = call("PATCH", f"/rest/v1/events?id=eq.{mail_event}", manager, {"status": "cancelled"})
    status, data = call("POST", by_token, None, {"mail_token": token}, prefer=None)
    check("giải đã hủy: trang phản hồi báo đã hủy", status == 200 and data["state"] == "cancelled", (status, data))
    status, data = call("POST", respond, None, {"mail_token": token, "answer": "accepted"}, prefer=None)
    check("giải đã hủy thì không phản hồi được bằng liên kết", status == 400, (status, data))
    status, rows = call("DELETE", f"/rest/v1/invitations?id=eq.{mail_inv}", manager)
    status, data = call("POST", by_token, None, {"mail_token": token}, prefer=None)
    check("thu hồi lời mời thì liên kết hết hiệu lực", status == 200 and data is None, (status, data))
    status, rows = call("POST", "/rest/v1/events", manager, dict(event_body, name=f"ZZ Test thư mời 2 {tag}"))
    mail_event_2 = rows[0]["id"]
    call("POST", remove_login, manager, {"target": ids["b"]}, prefer=None)
    status, rows = call("PATCH", f"/rest/v1/profiles?id=eq.{ids['b']}", manager, {"contact_email": contact})
    status, rows = call("POST", "/rest/v1/invitations", manager, invite("b", mail_event_2))
    mail_inv_2 = rows[0]["id"]
    status, data = call("POST", send, manager, {"invitation_ids": [mail_inv_2]}, prefer=None)
    status, rows = call("GET", f"/rest/v1/invitation_emails?select=*&invitation_id=eq.{mail_inv_2}", manager)
    check("CTV không có tài khoản đăng nhập: thư gửi tới email liên hệ", data == {"sent": 1, "no_email": 0, "failed": 0}
          and rows[0]["to_email"] == contact, (data, rows))
    status, rows = call("PATCH", f"/rest/v1/profiles?id=eq.{ids['b']}", manager, {"contact_email": None})
    status, data = call("POST", send, manager, {"invitation_ids": [mail_inv_2]}, prefer=None)
    status, rows = call("GET", f"/rest/v1/invitation_emails?select=*&invitation_id=eq.{mail_inv_2}", manager)
    check("CTV chưa có email: không gửi thư, ghi rõ là chưa có email", data == {"sent": 0, "no_email": 1, "failed": 0}
          and rows[0]["status"] == "no_email", (data, rows))

    print("18. Ảnh đại diện của CTV (kho ảnh)")
    avatar = f"zz-{tag}-avatar.jpg"
    avatar_url = f"{URL}/storage/v1/object/public/ctv-avatars/{avatar}"
    remove_avatars = "/storage/v1/object/ctv-avatars"
    status, data = upload(avatar, None, picture, bucket="ctv-avatars")
    check("chưa đăng nhập không tải ảnh đại diện lên được", denied(status, data), (status, data))
    status, data = upload(avatar, ctv_c, picture, bucket="ctv-avatars")
    check("CTV không tải ảnh đại diện lên được", denied(status, data), (status, data))
    status, data = upload(avatar, manager, picture, bucket="ctv-avatars")
    check("quản lý tải ảnh đại diện lên được", status == 200 and data.get("Key") == "ctv-avatars/" + avatar, (status, data))
    status, data = upload(f"zz-{tag}-avatar.png", manager, picture, "image/png", bucket="ctv-avatars")
    check("kho ảnh đại diện chỉ nhận JPEG", status >= 400, (status, data))
    status, data = upload(f"zz-{tag}-avatar-big.jpg", manager, picture + bytes(1024 * 1024), bucket="ctv-avatars")
    check("ảnh đại diện quá 1 MB bị từ chối", status >= 400, (status, data))
    with urllib.request.urlopen(avatar_url) as response:
        check("ảnh đại diện đọc được qua đường link công khai", response.read() == picture, response.status)
    status, rows = call("PATCH", f"/rest/v1/profiles?id=eq.{ids['c']}", ctv_c, {"avatar_url": avatar_url})
    check("CTV không tự đổi được ảnh đại diện trong hồ sơ", status in (401, 403) or rows == [], (status, rows))
    status, rows = call("PATCH", f"/rest/v1/profiles?id=eq.{ids['b']}", manager, {"avatar_url": avatar_url})
    check("quản lý gán ảnh đại diện cho CTV B", status == 200 and rows and rows[0]["avatar_url"] == avatar_url, (status, rows))
    status, data = call("DELETE", remove_avatars, ctv_c, {"prefixes": [avatar]}, prefer=None)
    check("CTV không xóa được ảnh đại diện", status == 200 and data == [], (status, data))
    status, data = call("DELETE", remove_avatars, manager, {"prefixes": [avatar]}, prefer=None)
    check("quản lý xóa được ảnh đại diện cũ", status == 200 and [o["name"] for o in data] == [avatar], (status, data))
    try:
        urllib.request.urlopen(avatar_url)
        check("ảnh đại diện đã xóa thì đường link không còn mở được", False, "vẫn mở được")
    except urllib.error.HTTPError as error:
        check("ảnh đại diện đã xóa thì đường link không còn mở được", error.code == 404, error.code)

    print("19. Thiết bị Studio")
    blocked = lambda status, rows: status in (401, 403) or rows == []
    cam_code, cable_code = f"ZZ-{tag}-CAM".upper(), f"ZZ-{tag}-CAP".upper()
    cam_body = {"code": f" zz-{tag}-cam ", "name": "ZZ Test camera", "category": "Camera", "serial": "SN-1",
                "out_quantity": 5, "status": "out"}
    status, rows = call("POST", "/rest/v1/assets", None, cam_body)
    check("chưa đăng nhập không thêm được thiết bị", status in (401, 403), (status, rows))
    status, rows = call("POST", "/rest/v1/assets", ctv_c, cam_body)
    check("CTV không thêm được thiết bị", status in (401, 403), (status, rows))
    status, rows = call("POST", "/rest/v1/assets", manager, cam_body)
    check("quản lý thêm thiết bị: mã viết hoa, luôn bắt đầu ở trạng thái trong kho",
          status == 201 and rows[0]["code"] == cam_code and rows[0]["out_quantity"] == 0 and rows[0]["status"] == "in_stock"
          and rows[0]["quantity"] == 1 and rows[0]["condition"] == "good", (status, rows))
    cam = rows[0]["id"]
    status, rows = call("POST", "/rest/v1/assets", manager, {"code": cam_code.lower(), "name": "ZZ Test trùng mã"})
    check("không thêm được thiết bị trùng mã tài sản", status == 400 and "đã được dùng" in rows["message"], (status, rows))
    status, rows = call("POST", "/rest/v1/assets", manager, {"code": cable_code, "name": "ZZ Test dây cáp", "unit": "Cuộn", "quantity": 10})
    check("thiết bị không serial quản lý theo số lượng", status == 201 and rows[0]["quantity"] == 10, (status, rows))
    cable = rows[0]["id"]
    for name, token in (("chưa đăng nhập", None), ("CTV", ctv_c)):
        for table in ("assets", "equipment_events", "equipment_reservations", "equipment_moves", "equipment_checks"):
            status, rows = call("GET", f"/rest/v1/{table}?select=*", token)
            check(f"{name} không đọc được {table}", blocked(status, rows), (status, rows))
    status, rows = call("PATCH", f"/rest/v1/assets?id=eq.{cam}", ctv_c, {"name": "ZZ Test bị sửa"})
    check("CTV không sửa được thiết bị", blocked(status, rows), (status, rows))
    status, rows = call("DELETE", f"/rest/v1/assets?id=eq.{cam}", ctv_c)
    check("CTV không xóa được thiết bị", blocked(status, rows), (status, rows))
    status, rows = call("PATCH", f"/rest/v1/assets?id=eq.{cam}", manager, {"location": "Kho A", "out_quantity": 1, "status": "repair"})
    check("quản lý sửa thiết bị; số đang mang đi và trạng thái không sửa tay được",
          status == 200 and rows[0]["location"] == "Kho A" and rows[0]["out_quantity"] == 0 and rows[0]["status"] == "in_stock", (status, rows))

    day = lambda offset: (datetime.date.today() + datetime.timedelta(days=offset)).isoformat()
    event_row = lambda name, start, end: {"name": f"ZZ Test thiết bị {name} {tag}", "depart_date": day(start), "return_date": day(end)}
    status, rows = call("POST", "/rest/v1/equipment_events", ctv_c, event_row("x", 10, 12))
    check("CTV không tạo được sự kiện thiết bị", status in (401, 403), (status, rows))
    status, rows = call("POST", "/rest/v1/equipment_events", manager, event_row("1", 10, 12))
    year = (datetime.date.today() + datetime.timedelta(days=10)).year
    check("quản lý tạo sự kiện: mã tự sinh EVT-<năm>-<số>", status == 201 and rows[0]["code"].startswith(f"EVT-{year}-")
          and rows[0]["prep_status"] == "new", (status, rows))
    ev1, ev1_code = rows[0]["id"], rows[0]["code"]
    status, rows = call("POST", "/rest/v1/equipment_events", manager, event_row("2", 11, 13))
    check("sự kiện thứ hai nhận số kế tiếp", status == 201 and int(rows[0]["code"][-3:]) == int(ev1_code[-3:]) + 1, (status, rows))
    ev2 = rows[0]["id"]
    status, rows = call("POST", "/rest/v1/equipment_events", manager, event_row("3", 20, 21))
    ev3 = rows[0]["id"]
    status, rows = call("POST", "/rest/v1/equipment_events", manager, event_row("sai ngày", 12, 10))
    check("ngày về trước ngày đi bị từ chối", status == 400 and "Ngày về" in rows["message"], (status, rows))

    hold = lambda ev, asset, quantity=1: {"event_id": ev, "asset_id": asset, "quantity": quantity}
    status, rows = call("POST", "/rest/v1/equipment_reservations", manager, hold(ev1, cam))
    check("giữ camera cho sự kiện 1", status == 201, (status, rows))
    status, rows = call("POST", "/rest/v1/equipment_reservations", manager, hold(ev2, cam))
    check("camera đã giữ thì sự kiện trùng ngày không giữ được nữa", status == 400 and ev1_code in rows["message"], (status, rows))
    status, rows = call("POST", "/rest/v1/equipment_reservations", manager, hold(ev3, cam))
    check("sự kiện khác ngày vẫn giữ được camera đó", status == 201, (status, rows))
    status, rows = call("POST", "/rest/v1/equipment_reservations", manager, hold(ev1, cable, 6))
    status, rows = call("POST", "/rest/v1/equipment_reservations", manager, hold(ev2, cable, 5))
    check("dây cáp: giữ quá số còn lại cho khoảng ngày trùng bị từ chối", status == 400 and "chỉ còn 4" in rows["message"], (status, rows))
    status, rows = call("POST", "/rest/v1/equipment_reservations", manager, hold(ev2, cable, 4))
    check("dây cáp: giữ vừa đủ số còn lại thì được", status == 201, (status, rows))
    status, rows = call("PATCH", f"/rest/v1/equipment_events?id=eq.{ev1}", manager, {"prep_status": "cancelled"})
    status, rows = call("POST", "/rest/v1/equipment_reservations", manager, hold(ev2, cam))
    check("sự kiện 1 hủy thì camera giữ được cho sự kiện 2", status == 201, (status, rows))

    move = lambda kind, asset, quantity=1, **more: dict({"kind": kind, "asset_id": asset, "quantity": quantity,
                                                         "giver": "ZZ Kho", "receiver": "ZZ Nhận"}, **more)
    asset_of = lambda asset: call("GET", f"/rest/v1/assets?select=*&id=eq.{asset}", manager)[1][0]
    status, rows = call("POST", "/rest/v1/equipment_moves", ctv_c, move("out", cam))
    # CTV không đọc được bảng assets nên trigger báo "không tìm thấy thiết bị" (400) trước cả khi RLS chặn lệnh ghi.
    check("CTV không lập được phiếu", status in (400, 401, 403) and asset_of(cam)["out_quantity"] == 0, (status, rows))
    status, rows = call("POST", "/rest/v1/equipment_moves", manager, move("return", cam))
    check("thiết bị đang trong kho thì không lập được phiếu trả", status == 400 and "không trả được" in rows["message"], (status, rows))
    status, rows = call("POST", "/rest/v1/equipment_moves", manager, move("out", cam, event_id=ev2, condition_out="good", code="TU-DAT"))
    check("phiếu xuất: mã phiếu tự sinh PX-<năm>-<số>", status == 201 and rows[0]["code"].startswith("PX-") and not rows[0]["confirmed"], (status, rows))
    out_move = rows[0]["id"]
    row = asset_of(cam)
    check("sau phiếu xuất: thiết bị đang mang đi", row["status"] == "out" and row["out_quantity"] == 1, row)
    status, rows = call("POST", "/rest/v1/equipment_moves", manager, move("out", cam))
    check("thiết bị đang mang đi thì không xuất lần nữa", status == 400 and "chỉ còn 0" in rows["message"], (status, rows))
    status, rows = call("PATCH", f"/rest/v1/equipment_moves?id=eq.{out_move}", manager, {"receiver": "ZZ Sửa"})
    check("phiếu đã lập không sửa được nội dung", status in (401, 403), (status, rows))
    status, rows = call("DELETE", f"/rest/v1/equipment_moves?id=eq.{out_move}", manager)
    check("phiếu đã lập không xóa được", status in (401, 403), (status, rows))
    status, rows = call("PATCH", f"/rest/v1/equipment_moves?id=eq.{out_move}", ctv_c, {"confirmed": True})
    check("CTV không xác nhận bàn giao được", blocked(status, rows), (status, rows))
    status, rows = call("PATCH", f"/rest/v1/equipment_moves?id=eq.{out_move}", manager, {"confirmed": True})
    check("quản lý tích xác nhận bàn giao", status == 200 and rows[0]["confirmed"] and rows[0]["receiver"] == "ZZ Nhận", (status, rows))
    status, rows = call("PATCH", f"/rest/v1/equipment_moves?id=eq.{out_move}", manager, {"confirmed": False})
    check("đã xác nhận thì không bỏ xác nhận được", status == 400, (status, rows))
    status, rows = call("DELETE", f"/rest/v1/assets?id=eq.{cam}", manager)
    check("thiết bị đã có phiếu thì không xóa được", status == 409, (status, rows))
    status, rows = call("DELETE", f"/rest/v1/equipment_events?id=eq.{ev2}", manager)
    check("sự kiện đã có phiếu thì không xóa được", status == 409, (status, rows))
    status, rows = call("POST", "/rest/v1/equipment_moves", manager, move("return", cam, condition_in="check", checker="ZZ Kiểm"))
    row = asset_of(cam)
    check("phiếu trả: thiết bị về kho, tình trạng theo lúc nhận lại", status == 201 and row["status"] == "in_stock"
          and row["out_quantity"] == 0 and row["condition"] == "check", (status, row))
    status, rows = call("POST", "/rest/v1/equipment_moves", manager, move("out", cable, 7))
    status, rows = call("POST", "/rest/v1/equipment_moves", manager, move("out", cable, 4))
    check("dây cáp: xuất quá số còn trong kho bị từ chối", status == 400 and "chỉ còn 3" in rows["message"], (status, rows))
    status, rows = call("PATCH", f"/rest/v1/assets?id=eq.{cable}", manager, {"quantity": 5})
    check("không giảm số lượng xuống dưới số đang mang đi", status == 400 and "đang mang đi" in rows["message"], (status, rows))
    status, rows = call("POST", "/rest/v1/equipment_moves", manager, move("return", cable, 5, missing_quantity=6))
    check("số thiếu / hỏng không được lớn hơn số trả", status == 400, (status, rows))
    status, rows = call("POST", "/rest/v1/equipment_moves", manager, move("return", cable, 5, missing_quantity=1))
    row = asset_of(cable)
    check("dây cáp: trả một phần thì vẫn còn đang mang đi", status == 201 and row["out_quantity"] == 2 and row["status"] == "out", (status, row))
    status, rows = call("POST", "/rest/v1/equipment_moves", manager, move("transfer", cam))
    check("phiếu chuyển kho phải có vị trí chuyển đến", status == 400 and "vị trí chuyển đến" in rows["message"], (status, rows))
    status, rows = call("POST", "/rest/v1/equipment_moves", manager, move("transfer", cam, to_location="Kho B"))
    check("phiếu chuyển kho đổi vị trí lưu của thiết bị", status == 201 and asset_of(cam)["location"] == "Kho B", (status, rows))
    status, rows = call("POST", "/rest/v1/equipment_moves", manager, move("repair", cam))
    row = asset_of(cam)
    check("phiếu đưa sửa: thiết bị chuyển sang đang sửa", status == 201 and row["status"] == "repair" and row["out_quantity"] == 1, (status, row))
    status, rows = call("PATCH", f"/rest/v1/assets?id=eq.{cable}", manager, {"is_lost": True})
    status, rows = call("POST", "/rest/v1/equipment_moves", manager, move("out", cable))
    check("thiết bị đánh dấu thất lạc thì không xuất được", status == 400 and "thất lạc" in rows["message"], (status, rows))

    check_row = lambda offset, condition: {"asset_id": cam, "checked_on": day(offset), "checker": "ZZ Kiểm", "actual_condition": condition,
                                           "repair_cost": 150000}
    status, rows = call("POST", "/rest/v1/equipment_checks", ctv_c, check_row(0, "good"))
    check("CTV không ghi được kiểm kê", status in (401, 403), (status, rows))
    status, rows = call("POST", "/rest/v1/equipment_checks", manager, check_row(0, "broken"))
    check("kiểm kê mới nhất cập nhật tình trạng thiết bị", status == 201 and asset_of(cam)["condition"] == "broken", (status, rows))
    check_id = rows[0]["id"]
    status, rows = call("POST", "/rest/v1/equipment_checks", manager, check_row(-30, "good"))
    check("ghi bù lần kiểm kê cũ không đổi tình trạng hiện tại", status == 201 and asset_of(cam)["condition"] == "broken", (status, rows))
    status, rows = call("PATCH", f"/rest/v1/equipment_checks?id=eq.{check_id}", manager, {"repair_content": "ZZ thay pin"})
    check("quản lý sửa được dòng kiểm kê", status == 200 and rows[0]["repair_content"] == "ZZ thay pin", (status, rows))
    status, rows = call("DELETE", f"/rest/v1/equipment_checks?id=eq.{check_id}", manager)
    check("quản lý xóa được dòng kiểm kê", status == 200 and len(rows) == 1, (status, rows))
    status, rows = call("DELETE", f"/rest/v1/equipment_events?id=eq.{ev3}", manager)
    check("sự kiện chưa có phiếu thì xóa được, kèm phần giữ thiết bị", status == 200 and len(rows) == 1
          and call("GET", f"/rest/v1/equipment_reservations?select=*&event_id=eq.{ev3}", manager)[1] == [], (status, rows))

    print()
    print("KẾT QUẢ:", "TẤT CẢ ĐẠT" if not failures else f"{len(failures)} mục KHÔNG đạt: {failures}")
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
