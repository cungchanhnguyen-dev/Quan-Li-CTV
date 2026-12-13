-- =====================================================================
-- S Studio - Migration 0002: tự đăng ký tài khoản và phân quyền
-- Chạy sau 0001_init.sql (Supabase SQL Editor hoặc `supabase db push`).
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. TỰ ĐĂNG KÝ
-- Người dùng tự đăng ký trong app. Tài khoản mới vẫn LUÔN là 'ctv' và chưa kích hoạt
-- (không tin metadata về vai trò); chỉ lấy họ tên, số điện thoại, chuyên môn do người đăng ký khai.
-- Khi là tự đăng ký (self_registered), mọi quản lý đang hoạt động nhận thông báo "chờ duyệt".
-- Cờ self_registered do client gửi: bỏ cờ chỉ làm mất thông báo, không cấp thêm quyền gì.
-- ---------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
    meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
    display_name text := left(trim(coalesce(meta ->> 'full_name', '')), 120);
begin
    insert into public.profiles (id, email, full_name, phone, specialty)
    values (new.id, coalesce(new.email, ''), display_name,
            nullif(left(trim(coalesce(meta ->> 'phone', '')), 30), ''),
            nullif(left(trim(coalesce(meta ->> 'specialty', '')), 80), ''));

    if coalesce(meta ->> 'self_registered', '') = 'true' then
        insert into public.notifications (user_id, type, title, body)
        select p.id, 'account_pending', 'Tài khoản mới chờ duyệt',
               case when display_name <> '' then display_name || ' · ' else '' end || coalesce(new.email, '')
        from public.profiles p
        where p.role = 'manager' and p.is_active;
    end if;
    return new;
end;
$$;

-- ---------------------------------------------------------------------
-- 2. PHÂN QUYỀN
-- Quản lý đổi vai trò / kích hoạt tài khoản khác qua policy profiles_update_manager (0001).
-- Không ai được tự đổi vai trò hay tự ngưng tài khoản của chính mình, để hệ thống luôn còn quản lý.
-- (auth.uid() là null khi chạy trong SQL Editor nên quản trị viên cơ sở dữ liệu không bị chặn.)
-- ---------------------------------------------------------------------
create function public.guard_profile()
returns trigger
language plpgsql set search_path = ''
as $$
begin
    if old.id = (select auth.uid())
       and (new.role is distinct from old.role or new.is_active is distinct from old.is_active) then
        raise exception 'Không thể tự đổi vai trò hoặc tự ngưng tài khoản của chính mình';
    end if;
    return new;
end;
$$;

create trigger profiles_guard before update on public.profiles
    for each row execute function public.guard_profile();
