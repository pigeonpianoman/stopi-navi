// ストピナビ：投稿通知をGmailで受け取るための Google Apps Script
// 鳩ピアノのGoogleアカウントで script.google.com を開き、新しいプロジェクトにこのコードを貼る。
// 下の TOKEN を、Supabase の notify.sql に入れたのと同じ合言葉にする。
// 「デプロイ」→「新しいデプロイ」→ 種類「ウェブアプリ」、実行ユーザー「自分」、アクセス「全員」でデプロイし、
// 表示された「ウェブアプリのURL」を notify.sql に貼る。

const TOKEN = 'ここに合言葉';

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

// 動作確認用：エディタでこの関数を選んで「実行」すると、テストメールが届く（初回は権限の許可が必要）
function testMail() {
  MailApp.sendEmail(Session.getEffectiveUser().getEmail(), 'ストピナビ：通知のテスト', 'このメールが届いていれば、Gmail通知の準備はできています。');
}
