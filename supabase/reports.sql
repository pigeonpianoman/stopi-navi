-- ストピナビ：報告を保存するテーブル（Supabase の SQL Editor に貼って実行）

create table if not exists public.reports (
  id          bigint generated always as identity primary key,
  piano_id    text        not null,                 -- pianos.json の id（例: A01）
  result      text        not null check (result in ('ok', 'ng')),  -- ok=弾けた / ng=ダメだった
  device_id   text        not null,                 -- 端末ごとのランダムID（個人情報ではない）
  distance_m  integer,                              -- 報告時のピアノまでの距離
  created_at  timestamptz not null default now()
);

create index if not exists reports_piano_time on public.reports (piano_id, created_at desc);

-- 誰でも読み書きできるが、更新・削除はできないようにする
alter table public.reports enable row level security;

-- 他の人の device_id が見えないよう、読める列を限定する（取り消しの悪用防止）
revoke select on public.reports from anon;
grant select (id, piano_id, result, created_at) on public.reports to anon;
grant insert (piano_id, result, device_id, distance_m) on public.reports to anon;

create policy "anyone can read reports"
  on public.reports for select
  to anon
  using (true);

create policy "anyone can add a report"
  on public.reports for insert
  to anon
  with check (
    result in ('ok', 'ng')
    and length(piano_id) <= 10
    and length(device_id) between 8 and 64
  );

-- 報告の取り消し：自分の端末の報告を、報告から3時間以内なら削除できる
create or replace function public.undo_report(p_id bigint, p_device text)
returns boolean
language sql
security definer
set search_path = public
as $$
  with d as (
    delete from public.reports
    where id = p_id and device_id = p_device and created_at > now() - interval '3 hours'
    returning 1
  )
  select exists (select 1 from d);
$$;
grant execute on function public.undo_report(bigint, text) to anon;

-- 注意：取り消し回数の上限（1ピアノ1日2回）もアプリ側だけで管理しています。
-- 注意：いたずら対策（同じ端末の連打防止）は今はアプリ側だけで行っています。
-- 本格公開の前に、Edge Function などでサーバー側の制限を足すのがおすすめです。
