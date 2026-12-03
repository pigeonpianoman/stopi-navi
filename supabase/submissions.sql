-- ストピナビ：利用者からの「ピアノ追加・情報の修正」投稿を受け取るテーブル
-- Supabase の SQL Editor に貼って実行（reports の SQL とは別。何度実行しても大丈夫）

create table if not exists public.submissions (
  id          bigint generated always as identity primary key,
  created_at  timestamptz not null default now(),
  kind        text not null check (kind in ('add', 'hours', 'gone', 'paused', 'place', 'other')),
  -- add=ピアノ追加 / hours=利用時間 / gone=撤去 / paused=休止 / place=位置ずれ / other=その他
  piano_id    text,               -- 既存ピアノへの修正のとき（pianos.json の id）
  piano_name  text,               -- そのピアノの名前（確認しやすいように一緒に保存）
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
alter table public.submissions add column if not exists photos text[];      -- 前のSQLを実行済みの場合用
alter table public.submissions add column if not exists piano_name text;    -- 同上
create index if not exists submissions_status_time on public.submissions (status, created_at desc);
create index if not exists submissions_device_time on public.submissions (device_id, created_at desc);

-- 外（アプリ）からは直接読み書きさせない。投稿は下の関数経由だけ
alter table public.submissions enable row level security;
revoke all on public.submissions from anon, authenticated;

drop function if exists public.submit_suggestion(text, text, text, text, text, text, text, double precision, double precision, text);
drop function if exists public.submit_suggestion(text, text, text, text, text, text, text, double precision, double precision, text, text[]);
create or replace function public.submit_suggestion(
  p_kind text, p_piano_id text, p_name text, p_place text, p_hours text,
  p_note text, p_url text, p_lat double precision, p_lng double precision, p_device text,
  p_photos text[] default null, p_piano_name text default null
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
     or length(coalesce(p_hours, '')) > 150 or length(coalesce(p_note, '')) > 600 or length(coalesce(p_url, '')) > 400 or length(coalesce(p_piano_name, '')) > 80 then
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
  insert into public.submissions (kind, piano_id, piano_name, name, place, hours, note, url, lat, lng, photos, device_id)
  values (p_kind, nullif(p_piano_id, ''), nullif(trim(p_piano_name), ''), nullif(trim(p_name), ''), nullif(trim(p_place), ''), nullif(trim(p_hours), ''),
          nullif(trim(p_note), ''), nullif(trim(p_url), ''), p_lat, p_lng, nullif(p_photos, '{}'), p_device)
  returning id into new_id;
  return new_id;
end;
$$;
revoke all on function public.submit_suggestion(text, text, text, text, text, text, text, double precision, double precision, text, text[], text) from public;
grant execute on function public.submit_suggestion(text, text, text, text, text, text, text, double precision, double precision, text, text[], text) to anon;

-- すでに届いている投稿にピアノ名を入れる（2026-12-03時点のピアノ一覧）
update public.submissions s set piano_name = m.name
from (values ('O01','JRセントラルタワーズ 2階'),('O02','ナディアパーク 2階アトリウム'),('O03','地下鉄東山線 本陣駅 本陣ギャラリー'),('O04','JR豊橋駅 東西自由連絡通路'),('O05','JR岡崎駅 2階（OKAZAKI STREET PIANO）'),('O06','都市緑化植物園 緑の相談所'),('O07','JR高蔵寺駅'),('O08','新城文化会館 2階ロビー'),('O09','セントレア 第1ターミナル4階「ひこうピ」'),('O10','名鉄柏森駅 改札前「駅＆まちピアノ」'),('O11','JR大垣駅 南北自由通路「おおがき駅ピアノ」'),('O12','日本昭和音楽村「YOSHI PIANO」'),('O13','松栄楽器本店「258ピアノ」'),('O14','日本まん真ん中センター 373ホール'),('O15','岐阜市役所 1階 ミンナト'),('O16','柳ケ瀬グラッスル35 本館2階'),('O17','JR伊賀上野駅 待合室'),('O18','近鉄宇治山田駅 1階'),('O19','朝津味 交流館「森のピアノ」'),('O20','まちかどピアノ（本町）'),('O21','鳥羽展望台 海女のテラス'),('O22','清水駅前銀座商店街 アーケード'),('O23','JR東静岡駅 コンコース'),('O24','JR清水駅（改札を出て東口方面）'),('O25','マークイズ静岡'),('O26','はままちプラス（遠鉄新浜松駅高架下）'),('O27','JR浜松駅 新幹線コンコース「喫茶カワイ」'),('O28','道の駅 富士川楽座 4階 展望ラウンジ'),('T01','アスティ静岡「駅ピアノ」（期間限定）'),('N01','星が丘テラス WEST 1F'),('N02','名鉄一宮駅 コンコース「駅ピアノ138」'),('N03','名鉄西尾駅 2階「おいでっき」'),('N04','クラシティ1F「お絵描きピアノ」（知多半田駅前）'),('N05','犬山キャスタ 1F'),('N07','豊田参合館 1F「みんなのピアノ」'),('N09','三河田原駅 交流ひろば「菜の花ピアノ」'),('N10','JR多治見駅 南北自由通路'),('N11','アスピア玉城「温泉ピアノ」'),('N12','焼津さかなセンター'),('N13','静岡県護国神社 社務所内'),('N14','沼津仲見世商店街（月1回程度）'),('N15','モリコロパーク 西口案内所・休憩所「水辺のPiano」'),('T02','岐阜シティ・タワー43 1階（期間限定）')) as m(id, name)
where s.piano_id = m.id and s.piano_name is null;

-- 通知メールのボタンからステータスを変える（合言葉を知っている Google Apps Script だけが呼べる）
create or replace function public.set_submission_status(p_id bigint, p_status text, p_token text)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare v_token text;
begin
  select decrypted_secret into v_token from vault.decrypted_secrets where name = 'stopi_mail_token' limit 1;
  if v_token is null or p_token is distinct from v_token then raise exception 'forbidden'; end if;
  if p_status not in ('new', 'done', 'rejected') then raise exception 'bad status'; end if;
  update public.submissions set status = p_status where id = p_id;
  return found;
end;
$$;
revoke all on function public.set_submission_status(bigint, text, text) from public;
grant execute on function public.set_submission_status(bigint, text, text) to anon;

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
