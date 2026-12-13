-- =====================================================================
-- Studio - Migration 0011: quản lý thiết bị Studio
-- Chạy sau 0010_ctv_avatars.sql.
--
-- Năm bảng, chỉ quản lý đang hoạt động đọc / ghi được (CTV và người chưa đăng nhập không thấy gì):
--   assets                  danh mục tài sản - mỗi thiết bị có serial một dòng (số lượng 1); thiết bị không serial
--                           (dây cáp, chân máy...) quản lý theo nhóm với số lượng > 1
--   equipment_events        sự kiện dùng thiết bị (mã EVT-<năm>-<số>)
--   equipment_reservations  thiết bị được giữ trước cho một sự kiện
--   equipment_moves         phiếu xuất - nhập: nhật ký CHỈ THÊM, không sửa / xóa (trừ tích "xác nhận bàn giao")
--   equipment_checks        kiểm kê - bảo trì
--
-- Số đang mang đi (assets.out_quantity) và trạng thái trong kho / đang mang đi / đang sửa (assets.status) do phiếu
-- xuất - nhập tự cập nhật; client không ghi thẳng được hai cột này.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Danh mục tài sản
-- ---------------------------------------------------------------------
create table public.assets (
    id             uuid primary key default gen_random_uuid(),
    code           text not null,                      -- mã tài sản, ví dụ CAM-001 (luôn viết hoa)
    name           text not null,
    category       text,                               -- nhóm tài sản: Camera, Âm thanh, Ánh sáng...
    brand_model    text,
    serial         text,
    unit           text not null default 'Cái',
    quantity       integer not null default 1 check (quantity >= 1),
    out_quantity   integer not null default 0 check (out_quantity >= 0),  -- đang mang đi / đang sửa (do phiếu cập nhật)
    location       text,                               -- vị trí lưu
    department     text,                               -- bộ phận quản lý
    keeper         text,                               -- người phụ trách
    condition      text not null default 'good' check (condition in ('good', 'check', 'broken', 'disposed')),
    status         text not null default 'in_stock' check (status in ('in_stock', 'out', 'repair')),
    is_lost        boolean not null default false,     -- quản lý đánh dấu thất lạc
    purchase_date  date,
    purchase_value numeric(14, 0) check (purchase_value >= 0),
    notes          text,                               -- phụ kiện đi kèm / ghi chú
    created_at     timestamptz not null default now(),
    updated_at     timestamptz not null default now()
);
create unique index assets_code_key on public.assets (code);

create function public.guard_asset()
returns trigger language plpgsql set search_path = ''
as $$
begin
    new.code := upper(btrim(coalesce(new.code, '')));
    new.name := btrim(coalesce(new.name, ''));
    if new.code = '' then
        raise exception 'Chưa nhập mã tài sản';
    end if;
    if new.name = '' then
        raise exception 'Chưa nhập tên thiết bị';
    end if;
    if exists (select 1 from public.assets a where a.code = new.code and a.id <> new.id) then
        raise exception 'Mã tài sản % đã được dùng cho thiết bị khác', new.code;
    end if;
    if tg_op = 'INSERT' then
        new.out_quantity := 0;
        new.status := 'in_stock';
    elsif pg_trigger_depth() = 1 then
        -- Sửa trực tiếp từ client: số đang mang đi và trạng thái chỉ đổi qua phiếu xuất - nhập.
        new.out_quantity := old.out_quantity;
        new.status := old.status;
    end if;
    if new.quantity < new.out_quantity then
        raise exception 'Số lượng không được nhỏ hơn số đang mang đi (%)', new.out_quantity;
    end if;
    return new;
end;
$$;

create trigger assets_guard before insert or update on public.assets
    for each row execute function public.guard_asset();
create trigger assets_touch before update on public.assets
    for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------
-- Sự kiện dùng thiết bị
-- ---------------------------------------------------------------------
create table public.equipment_events (
    id             uuid primary key default gen_random_uuid(),
    code           text not null default '',           -- để trống khi tạo: tự sinh EVT-<năm>-<số thứ tự>
    name           text not null,
    location       text,
    depart_date    date not null,
    return_date    date not null,                      -- ngày về dự kiến
    requester      text,
    approver       text,
    equipment_lead text,                               -- người phụ trách thiết bị
    prep_status    text not null default 'new'
                   check (prep_status in ('new', 'preparing', 'ready', 'out', 'returned', 'cancelled')),
    notes          text,
    created_at     timestamptz not null default now(),
    updated_at     timestamptz not null default now()
);
create unique index equipment_events_code_key on public.equipment_events (code);

create function public.guard_equipment_event()
returns trigger language plpgsql set search_path = ''
as $$
declare
    prefix text;
begin
    new.name := btrim(coalesce(new.name, ''));
    new.code := upper(btrim(coalesce(new.code, '')));
    if new.name = '' then
        raise exception 'Chưa nhập tên sự kiện';
    end if;
    if new.return_date < new.depart_date then
        raise exception 'Ngày về dự kiến phải từ ngày đi trở về sau';
    end if;
    if new.code = '' then
        prefix := 'EVT-' || to_char(new.depart_date, 'YYYY') || '-';
        -- Khóa để hai người tạo cùng lúc không nhận trùng số.
        lock table public.equipment_events in share row exclusive mode;
        select prefix || lpad((coalesce(max(substring(e.code from '(\d+)$')::integer), 0) + 1)::text, 3, '0')
          into new.code
          from public.equipment_events e
         where e.code ~ ('^' || prefix || '\d+$');
    elsif exists (select 1 from public.equipment_events e where e.code = new.code and e.id <> new.id) then
        raise exception 'Mã sự kiện % đã được dùng', new.code;
    end if;
    return new;
end;
$$;

create trigger equipment_events_guard before insert or update on public.equipment_events
    for each row execute function public.guard_equipment_event();
create trigger equipment_events_touch before update on public.equipment_events
    for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------
-- Giữ thiết bị cho sự kiện (trước ngày xuất kho)
-- ---------------------------------------------------------------------
create table public.equipment_reservations (
    id         uuid primary key default gen_random_uuid(),
    event_id   uuid not null references public.equipment_events (id) on delete cascade,
    asset_id   uuid not null references public.assets (id) on delete cascade,
    quantity   integer not null default 1 check (quantity >= 1),
    created_at timestamptz not null default now(),
    unique (event_id, asset_id)
);
create index equipment_reservations_asset on public.equipment_reservations (asset_id);

-- Một thiết bị không được giữ quá số lượng của nó cho các sự kiện trùng ngày (bỏ qua sự kiện đã trả đủ / đã hủy).
create function public.guard_equipment_reservation()
returns trigger language plpgsql set search_path = ''
as $$
declare
    a     public.assets;
    ev    public.equipment_events;
    taken integer;
    clash text;
begin
    select * into a from public.assets where id = new.asset_id;
    select * into ev from public.equipment_events where id = new.event_id;
    if a.id is null or ev.id is null then
        raise exception 'Không tìm thấy thiết bị hoặc sự kiện';
    end if;
    if a.is_lost or a.condition = 'disposed' then
        raise exception 'Thiết bị % đã thanh lý hoặc đang thất lạc, không giữ được', a.code;
    end if;
    select coalesce(sum(r.quantity), 0), string_agg(e.code, ', ' order by e.depart_date)
      into taken, clash
      from public.equipment_reservations r
      join public.equipment_events e on e.id = r.event_id
     where r.asset_id = new.asset_id and r.id <> new.id and r.event_id <> new.event_id
       and e.prep_status not in ('returned', 'cancelled')
       and e.depart_date <= ev.return_date and e.return_date >= ev.depart_date;
    if new.quantity > a.quantity then
        raise exception 'Thiết bị % chỉ có số lượng %', a.code, a.quantity;
    end if;
    if taken + new.quantity > a.quantity then
        raise exception 'Thiết bị % chỉ còn % cho khoảng ngày này (đã giữ cho %)', a.code, greatest(a.quantity - taken, 0), clash;
    end if;
    return new;
end;
$$;

create trigger equipment_reservations_guard before insert or update on public.equipment_reservations
    for each row execute function public.guard_equipment_reservation();

-- ---------------------------------------------------------------------
-- Phiếu xuất - nhập: mỗi lần xuất / trả / chuyển kho / đưa sửa là một dòng mới
-- ---------------------------------------------------------------------
create table public.equipment_moves (
    id               uuid primary key default gen_random_uuid(),
    code             text not null default '',          -- tự sinh PX-<năm>-<số thứ tự trong năm>
    happened_at      timestamptz not null default now(),-- ngày giờ giao dịch (với phiếu Trả: ngày giờ trả thực tế)
    event_id         uuid references public.equipment_events (id) on delete restrict,
    kind             text not null check (kind in ('out', 'return', 'transfer', 'repair')),
    asset_id         uuid not null references public.assets (id) on delete restrict,
    quantity         integer not null default 1 check (quantity >= 1),
    giver            text,                              -- người giao
    receiver         text,                              -- người nhận / người đang giữ
    condition_out    text check (condition_out in ('good', 'check', 'broken', 'disposed')),
    accessories_out  text,
    condition_in     text check (condition_in in ('good', 'check', 'broken', 'disposed')),
    missing_quantity integer not null default 0 check (missing_quantity >= 0),  -- trong số trả lại: thiếu / hỏng
    checker          text,                              -- người kiểm nhận
    to_location      text,                              -- phiếu Chuyển kho: vị trí chuyển đến
    confirmed        boolean not null default false,    -- xác nhận bàn giao
    notes            text,                              -- ghi chú, hướng xử lý nếu hỏng / mất
    created_at       timestamptz not null default now(),
    check (missing_quantity <= quantity)
);
create unique index equipment_moves_code_key on public.equipment_moves (code);
create index equipment_moves_asset on public.equipment_moves (asset_id);
create index equipment_moves_event on public.equipment_moves (event_id);

create function public.apply_equipment_move()
returns trigger language plpgsql set search_path = ''
as $$
declare
    a      public.assets;
    prefix text;
begin
    select * into a from public.assets where id = new.asset_id for update;
    if a.id is null then
        raise exception 'Không tìm thấy thiết bị';
    end if;
    -- Mã phiếu đánh số liên tục trong năm (phiếu bị từ chối không làm nhảy số). Khóa để hai người lập phiếu cùng lúc
    -- không nhận trùng số.
    prefix := 'PX-' || to_char(new.happened_at at time zone 'Asia/Ho_Chi_Minh', 'YYYY') || '-';
    perform pg_advisory_xact_lock(hashtext('public.equipment_moves.code'));
    select prefix || lpad((coalesce(max(substring(m.code from '(\d+)$')::integer), 0) + 1)::text, 4, '0')
      into new.code
      from public.equipment_moves m
     where m.code ~ ('^' || prefix || '\d+$');

    if new.kind in ('out', 'repair') then
        if a.is_lost then
            raise exception 'Thiết bị % đang được đánh dấu thất lạc', a.code;
        end if;
        if a.condition = 'disposed' then
            raise exception 'Thiết bị % đã thanh lý', a.code;
        end if;
        if new.quantity > a.quantity - a.out_quantity then
            raise exception 'Thiết bị % chỉ còn % trong kho', a.code, a.quantity - a.out_quantity;
        end if;
        update public.assets
           set out_quantity = out_quantity + new.quantity,
               status = case when new.kind = 'repair' then 'repair' else 'out' end
         where id = a.id;
    elsif new.kind = 'return' then
        if new.quantity > a.out_quantity then
            raise exception 'Thiết bị % chỉ đang ở ngoài kho %, không trả được %', a.code, a.out_quantity, new.quantity;
        end if;
        update public.assets
           set out_quantity = out_quantity - new.quantity,
               status = case when out_quantity - new.quantity = 0 then 'in_stock' else status end,
               condition = coalesce(new.condition_in, condition)
         where id = a.id;
    else
        new.to_location := btrim(coalesce(new.to_location, ''));
        if new.to_location = '' then
            raise exception 'Chưa nhập vị trí chuyển đến';
        end if;
        update public.assets set location = new.to_location where id = a.id;
    end if;
    return new;
end;
$$;

create trigger equipment_moves_apply before insert on public.equipment_moves
    for each row execute function public.apply_equipment_move();

-- Sau khi tạo, phiếu chỉ được tích "xác nhận bàn giao" (quyền UPDATE bên dưới chỉ mở đúng cột confirmed).
create function public.guard_equipment_move_update()
returns trigger language plpgsql set search_path = ''
as $$
begin
    if old.confirmed then
        raise exception 'Phiếu % đã được xác nhận bàn giao', old.code;
    end if;
    if not new.confirmed then
        raise exception 'Phiếu chỉ được tích xác nhận bàn giao, không sửa nội dung khác';
    end if;
    return new;
end;
$$;

create trigger equipment_moves_guard_update before update on public.equipment_moves
    for each row execute function public.guard_equipment_move_update();

-- ---------------------------------------------------------------------
-- Kiểm kê - bảo trì
-- ---------------------------------------------------------------------
create table public.equipment_checks (
    id               uuid primary key default gen_random_uuid(),
    checked_on       date not null default current_date,
    asset_id         uuid not null references public.assets (id) on delete cascade,
    checker          text,
    actual_condition text not null check (actual_condition in ('good', 'check', 'broken', 'disposed')),
    discrepancy      text,                              -- chênh lệch so với sổ
    repair_content   text,
    repair_cost      numeric(14, 0) check (repair_cost >= 0),
    next_check_on    date,
    notes            text,
    created_at       timestamptz not null default now(),
    updated_at       timestamptz not null default now()
);
create index equipment_checks_asset on public.equipment_checks (asset_id);

-- Lần kiểm kê mới nhất của một thiết bị cập nhật "tình trạng" trong danh mục tài sản.
create function public.apply_equipment_check()
returns trigger language plpgsql set search_path = ''
as $$
begin
    if not exists (select 1 from public.equipment_checks c
                    where c.asset_id = new.asset_id and c.id <> new.id and c.checked_on > new.checked_on) then
        update public.assets set condition = new.actual_condition where id = new.asset_id;
    end if;
    return new;
end;
$$;

create trigger equipment_checks_apply after insert on public.equipment_checks
    for each row execute function public.apply_equipment_check();
create trigger equipment_checks_touch before update on public.equipment_checks
    for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------
-- Quyền: chỉ quản lý
-- ---------------------------------------------------------------------
alter table public.assets enable row level security;
alter table public.equipment_events enable row level security;
alter table public.equipment_reservations enable row level security;
alter table public.equipment_moves enable row level security;
alter table public.equipment_checks enable row level security;

revoke all on public.assets, public.equipment_events, public.equipment_reservations, public.equipment_moves,
              public.equipment_checks from anon, authenticated;
grant select, insert, update, delete on public.assets, public.equipment_events, public.equipment_reservations,
                                        public.equipment_checks to authenticated;
grant select, insert on public.equipment_moves to authenticated;
grant update (confirmed) on public.equipment_moves to authenticated;

create policy assets_manager_all on public.assets for all to authenticated
    using (public.is_manager()) with check (public.is_manager());
create policy equipment_events_manager_all on public.equipment_events for all to authenticated
    using (public.is_manager()) with check (public.is_manager());
create policy equipment_reservations_manager_all on public.equipment_reservations for all to authenticated
    using (public.is_manager()) with check (public.is_manager());
create policy equipment_checks_manager_all on public.equipment_checks for all to authenticated
    using (public.is_manager()) with check (public.is_manager());
create policy equipment_moves_manager_select on public.equipment_moves for select to authenticated
    using (public.is_manager());
create policy equipment_moves_manager_insert on public.equipment_moves for insert to authenticated
    with check (public.is_manager());
create policy equipment_moves_manager_confirm on public.equipment_moves for update to authenticated
    using (public.is_manager()) with check (public.is_manager());

alter publication supabase_realtime add table public.assets;
alter publication supabase_realtime add table public.equipment_events;
alter publication supabase_realtime add table public.equipment_reservations;
alter publication supabase_realtime add table public.equipment_moves;
alter publication supabase_realtime add table public.equipment_checks;
