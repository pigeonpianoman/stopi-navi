-- ストピナビ：投稿（submissions）が届いたら Discord に通知する
-- 使い方：
--   1. 下の「ここにDiscordのWebhook URLを貼る」を、自分のDiscordで作ったWebhook URLに置き換える
--   2. Supabase の SQL Editor に全部貼って実行（何度実行しても大丈夫。URLを変えたいときも再実行）
-- Webhook URL は Supabase の Vault（暗号化された保管庫）に入れるので、GitHub やアプリには残らない

create extension if not exists pg_net with schema extensions;

-- Webhook URL を Vault に保存（同じ名前があれば上書き）
do $$
declare
  v_url text := 'ここにDiscordのWebhook URLを貼る';
  v_id uuid;
begin
  if v_url not like 'https://discord.com/api/webhooks/%' and v_url not like 'https://discordapp.com/api/webhooks/%' then
    raise exception 'Discord の Webhook URL を貼ってから実行してください';
  end if;
  select id into v_id from vault.secrets where name = 'stopi_discord_webhook';
  if v_id is null then
    perform vault.create_secret(v_url, 'stopi_discord_webhook', 'ストピナビ投稿通知用');
  else
    perform vault.update_secret(v_id, v_url);
  end if;
end $$;

-- 投稿が入ったら Discord に送る
create or replace function public.notify_submission()
returns trigger
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_url text;
  v_kind text;
  v_msg text;
begin
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'stopi_discord_webhook' limit 1;
  if v_url is null then return new; end if;

  v_kind := case new.kind
    when 'add' then '🆕 ピアノ追加'
    when 'hours' then '🕒 利用時間'
    when 'gone' then '❌ 撤去'
    when 'paused' then '⏸ 休止'
    when 'place' then '📍 位置ずれ'
    else '💬 その他' end;

  v_msg := concat_ws(E'\n',
    '**ストピナビに投稿が届きました**：' || v_kind,
    case when new.piano_id is not null then 'ピアノ：' || new.piano_id end,
    case when new.name  is not null then '名前：' || left(new.name, 80) end,
    case when new.place is not null then '場所：' || left(new.place, 150) end,
    case when new.hours is not null then '利用時間：' || left(new.hours, 150) end,
    case when new.note  is not null then 'くわしく：' || left(new.note, 600) end,
    case when new.url   is not null then '情報源：<' || left(new.url, 400) || '>' end,
    case when new.lat   is not null then '位置：https://www.google.com/maps?q=' || new.lat || ',' || new.lng end,
    case when coalesce(array_length(new.photos, 1), 0) > 0 then '写真：' || array_length(new.photos, 1) || '枚（Storage の submission-photos）' end,
    '確認：https://supabase.com/dashboard/project/dgwhyxkrgeujnhhdganf/editor（submissions の id ' || new.id || '）'
  );

  perform net.http_post(
    url := v_url,
    -- allowed_mentions を空にして、投稿内容に @everyone などがあっても通知が暴発しないようにする
    body := jsonb_build_object('content', left(v_msg, 1900), 'allowed_mentions', jsonb_build_object('parse', '[]'::jsonb)),
    headers := '{"Content-Type": "application/json"}'::jsonb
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
