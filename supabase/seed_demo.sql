-- =====================================================================
-- DỮ LIỆU DEMO - KHÔNG chạy trên môi trường production.
--
-- Điều kiện: đã tạo sẵn các tài khoản đăng nhập (Supabase Dashboard > Authentication > Users > Add user,
-- bật "Auto Confirm User"; hoặc backend cục bộ tự tạo khi chạy `server.py --seed-demo`):
--     manager@sstudio.demo                      -> quản lý
--     ctv01@sstudio.demo ... ctv24@sstudio.demo -> cộng tác viên (tạo bao nhiêu dùng bấy nhiêu, tối thiểu ctv01..ctv03)
--
-- File này chỉ: đặt vai trò/hồ sơ cho các tài khoản trên, tạo 5 giải đấu mẫu và lời mời mẫu cho giải đầu tiên.
-- Chạy lại nhiều lần không tạo trùng. Mọi con số trên dashboard đều được đếm từ các dòng thật này.
-- =====================================================================

update public.profiles
set role = 'manager', is_active = true, full_name = 'Nguyễn Hải Đăng', phone = '0901 000 001'
where email = 'manager@sstudio.demo';

update public.profiles p
set full_name = d.full_name, specialty = d.specialty, phone = d.phone, is_active = true
from (values
    ('ctv01@sstudio.demo', 'Lê Minh Anh',        'Kỹ thuật âm thanh', '0902 000 001'),
    ('ctv02@sstudio.demo', 'Trần Quốc Bảo',      'Quay phim',         '0902 000 002'),
    ('ctv03@sstudio.demo', 'Phạm Hoàng Long',    'Hỗ trợ sân khấu',   '0902 000 003'),
    ('ctv04@sstudio.demo', 'Nguyễn Thu Hà',      'MC / Bình luận',    '0902 000 004'),
    ('ctv05@sstudio.demo', 'Võ Đức Huy',         'Ánh sáng',          '0902 000 005'),
    ('ctv06@sstudio.demo', 'Đặng Gia Khang',     'Trọng tài',         '0902 000 006'),
    ('ctv07@sstudio.demo', 'Bùi Ngọc Lan',       'Hậu cần',           '0902 000 007'),
    ('ctv08@sstudio.demo', 'Hoàng Tuấn Kiệt',    'Kỹ thuật âm thanh', '0902 000 008'),
    ('ctv09@sstudio.demo', 'Đỗ Khánh Linh',      'Quay phim',         '0902 000 009'),
    ('ctv10@sstudio.demo', 'Ngô Thanh Tùng',     'Hỗ trợ sân khấu',   '0902 000 010'),
    ('ctv11@sstudio.demo', 'Dương Mỹ Duyên',     'MC / Bình luận',    '0902 000 011'),
    ('ctv12@sstudio.demo', 'Lý Nhật Nam',        'Ánh sáng',          '0902 000 012'),
    ('ctv13@sstudio.demo', 'Phan Bảo Ngọc',      'Trọng tài',         '0902 000 013'),
    ('ctv14@sstudio.demo', 'Trịnh Công Sơn',     'Hậu cần',           '0902 000 014'),
    ('ctv15@sstudio.demo', 'Vũ Hải Yến',         'Quay phim',         '0902 000 015'),
    ('ctv16@sstudio.demo', 'Mai Quang Vinh',     'Hỗ trợ sân khấu',   '0902 000 016'),
    ('ctv17@sstudio.demo', 'Tạ Phương Thảo',     'Hậu cần',           '0902 000 017'),
    ('ctv18@sstudio.demo', 'Châu Minh Trí',      'Kỹ thuật âm thanh', '0902 000 018'),
    ('ctv19@sstudio.demo', 'Lâm Tường Vy',       'MC / Bình luận',    '0902 000 019'),
    ('ctv20@sstudio.demo', 'Đinh Trọng Nghĩa',   'Trọng tài',         '0902 000 020'),
    ('ctv21@sstudio.demo', 'Hồ Anh Thư',         'Hậu cần',           '0902 000 021'),
    ('ctv22@sstudio.demo', 'Cao Việt Hoàng',     'Ánh sáng',          '0902 000 022'),
    ('ctv23@sstudio.demo', 'Quách Bích Trâm',    'Quay phim',         '0902 000 023'),
    ('ctv24@sstudio.demo', 'Tô Gia Bảo',         'Hỗ trợ sân khấu',   '0902 000 024')
) as d (email, full_name, specialty, phone)
where p.email = d.email;

do $$
declare
    manager_id uuid := (select id from public.profiles where email = 'manager@sstudio.demo');
    final_id uuid;
    showmatch_id uuid;
begin
    if manager_id is null then
        raise exception 'Chưa có tài khoản manager@sstudio.demo - hãy tạo tài khoản trước khi chạy seed';
    end if;

    select id into final_id from public.events where name = 'Chung kết Liên Quân Mobile';
    if final_id is null then
        insert into public.events (name, category, starts_at, ends_at, venue, response_deadline, positions, created_by)
        values ('Chung kết Liên Quân Mobile', 'Sự kiện Esports',
                '2026-12-12 08:00+07', '2026-12-12 21:00+07', 'Nhà thi đấu Phú Thọ', '2026-12-10 18:00+07',
                '[{"name": "Kỹ thuật âm thanh", "quantity": 3}, {"name": "Quay phim", "quantity": 4},
                  {"name": "Hỗ trợ sân khấu", "quantity": 4}, {"name": "MC / Bình luận", "quantity": 3},
                  {"name": "Ánh sáng", "quantity": 3}, {"name": "Trọng tài", "quantity": 3},
                  {"name": "Hậu cần", "quantity": 4}]'::jsonb,
                manager_id)
        returning id into final_id;

        -- Mời toàn bộ CTV demo theo đúng chuyên môn.
        insert into public.invitations (event_id, ctv_id, position, invited_by)
        select final_id, p.id, p.specialty, manager_id
        from public.profiles p
        where p.role = 'ctv' and p.is_active and p.email like 'ctv__@sstudio.demo';

        -- Phản hồi mẫu: ctv01 còn chờ (để thử bấm Đồng ý/Từ chối trên app), 16 người đồng ý, 4 người từ chối.
        update public.invitations i set status = 'accepted', responded_at = now()
        from public.profiles p
        where i.event_id = final_id and i.ctv_id = p.id
          and p.email between 'ctv02@sstudio.demo' and 'ctv17@sstudio.demo';

        update public.invitations i set status = 'declined', responded_at = now(), decline_reason = 'Bận lịch cá nhân'
        from public.profiles p
        where i.event_id = final_id and i.ctv_id = p.id
          and p.email between 'ctv18@sstudio.demo' and 'ctv21@sstudio.demo';
    end if;

    -- Giải thứ hai trùng giờ với giải trên: dùng để thử cảnh báo trùng lịch khi mời CTV.
    select id into showmatch_id from public.events where name = 'Showmatch Free Fire cuối năm';
    if showmatch_id is null then
        insert into public.events (name, category, starts_at, ends_at, venue, response_deadline, positions, created_by)
        values ('Showmatch Free Fire cuối năm', 'Sự kiện Esports',
                '2026-12-12 14:00+07', '2026-12-12 18:00+07', 'Nhà văn hóa Thanh Niên, Quận 1', '2026-12-11 12:00+07',
                '[{"name": "Quay phim", "quantity": 2}, {"name": "MC / Bình luận", "quantity": 1}]'::jsonb,
                manager_id);
    end if;

    -- Ba giải sắp tới chưa gửi lời mời: dùng để thử chọn CTV và gửi lời mời từ đầu.
    insert into public.events (name, category, starts_at, ends_at, venue, response_deadline, positions, created_by)
    select d.name, 'Sự kiện Esports', d.starts_at, d.ends_at, d.venue, d.deadline, d.positions, manager_id
    from (values
        ('Vòng loại Giải Sinh viên mùa Đông', '2026-12-19 09:00+07'::timestamptz, '2026-12-19 18:00+07'::timestamptz,
         'Nhà văn hóa Sinh viên', '2026-12-17 18:00+07'::timestamptz,
         '[{"name": "Trọng tài", "quantity": 2}, {"name": "Quay phim", "quantity": 2}, {"name": "Hậu cần", "quantity": 2}]'::jsonb),
        ('Giao hữu cộng đồng cuối năm', '2026-12-27 13:00+07', '2026-12-27 20:00+07',
         'Nhà thi đấu Phú Thọ', '2026-12-24 18:00+07',
         '[{"name": "MC / Bình luận", "quantity": 2}, {"name": "Kỹ thuật âm thanh", "quantity": 1}]'),
        ('Khai mạc Giải Mùa Xuân 2027', '2027-01-09 08:00+07', '2027-01-09 17:00+07',
         'Cung thể thao Tiên Sơn', '2027-01-05 18:00+07',
         '[{"name": "Hỗ trợ sân khấu", "quantity": 3}, {"name": "Ánh sáng", "quantity": 2}, {"name": "Quay phim", "quantity": 2}]')
    ) as d (name, starts_at, ends_at, venue, deadline, positions)
    where not exists (select 1 from public.events e where e.name = d.name);
end $$;
