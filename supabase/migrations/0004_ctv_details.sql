-- =====================================================================
-- Studio - Migration 0004: hồ sơ chi tiết của CTV và kho ảnh giấy tờ RIÊNG TƯ
-- Chạy sau 0003_event_covers.sql.
--
-- Đây là dữ liệu cá nhân nhạy cảm (số CCCD, mã số thuế, tài khoản ngân hàng, ảnh CCCD) nên tách khỏi bảng
-- profiles và chỉ hai nhóm đọc được: quản lý đang hoạt động, và chính CTV đó. Chỉ quản lý được ghi.
-- =====================================================================

create table public.ctv_details (
    profile_id          uuid primary key references public.profiles (id) on delete cascade,
    partner_type        text,   -- "Loại" trong hồ sơ đối tác
    english_name        text,
    id_number           text,   -- số CCCD
    id_issue_info       text,   -- ngày cấp / nơi cấp nếu hồ sơ có ghi
    tax_code            text,
    address             text,
    mailing_address     text,
    bank_account_name   text,
    bank_account_number text,
    bank_name           text,
    bank_branch         text,
    vendor_link         text,   -- link hồ sơ đối tác (Gigi)
    id_front_path       text,   -- tên file trong bucket ctv-documents
    id_back_path        text,
    created_at          timestamptz not null default now(),
    updated_at          timestamptz not null default now()
);

create trigger ctv_details_touch before update on public.ctv_details
    for each row execute function public.touch_updated_at();

alter table public.ctv_details enable row level security;

create policy ctv_details_select on public.ctv_details for select to authenticated
    using (profile_id = (select auth.uid()) or public.is_manager());
create policy ctv_details_manager_all on public.ctv_details for all to authenticated
    using (public.is_manager()) with check (public.is_manager());

-- ---------------------------------------------------------------------
-- Kho ảnh giấy tờ: bucket KHÔNG công khai. File đặt tên "<id của CTV>/<tên file>".
-- Muốn xem phải xin đường link tạm (signed URL) bằng phiên đăng nhập có quyền SELECT dưới đây.
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('ctv-documents', 'ctv-documents', false, 3145728, array['image/jpeg'])
on conflict (id) do nothing;

create policy ctv_documents_select on storage.objects for select to authenticated
    using (bucket_id = 'ctv-documents'
           and ((select public.is_manager()) or split_part(name, '/', 1) = (select auth.uid())::text));
create policy ctv_documents_manager_insert on storage.objects for insert to authenticated
    with check (bucket_id = 'ctv-documents' and (select public.is_manager()));
create policy ctv_documents_manager_update on storage.objects for update to authenticated
    using (bucket_id = 'ctv-documents' and (select public.is_manager()))
    with check (bucket_id = 'ctv-documents' and (select public.is_manager()));
create policy ctv_documents_manager_delete on storage.objects for delete to authenticated
    using (bucket_id = 'ctv-documents' and (select public.is_manager()));
