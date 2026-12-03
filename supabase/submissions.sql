-- ストピナビ：利用者からの「ピアノ追加・情報の修正」投稿を受け取るテーブル
-- Supabase の SQL Editor に貼って実行（reports の SQL とは別。何度実行しても大丈夫）

create table if not exists public.submissions (
  id          bigint generated always as identity primary key,
  created_at  timestamptz not null default now(),
  kind        text not null check (kind in ('add', 'hours', 'gone', 'paused', 'place', 'other')),
  -- add=ピアノ追加 / hours=利用時間 / gone=撤去 / paused=休止 / place=位置ずれ / other=その他
  piano_id    text,               -- 既存ピアノへの修正のとき（pianos.json の id）
  name        text,               -- 追加：ピアノ・施設の名前
  place       text,               -- 追加：設置場所・住所
  hours       text,               -- 利用時間
  note        text,               -- くわしく
  url         text,               -- 情報源のURL
  lat         double precision,   -- ピアノの位置（追加・位置ずれのとき）
  lng         double precision,
  photos      text[],             -- 写真（Storage の submission-photos バケット内のパス。最大3枚）
  device_id   text not null,      -- 端末ごとのランダムID（いたずら対策用。外からは読めない）
  status      text not null default 'new' check (status in ('new', 'done', 'rejected'))
  -- 確認したら Table Editor で done（反映済み）か rejected（見送り）に変える
);
alter table public.submissions add column if not exists photos text[];  -- 前のSQLを実行済みの場合用
create index if not exists submissions_status_time on public.submissions (status, created_at desc);
create index if not exists submissions_device_time on public.submissions (device_id, created_at desc);

-- 外（アプリ）からは直接読み書きさせない。投稿は下の関数経由だけ
alter table public.submissions enable row level security;
revoke all on public.submissions from anon, authenticated;

drop function if exists public.submit_suggestion(text, text, text, text, text, text, text, double precision, double precision, text);
create or replace function public.submit_suggestion(
  p_kind text, p_piano_id text, p_name text, p_place text, p_hours text,
  p_note text, p_url text, p_lat double precision, p_lng double precision, p_device text,
  p_photos text[] default null
) returns bigint
language plpgsql
security definer
set search_path = public
as $$
declare new_id bigint;
begin
  if p_kind not in ('add', 'hours', 'gone', 'paused', 'place', 'other') then raise exception 'bad kind'; end if;
  if p_device is null or length(p_device) not between 8 and 64 then raise exception 'bad device'; end if;
  if length(coalesce(p_piano_id, '')) > 10 or length(coalesce(p_name, '')) > 80 or length(coalesce(p_place, '')) > 150
     or length(coalesce(p_hours, '')) > 150 or length(coalesce(p_note, '')) > 600 or length(coalesce(p_url, '')) > 400 then
    raise exception 'too long';
  end if;
  if p_kind = 'add' and (coalesce(trim(p_name), '') = '' or p_lat is null or p_lng is null) then raise exception 'missing'; end if;
  if p_kind <> 'add' and coalesce(p_piano_id, '') = '' then raise exception 'missing piano'; end if;
  if p_lat is not null and (p_lat not between 20 and 46 or p_lng not between 122 and 154) then raise exception 'out of japan'; end if;
  if coalesce(array_length(p_photos, 1), 0) > 3 then raise exception 'too many photos'; end if;
  if exists (select 1 from unnest(coalesce(p_photos, '{}')) ph where ph !~ ('^' || p_device || '/[A-Za-z0-9_-]{6,40}\.jpg$')) then
    raise exception 'bad photo';
  end if;
  -- いたずら対策：1つの端末から24時間に10件まで
  if (select count(*) from public.submissions where device_id = p_device and created_at > now() - interval '24 hours') >= 10 then
    raise exception 'limit';
  end if;
  insert into public.submissions (kind, piano_id, name, place, hours, note, url, lat, lng, photos, device_id)
  values (p_kind, nullif(p_piano_id, ''), nullif(trim(p_name), ''), nullif(trim(p_place), ''), nullif(trim(p_hours), ''),
          nullif(trim(p_note), ''), nullif(trim(p_url), ''), p_lat, p_lng, nullif(p_photos, '{}'), p_device)
  returning id into new_id;
  return new_id;
end;
$$;
revoke all on function public.submit_suggestion(text, text, text, text, text, text, text, double precision, double precision, text, text[]) from public;
grant execute on function public.submit_suggestion(text, text, text, text, text, text, text, double precision, double precision, text, text[]) to anon;

-- ===== 写真の置き場所（Storage） =====
-- 非公開のバケット。アプリからはアップロードだけでき、見る・消す・上書きはできない
-- 写真はアプリ側で長辺1600px以内のJPEGに縮小し、撮影場所などの情報（EXIF）を消してから送る
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('submission-photos', 'submission-photos', false, 2097152, array['image/jpeg'])
on conflict (id) do update set public = false, file_size_limit = 2097152, allowed_mime_types = array['image/jpeg'];

drop policy if exists "anon can upload submission photos" on storage.objects;
create policy "anon can upload submission photos"
  on storage.objects for insert
  to anon
  with check (
    bucket_id = 'submission-photos'
    and name ~ '^[A-Za-z0-9]{8,64}/[A-Za-z0-9_-]{6,40}\.jpg$'
  );
-- 写真は Supabase の Storage → submission-photos で見られる（submissions.photos のパスと対応）
