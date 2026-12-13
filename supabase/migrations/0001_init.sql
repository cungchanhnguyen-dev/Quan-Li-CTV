-- =====================================================================
-- S Studio - Quản lý cộng tác viên sự kiện Esports
-- Migration 0001: bảng, trigger nghiệp vụ, Row Level Security, Realtime
-- Chạy một lần trong Supabase SQL Editor (hoặc `supabase db push`).
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. BẢNG
-- ---------------------------------------------------------------------
create table public.profiles (
    id          uuid primary key references auth.users (id) on delete cascade,
    email       text not null,
    full_name   text not null default '',
    phone       text,
    role        text not null default 'ctv' check (role in ('manager', 'ctv')),
    specialty   text,
    avatar_url  text,
    -- Tài khoản mới luôn ở trạng thái chưa kích hoạt cho tới khi quản lý duyệt.
    is_active   boolean not null default false,
    created_at  timestamptz not null default now(),
    updated_at  timestamptz not null default now()
);

create table public.events (
    id                 uuid primary key default gen_random_uuid(),
    name               text not null check (length(trim(name)) > 0),
    category           text not null default 'Sự kiện Esports',
    starts_at          timestamptz not null,
    ends_at            timestamptz not null,
    venue              text not null default '',
    cover_url          text,
    -- Vị trí công việc và số lượng CTV cần: [{"name": "Kỹ thuật âm thanh", "quantity": 2}, ...]
    positions          jsonb not null default '[]'::jsonb,
    response_deadline  timestamptz not null,
    status             text not null default 'scheduled' check (status in ('scheduled', 'cancelled')),
    created_by         uuid references public.profiles (id) on delete set null default auth.uid(),
    created_at         timestamptz not null default now(),
    updated_at         timestamptz not null default now(),
    constraint events_time_order check (ends_at > starts_at),
    constraint events_deadline_before_start check (response_deadline <= starts_at)
);

create table public.invitations (
    id             uuid primary key default gen_random_uuid(),
    event_id       uuid not null references public.events (id) on delete cascade,
    ctv_id         uuid not null references public.profiles (id) on delete cascade,
    position       text not null check (length(trim(position)) > 0),
    status         text not null default 'pending' check (status in ('pending', 'accepted', 'declined')),
    decline_reason text,
    invited_by     uuid references public.profiles (id) on delete set null default auth.uid(),
    sent_at        timestamptz not null default now(),
    responded_at   timestamptz,
    unique (event_id, ctv_id)
);

create table public.notifications (
    id             uuid primary key default gen_random_uuid(),
    user_id        uuid not null references public.profiles (id) on delete cascade,
    type           text not null,
    title          text not null,
    body           text not null default '',
    event_id       uuid references public.events (id) on delete cascade,
    invitation_id  uuid references public.invitations (id) on delete set null,
    is_read        boolean not null default false,
    created_at     timestamptz not null default now()
);

create index invitations_ctv_idx on public.invitations (ctv_id);
create index invitations_event_idx on public.invitations (event_id);
create index notifications_user_idx on public.notifications (user_id, created_at desc);
create index events_starts_idx on public.events (starts_at);

-- ---------------------------------------------------------------------
-- 2. HÀM TIỆN ÍCH
-- ---------------------------------------------------------------------
-- security definer để policy đọc được bảng profiles mà không đệ quy RLS.
create function public.is_manager()
returns boolean
language sql stable security definer set search_path = ''
as $$
    select exists (
        select 1 from public.profiles
        where id = (select auth.uid()) and role = 'manager' and is_active
    );
$$;

create function public.touch_updated_at()
returns trigger language plpgsql set search_path = ''
as $$
begin
    new.updated_at := now();
    return new;
end;
$$;

create trigger profiles_touch before update on public.profiles
    for each row execute function public.touch_updated_at();
create trigger events_touch before update on public.events
    for each row execute function public.touch_updated_at();

-- Tạo profile khi có tài khoản Auth mới. Vai trò LUÔN là 'ctv' và chưa kích hoạt:
-- không tin metadata do client gửi lên, nên tự đăng ký không thể thành quản lý.
create function public.handle_new_user()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
    insert into public.profiles (id, email, full_name)
    values (new.id, coalesce(new.email, ''), coalesce(new.raw_user_meta_data ->> 'full_name', ''));
    return new;
end;
$$;

create trigger on_auth_user_created after insert on auth.users
    for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------
-- 3. LUẬT NGHIỆP VỤ CHO LỜI MỜI
-- ---------------------------------------------------------------------
create function public.guard_invitation()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
    ev public.events;
    target public.profiles;
    acting_as_user boolean := (select auth.uid()) is not null;
begin
    select * into ev from public.events where id = new.event_id;

    if tg_op = 'INSERT' then
        select * into target from public.profiles where id = new.ctv_id;
        if target.role <> 'ctv' or not target.is_active then
            raise exception 'CTV không tồn tại hoặc đã ngưng hoạt động';
        end if;
        if ev.status <> 'scheduled' then
            raise exception 'Giải đấu đã bị hủy, không thể gửi lời mời';
        end if;
        new.status := 'pending';
        new.decline_reason := null;
        new.responded_at := null;
        new.sent_at := now();
        return new;
    end if;

    -- UPDATE bởi CTV: chỉ được phản hồi lời mời đang chờ của chính mình.
    if acting_as_user and not public.is_manager() then
        if old.ctv_id <> (select auth.uid()) then
            raise exception 'Bạn không có quyền với lời mời này';
        end if;
        if new.event_id <> old.event_id or new.ctv_id <> old.ctv_id
           or new.position <> old.position
           or new.invited_by is distinct from old.invited_by then
            raise exception 'Chỉ được cập nhật phản hồi của lời mời';
        end if;
        if old.status <> 'pending' then
            raise exception 'Lời mời này đã được phản hồi';
        end if;
        if new.status not in ('accepted', 'declined') then
            raise exception 'Phản hồi không hợp lệ';
        end if;
        if ev.status <> 'scheduled' then
            raise exception 'Giải đấu đã bị hủy';
        end if;
        if now() > ev.response_deadline then
            raise exception 'Đã quá hạn phản hồi';
        end if;
        if not exists (select 1 from public.profiles where id = old.ctv_id and is_active) then
            raise exception 'Tài khoản đã ngưng hoạt động';
        end if;
        new.sent_at := old.sent_at;
        new.responded_at := now();
        if new.status = 'accepted' then
            new.decline_reason := null;
        else
            new.decline_reason := nullif(trim(coalesce(new.decline_reason, '')), '');
        end if;
        return new;
    end if;

    -- UPDATE bởi quản lý: gửi lại lời mời => trở về trạng thái chờ.
    if new.status = 'pending' and old.status <> 'pending' then
        new.decline_reason := null;
        new.responded_at := null;
        new.sent_at := now();
    end if;
    return new;
end;
$$;

create trigger invitations_guard before insert or update on public.invitations
    for each row execute function public.guard_invitation();

-- ---------------------------------------------------------------------
-- 4. THÔNG BÁO (do trigger tạo, client không tự chèn được)
-- ---------------------------------------------------------------------
create function public.notify_invitation()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
    ev_name text;
    ctv_name text;
    recipient uuid;
begin
    select name into ev_name from public.events where id = new.event_id;

    if tg_op = 'INSERT' or (new.status = 'pending' and old.status <> 'pending') then
        insert into public.notifications (user_id, type, title, body, event_id, invitation_id)
        values (new.ctv_id, 'invitation', 'Lời mời cộng tác mới',
                ev_name || ' · ' || new.position, new.event_id, new.id);
    elsif new.status <> old.status and new.status in ('accepted', 'declined') then
        select full_name into ctv_name from public.profiles where id = new.ctv_id;
        recipient := coalesce(new.invited_by, (select created_by from public.events where id = new.event_id));
        if recipient is not null then
            insert into public.notifications (user_id, type, title, body, event_id, invitation_id)
            values (recipient,
                    case when new.status = 'accepted' then 'response_accepted' else 'response_declined' end,
                    ctv_name || case when new.status = 'accepted' then ' đã đồng ý' else ' đã từ chối' end,
                    ev_name || ' · ' || new.position
                        || case when new.decline_reason is not null then ' · Lý do: ' || new.decline_reason else '' end,
                    new.event_id, new.id);
        end if;
    end if;
    return null;
end;
$$;

create trigger invitations_notify after insert or update on public.invitations
    for each row execute function public.notify_invitation();

create function public.notify_event_cancelled()
returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
    if new.status = 'cancelled' and old.status <> 'cancelled' then
        insert into public.notifications (user_id, type, title, body, event_id, invitation_id)
        select i.ctv_id, 'event_cancelled', 'Giải đấu đã bị hủy', new.name, new.id, i.id
        from public.invitations i
        where i.event_id = new.id and i.status in ('pending', 'accepted');
    end if;
    return null;
end;
$$;

create trigger events_notify_cancel after update on public.events
    for each row execute function public.notify_event_cancelled();

-- ---------------------------------------------------------------------
-- 5. ROW LEVEL SECURITY
-- ---------------------------------------------------------------------
alter table public.profiles      enable row level security;
alter table public.events        enable row level security;
alter table public.invitations   enable row level security;
alter table public.notifications enable row level security;

-- Không có truy cập ẩn danh; mọi thứ yêu cầu đăng nhập.
revoke all on public.profiles, public.events, public.invitations, public.notifications from anon;
revoke all on public.profiles, public.events, public.invitations, public.notifications from authenticated;
grant select, update on public.profiles to authenticated;
grant select, insert, update, delete on public.events to authenticated;
grant select, insert, update, delete on public.invitations to authenticated;
grant select on public.notifications to authenticated;
grant update (is_read) on public.notifications to authenticated;

-- profiles: CTV chỉ đọc hồ sơ của mình; quản lý đọc/sửa tất cả.
create policy profiles_select on public.profiles for select to authenticated
    using (id = (select auth.uid()) or public.is_manager());
create policy profiles_update_manager on public.profiles for update to authenticated
    using (public.is_manager()) with check (public.is_manager());

-- events: quản lý toàn quyền; CTV chỉ đọc giải mình được mời.
create policy events_manager_all on public.events for all to authenticated
    using (public.is_manager()) with check (public.is_manager());
create policy events_select_invited on public.events for select to authenticated
    using (exists (
        select 1 from public.invitations i
        where i.event_id = events.id and i.ctv_id = (select auth.uid())
    ));

-- invitations: quản lý toàn quyền; CTV chỉ đọc lời mời của mình và chỉ cập nhật phản hồi.
create policy invitations_manager_all on public.invitations for all to authenticated
    using (public.is_manager()) with check (public.is_manager());
create policy invitations_select_own on public.invitations for select to authenticated
    using (ctv_id = (select auth.uid()));
create policy invitations_respond_own on public.invitations for update to authenticated
    using (ctv_id = (select auth.uid()) and status = 'pending')
    with check (ctv_id = (select auth.uid()) and status in ('accepted', 'declined'));

-- notifications: mỗi người chỉ đọc và đánh dấu đã đọc thông báo của mình.
create policy notifications_select_own on public.notifications for select to authenticated
    using (user_id = (select auth.uid()));
create policy notifications_update_own on public.notifications for update to authenticated
    using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- ---------------------------------------------------------------------
-- 6. REALTIME (RLS vẫn áp dụng cho sự kiện realtime)
-- ---------------------------------------------------------------------
alter publication supabase_realtime add table public.profiles;
alter publication supabase_realtime add table public.events;
alter publication supabase_realtime add table public.invitations;
alter publication supabase_realtime add table public.notifications;
