-- ストピナビ：投稿（submissions）が届いたら Gmail に通知する
-- 仕組み：Supabase → Google Apps Script（鳩ピアノのGoogleアカウント）→ Gmail
-- 使い方：
--   1. 先に gas/notify.gs を Google Apps Script にデプロイして「ウェブアプリのURL」をコピーしておく
--   2. 下の2か所（ウェブアプリのURL・合言葉）を書き換える。合言葉は notify.gs の TOKEN と同じにする
--   3. Supabase の SQL Editor に全部貼って実行（何度実行しても大丈夫。URLや合言葉を変えたいときも再実行）
--   ※ 一度設定したあとは、2か所を書き換えずにそのまま実行すると、保存済みのURL・合言葉を使い続ける
-- URL と合言葉は Supabase の Vault（暗号化された保管庫）に入るので、GitHub やアプリには残らない

create extension if not exists pg_net with schema extensions;
create extension if not exists pgcrypto with schema extensions;

do $$
declare
  v_url   text := 'ここにウェブアプリのURL';
  v_token text := 'ここに合言葉';
  v_id uuid;
begin
  if v_url = 'ここにウェブアプリのURL' and v_token = 'ここに合言葉' then
    if not exists (select 1 from vault.secrets where name = 'stopi_mail_url') then
      raise exception 'ウェブアプリのURLと合言葉を入れてから実行してください';
    end if;
    return;  -- 保存済みの設定をそのまま使う
  end if;
  if v_url not like 'https://script.google.com/macros/s/%' then
    raise exception 'Google Apps Script のウェブアプリのURL（https://script.google.com/macros/s/…/exec）を貼ってから実行してください';
  end if;
  if length(v_token) < 16 then
    raise exception '合言葉を入れてから実行してください';
  end if;
  select id into v_id from vault.secrets where name = 'stopi_mail_url';
  if v_id is null then perform vault.create_secret(v_url, 'stopi_mail_url', 'ストピナビ投稿通知：GASのURL');
  else perform vault.update_secret(v_id, v_url); end if;
  select id into v_id from vault.secrets where name = 'stopi_mail_token';
  if v_id is null then perform vault.create_secret(v_token, 'stopi_mail_token', 'ストピナビ投稿通知：合言葉');
  else perform vault.update_secret(v_id, v_token); end if;
end $$;

-- 以前の Discord 版の通知が入っていれば、その保管データは使わない（消さなくても動作に影響なし）

create or replace function public.notify_submission()
returns trigger
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_url text;
  v_token text;
  v_kind text;
  v_body text;
  v_sig text;
  v_app constant text := 'https://radiant-crisp-8f8b46.netlify.app/';
begin
  select decrypted_secret into v_url   from vault.decrypted_secrets where name = 'stopi_mail_url'   limit 1;
  select decrypted_secret into v_token from vault.decrypted_secrets where name = 'stopi_mail_token' limit 1;
  if v_url is null or v_token is null then return new; end if;

  v_kind := case new.kind
    when 'add' then 'ピアノ追加'
    when 'hours' then '利用時間'
    when 'gone' then '撤去'
    when 'paused' then '休止'
    when 'place' then '位置ずれ'
    else 'その他' end;

  -- ステータス変更ボタン用の署名（合言葉で作るので、URLを推測して他の投稿を書き換えることはできない）
  v_sig := encode(extensions.hmac(new.id::text, v_token, 'sha256'), 'hex');

  v_body := concat_ws(E'\n',
    'ストピナビに投稿が届きました（' || v_kind || '）',
    '',
    case when new.piano_id is not null then 'ピアノ：' || coalesce(new.piano_name || '（' || new.piano_id || '）', new.piano_id) end,
    case when new.piano_id is not null then 'アプリで見る：' || v_app || '?p=' || new.piano_id end,
    case when new.name  is not null then '名前：' || new.name end,
    case when new.place is not null then '場所：' || new.place end,
    case when new.hours is not null then '利用時間：' || new.hours end,
    case when new.note  is not null then 'くわしく：' || new.note end,
    case when new.url   is not null then '情報源：' || new.url end,
    case when new.lat   is not null then '位置：https://www.google.com/maps?q=' || new.lat || ',' || new.lng end,
    case when coalesce(array_length(new.photos, 1), 0) > 0 then '写真：' || array_length(new.photos, 1) || '枚（Supabase の Storage → submission-photos）' end,
    '',
    '▼ ステータスを変える（反映済み・見送り）',
    v_url || '?id=' || new.id || '&sig=' || v_sig,
    '',
    'Supabaseで見る：https://supabase.com/dashboard/project/dgwhyxkrgeujnhhdganf/editor（submissions の id ' || new.id || '）'
  );

  perform net.http_post(
    url := v_url,
    body := jsonb_build_object('token', v_token, 'subject', '【ストピナビ】' || v_kind || '：' || coalesce(new.piano_name, new.name, new.piano_id, '') || ' #' || new.id, 'body', v_body),
    headers := '{"Content-Type": "application/json"}'::jsonb,
    timeout_milliseconds := 10000
  );
  return new;
exception when others then
  -- 通知に失敗しても、投稿そのものは保存する
  return new;
end;
$$;

revoke all on function public.notify_submission() from public, anon, authenticated;

drop trigger if exists submissions_notify on public.submissions;
create trigger submissions_notify
  after insert on public.submissions
  for each row execute function public.notify_submission();
