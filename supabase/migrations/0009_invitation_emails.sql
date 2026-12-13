-- =====================================================================
-- Studio - Migration 0009: gửi lời mời qua email, CTV phản hồi bằng liên kết trong thư
-- Chạy sau 0008_ctv_contact_email.sql.
--
-- Luồng:
--   1. Quản lý gửi lời mời trong ứng dụng (bảng invitations, như cũ).
--   2. Ứng dụng gọi dịch vụ gửi thư (Edge Function "send-invitation-emails"; trên máy thử là dev/local-backend).
--      Dịch vụ gọi prepare_invitation_emails() bằng phiên của quản lý để lấy nội dung thư đã soạn sẵn,
--      gửi thư đi rồi gọi mark_invitation_email() để ghi kết quả.
--   3. Thư chứa liên kết tới trang phản hồi (web/respond.html) kèm một mã bí mật riêng cho từng lời mời.
--      Trang đó không cần đăng nhập: nó gọi invitation_by_token() để hiện lời mời và respond_by_token()
--      để ghi phản hồi. Phản hồi đi qua đúng bảng invitations nên quản lý nhận thông báo như khi CTV
--      phản hồi trong ứng dụng.
--
-- Ai có mã trong thư thì phản hồi được lời mời đó (và chỉ lời mời đó), nên mã chỉ nằm trong thư gửi cho CTV;
-- CTV không đọc được bảng invitation_emails, người chưa đăng nhập không đọc được bảng nào.
-- Giờ trong thư và trên trang phản hồi tính theo giờ Việt Nam (Asia/Ho_Chi_Minh).
-- =====================================================================

create table public.invitation_emails (
    invitation_id uuid primary key references public.invitations (id) on delete cascade,
    token         uuid not null unique default gen_random_uuid(),
    to_email      text,
    -- queued: đã soạn, đang chờ dịch vụ gửi thư · sent: đã gửi · failed: gửi lỗi · no_email: CTV chưa có email
    status        text not null default 'queued' check (status in ('queued', 'sent', 'failed', 'no_email')),
    detail        text,
    updated_at    timestamptz not null default now()
);

alter table public.invitation_emails enable row level security;
revoke all on public.invitation_emails from anon, authenticated;
-- Chỉ đọc, và chỉ quản lý; mọi thao tác ghi đi qua các hàm bên dưới.
grant select on public.invitation_emails to authenticated;
create policy invitation_emails_select_manager on public.invitation_emails for select to authenticated
    using (public.is_manager());

-- ---------------------------------------------------------------------
-- Hàm phụ (chỉ các hàm security definer bên dưới gọi)
-- ---------------------------------------------------------------------
create function public.html_escape(value text)
returns text
language sql immutable set search_path = ''
as $$
    select replace(replace(replace(replace(coalesce(value, ''), '&', '&amp;'), '<', '&lt;'), '>', '&gt;'), '"', '&quot;');
$$;

-- "24.12.2026, 09:00 – 18:00" hoặc "09:00 24.12.2026 – 18:00 26.12.2026" với giải nhiều ngày.
create function public.event_time_text(starts timestamptz, ends timestamptz)
returns text
language sql stable set search_path = ''
as $$
    select case
        when (starts at time zone 'Asia/Ho_Chi_Minh')::date = (ends at time zone 'Asia/Ho_Chi_Minh')::date
        then to_char(starts at time zone 'Asia/Ho_Chi_Minh', 'DD.MM.YYYY') || ', '
             || to_char(starts at time zone 'Asia/Ho_Chi_Minh', 'HH24:MI') || ' – '
             || to_char(ends at time zone 'Asia/Ho_Chi_Minh', 'HH24:MI')
        else to_char(starts at time zone 'Asia/Ho_Chi_Minh', 'HH24:MI DD.MM.YYYY') || ' – '
             || to_char(ends at time zone 'Asia/Ho_Chi_Minh', 'HH24:MI DD.MM.YYYY')
    end;
$$;

-- ---------------------------------------------------------------------
-- Soạn thư mời cho các lời mời đang chờ phản hồi. Trả về mảng JSON:
--   [{ "invitation_id", "to", "subject", "html", "text" }, ...]   ("to" = null khi CTV chưa có email)
-- link_base là địa chỉ trang phản hồi, ví dụ https://ten-mien/respond.html
-- ---------------------------------------------------------------------
create function public.prepare_invitation_emails(ids uuid[], link_base text)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
    item record;
    mail_token uuid;
    link text;
    time_text text;
    deadline_text text;
    sender text;
    result jsonb := '[]'::jsonb;
begin
    if not public.is_manager() then
        raise exception 'Chỉ quản lý mới gửi được email mời cộng tác viên.' using errcode = '42501';
    end if;
    if coalesce(link_base, '') !~ '^https?://[^[:space:]"<>]+$' then
        raise exception 'Địa chỉ trang phản hồi không hợp lệ.';
    end if;
    select nullif(trim(full_name), '') into sender from public.profiles where id = (select auth.uid());

    for item in
        select i.id, i.position, e.name as event_name, e.venue, e.starts_at, e.ends_at, e.response_deadline,
               p.full_name,
               -- Email của CTV: email đăng nhập, hoặc email liên hệ khi CTV chưa có tài khoản (xem 0008).
               nullif(trim(case when p.email like '%.invalid' then coalesce(p.contact_email, '') else p.email end), '') as to_email
          from public.invitations i
          join public.events e on e.id = i.event_id
          join public.profiles p on p.id = i.ctv_id
         where i.id = any (ids) and i.status = 'pending' and e.status = 'scheduled'
         order by i.sent_at, i.id
    loop
        -- Gửi lại (mời lại) vẫn dùng mã cũ của lời mời đó.
        insert into public.invitation_emails (invitation_id, to_email, status)
        values (item.id, item.to_email, case when item.to_email is null then 'no_email' else 'queued' end)
        on conflict (invitation_id) do update
            set to_email = excluded.to_email, status = excluded.status, detail = null, updated_at = now()
        returning token into mail_token;

        if item.to_email is null then
            result := result || jsonb_build_object('invitation_id', item.id, 'to', null);
            continue;
        end if;

        link := link_base || '?t=' || mail_token::text;
        time_text := public.event_time_text(item.starts_at, item.ends_at);
        deadline_text := to_char(item.response_deadline at time zone 'Asia/Ho_Chi_Minh', 'HH24:MI DD.MM.YYYY');

        result := result || jsonb_build_object(
            'invitation_id', item.id,
            'to', item.to_email,
            'subject', 'Lời mời cộng tác: ' || item.event_name || ' · ' || item.position,
            'text',
                'Chào ' || item.full_name || ',' || E'\n\n'
                || coalesce(sender, 'Studio') || ' mời bạn cộng tác tại giải "' || item.event_name || '".' || E'\n\n'
                || 'Vị trí: ' || item.position || E'\n'
                || 'Thời gian: ' || time_text || E'\n'
                || 'Địa điểm: ' || coalesce(nullif(trim(item.venue), ''), '(chưa có)') || E'\n'
                || 'Hạn phản hồi: ' || deadline_text || E'\n\n'
                || 'Đồng ý tham gia: ' || link || '&a=accept' || E'\n'
                || 'Từ chối: ' || link || '&a=decline' || E'\n\n'
                || 'Liên kết mở trang xác nhận; phản hồi chỉ được ghi nhận sau khi bạn bấm xác nhận trên trang đó.' || E'\n'
                || 'Liên kết này dành riêng cho bạn, vui lòng không chuyển tiếp cho người khác.',
            'html',
                '<div style="margin:0;padding:24px 12px;background:#f5f8fd;font-family:''Segoe UI'',Roboto,Arial,sans-serif;color:#101c3d">'
                || '<div style="max-width:520px;margin:0 auto;background:#ffffff;border:1px solid #d8e0ee;border-radius:14px;padding:28px">'
                || '<div style="font-size:12px;letter-spacing:1px;color:#4b5874;font-weight:600">STUDIO · LỜI MỜI CỘNG TÁC</div>'
                || '<div style="font-size:22px;font-weight:700;margin:10px 0 18px;line-height:1.3">' || public.html_escape(item.event_name) || '</div>'
                || '<p style="font-size:15px;line-height:1.6;margin:0 0 16px">Chào ' || public.html_escape(item.full_name) || ',<br>'
                || public.html_escape(coalesce(sender, 'Studio')) || ' mời bạn cộng tác tại giải này với vị trí <b>'
                || public.html_escape(item.position) || '</b>.</p>'
                || '<table style="width:100%;border-collapse:collapse;font-size:14px;line-height:1.5;margin:0 0 22px">'
                || '<tr><td style="padding:7px 0;color:#4b5874;width:120px;border-top:1px solid #e6ebf4">Thời gian</td>'
                || '<td style="padding:7px 0;border-top:1px solid #e6ebf4">' || public.html_escape(time_text) || '</td></tr>'
                || '<tr><td style="padding:7px 0;color:#4b5874;border-top:1px solid #e6ebf4">Địa điểm</td>'
                || '<td style="padding:7px 0;border-top:1px solid #e6ebf4">' || public.html_escape(coalesce(nullif(trim(item.venue), ''), '(chưa có)')) || '</td></tr>'
                || '<tr><td style="padding:7px 0;color:#4b5874;border-top:1px solid #e6ebf4">Vị trí</td>'
                || '<td style="padding:7px 0;border-top:1px solid #e6ebf4">' || public.html_escape(item.position) || '</td></tr>'
                || '<tr><td style="padding:7px 0;color:#4b5874;border-top:1px solid #e6ebf4;border-bottom:1px solid #e6ebf4">Hạn phản hồi</td>'
                || '<td style="padding:7px 0;border-top:1px solid #e6ebf4;border-bottom:1px solid #e6ebf4"><b>' || public.html_escape(deadline_text) || '</b></td></tr>'
                || '</table>'
                || '<a href="' || public.html_escape(link || '&a=accept') || '" style="display:inline-block;background:#1f9d62;color:#ffffff;'
                || 'text-decoration:none;font-size:15px;font-weight:600;padding:12px 22px;border-radius:10px;margin:0 8px 8px 0">Đồng ý tham gia</a>'
                || '<a href="' || public.html_escape(link || '&a=decline') || '" style="display:inline-block;background:#ffffff;color:#c93a3a;'
                || 'text-decoration:none;font-size:15px;font-weight:600;padding:11px 22px;border-radius:10px;border:1px solid #e3b4b4;margin:0 0 8px 0">Từ chối</a>'
                || '<p style="font-size:12px;line-height:1.6;color:#4b5874;margin:18px 0 0">Nút sẽ mở trang xác nhận; phản hồi chỉ được ghi nhận sau khi bạn bấm xác nhận trên trang đó. '
                || 'Liên kết này dành riêng cho bạn, vui lòng không chuyển tiếp cho người khác.</p>'
                || '</div></div>');
    end loop;
    return result;
end;
$$;

-- Dịch vụ gửi thư ghi lại kết quả: 'sent' hoặc 'failed' (kèm mô tả lỗi).
create function public.mark_invitation_email(invitation uuid, new_status text, new_detail text default null)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
    if not public.is_manager() then
        raise exception 'Chỉ quản lý mới ghi được trạng thái email mời.' using errcode = '42501';
    end if;
    if new_status not in ('sent', 'failed') then
        raise exception 'Trạng thái email không hợp lệ.';
    end if;
    update public.invitation_emails
       set status = new_status, detail = left(new_detail, 300), updated_at = now()
     where invitation_id = invitation;
end;
$$;

-- ---------------------------------------------------------------------
-- Trang phản hồi (không đăng nhập) đọc lời mời bằng mã trong thư. Mã sai hoặc lời mời đã bị thu hồi: trả về null.
-- state: open (còn phản hồi được) | answered | cancelled | expired | inactive
-- ---------------------------------------------------------------------
create function public.invitation_by_token(mail_token uuid)
returns jsonb
language sql stable security definer set search_path = ''
as $$
    select jsonb_build_object(
               'ctv_name', p.full_name,
               'event_name', e.name,
               'time_text', public.event_time_text(e.starts_at, e.ends_at),
               'venue', e.venue,
               'position', i.position,
               'deadline_text', to_char(e.response_deadline at time zone 'Asia/Ho_Chi_Minh', 'HH24:MI DD.MM.YYYY'),
               'status', i.status,
               'decline_reason', i.decline_reason,
               'state', case when e.status <> 'scheduled' then 'cancelled'
                             when i.status <> 'pending' then 'answered'
                             when now() > e.response_deadline then 'expired'
                             when not p.is_active then 'inactive'
                             else 'open' end)
      from public.invitation_emails m
      join public.invitations i on i.id = m.invitation_id
      join public.events e on e.id = i.event_id
      join public.profiles p on p.id = i.ctv_id
     where m.token = mail_token;
$$;

-- Ghi phản hồi bằng mã trong thư, cùng luật với phản hồi trong ứng dụng (guard_invitation trong 0001):
-- chỉ lời mời đang chờ, giải chưa hủy, còn hạn, CTV còn hoạt động. Trả về lời mời sau khi ghi.
create function public.respond_by_token(mail_token uuid, answer text, reason text default null)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
    inv public.invitations;
    ev public.events;
begin
    if answer is null or answer not in ('accepted', 'declined') then
        raise exception 'Phản hồi không hợp lệ';
    end if;
    select i.* into inv
      from public.invitations i
      join public.invitation_emails m on m.invitation_id = i.id
     where m.token = mail_token
       for update of i;
    if not found then
        raise exception 'Lời mời không còn hiệu lực';
    end if;
    select * into ev from public.events where id = inv.event_id;
    if ev.status <> 'scheduled' then
        raise exception 'Giải đấu đã bị hủy';
    end if;
    if inv.status <> 'pending' then
        raise exception 'Lời mời này đã được phản hồi';
    end if;
    if now() > ev.response_deadline then
        raise exception 'Đã quá hạn phản hồi';
    end if;
    if not exists (select 1 from public.profiles where id = inv.ctv_id and is_active) then
        raise exception 'Tài khoản đã ngưng hoạt động';
    end if;

    -- Trigger invitations_notify báo cho quản lý như khi CTV phản hồi trong ứng dụng.
    update public.invitations
       set status = answer,
           decline_reason = case when answer = 'declined' then nullif(left(trim(coalesce(reason, '')), 300), '') end,
           responded_at = now()
     where id = inv.id;

    return public.invitation_by_token(mail_token);
end;
$$;

revoke execute on function public.html_escape(text) from public, anon, authenticated;
revoke execute on function public.event_time_text(timestamptz, timestamptz) from public, anon, authenticated;
revoke execute on function public.prepare_invitation_emails(uuid[], text) from public, anon;
revoke execute on function public.mark_invitation_email(uuid, text, text) from public, anon;
grant execute on function public.prepare_invitation_emails(uuid[], text) to authenticated;
grant execute on function public.mark_invitation_email(uuid, text, text) to authenticated;
-- Hai hàm của trang phản hồi: gọi được bằng anon key, việc được phép hay không do mã trong thư quyết định.
revoke execute on function public.invitation_by_token(uuid) from public;
revoke execute on function public.respond_by_token(uuid, text, text) from public;
grant execute on function public.invitation_by_token(uuid) to anon, authenticated;
grant execute on function public.respond_by_token(uuid, text, text) to anon, authenticated;
