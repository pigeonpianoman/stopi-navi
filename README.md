# ストピナビ

東海4県のストリートピアノを地図に出し、「今やっているか」を色で表示するウェブアプリの試作版です。
報告ボタンは「弾けた！」と「ダメだった→次を探す」の2つだけです。

## 中身

| ファイル | 役割 |
|---|---|
| site/index.html | アプリ本体（地図・一覧・報告ボタン・投稿フォーム） |
| site/legal.html | 利用規約・プライバシーポリシー・お問い合わせ |
| site/pianos.json | ピアノ43台のデータ（「公式情報ベース」シートから作成） |
| site/holidays.json | 祝日の一覧（内閣府の発表から作成。2027年まで入っています。毎年2月頃に翌年分が発表されたら追加） |
| site/config.js | 設定（Supabaseの接続先、報告できる距離、運営者のリンクなど） |
| supabase/reports.sql | 報告を保存するテーブル（Supabase の SQL Editor で実行済み） |
| supabase/submissions.sql | 「ピアノ追加・情報の修正」投稿と写真の受け口（実行済み） |
| supabase/notify.sql | 投稿が届いたらGmailに通知（GASのURLと合言葉を入れて実行） |
| gas/notify.gs | Gmail通知用の Google Apps Script（鳩ピアノのGoogleアカウントでデプロイ） |
| data/googlemymaps_pianos.csv | Googleマイマップ取り込み用 |
| netlify.toml | Netlify の設定（site フォルダだけを公開） |

## 公開のしかた

公開URL：https://stopi-navi.netlify.app/


GitHub の main ブランチに保存すると、Netlify が自動で公開します（数十秒）。zip を手で上げる必要はありません。
公開されるのは site フォルダの中だけで、README や SQL は公開されません。

## 使い方

- 下の一覧は「開く ▲／閉じる ▼」か、上の取っ手で開け閉めできます。地図をタップしても閉じます
- ピアノのピンか一覧の行をタップすると詳細と報告ボタンが出ます
- 報告すると3時間は「報告済み」になり、取り消しボタンだけが出ます。取り消しは1つのピアノにつき1日2回まで（config.js で変更可）

## 色の意味

- 緑：今やってる（利用時間内）
- グレー：時間外（「今日 10:00から」のように次に開く時刻を表示）
- オレンジ：3時間以内に「ダメだった」の報告あり
- 黄：休止の報告あり
- 薄いグレー：撤去・移転の報告あり

## まず試す（報告はこの端末だけに保存される「お試しモード」）

位置情報はHTTPSのページでしか使えないので、ネットに置いて試すのが一番簡単です。

1. https://app.netlify.com/drop を開く（無料アカウントが必要）
2. この stopi-map フォルダをまるごとドラッグ＆ドロップ
3. 発行されたURLをスマホで開く

Cloudflare Pages や GitHub Pages でも同じように置くだけで動きます。

**現在はテスト用に config.js の REPORT_RADIUS_M を 0（どこからでも報告できる）にしています。公開前に 500 に戻してください。**

## 報告をみんなで共有する（Supabase）

1. https://supabase.com で無料プロジェクトを作る
2. SQL Editor に supabase/reports.sql と supabase/submissions.sql を貼って実行
3. Project Settings > API の「Project URL」と「anon public」キーを config.js に書く
4. もう一度アップロードし直す

## Googleマップで全部表示する（Googleマイマップ）

1. https://www.google.com/mymaps で「新しい地図を作成」
2. 「インポート」で data/googlemymaps_pianos.csv を選び、位置は「緯度」「経度」、タイトルは「名前」を選ぶ
3. 「スタイル」で「状態」ごとに色分けし、地図を「リンクを知っている全員が閲覧可」で共有
4. 共有リンクを config.js の MYMAPS_URL に入れると、アプリ上部に「Gマップ」ボタンが出る

マイマップはCSVを読み込んだ時点の情報のままです。「今やってる」の色分けや「今弾けるだけ」の絞り込み、報告は反映されません。

## データの更新

site/pianos.json を書き換えれば反映されます。利用時間は sched に「曜日（0=日〜6=土）・開始・終了」の形で入っています。

## 今の試作版でできないこと

- 祝日・年末年始・「毎月最終日曜」などの休みは判定に入っていません（メモ欄に表示のみ）
- 「始発〜終電」は 5:30〜24:00 の目安で判定しています
- 報告の連打防止は端末側だけです（本格公開前にサーバー側の制限を追加）
- 地図はOpenFreeMap（OpenStreetMapのデータ）を使っています。登録・APIキー不要で、商用利用もできます。右上の出典表示（OpenFreeMap © OpenMapTiles © OpenStreetMap）は消さないでください
- OpenFreeMapが読み込めない端末や障害時は、国土地理院の「淡色地図」（地理院タイル）に自動で切り替わります（こちらも出典表示が必要です）
- 座標がない2台（JRゲートタワー、菰野ピアノ歴史館）と、撤去済みの7台は地図に出していません

- 運営者のリンクは config.js の YOUTUBE_URL、お問い合わせ先は CONTACTS（X・Instagram・メール）に入れると、一覧の下と legal.html に表示されます。空のものは表示されず、全部空だと「準備中」と出ます
- 外部サービス（ホスティング先、アクセス解析、広告など）を変えたり足したりしたら、legal.html の「4. 利用している外部サービス」「5. Cookie・アクセス解析・広告」も直してください

## 投稿（ピアノ追加・情報の修正）の確認のしかた
- アプリの「＋ ここにないピアノを教える」と、各ピアノの「✎ 情報が違う・変わったことを知らせる」から届きます。利用時間が不明なピアノには「利用時間を教える」も出ます
- Supabase の Table Editor → submissions に溜まります。status が new のものが未確認です
- 投稿が届くと Gmail に通知が来ます。件名と本文にピアノの名前が入り、「アプリで見る」リンクでそのピアノを開けます
- 内容を確かめてシートと pianos.json に反映したら、通知メールの「ステータスを変える」リンクから「反映済み」か「見送り」を押してください（Supabase の Table Editor で status を done / rejected に変えても同じです）
- アプリのURLに ?p=O07 のようにIDを付けると、そのピアノが開いた状態で表示されます
- 写真（最大3枚）は Storage → submission-photos に入ります。submissions の photos 列のパスと対応しています。写真はアプリ側で長辺1600pxのJPEGに縮小し、撮影場所などの情報を消してから送っています。Supabase無料枠のストレージは1GBなので、反映し終わった写真はときどき消してください
- いたずら対策として、1つの端末から24時間に10件までに制限しています

## 祝日・季節の営業時間
- 祝日は site/holidays.json で判定します
- ピアノごとの祝日の扱いは pianos.json の hol で決めます
  - hol: "sun" … 祝日は日曜と同じ時間で開いている（土日祝のピアノ、定休日でも祝日は開く施設）
  - hol: "shift" … 上に加えて、定休日が祝日なら翌平日が休み（「月曜休館、祝日の場合は翌平日」など）
  - hol なし … 祝日も普段の曜日どおり（毎日開いている施設など）
- 季節で時間が変わる場合は、sched の各時間帯に m（月のリスト）を付けます（例：都市緑化植物園は4〜10月だけ18:00まで）

## 期間限定・月ごとの予定
- 期間限定のピアノは pianos.json に until（最終日）を入れると、その翌日から地図と一覧に出なくなります（時間帯がすべて日付指定なら、その最終日を自動で使います）
- ナディアパークのように毎月「休止日」が出るピアノは、closedDates に日付を足し、schedThrough を反映した月（例 "2027-01"）に更新してください
- schedThrough より先の月は「未確認」（灰色）になり、詳細に「◯月の休止日はまだ反映していません」と出ます。うっかり更新を忘れても「弾ける」と言い切ることはありません

## 検索エンジン（Google Search Console）
- index.html の <meta name="google-site-verification" …> は Search Console の所有者確認用です。消すと確認が外れるので残してください
- site/robots.txt と site/sitemap.xml は検索エンジン向けの案内です。ページを増やしたら sitemap.xml にも追加してください

## アクセス解析（Umami Cloud）
- config.js の UMAMI_WEBSITE_ID に Umami の Website ID を入れると有効になります（空なら読み込まない）
- Cookie は使いません。ブラウザの「トラッキング拒否」設定の人は数えません
- 記録しているイベント：piano-open（ピアノの詳細を開いた）、report-ok / report-ng（報告）、submit-種類（投稿）、link-route / link-gmaps / link-official / link-stpia（各リンク）、link-youtube（鳩ピアノチャンネルへのリンク）
- 無料のHobbyプランは月10万イベントまで。超えそうになったら記録するイベントを減らすか、有料プランを検討
