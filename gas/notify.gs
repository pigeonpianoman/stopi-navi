// ストピナビ：投稿通知をGmailで受け取るための Google Apps Script
// 鳩ピアノのGoogleアカウントで script.google.com を開き、新しいプロジェクトにこのコードを貼る。
// 下の TOKEN を、Supabase の notify.sql に入れたのと同じ合言葉にする。
// 「デプロイ」→「新しいデプロイ」→ 種類「ウェブアプリ」、実行ユーザー「自分」、アクセス「全員」でデプロイし、
// 表示された「ウェブアプリのURL」を notify.sql に貼る。
// コードを更新したときは「デプロイ」→「デプロイを管理」→ 鉛筆 →「バージョン：新バージョン」→「デプロイ」（URLは変わらない）

const TOKEN = 'ここに合言葉';

// ステータス変更ボタン用（Supabase の接続先。アプリの config.js と同じ公開用の値）
const SUPABASE_URL = 'https://dgwhyxkrgeujnhhdganf.supabase.co';
const SUPABASE_KEY = 'sb_publishable_Ppo11w6OSdIwbVk6bVCH5g__JepE4AS';

function doPost(e) {
  let d;
  try { d = JSON.parse(e.postData.contents); } catch (err) { return out('bad request'); }
  if (!d || d.token !== TOKEN) return out('forbidden');
  MailApp.sendEmail({
    to: Session.getEffectiveUser().getEmail(),   // このスクリプトを作ったアカウントのGmailに届く
    subject: String(d.subject || 'ストピナビに投稿が届きました').slice(0, 200),
    body: String(d.body || '').slice(0, 5000),
    name: 'ストピナビ'
  });
  return out('ok');
}

function out(t) { return ContentService.createTextOutput(t); }

// ---------- 通知メールの「ステータスを変える」リンク ----------
function sign(id) {
  return Utilities.computeHmacSha256Signature(String(id), TOKEN)
    .map(b => ('0' + (b & 0xff).toString(16)).slice(-2)).join('');
}

// リンクを開くと、ボタンだけの確認ページを出す（開いただけでは変わらない）
function doGet(e) {
  const id = String(e.parameter.id || ''), sig = String(e.parameter.sig || '');
  if (!/^\d+$/.test(id) || sig !== sign(id)) return HtmlService.createHtmlOutput('<p>リンクが正しくありません。</p>');
  const t = HtmlService.createTemplate(PAGE);
  t.id = id; t.sig = sig;
  return t.evaluate().setTitle('ストピナビ：投稿 #' + id).addMetaTag('viewport', 'width=device-width, initial-scale=1');
}

// ボタンが押されたら Supabase のステータスを書き換える
function setStatus(id, sig, status) {
  if (sig !== sign(id)) throw new Error('リンクが正しくありません');
  if (['new', 'done', 'rejected'].indexOf(status) < 0) throw new Error('bad status');
  const r = UrlFetchApp.fetch(SUPABASE_URL + '/rest/v1/rpc/set_submission_status', {
    method: 'post', contentType: 'application/json', muteHttpExceptions: true,
    headers: {apikey: SUPABASE_KEY},
    payload: JSON.stringify({p_id: Number(id), p_status: status, p_token: TOKEN})
  });
  if (r.getResponseCode() !== 200 || r.getContentText() !== 'true') throw new Error('変更できませんでした（' + r.getResponseCode() + '）');
  return {done: '反映済み', rejected: '見送り', new: '未確認'}[status];
}

const PAGE = `<!doctype html><html><body style="font:16px/1.6 sans-serif;max-width:480px;margin:24px auto;padding:0 16px">
<h2 style="font-size:20px">ストピナビ：投稿 #<?= id ?></h2>
<p>この投稿のステータスを変えます。</p>
<p><button onclick="go('done')" style="font-size:16px;padding:12px 18px;margin:4px;background:#1f9d55;color:#fff;border:0;border-radius:10px">反映済みにする</button>
<button onclick="go('rejected')" style="font-size:16px;padding:12px 18px;margin:4px;background:#6b7280;color:#fff;border:0;border-radius:10px">見送りにする</button>
<button onclick="go('new')" style="font-size:14px;padding:10px 14px;margin:4px;background:#fff;border:1.5px solid #999;border-radius:10px">未確認に戻す</button></p>
<p id="msg"></p>
<script>
function go(s){
  document.getElementById('msg').textContent = '変更中…';
  google.script.run
    .withSuccessHandler(function(t){ document.getElementById('msg').textContent = '「' + t + '」にしました。このページは閉じてOKです。'; })
    .withFailureHandler(function(e){ document.getElementById('msg').textContent = e.message; })
    .setStatus('<?= id ?>', '<?= sig ?>', s);
}
</script></body></html>`;

// 動作確認用：エディタでこの関数を選んで「実行」すると、テストメールが届く（初回は権限の許可が必要）
function testMail() {
  MailApp.sendEmail(Session.getEffectiveUser().getEmail(), 'ストピナビ：通知のテスト', 'このメールが届いていれば、Gmail通知の準備はできています。');
}

// 権限の許可用：エディタでこの関数を選んで「実行」すると、「外部サービスへの接続」の許可画面が出る
// （ステータス変更でSupabaseに接続するために必要。一度許可すればOK）
function authorize() {
  UrlFetchApp.fetch(SUPABASE_URL + '/rest/v1/', {muteHttpExceptions: true, headers: {apikey: SUPABASE_KEY}});
  Logger.log('許可できました');
}
