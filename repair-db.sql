-- ============================================================
-- ระบบติดตามการซ่อม แผนกคอมพิวเตอร์ (ปวช.)
-- ไฟล์ SQL สำหรับสร้างฐานข้อมูลบน Supabase
-- วิธีใช้: Supabase > SQL Editor > วางทั้งไฟล์ แล้วกด Run
--          (หรือจะวางทีละส่วนตามหมายเลข 1-6 ก็ได้)
-- ============================================================


-- ------------------------------------------------------------
-- 1) ส่วนขยายสำหรับเข้ารหัสรหัสผ่าน (pgcrypto)
-- ------------------------------------------------------------
create extension if not exists pgcrypto with schema extensions;


-- ------------------------------------------------------------
-- 2) ตาราง repairs (งานซ่อม)
-- ------------------------------------------------------------
create table if not exists public.repairs (
  id          bigint generated always as identity primary key,   -- รหัสงาน สร้างอัตโนมัติ
  created_at  timestamptz not null default now(),                -- วันเวลาที่แจ้ง
  reporter    text not null check (length(btrim(reporter)) > 0), -- ผู้แจ้ง (ห้ามว่าง)
  room        text not null check (length(btrim(room))     > 0), -- ห้อง (ห้ามว่าง)
  device      text not null check (length(btrim(device))   > 0), -- อุปกรณ์ (ห้ามว่าง)
  problem     text not null check (length(btrim(problem))  > 0), -- อาการเสีย (ห้ามว่าง)
  status      text not null default 'รอดำเนินการ'
              check (status in ('รอดำเนินการ', 'กำลังซ่อม', 'รออะไหล่', 'ซ่อมเสร็จ')),
  note        text not null default ''                           -- บันทึกของช่าง
);


-- ------------------------------------------------------------
-- 3) ตาราง users (ผู้ใช้ระบบ)
--    เก็บเป็น password_hash เท่านั้น ไม่เก็บรหัสผ่านจริง
-- ------------------------------------------------------------
create table if not exists public.users (
  id             bigint generated always as identity primary key,
  username       text not null unique,                           -- ห้ามซ้ำ
  password_hash  text not null,                                  -- รหัสผ่านที่เข้ารหัสแล้ว
  role           text not null check (role in ('admin', 'tech'))
);


-- ------------------------------------------------------------
-- 4) เพิ่มผู้ใช้ admin และ tech (เข้ารหัสด้วย bcrypt)
--    รันซ้ำได้ ไม่เกิดแถวซ้ำ
-- ------------------------------------------------------------
insert into public.users (username, password_hash, role) values
  ('admin', extensions.crypt('admin123', extensions.gen_salt('bf')), 'admin'),
  ('tech',  extensions.crypt('123456',   extensions.gen_salt('bf')), 'tech')
on conflict (username) do nothing;


-- ------------------------------------------------------------
-- 5) ฟังก์ชัน login(p_username, p_password)
--    คืนค่า username และ role เมื่อรหัสถูกต้อง (ถ้าผิดจะไม่คืนแถวใดเลย)
--    security definer = ฟังก์ชันอ่านตาราง users แทนเว็บได้
--    โดยที่เว็บไม่ต้องอ่านตาราง users โดยตรง
-- ------------------------------------------------------------
create or replace function public.login(p_username text, p_password text)
returns table (username text, role text)
language sql
security definer
set search_path = ''
as $$
  select u.username, u.role
  from public.users u
  where u.username = p_username
    and u.password_hash = extensions.crypt(p_password, u.password_hash);
$$;

revoke all     on function public.login(text, text) from public;
grant  execute on function public.login(text, text) to anon;


-- ------------------------------------------------------------
-- 6) RLS, GRANT และ Policy
-- ------------------------------------------------------------

-- 6.1 ตาราง users: เปิด RLS และห้ามฝั่งเว็บเข้าถึงโดยตรง
--     (ไม่สร้าง policy ใด ๆ + ถอนสิทธิ์ทั้งหมด)
alter table public.users enable row level security;
revoke all on public.users from anon, authenticated;

-- 6.2 ตาราง repairs: เปิด RLS แล้วให้เว็บ (anon) ใช้งานได้
--     (drop policy if exists ทำให้รันไฟล์ซ้ำได้)
alter table public.repairs enable row level security;

grant select, insert, delete on public.repairs to anon;
grant update (status, note)  on public.repairs to anon;   -- เว็บแก้ได้เฉพาะสถานะและบันทึกช่าง

drop policy if exists "repairs_select" on public.repairs;
create policy "repairs_select" on public.repairs
  for select to anon using (true);

drop policy if exists "repairs_insert" on public.repairs;
create policy "repairs_insert" on public.repairs
  for insert to anon with check (true);

drop policy if exists "repairs_update" on public.repairs;
create policy "repairs_update" on public.repairs
  for update to anon using (true) with check (true);

drop policy if exists "repairs_delete" on public.repairs;
create policy "repairs_delete" on public.repairs
  for delete to anon using (true);
