# Backend Python của Studio CTV cho máy chủ riêng. Build từ thư mục gốc của project (xem docker-compose.yml):
# image chỉ chứa server.py, các file SQL bổ trợ và supabase/migrations. Cơ sở dữ liệu chạy ở container PostgreSQL riêng.
FROM python:3.12-slim

ENV PYTHONUNBUFFERED=1 PYTHONIOENCODING=utf-8
WORKDIR /srv

# Không cài pixeltable-pgserver (PostgreSQL nhúng): trên máy chủ backend nối tới PostgreSQL qua DATABASE_URL.
RUN pip install --no-cache-dir "psycopg[binary]" aiohttp

COPY dev/local-backend/server.py dev/local-backend/*.sql dev/local-backend/
COPY supabase/migrations/ supabase/migrations/

EXPOSE 54321
CMD ["python", "dev/local-backend/server.py", "--host", "0.0.0.0"]
