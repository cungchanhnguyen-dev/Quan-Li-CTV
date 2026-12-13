"""Backend Python của S Studio CTV: bản thử trên máy, và bản tự đặt trên máy chủ riêng bằng Docker (xem DEPLOY.md).

Chạy PostgreSQL thật (nhúng qua pip) với đúng file supabase/migrations/*.sql, rồi mô phỏng
phần API Supabase mà ứng dụng dùng:
  - /auth/v1/...       đăng nhập, làm mới token, đăng ký (thay GoTrue)
  - /rest/v1/<bảng>    đọc/ghi qua SQL với role `authenticated` + JWT claims, nên RLS và trigger
                       trong migration được PostgreSQL thực thi thật (thay PostgREST)
  - /realtime/v1/websocket  báo "bảng X vừa đổi" theo giao thức Phoenix (thay Realtime)
  - /storage/v1/object/...  tải ảnh lên và đọc ảnh công khai; quyền tải lên do RLS trên
                       storage.objects quyết định, file nằm trong .data/storage (thay Storage)
  - /functions/v1/send-invitation-emails  "gửi" thư mời vào hộp thư giả .data/outbox, không có thư nào rời khỏi máy
                       (thay Edge Function gửi thư); xem thư tại /outbox (chỉ mở được trên chính máy này)

Dùng:
    python server.py                 # chạy ở http://127.0.0.1:54321
    python server.py --seed-demo     # tạo tài khoản + dữ liệu DEMO rồi chạy
    python server.py --reset         # xóa sạch dữ liệu cục bộ trước khi chạy

Trên máy chủ (docker-compose.yml) đặt thêm biến môi trường:
    DATABASE_URL        dùng PostgreSQL riêng thay cho PostgreSQL nhúng
    SSTUDIO_DATA        thư mục lưu ảnh tải lên, khóa ký JWT, hộp thư thử (mặc định: .data cạnh file này)
    SSTUDIO_PUBLIC_URL  (không bắt buộc) địa chỉ người dùng mở trang, dùng cho liên kết trong thư mời;
                        để trống thì lấy theo địa chỉ mà quản lý đang mở lúc gửi lời mời
"""
import argparse
import base64
import hashlib
import hmac
import html
import json
import mimetypes
import os
import pathlib
import functools
import secrets
import shutil
import time
import uuid

print = functools.partial(print, flush=True)  # log hiện ngay cả khi chuyển hướng ra file

import psycopg
from aiohttp import WSMsgType, web
from psycopg import sql
from psycopg.rows import dict_row

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
DATA = pathlib.Path(os.environ.get("SSTUDIO_DATA") or HERE / ".data")
TABLES = {"profiles", "events", "invitations", "notifications", "ctv_details", "invitation_emails",
          "assets", "equipment_events", "equipment_reservations", "equipment_moves", "equipment_checks"}
# Các hàm public.* gọi được qua /rest/v1/rpc/ (app, trang phản hồi lời mời, dịch vụ gửi thư).
RPC_FUNCTIONS = {"delete_ctv", "set_ctv_login", "remove_ctv_login",
                 "prepare_invitation_emails", "mark_invitation_email", "invitation_by_token", "respond_by_token"}
VOID_OID = 2278  # kiểu trả về void của PostgreSQL
DEMO_PASSWORD = "sstudio-demo"
DEMO_MANAGER = "manager@sstudio.demo"
DEMO_CTV_COUNT = 24


# ----------------------------------------------------------------------------
# JWT HS256 (chỉ dùng thư viện chuẩn)
# ----------------------------------------------------------------------------
def _b64(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def jwt_encode(claims: dict, secret: str) -> str:
    head = _b64(json.dumps({"alg": "HS256", "typ": "JWT"}).encode())
    body = _b64(json.dumps(claims).encode())
    sig = hmac.new(secret.encode(), f"{head}.{body}".encode(), hashlib.sha256).digest()
    return f"{head}.{body}.{_b64(sig)}"


def jwt_decode(token: str, secret: str):
    try:
        head, body, sig = token.split(".")
        expected = _b64(hmac.new(secret.encode(), f"{head}.{body}".encode(), hashlib.sha256).digest())
        if not hmac.compare_digest(sig, expected):
            return None
        claims = json.loads(base64.urlsafe_b64decode(body + "=" * (-len(body) % 4)))
        return claims if claims.get("exp", 0) > time.time() else None
    except Exception:
        return None


def hash_password(password: str, salt: str = "") -> str:
    salt = salt or secrets.token_hex(16)
    digest = hashlib.pbkdf2_hmac("sha256", password.encode(), bytes.fromhex(salt), 200_000).hex()
    return f"{salt}${digest}"


def check_password(password: str, stored: str) -> bool:
    if stored.startswith("$local$"):
        # Mật khẩu do hàm SQL set_ctv_login đặt, băm bằng bản thế extensions.crypt (supabase_shim_auth_admin.sql).
        salt = "$local$" + stored.split("$")[2]
        return hmac.compare_digest(salt + "$" + hashlib.sha256((salt + password).encode()).hexdigest(), stored)
    salt = stored.partition("$")[0]
    return hmac.compare_digest(hash_password(password, salt), stored)


# ----------------------------------------------------------------------------
# Ứng dụng
# ----------------------------------------------------------------------------
class LocalBackend:
    def __init__(self, conn: psycopg.Connection, secret: str, token_ttl: int):
        self.conn = conn
        self.secret = secret
        self.token_ttl = token_ttl
        self.sockets = {}  # ws -> topic đã join

    # ---------- tiện ích ----------
    def error(self, status, code, message, key="message"):
        return web.json_response({"code": code, "error_code": code, key: message}, status=status)

    def claims_of(self, request):
        auth = request.headers.get("Authorization", "")
        return jwt_decode(auth[7:], self.secret) if auth.startswith("Bearer ") else None

    def issue_session(self, cur, user):
        now = int(time.time())
        access = jwt_encode({"sub": str(user["id"]), "role": "authenticated", "email": user["email"],
                             "iat": now, "exp": now + self.token_ttl}, self.secret)
        refresh = secrets.token_urlsafe(24)
        cur.execute("insert into auth.refresh_tokens (token, user_id) values (%s, %s)", (refresh, user["id"]))
        return {"access_token": access, "token_type": "bearer", "expires_in": self.token_ttl,
                "refresh_token": refresh, "user": {"id": str(user["id"]), "email": user["email"]}}

    async def broadcast(self, *tables):
        for ws, topic in list(self.sockets.items()):
            for table in tables:
                frame = {"topic": topic, "event": "postgres_changes", "ref": None,
                         "payload": {"data": {"schema": "public", "table": table, "type": "UPDATE"}, "ids": []}}
                try:
                    await ws.send_json(frame)
                except Exception:
                    self.sockets.pop(ws, None)

    # ---------- /auth/v1 ----------
    async def token(self, request):
        body = await request.json()
        grant = request.query.get("grant_type")
        with self.conn.transaction(), self.conn.cursor(row_factory=dict_row) as cur:
            if grant == "password":
                cur.execute("select id, email, encrypted_password from auth.users where email = %s",
                            (body.get("email", "").lower(),))
                user = cur.fetchone()
                if not user or not check_password(body.get("password", ""), user["encrypted_password"]):
                    return self.error(400, "invalid_credentials", "Invalid login credentials", "msg")
                return web.json_response(self.issue_session(cur, user))
            if grant == "refresh_token":
                cur.execute("delete from auth.refresh_tokens where token = %s returning user_id",
                            (body.get("refresh_token", ""),))
                row = cur.fetchone()
                if not row:
                    return self.error(400, "refresh_token_not_found", "Invalid Refresh Token", "msg")
                cur.execute("select id, email from auth.users where id = %s", (row["user_id"],))
                return web.json_response(self.issue_session(cur, cur.fetchone()))
        return self.error(400, "invalid_request", "unsupported grant_type", "msg")

    def create_user(self, cur, email, password, metadata):
        cur.execute("insert into auth.users (email, encrypted_password, raw_user_meta_data) "
                    "values (%s, %s, %s) returning id, email",
                    (email.lower(), hash_password(password), json.dumps(metadata or {})))
        return cur.fetchone()

    async def signup(self, request):
        body = await request.json()
        email, password = body.get("email", ""), body.get("password", "")
        if len(password) < 6:
            return self.error(422, "weak_password", "Password should be at least 6 characters.", "msg")
        try:
            with self.conn.transaction(), self.conn.cursor(row_factory=dict_row) as cur:
                user = self.create_user(cur, email, password, body.get("data"))
                session = self.issue_session(cur, user)
        except psycopg.errors.UniqueViolation:
            return self.error(422, "user_already_exists", "User already registered", "msg")
        await self.broadcast("profiles")
        return web.json_response(session)

    async def admin_create_user(self, request):
        """POST /auth/v1/admin/users: tạo tài khoản bằng khóa service_role (công cụ quản trị), không tạo phiên."""
        claims = self.claims_of(request)
        if claims is None or claims.get("role") != "service_role":
            return self.error(403, "not_admin", "User not allowed", "msg")
        body = await request.json()
        email, password = body.get("email", ""), body.get("password", "")
        if "@" not in email or len(password) < 6:
            return self.error(422, "validation_failed", "A valid email and a password of 6+ characters are required", "msg")
        try:
            with self.conn.transaction(), self.conn.cursor(row_factory=dict_row) as cur:
                user = self.create_user(cur, email, password, body.get("user_metadata"))
        except psycopg.errors.UniqueViolation:
            return self.error(422, "email_exists", "A user with this email address has already been registered", "msg")
        await self.broadcast("profiles")
        return web.json_response({"id": str(user["id"]), "email": user["email"]})

    async def update_user(self, request):
        """PUT /auth/v1/user: người đang đăng nhập đổi mật khẩu của chính mình."""
        claims = self.claims_of(request)
        if claims is None or claims.get("role") != "authenticated":
            return self.error(401, "bad_jwt", "invalid JWT", "msg")
        password = (await request.json()).get("password", "")
        if len(password) < 6:
            return self.error(422, "weak_password", "Password should be at least 6 characters.", "msg")
        with self.conn.transaction(), self.conn.cursor(row_factory=dict_row) as cur:
            cur.execute("update auth.users set encrypted_password = %s where id = %s returning id, email",
                        (hash_password(password), claims["sub"]))
            user = cur.fetchone()
        if not user:
            return self.error(404, "user_not_found", "User not found", "msg")
        return web.json_response({"id": str(user["id"]), "email": user["email"]})

    async def logout(self, request):
        return web.Response(status=204)

    # ---------- /rest/v1 ----------
    @staticmethod
    def where_clause(query):
        parts, params = [], []
        for key, value in query.items():
            if key in ("select", "order", "limit", "on_conflict"):
                continue
            op, _, operand = value.partition(".")
            if op != "eq":
                raise ValueError(f"toán tử lọc chưa hỗ trợ: {value}")
            parts.append(sql.SQL("{}::text = %s").format(sql.Identifier(key)))
            params.append(operand)
        clause = sql.SQL(" where ") + sql.SQL(" and ").join(parts) if parts else sql.SQL("")
        return clause, params

    async def rest(self, request):
        table = request.match_info["table"]
        if table not in TABLES:
            return self.error(404, "PGRST205", f"Could not find the table 'public.{table}'")
        claims = self.claims_of(request)
        if claims is None:
            return self.error(401, "PGRST301", "JWT expired")
        role = claims.get("role", "anon")
        prefer = request.headers.get("Prefer", "")
        ident = sql.Identifier("public", table)
        method = request.method
        body = await request.json() if request.can_read_body else None

        try:
            where, params = self.where_clause(request.query)
            with self.conn.transaction(), self.conn.cursor() as cur:
                # Chạy như PostgREST: đổi sang role của JWT và đặt claims, để RLS + auth.uid() hoạt động thật.
                cur.execute(sql.SQL("set local role {}").format(sql.Identifier(role)))
                cur.execute("select set_config('request.jwt.claims', %s, true)", (json.dumps(claims),))

                if method == "GET":
                    order = sql.SQL("")
                    if "order" in request.query:
                        terms = []
                        for term in request.query["order"].split(","):
                            column, _, direction = term.partition(".")
                            terms.append(sql.Identifier(column) + sql.SQL(" desc" if direction == "desc" else " asc"))
                        order = sql.SQL(" order by ") + sql.SQL(", ").join(terms)
                    limit = sql.SQL(" limit {}").format(sql.Literal(int(request.query["limit"]))) \
                        if "limit" in request.query else sql.SQL("")
                    cur.execute(sql.SQL("select coalesce(json_agg(t), '[]')::text from (select * from {}{}{}{}) t")
                                .format(ident, where, order, limit), params)
                    return web.Response(text=cur.fetchone()[0], content_type="application/json")

                if method == "POST":
                    rows = body if isinstance(body, list) else [body]
                    columns = sorted({key for row in rows for key in row})
                    cols = sql.SQL(", ").join(map(sql.Identifier, columns))
                    conflict = sql.SQL("")
                    if "on_conflict" in request.query and "resolution=merge-duplicates" in prefer:
                        targets = request.query["on_conflict"].split(",")
                        updates = sql.SQL(", ").join(
                            sql.SQL("{0} = excluded.{0}").format(sql.Identifier(c)) for c in columns if c not in targets)
                        conflict = sql.SQL(" on conflict ({}) do update set {}").format(
                            sql.SQL(", ").join(map(sql.Identifier, targets)), updates)
                    statement = sql.SQL("insert into {t} ({c}) select {c} from json_populate_recordset(null::{t}, %s::json){k} "
                                        "returning row_to_json({n}.*)::text").format(
                        t=ident, c=cols, k=conflict, n=sql.Identifier(table))
                    cur.execute(statement, (json.dumps(rows),))
                    status = 201
                elif method == "PATCH":
                    columns = sorted(body)
                    cols = sql.SQL(", ").join(map(sql.Identifier, columns))
                    statement = sql.SQL("update {t} set ({c}) = (select {c} from json_populate_record(null::{t}, %s::json)){w} "
                                        "returning row_to_json({n}.*)::text").format(
                        t=ident, c=cols, w=where, n=sql.Identifier(table))
                    if len(columns) == 1:  # "set (a) = (select a ...)" cần ROW() khi chỉ có một cột
                        statement = sql.SQL("update {t} set {c} = (select {c} from json_populate_record(null::{t}, %s::json)){w} "
                                            "returning row_to_json({n}.*)::text").format(
                            t=ident, c=cols, w=where, n=sql.Identifier(table))
                    cur.execute(statement, [json.dumps(body)] + params)
                    status = 200
                elif method == "DELETE":
                    cur.execute(sql.SQL("delete from {t}{w} returning row_to_json({n}.*)::text").format(
                        t=ident, w=where, n=sql.Identifier(table)), params)
                    status = 200
                else:
                    return self.error(405, "PGRST117", "Unsupported HTTP method")
                result = "[" + ",".join(row[0] for row in cur.fetchall()) + "]"
        except psycopg.Error as exc:
            state = exc.sqlstate or "XX000"
            http = {"42501": 403, "23505": 409, "23503": 409, "P0001": 400}.get(state, 400)
            message = exc.diag.message_primary or str(exc)
            return web.json_response({"code": state, "message": message, "details": exc.diag.message_detail,
                                      "hint": exc.diag.message_hint}, status=http)
        except ValueError as exc:
            return self.error(400, "PGRST100", str(exc))

        await self.broadcast(table, "notifications")
        if "return=representation" in prefer:
            return web.Response(text=result, status=status, content_type="application/json")
        return web.Response(status=204 if status == 200 else status)

    async def rpc(self, request):
        """POST /rest/v1/rpc/<hàm>: gọi hàm public.<hàm> với tham số theo tên, dưới role của JWT (như PostgREST)."""
        name = request.match_info["function"]
        if name not in RPC_FUNCTIONS:
            return self.error(404, "PGRST202", f"Could not find the function public.{name}")
        claims = self.claims_of(request)
        if claims is None:
            return self.error(401, "PGRST301", "JWT expired")
        body = await request.json() if request.can_read_body else {}
        arguments = sql.SQL(", ").join(sql.SQL("{} => %s").format(sql.Identifier(key)) for key in body)
        try:
            with self.conn.transaction(), self.conn.cursor() as cur:
                cur.execute(sql.SQL("set local role {}").format(sql.Identifier(claims.get("role", "anon"))))
                cur.execute("select set_config('request.jwt.claims', %s, true)", (json.dumps(claims),))
                cur.execute(sql.SQL("select {}({})").format(sql.Identifier("public", name), arguments), list(body.values()))
                returns_void = cur.description[0].type_code == VOID_OID
                result = cur.fetchone()[0]
        except psycopg.Error as exc:
            state = exc.sqlstate or "XX000"
            return web.json_response({"code": state, "message": exc.diag.message_primary or str(exc)},
                                     status={"42501": 403}.get(state, 400))
        await self.broadcast(*TABLES)
        if returns_void:
            return web.Response(status=204)
        return web.json_response(result)  # hàm trả json: PostgREST trả đúng giá trị đó (kể cả null)

    # ---------- /functions/v1 + hộp thư giả ----------
    async def send_invitation_emails(self, request):
        """POST /functions/v1/send-invitation-emails với {"invitation_ids": [...]} bằng phiên của quản lý.

        Đóng vai Edge Function gửi thư của bản thật: lấy thư đã soạn từ prepare_invitation_emails(), "gửi" bằng cách
        ghi vào hộp thư giả .data/outbox (KHÔNG có thư nào rời khỏi máy), rồi ghi kết quả bằng mark_invitation_email().
        """
        claims = self.claims_of(request)
        if claims is None:
            return self.error(401, "PGRST301", "JWT expired")
        ids = (await request.json()).get("invitation_ids", [])
        outbox = DATA / "outbox"
        outbox.mkdir(exist_ok=True)
        sent = no_email = 0
        try:
            with self.conn.transaction(), self.conn.cursor() as cur:
                cur.execute(sql.SQL("set local role {}").format(sql.Identifier(claims.get("role", "anon"))))
                cur.execute("select set_config('request.jwt.claims', %s, true)", (json.dumps(claims),))
                # Liên kết phản hồi trong thư: theo địa chỉ đã đặt (SSTUDIO_PUBLIC_URL), không thì theo đúng địa chỉ
                # mà quản lý đang mở trang (Nginx chuyển tiếp qua Host và X-Forwarded-Proto).
                site = self.public_url or f"{request.headers.get('X-Forwarded-Proto', request.scheme)}://{request.host}"
                cur.execute("select public.prepare_invitation_emails(%s::uuid[], %s)", (ids, site + "/app/respond.html"))
                for mail in cur.fetchone()[0]:
                    if not mail["to"]:
                        no_email += 1
                        continue
                    name = f"{time.strftime('%Y%m%d-%H%M%S')}-{mail['invitation_id'][:8]}-{secrets.token_hex(2)}.json"
                    mail["created_at"] = time.strftime("%H:%M:%S %d.%m.%Y")
                    (outbox / name).write_text(json.dumps(mail, ensure_ascii=False, indent=1), encoding="utf-8")
                    cur.execute("select public.mark_invitation_email(%s::uuid, 'sent')", (mail["invitation_id"],))
                    sent += 1
        except psycopg.Error as exc:
            state = exc.sqlstate or "XX000"
            return web.json_response({"code": state, "message": exc.diag.message_primary or str(exc)},
                                     status={"42501": 403}.get(state, 400))
        await self.broadcast("invitation_emails")
        return web.json_response({"sent": sent, "no_email": no_email, "failed": 0})

    @staticmethod
    def outbox_guard(request):
        # Thư chứa liên kết phản hồi thay cho CTV, nên hộp thư giả chỉ mở được ngay trên máy đang chạy backend.
        if request.remote not in ("127.0.0.1", "::1"):
            raise web.HTTPForbidden(text="Hộp thư thử chỉ mở được trên máy đang chạy backend.")

    async def outbox_list(self, request):
        """GET /outbox: danh sách thư trong hộp thư giả, mới nhất ở trên."""
        self.outbox_guard(request)
        rows = []
        for path in sorted((DATA / "outbox").glob("*.json"), reverse=True):
            mail = json.loads(path.read_text(encoding="utf-8"))
            rows.append(f"<tr><td>{html.escape(mail.get('created_at', ''))}</td><td>{html.escape(mail['to'])}</td>"
                        f"<td><a href=\"/outbox/{path.name}\">{html.escape(mail['subject'])}</a></td></tr>")
        body = ("<table><tr><th>Lúc</th><th>Gửi tới</th><th>Tiêu đề</th></tr>" + "".join(rows) + "</table>") if rows \
            else "<p>Chưa có thư nào. Gửi một lời mời trong ứng dụng rồi tải lại trang này.</p>"
        return web.Response(content_type="text/html", charset="utf-8", text=(
            "<!doctype html><html lang=\"vi\"><meta charset=\"utf-8\"><title>Hộp thư thử</title>"
            "<style>body{font-family:'Segoe UI',Arial,sans-serif;margin:32px;color:#101c3d}"
            "table{border-collapse:collapse}td,th{border-bottom:1px solid #d8e0ee;padding:8px 16px 8px 0;text-align:left}"
            ".note{color:#4b5874;max-width:720px;line-height:1.5}</style>"
            "<h2>Hộp thư thử (máy cục bộ)</h2>"
            "<p class=\"note\">Đây là những thư mà hệ thống <b>sẽ</b> gửi cho CTV. Ở máy thử không có thư nào được gửi ra ngoài; "
            "thư chỉ được lưu trong dev/local-backend/.data/outbox để xem trước.</p>" + body + "</html>"))

    async def outbox_mail(self, request):
        """GET /outbox/<tên file>: xem một thư như CTV sẽ thấy."""
        self.outbox_guard(request)
        root = (DATA / "outbox").resolve()
        path = (root / request.match_info["name"]).resolve()
        if path.parent != root or path.suffix != ".json" or not path.exists():
            raise web.HTTPNotFound()
        mail = json.loads(path.read_text(encoding="utf-8"))
        return web.Response(content_type="text/html", charset="utf-8", text=(
            "<!doctype html><html lang=\"vi\"><meta charset=\"utf-8\"><title>" + html.escape(mail["subject"]) + "</title>"
            "<div style=\"font-family:'Segoe UI',Arial,sans-serif;padding:14px 20px;border-bottom:1px solid #d8e0ee;color:#101c3d;line-height:1.6\">"
            "<a href=\"/outbox\">&larr; Hộp thư thử</a><br>"
            f"<b>Gửi tới:</b> {html.escape(mail['to'])}<br><b>Tiêu đề:</b> {html.escape(mail['subject'])}<br>"
            f"<b>Lúc:</b> {html.escape(mail.get('created_at', ''))}</div>" + mail["html"] + "</html>"))

    # ---------- /storage/v1 ----------
    async def storage_remove(self, request):
        """DELETE /storage/v1/object/<bucket> với {"prefixes": [tên file...]}: xóa những file người gọi được phép xóa."""
        bucket = request.match_info["bucket"]
        claims = self.claims_of(request)
        if claims is None:
            return self.storage_error(403, "Unauthorized", "jwt malformed")
        names = (await request.json()).get("prefixes", [])
        with self.conn.transaction(), self.conn.cursor() as cur:
            cur.execute(sql.SQL("set local role {}").format(sql.Identifier(claims.get("role", "anon"))))
            cur.execute("select set_config('request.jwt.claims', %s, true)", (json.dumps(claims),))
            # Policy DELETE trên storage.objects quyết định; file không được phép xóa bị bỏ qua, không báo lỗi (như Supabase).
            cur.execute("delete from storage.objects where bucket_id = %s and name = any(%s) returning name", (bucket, names))
            removed = [row[0] for row in cur.fetchall()]
        for name in removed:
            path = self.storage_path(bucket, name)
            if path is not None and path.exists():
                path.unlink()
        return web.json_response([{"bucket_id": bucket, "name": name} for name in removed])

    @staticmethod
    def storage_error(status, error, message):
        # Supabase Storage báo lỗi dạng {"statusCode": "403", "error": ..., "message": ...};
        # lỗi quyền và lỗi trùng tên đi kèm HTTP 400 ở các bản Storage cũ, nên mô phỏng đúng trường hợp khó đó.
        return web.json_response({"statusCode": str(status), "error": error, "message": message},
                                 status=400 if status in (403, 409) else status)

    @staticmethod
    def storage_path(bucket, name):
        root = (DATA / "storage" / bucket).resolve()
        path = (root / name).resolve()
        return path if root in path.parents else None  # chặn tên file thoát khỏi thư mục kho

    async def storage_upload(self, request):
        bucket, name = request.match_info["bucket"], request.match_info["name"]
        claims = self.claims_of(request)
        if claims is None:
            return self.storage_error(403, "Unauthorized", "jwt malformed")
        data = await request.read()
        content_type = request.content_type
        path = self.storage_path(bucket, name)
        try:
            with self.conn.transaction(), self.conn.cursor(row_factory=dict_row) as cur:
                cur.execute("select file_size_limit, allowed_mime_types from storage.buckets where id = %s", (bucket,))
                info = cur.fetchone()
                if not info or path is None:
                    return self.storage_error(404, "Bucket not found", "Bucket not found")
                if info["file_size_limit"] and len(data) > info["file_size_limit"]:
                    return self.storage_error(413, "Payload too large", "The object exceeded the maximum allowed size")
                if info["allowed_mime_types"] and content_type not in info["allowed_mime_types"]:
                    return self.storage_error(415, "invalid_mime_type", f"mime type {content_type} is not supported")
                # Chèn dòng với role của JWT để policy trên storage.objects được PostgreSQL kiểm tra thật.
                cur.execute(sql.SQL("set local role {}").format(sql.Identifier(claims.get("role", "anon"))))
                cur.execute("select set_config('request.jwt.claims', %s, true)", (json.dumps(claims),))
                # Không dùng RETURNING: nó đòi thêm quyền SELECT, trong khi Supabase chỉ cần policy INSERT để tải file mới.
                object_id = uuid.uuid4()
                # Header x-upsert: ghi đè file trùng tên (cần thêm quyền SELECT + UPDATE, như Supabase).
                upsert = " on conflict (bucket_id, name) do update set metadata = excluded.metadata" \
                    if request.headers.get("x-upsert", "").lower() == "true" else ""
                cur.execute("insert into storage.objects (id, bucket_id, name, owner, metadata) values (%s, %s, %s, %s, %s)" + upsert,
                            (object_id, bucket, name, claims.get("sub"), json.dumps({"mimetype": content_type, "size": len(data)})))
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(data)
        except psycopg.errors.InsufficientPrivilege:
            return self.storage_error(403, "Unauthorized", "new row violates row-level security policy")
        except psycopg.errors.UniqueViolation:
            return self.storage_error(409, "Duplicate", "The resource already exists")
        return web.json_response({"Key": f"{bucket}/{name}", "Id": str(object_id)})

    async def storage_public(self, request):
        bucket, name = request.match_info["bucket"], request.match_info["name"]
        path = self.storage_path(bucket, name)
        row = self.conn.execute(
            "select o.metadata ->> 'mimetype' from storage.objects o join storage.buckets b on b.id = o.bucket_id "
            "where b.public and o.bucket_id = %s and o.name = %s", (bucket, name)).fetchone()
        if not row or path is None or not path.exists():
            return self.storage_error(404, "not_found", "Object not found")
        return web.Response(body=path.read_bytes(), content_type=row[0] or "application/octet-stream",
                            headers={"Cache-Control": "max-age=3600"})

    async def storage_sign(self, request):
        """POST /storage/v1/object/sign/<bucket>/<name>: cấp đường link tạm cho file mà người gọi được phép đọc."""
        bucket, name = request.match_info["bucket"], request.match_info["name"]
        claims = self.claims_of(request)
        if claims is None:
            return self.storage_error(403, "Unauthorized", "jwt malformed")
        body = await request.json() if request.can_read_body else {}
        expires = int(body.get("expiresIn", 0))
        if expires <= 0:
            return self.storage_error(400, "invalid_request", "expiresIn must be a positive number")
        with self.conn.transaction(), self.conn.cursor() as cur:
            # Đọc với role của JWT: policy SELECT trên storage.objects quyết định có thấy file hay không.
            cur.execute(sql.SQL("set local role {}").format(sql.Identifier(claims.get("role", "anon"))))
            cur.execute("select set_config('request.jwt.claims', %s, true)", (json.dumps(claims),))
            cur.execute("select 1 from storage.objects where bucket_id = %s and name = %s", (bucket, name))
            visible = cur.fetchone() is not None
        if not visible:  # Supabase cũng trả "không tìm thấy" khi không có quyền, để không lộ file nào tồn tại
            return self.storage_error(404, "not_found", "Object not found")
        token = jwt_encode({"url": f"{bucket}/{name}", "exp": int(time.time()) + expires}, self.secret)
        return web.json_response({"signedURL": f"/object/sign/{bucket}/{name}?token={token}"})

    async def storage_signed(self, request):
        """GET /storage/v1/object/sign/<bucket>/<name>?token=...: trả file nếu link tạm còn hạn và đúng file."""
        bucket, name = request.match_info["bucket"], request.match_info["name"]
        claims = jwt_decode(request.query.get("token", ""), self.secret)
        path = self.storage_path(bucket, name)
        if claims is None or claims.get("url") != f"{bucket}/{name}":
            return self.storage_error(400, "InvalidJWT", "signature verification failed or token expired")
        row = self.conn.execute("select metadata ->> 'mimetype' from storage.objects where bucket_id = %s and name = %s",
                                (bucket, name)).fetchone()
        if not row or path is None or not path.exists():
            return self.storage_error(404, "not_found", "Object not found")
        return web.Response(body=path.read_bytes(), content_type=row[0] or "application/octet-stream",
                            headers={"Cache-Control": "no-store"})

    # ---------- /realtime/v1/websocket ----------
    async def realtime(self, request):
        ws = web.WebSocketResponse(heartbeat=30)
        await ws.prepare(request)
        async for message in ws:
            if message.type != WSMsgType.TEXT:
                continue
            frame = json.loads(message.data)
            event, topic, ref = frame.get("event"), frame.get("topic"), frame.get("ref")
            if event == "phx_join":
                self.sockets[ws] = topic
            if event in ("phx_join", "heartbeat", "access_token"):
                await ws.send_json({"topic": topic, "event": "phx_reply", "ref": ref,
                                    "payload": {"status": "ok", "response": {}}})
        self.sockets.pop(ws, None)
        return ws


# ----------------------------------------------------------------------------
# Khởi tạo cơ sở dữ liệu
# ----------------------------------------------------------------------------
def prepare_database(conn: psycopg.Connection):
    conn.execute("create table if not exists public._local_migrations (name text primary key, applied_at timestamptz default now())")
    applied = {row[0] for row in conn.execute("select name from public._local_migrations")}
    files = [HERE / "supabase_shim.sql", HERE / "supabase_shim_storage.sql", HERE / "supabase_shim_service.sql",
             HERE / "supabase_shim_auth_admin.sql"] + sorted((ROOT / "supabase" / "migrations").glob("*.sql"))
    for path in files:
        if path.name in applied:
            continue
        print(f"  áp dụng {path.relative_to(ROOT)}")
        with conn.transaction():
            conn.execute(path.read_text(encoding="utf-8"))
            conn.execute("insert into public._local_migrations (name) values (%s)", (path.name,))


def seed_demo(conn: psycopg.Connection, backend: LocalBackend):
    """Tạo tài khoản DEMO rồi chạy supabase/seed_demo.sql (cùng file dùng cho Supabase)."""
    emails = [DEMO_MANAGER] + [f"ctv{n:02d}@sstudio.demo" for n in range(1, DEMO_CTV_COUNT + 1)]
    with conn.transaction(), conn.cursor(row_factory=dict_row) as cur:
        for email in emails:
            cur.execute("select 1 from auth.users where email = %s", (email,))
            if not cur.fetchone():
                backend.create_user(cur, email, DEMO_PASSWORD, {})
        cur.execute((ROOT / "supabase" / "seed_demo.sql").read_text(encoding="utf-8"))
    print(f"  dữ liệu DEMO: {DEMO_MANAGER} và ctv01..ctv{DEMO_CTV_COUNT:02d}@sstudio.demo, mật khẩu '{DEMO_PASSWORD}'")


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--port", type=int, default=54321)
    parser.add_argument("--host", default="127.0.0.1", help="đặt 0.0.0.0 để điện thoại trong cùng mạng LAN truy cập được")
    parser.add_argument("--reset", action="store_true", help="xóa toàn bộ dữ liệu cục bộ trước khi chạy")
    parser.add_argument("--seed-demo", action="store_true", help="tạo tài khoản và dữ liệu DEMO")
    parser.add_argument("--token-ttl", type=int, default=3600, help="thời hạn access token (giây)")
    parser.add_argument("--public-url", default=os.environ.get("SSTUDIO_PUBLIC_URL", ""),
                        help="địa chỉ người dùng mở trang khi chạy sau Nginx, ví dụ https://ctv.cong-ty.vn")
    args = parser.parse_args()

    DATA.mkdir(parents=True, exist_ok=True)

    secret_file = DATA / "jwt-secret.txt"
    if not secret_file.exists():
        secret_file.write_text(secrets.token_urlsafe(32))
    secret = secret_file.read_text().strip()

    database_url = os.environ.get("DATABASE_URL", "")
    if database_url:
        print("Kết nối PostgreSQL theo DATABASE_URL...")
        for attempt in range(30):  # khi máy chủ vừa khởi động lại, PostgreSQL có thể lên chậm hơn backend
            try:
                conn = psycopg.connect(database_url, autocommit=True)
                break
            except psycopg.OperationalError as error:
                if attempt == 29:
                    raise SystemExit(f"Không kết nối được PostgreSQL: {error}")
                time.sleep(2)
    else:
        import pixeltable_pgserver as pgserver  # import muộn để --help chạy được khi chưa cài

        print("Khởi động PostgreSQL cục bộ...")
        server = pgserver.get_server(DATA / "pgdata")
        conn = psycopg.connect(server.get_uri(), autocommit=True)
    if args.reset:
        # Xóa bằng SQL (không xóa thư mục dữ liệu) để chạy được cả khi PostgreSQL cục bộ còn đang mở.
        print("  xóa toàn bộ dữ liệu cục bộ")
        conn.execute("drop schema if exists public cascade; create schema public; drop schema if exists auth cascade; "
                     "drop schema if exists storage cascade")
        shutil.rmtree(DATA / "storage", ignore_errors=True)
    prepare_database(conn)

    backend = LocalBackend(conn, secret, args.token_ttl)
    if args.seed_demo:
        seed_demo(conn, backend)

    # anon key cục bộ: JWT role=anon ký bằng secret cục bộ (không phải khóa Supabase thật).
    anon_key = jwt_encode({"role": "anon", "iss": "sstudio-local", "exp": int(time.time()) + 10 * 365 * 86400}, secret)
    config = DATA / "app-config.json"
    public_host = "127.0.0.1" if args.host in ("127.0.0.1", "0.0.0.0") else args.host
    public_url = args.public_url.rstrip("/") or f"http://{public_host}:{args.port}"
    config.write_text(json.dumps({"supabaseUrl": public_url, "supabaseAnonKey": anon_key}, indent=4))
    # Khóa service_role CỤC BỘ cho công cụ quản trị (nhập dữ liệu). Chỉ nằm trong .data, không bao giờ đưa vào app.
    service_key = jwt_encode({"role": "service_role", "iss": "sstudio-local", "exp": int(time.time()) + 365 * 86400}, secret)
    (DATA / "service-role-key.txt").write_text(service_key)

    @web.middleware
    async def cors(request, handler):
        """Cho phép bản web (WebAssembly) mở từ địa chỉ khác gọi API, như Supabase thật."""
        if conn.broken:
            # Mất kết nối PostgreSQL (ví dụ container db vừa khởi động lại): thoát để Docker chạy lại backend và nối lại.
            print("Mất kết nối PostgreSQL, backend dừng để được khởi động lại.")
            os._exit(1)
        if request.method == "OPTIONS":
            response = web.Response(status=204)
        else:
            try:
                response = await handler(request)
            except web.HTTPException as error:
                response = error
        if request.path.startswith("/app/"):
            # Bản web: trình duyệt phải hỏi lại máy chủ mỗi lần mở, nếu không sẽ giữ bản cũ sau khi build lại.
            response.headers["Cache-Control"] = "no-cache"
        response.headers["Access-Control-Allow-Origin"] = "*"
        response.headers["Access-Control-Allow-Methods"] = "GET, POST, PUT, PATCH, DELETE, OPTIONS"
        response.headers["Access-Control-Allow-Headers"] = "apikey, authorization, content-type, prefer"
        return response

    # Nhận thân request tới 8 MB để giới hạn dung lượng của bucket (không phải của aiohttp) là thứ từ chối file lớn.
    app = web.Application(middlewares=[cors], client_max_size=8 * 1024 * 1024)
    app.router.add_post("/auth/v1/token", backend.token)
    app.router.add_post("/auth/v1/signup", backend.signup)
    app.router.add_post("/auth/v1/logout", backend.logout)
    app.router.add_put("/auth/v1/user", backend.update_user)
    app.router.add_post("/auth/v1/admin/users", backend.admin_create_user)
    app.router.add_get("/realtime/v1/websocket", backend.realtime)
    app.router.add_post("/rest/v1/rpc/{function}", backend.rpc)
    app.router.add_route("*", "/rest/v1/{table}", backend.rest)
    # Liên kết trong thư mời trỏ tới trang phản hồi của bản web (web/respond.html, do build-web.ps1 chép vào dist/web).
    backend.public_url = args.public_url.rstrip("/")

    async def runtime_config(request):
        """Cấu hình bản web đọc lúc mở trang. Địa chỉ để trống = cùng địa chỉ với trang, nên một bản build chạy ở mọi máy chủ."""
        return web.Response(content_type="text/javascript", charset="utf-8", text="window.SSTUDIO_CONFIG = "
                            + json.dumps({"supabaseUrl": "", "supabaseAnonKey": anon_key}) + ";\n")

    app.router.add_get("/app/respond-config.js", runtime_config)  # đăng ký trước thư mục tĩnh /app/ bên dưới
    app.router.add_post("/functions/v1/send-invitation-emails", backend.send_invitation_emails)
    app.router.add_get("/outbox", backend.outbox_list)
    app.router.add_get("/outbox/{name}", backend.outbox_mail)
    app.router.add_delete("/storage/v1/object/{bucket}", backend.storage_remove)
    app.router.add_get("/storage/v1/object/public/{bucket}/{name:.+}", backend.storage_public)
    # Đăng ký trước route tải lên chung, nếu không "sign" sẽ bị hiểu là tên bucket.
    app.router.add_post("/storage/v1/object/sign/{bucket}/{name:.+}", backend.storage_sign)
    app.router.add_get("/storage/v1/object/sign/{bucket}/{name:.+}", backend.storage_signed)
    app.router.add_post("/storage/v1/object/{bucket}/{name:.+}", backend.storage_upload)

    print(f"Backend thử nghiệm: http://{args.host}:{args.port}")
    # Bản web (nếu đã build bằng build-web.ps1 vào dist/web) được phục vụ luôn tại /app/ để mở thử bằng trình duyệt.
    web_build = ROOT / "dist" / "web"
    if (web_build / "index.html").exists():
        mimetypes.add_type("application/wasm", ".wasm")
        mimetypes.add_type("text/javascript", ".js")

        async def open_app(request):
            raise web.HTTPFound("/app/index.html")

        for old_path in ("/", "/app", "/app/", "/app/SStudioCTV.html"):  # kể cả địa chỉ của các bản trước
            app.router.add_get(old_path, open_app)
        app.router.add_static("/app/", web_build)
        print(f"Bản web:            {public_url}/app/index.html")
    print(f"Cấu hình cho app:   {config}")
    print("  PowerShell:  $env:SSTUDIO_CONFIG = '" + str(config) + "'")
    web.run_app(app, host=args.host, port=args.port, print=None)


if __name__ == "__main__":
    main()
