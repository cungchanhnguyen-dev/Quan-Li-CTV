-- Mô phỏng role service_role của Supabase cho backend cục bộ: bỏ qua RLS, dùng cho công cụ quản trị
-- (ví dụ tools/import_ctv_excel.py). Trên Supabase thật role này có sẵn.
do $$
begin
    if not exists (select from pg_roles where rolname = 'service_role') then
        create role service_role nologin bypassrls;
    end if;
end
$$;

grant usage on schema public, auth, storage to service_role;
grant all on all tables in schema public to service_role;
grant all on all tables in schema storage to service_role;
alter default privileges in schema public grant all on tables to service_role;
