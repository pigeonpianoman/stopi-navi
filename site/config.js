// ストピナビの設定
// Supabase を使うときは、下の2つを自分のプロジェクトの値に書き換えてください。
// 空のままだと「お試しモード」になり、報告はこの端末の中にだけ保存されます。
window.STOPI_CONFIG = {
  SUPABASE_URL: "https://dgwhyxkrgeujnhhdganf.supabase.co",        // 例: "https://xxxxxxxx.supabase.co"
  SUPABASE_ANON_KEY: "sb_publishable_Ppo11w6OSdIwbVk6bVCH5g__JepE4AS",   // Supabase の Project Settings > API にある anon public キー

  REPORT_RADIUS_M: 500,      // ピアノから何メートル以内なら報告できるか（0 にすると距離チェックなし）
  REPORT_LOCK_HOURS: 3,    // 報告後、この時間は同じピアノに再報告できず「報告済み」と表示する
  UNDO_LIMIT_PER_DAY: 2,   // 1つのピアノにつき、1日に報告を取り消せる回数
  REPORT_FRESH_HOURS: 3,   // 「ダメだった」報告をこの時間だけ地図に反映する
  MYMAPS_URL: "",          // Googleマイマップを作ったらそのURLを入れると、上に「Gマップ」ボタンが出る
  DEFAULT_CENTER: [35.1709, 136.8815], // 現在地が取れないときの初期位置（名古屋駅）
  DEFAULT_ZOOM: 11,
  // アクセス解析（Umami Cloud）のWebsite ID。空ならアクセス解析は読み込まない
  UMAMI_WEBSITE_ID: "8448427d-84bf-49c0-9f9f-e3b68ecd3639",
  // 運営者（鳩ピアノチャンネル）のリンク。URLを入れたものだけ、一覧の下と legal.html に表示される
  YOUTUBE_URL: "https://www.youtube.com/@pigeonpiano",         // 例: "https://www.youtube.com/@xxxx"
  CONTACTS: [              // お問い合わせ先（上から順に表示）
    {label: "X", url: "https://x.com/pigeonpianoman"},         // 例: "https://x.com/xxxx"
    {label: "Instagram", url: "https://www.instagram.com/pigeonpianoman/"},
    {label: "TikTok", url: "https://www.tiktok.com/@pegion_piano"},
    {label: "メール", url: "mailto:pigeon.pianoman@gmail.com"}     // 例: "mailto:xxxx@gmail.com"
  ]
};
