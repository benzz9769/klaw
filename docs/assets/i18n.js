/* Klaw website copy — English is the source language and the default. */
(function () {
  'use strict';

  var EN = {
    meta: {
      title: 'Klaw 苔 — Koke Edition v3.0.0 | ASMR keyboard sounds for macOS',
      desc: 'Meet Koke, a jade forest spirit who turns typing into calm. Twenty tactile, natural and musical voices. Download free for macOS. 100% on-device and offline.'
    },
    nav: { skip: 'Skip to content', primary: 'Primary', story: 'Story', sounds: 'Sounds', install: 'Install', download: 'Download', home: 'Klaw — home', langAria: 'Choose language' },
    hero: {
      badgeNew: 'Interactive 3D', badgeVer: 'v3.0.0 · Koke Edition',
      titleA: 'A little ritual', titleB: 'in every keystroke.',
      lead: 'Meet Koke, a jade forest spirit who turns typing into calm. Twenty tactile, natural and musical voices. One quiet place to type.',
      dl: 'Download Now', more: 'See what’s new',
      m1: 'Free forever', m2: 'macOS 14+', m3: 'Apple silicon', m4: '100% on-device',
      scroll: 'Scroll to turn the MacBook',
      macAria: 'Interactive 3D MacBook Pro 14-inch M5 running Klaw v3.0.0 on the Play screen with Matcha Linear and Koke.'
    },
    ui: {
      greeting: 'Good evening', matcha: 'Matcha Linear', tabPlay: 'Play', tabSounds: 'Sounds', tabSettings: 'Settings', tabTune: 'Tune',
      keyboardMeta: 'Keyboard · 22 keys', preview: 'Play preview', touchKeys: 'Try the keys', live: 'Live', typing: 'Start typing here…',
      libraryTitle: 'Sound library', voices: '20 voices', all: 'All', keyboards: 'Keyboards', mouse: 'Mouse', nature: 'Nature', instruments: 'Instruments',
      tuneKicker: 'Now playing', volume: 'Volume', tone: 'Tone', deep: 'Deep', bright: 'Bright',
      layersTitle: 'Layer the room', layersBadge: 'Live mix',
      layerMouse: 'Mouse clicks & wheel', layerRain: 'Rain ambience', layerStream: 'Stream ambience', layerWind: 'Wind ambience',
      mix: 'Matcha + Kumo + Ame rain layering now',
      quietStatus: 'Microphone in use', quietHeading: 'Quiet mode is on', quietBody: 'Klaw gently fades out while your call or meeting is active.',
      autoQuiet: 'Auto-quiet in calls', autoQuietSub: 'When another app uses the microphone', mouseSounds: 'Mouse sounds', mouseSub: 'Clicks and scroll wheel', launchLogin: 'Launch at login', launchSub: 'Lives quietly in your menu bar',
      language: 'Language', appearance: 'Appearance', light: 'Washi light', dark: 'Sumi dark'
    },
    stats: { voices: 'voices to explore', ambience: 'ambience loops', langs: 'app languages', offline: 'on-device & offline' },
    story: { eyebrow: 'Three quiet upgrades', macAria: 'Interactive 3D MacBook Pro 14-inch M5 turning to show Klaw’s sound library, tune studio and quiet settings.', p1: 'Sound', p2: 'Tune', p3: 'Quiet' },
    f1: {
      kicker: '01 · Sound library', title: 'Every key finds its voice.',
      body: 'Ten keyboards, from Matcha Linear to Sumi Ink. Kumo Click for your mouse. Four nature moods and five instruments, all one click away.',
      chip: '20 voices · 5 categories'
    },
    f2: {
      kicker: '02 · Tune & layer', title: 'Shape the room around you.',
      body: 'Dial in the perfect tone with live EQ, then layer soft mouse clicks, rain, a stream or wind beneath your keys.',
      chip: 'Live EQ · Mouse · Ambience'
    },
    f3: {
      kicker: '03 · Quiet & personal', title: 'Quiet when it matters.',
      body: 'Klaw fades out when a call uses your microphone, waits in the menu bar, and speaks four languages. Dress it in washi light or sumi dark.',
      chip: 'Auto-quiet · Menu bar · 4 languages'
    },
    cta: {
      eyebrow: 'Koke Edition · Version 3.0.0',
      titleA: 'Bring a little calm', titleB: 'to your keyboard.',
      lead: 'Free, open source, and entirely yours. No account, no subscription, no cloud.',
      priceLabel: 'Price', price: 'Free', priceNote: 'Forever. No account needed.',
      dl: 'Download for macOS', github: 'View source on GitHub',
      includes: 'Inside the Koke Edition',
      i1: '20 voices plus a mouse layer', i2: 'Rain, stream and wind ambience', i3: 'Auto-quiet during calls', i4: 'Washi light and sumi dark themes', i5: 'Thai, English, Japanese and Chinese'
    },
    install: {
      eyebrow: 'Getting started', title: 'On your Mac in a minute.', step1: 'Step 01', step2: 'Step 02', step3: 'Step 03',
      lead: 'No account. No setup wizard. Just quieter typing.',
      s1t: 'Download & unzip', s1b: 'Open Klaw.app.zip, then drag Klaw into Applications.',
      s2t: 'Open with right-click', s2b: 'Choose Open the first time. Klaw is ad-hoc signed, not notarized.',
      s3t: 'Grant permissions', s3b: 'Allow Accessibility and Input Monitoring to hear keys in other apps. In-app play works without them.',
      note: 'Requires macOS 14 Sonoma or later on Apple silicon. Windows is not available.'
    },
    footer: {
      tagline: 'A quieter ritual for your Mac.', updated: 'Updated December 2026', releases: 'Releases', license: 'MIT License', credits: 'Sound Credits',
      rights: '© 2026 Klaw. Code MIT · Sounds CC0 · Inter & Anuphan fonts under OFL.',
      top: 'Back to top'
    }
  };

  var TH = {
    meta: {
      title: 'Klaw 苔 — Koke Edition v3.0.0 | เสียงคีย์บอร์ด ASMR สำหรับ macOS',
      desc: 'รู้จัก Koke วิญญาณแห่งป่าหยกที่เปลี่ยนการพิมพ์ให้เป็นความสงบ 20 เสียง ทั้งสัมผัสธรรมชาติและเสียงดนตรี ดาวน์โหลดฟรีสำหรับ macOS ทำงานในเครื่องแบบออฟไลน์ทั้งหมด'
    },
    nav: { skip: 'ข้ามไปยังเนื้อหา', primary: 'เมนูหลัก', story: 'เรื่องราว', sounds: 'เสียง', install: 'วิธีติดตั้ง', download: 'ดาวน์โหลด', home: 'Klaw หน้าหลัก', langAria: 'เลือกภาษา' },
    hero: {
      badgeNew: '3D แบบโต้ตอบ', badgeVer: 'v3.0.0 · Koke Edition',
      titleA: 'พิธีเล็ก ๆ', titleB: 'ในทุกการกดปุ่ม',
      lead: 'รู้จัก Koke วิญญาณแห่งป่าหยกที่เปลี่ยนการพิมพ์ให้เป็นความสงบ 20 เสียง ทั้งสัมผัสธรรมชาติและเสียงดนตรี อยู่ในที่เงียบ ๆ แห่งเดียวสำหรับการพิมพ์ของคุณ',
      dl: 'ดาวน์โหลดเลย', more: 'ดูว่าอัปเดตอะไรบ้าง',
      m1: 'ฟรีตลอดไป', m2: 'macOS 14 ขึ้นไป', m3: 'Apple silicon', m4: 'ทำงานในเครื่อง 100%',
      scroll: 'เลื่อนเพื่อหมุน MacBook',
      macAria: 'MacBook Pro 14 นิ้ว M5 แบบ 3D แบบโต้ตอบ แสดง Klaw v3.0.0 หน้าเล่นเสียง Matcha Linear พร้อม Koke วิญญาณแห่งป่าหยก'
    },
    ui: {
      greeting: 'สวัสดีตอนเย็น', matcha: 'Matcha Linear', tabPlay: 'เล่น', tabSounds: 'เสียง', tabSettings: 'ตั้งค่า', tabTune: 'ปรับเสียง',
      keyboardMeta: 'คีย์บอร์ด · 22 ปุ่ม', preview: 'ฟังตัวอย่าง', touchKeys: 'ลองกดปุ่มดู', live: 'เล่นอยู่', typing: 'เริ่มพิมพ์ตรงนี้…',
      libraryTitle: 'คลังเสียง', voices: '20 เสียง', all: 'ทั้งหมด', keyboards: 'คีย์บอร์ด', mouse: 'เมาส์', nature: 'ธรรมชาติ', instruments: 'เครื่องดนตรี',
      tuneKicker: 'กำลังเล่น', volume: 'ความดัง', tone: 'โทนเสียง', deep: 'ทุ้ม', bright: 'ใส',
      layersTitle: 'เติมบรรยากาศรอบตัว', layersBadge: 'มิกซ์สด',
      layerMouse: 'คลิกและล้อเมาส์', layerRain: 'เสียงฝน', layerStream: 'เสียงลำธาร', layerWind: 'เสียงสายลม',
      mix: 'Matcha + Kumo + Ame rain กำลังเล่นอยู่',
      quietStatus: 'ไมโครโฟนกำลังทำงาน', quietHeading: 'โหมดเงียบเปิดอยู่', quietBody: 'Klaw จะค่อย ๆ เบาลงอัตโนมัติระหว่างที่คุณกำลังใช้งานสายหรือประชุม',
      autoQuiet: 'เงียบอัตโนมัติเมื่อมีสาย', autoQuietSub: 'เมื่อแอปอื่นใช้ไมโครโฟน', mouseSounds: 'เสียงเมาส์', mouseSub: 'คลิกและล้อเมาส์', launchLogin: 'เปิดเมื่อเข้าสู่ระบบ', launchSub: 'ทำงานอยู่ที่เมนูบาร์',
      language: 'ภาษา', appearance: 'ธีม', light: 'วาชิสว่าง', dark: 'ซูมิมืด'
    },
    stats: { voices: 'เสียงในคลังให้เลือกฟัง', ambience: 'เสียงบรรยากาศ', langs: 'ภาษาของแอป', offline: 'ทำงานในเครื่อง' },
    story: { eyebrow: 'สามอัปเกรดสุดสงบ', macAria: 'MacBook Pro 14 นิ้ว M5 แบบ 3D แบบโต้ตอบ หมุนแสดงคลังเสียง ห้องปรับเสียง และการตั้งค่าโหมดเงียบของ Klaw', p1: 'เสียง', p2: 'ปรับแต่ง', p3: 'ความเงียบ' },
    f1: {
      kicker: '01 · คลังเสียง', title: 'ทุกปุ่มมีเสียงของตัวเอง',
      body: 'คีย์บอร์ด 10 แบบ ตั้งแต่ Matcha Linear ถึง Sumi Ink เมาส์ Kumo Click ธรรมชาติ 4 อารมณ์ และเครื่องดนตรีอีก 5 ชิ้น อยู่แค่คลิกเดียว',
      chip: '20 เสียง · 5 หมวด'
    },
    f2: {
      kicker: '02 · ปรับและผสมเสียง', title: 'จัดบรรยากาศให้เป็นของคุณ',
      body: 'ปรับโทนเสียงให้พอดีด้วยอีคิวสด แล้วเติมคลิกเมาส์เบา ๆ ฝน ลำธาร หรือสายลมลงใต้เสียงคีย์ของคุณ',
      chip: 'อีคิวสด · เมาส์ · บรรยากาศ'
    },
    f3: {
      kicker: '03 · เงียบและเป็นของคุณ', title: 'เงียบเมื่อถึงเวลาสำคัญ',
      body: 'Klaw จะค่อย ๆ เบาลงเมื่อมีสายใช้งานไมโครโฟน ทำงานรออยู่ที่เมนูบาร์ และพูดได้สี่ภาษา ในธีมวาชิสว่างหรือซูมิมืด',
      chip: 'เงียบอัตโนมัติ · เมนูบาร์ · 4 ภาษา'
    },
    cta: {
      eyebrow: 'Koke Edition · เวอร์ชัน 3.0.0',
      titleA: 'เติมความสงบ', titleB: 'ให้คีย์บอร์ดของคุณ',
      lead: 'ฟรี โอเพนซอร์ส และเป็นของคุณทั้งหมด ไม่ต้องมีบัญชี ไม่มีค่าสมาชิก ไม่ต้องใช้คลาวด์',
      priceLabel: 'ราคา', price: 'ฟรี', priceNote: 'ฟรีตลอดไป ไม่ต้องสมัครบัญชี',
      dl: 'ดาวน์โหลดสำหรับ macOS', github: 'ดูซอร์สโค้ดบน GitHub',
      includes: 'มีอะไรใน Koke Edition',
      i1: '20 เสียงพร้อมเลเยอร์เมาส์', i2: 'บรรยากาศฝน ลำธาร และสายลม', i3: 'เงียบอัตโนมัติระหว่างมีสาย', i4: 'ธีมวาชิสว่างและซูมิมืด', i5: 'ไทย อังกฤษ ญี่ปุ่น และจีน'
    },
    install: {
      eyebrow: 'เริ่มต้นใช้งาน', title: 'พร้อมใช้บน Mac ในหนึ่งนาที', step1: 'ขั้นที่ 01', step2: 'ขั้นที่ 02', step3: 'ขั้นที่ 03',
      lead: 'ไม่ต้องมีบัญชี ไม่ต้องผ่านตัวช่วยตั้งค่า แค่การพิมพ์ที่เงียบขึ้น',
      s1t: 'ดาวน์โหลดและแตกไฟล์', s1b: 'เปิด Klaw.app.zip แล้วลาก Klaw ไปไว้ในโฟลเดอร์ Applications',
      s2t: 'เปิดด้วยการคลิกขวา', s2b: 'ครั้งแรกให้เลือก Open เพราะ Klaw ใช้ลายเซ็นชั่วคราว ยังไม่ได้ตรวจรับรอง',
      s3t: 'อนุญาตสิทธิ์', s3b: 'อนุญาต Accessibility และ Input Monitoring เพื่อฟังเสียงคีย์จากแอปอื่น ส่วนการเล่นในแอปใช้ได้โดยไม่ต้องอนุญาต',
      note: 'ต้องใช้ macOS 14 Sonoma ขึ้นไปบน Apple silicon ยังไม่มีเวอร์ชัน Windows'
    },
    footer: {
      tagline: 'พิธีเงียบ ๆ สำหรับเครื่อง Mac ของคุณ', updated: 'อัปเดตธันวาคม 2026', releases: 'รุ่นที่เผยแพร่', license: 'สัญญาอนุญาต MIT', credits: 'เครดิตเสียง',
      rights: '© 2026 Klaw โค้ด MIT · เสียง CC0 · ฟอนต์ Inter และ Anuphan ภายใต้ OFL',
      top: 'กลับขึ้นด้านบน'
    }
  };

  var JA = {
    meta: {
      title: 'Klaw 苔 — Koke Edition v3.0.0 | macOSのためのASMRキーボードサウンド',
      desc: '苔の精霊 Koke が、タイピングを静けさに変える。キーボード、マウス、自然、楽器の20の音。macOS向けに無料、すべて端末内でオフライン動作。'
    },
    nav: { skip: '本文へスキップ', primary: 'メインメニュー', story: 'ストーリー', sounds: 'サウンド', install: 'インストール', download: 'ダウンロード', home: 'Klaw ホーム', langAria: '言語を選ぶ' },
    hero: {
      badgeNew: 'インタラクティブ3D', badgeVer: 'v3.0.0 · Koke Edition',
      titleA: '静かな儀式を', titleB: 'ひと打ちごとに。',
      lead: '苔の森の精霊 Koke が、タイピングを穏やかな時間に変えます。触り心地のいいキーボード、自然、楽器の20の音。静かに打てる場所は、ここにあります。',
      dl: '今すぐダウンロード', more: '新しくなったこと',
      m1: 'ずっと無料', m2: 'macOS 14以降', m3: 'Apple silicon', m4: '100%端末内で',
      scroll: 'スクロールしてMacBookを回転',
      macAria: 'Klaw v3.0.0のプレイ画面とKokeを映す、インタラクティブ3DのMacBook Pro 14インチ M5。'
    },
    ui: {
      greeting: 'こんばんは', matcha: 'Matcha Linear', tabPlay: '再生', tabSounds: 'サウンド', tabSettings: '設定', tabTune: 'チューニング',
      keyboardMeta: 'キーボード · 22キー', preview: '試聴する', touchKeys: 'キーを試す', live: 'ライブ', typing: 'ここに入力してみて…',
      libraryTitle: 'サウンドライブラリ', voices: '20の音', all: 'すべて', keyboards: 'キーボード', mouse: 'マウス', nature: '自然', instruments: '楽器',
      tuneKicker: '再生中', volume: '音量', tone: '音色', deep: '深く', bright: '明るく',
      layersTitle: '部屋の空気を重ねる', layersBadge: 'ライブミックス',
      layerMouse: 'クリックとスクロール', layerRain: '雨の環境音', layerStream: '小川の環境音', layerWind: '風の環境音',
      mix: 'Matcha + Kumo + Ame rain を再生中',
      quietStatus: 'マイク使用中', quietHeading: 'クワイエットモード中', quietBody: '通話や会議のあいだ、Klaw は自動で静かになります。',
      autoQuiet: '通話中は自動で静かに', autoQuietSub: '他のアプリがマイクを使ったら', mouseSounds: 'マウス音', mouseSub: 'クリックとスクロール', launchLogin: 'ログイン時に起動', launchSub: 'メニューバーに常駐',
      language: '言語', appearance: '外観', light: '和紙ライト', dark: '墨ダーク'
    },
    stats: { voices: '選べる音の数', ambience: '環境音ループ', langs: 'アプリの対応言語', offline: '端末内で完結' },
    story: { eyebrow: '三つの静かな進化', macAria: '回転しながらKlawのサウンドライブラリ、チューニング、クワイエット設定を映すMacBook Pro 14インチ M5の3Dモデル。', p1: 'サウンド', p2: 'チューニング', p3: '静けさ' },
    f1: {
      kicker: '01 · サウンドライブラリ', title: 'すべてのキーに、声を。',
      body: 'Matcha Linear や Sumi Ink など、10種類のキーボード。マウスには Kumo Click。4つの自然の気配と5つの楽器が、ワンクリックで呼び出せます。',
      chip: '20の音 · 5カテゴリー'
    },
    f2: {
      kicker: '02 · 調律とレイヤー', title: '部屋の空気を、自分好みに。',
      body: 'ライブEQで音色を整え、やわらかなマウスクリックや雨、小川、風をキーの下に重ねる。指先の音が、部屋の空気になります。',
      chip: 'ライブEQ · マウス · 環境音'
    },
    f3: {
      kicker: '03 · 静けさと個性', title: '大切なときは、静かに。',
      body: '通話でマイクが使われると Klaw はそっと身を引きます。メニューバーで待機し、4つの言語に対応。和紙ライトと墨ダーク、その日の気分で。',
      chip: '自動クワイエット · 4言語'
    },
    cta: {
      eyebrow: 'Koke Edition · バージョン 3.0.0',
      titleA: '静けさを、', titleB: 'キーボードにも。',
      lead: '無料で、オープンソース。あなたのものです。アカウントも、サブスクリプションも、クラウドも不要。',
      priceLabel: '価格', price: '無料', priceNote: 'ずっと無料。アカウント不要。',
      dl: 'macOS版をダウンロード', github: 'GitHubでソースを見る',
      includes: 'Koke Edition の内容',
      i1: '20の音とマウスレイヤー', i2: '雨・小川・風の環境音', i3: '通話中の自動クワイエット', i4: '和紙ライトと墨ダークのテーマ', i5: '日本語・英語・タイ語・中国語'
    },
    install: {
      eyebrow: 'はじめかた', title: '1分で、Macに。', step1: 'ステップ 01', step2: 'ステップ 02', step3: 'ステップ 03',
      lead: 'アカウントも、セットアップウィザードも不要。静かなタイピングを、すぐに。',
      s1t: 'ダウンロードして解凍', s1b: 'Klaw.app.zip を開き、Klaw を Applications フォルダへドラッグします。',
      s2t: '右クリックで開く', s2b: '初回は「開く」を選びます。Klaw は ad-hoc 署名で、公証は受けていません。',
      s3t: '権限を許可', s3b: '他のアプリでのキー入力を聞くには、アクセシビリティと入力監視を許可します。アプリ内の再生は許可なしでも使えます。',
      note: 'macOS 14 Sonoma 以降、Apple silicon が必要です。Windows 版はありません。'
    },
    footer: {
      tagline: 'Macのための、静かな儀式。', updated: '2026年12月更新', releases: 'リリース', license: 'MITライセンス', credits: 'サウンドクレジット',
      rights: '© 2026 Klaw。コードは MIT、音は CC0、フォントは OFL。',
      top: 'トップへ戻る'
    }
  };

  var ZH = {
    meta: {
      title: 'Klaw 苔 — Koke Edition v3.0.0 | 为 macOS 打造的 ASMR 键盘声音',
      desc: '认识苔玉精灵 Koke，让每一次敲击都变得安静。20 种键盘、鼠标、自然与乐器声音。免费下载，专为 macOS，全程离线运行。'
    },
    nav: { skip: '跳到正文', primary: '主导航', story: '故事', sounds: '声音', install: '安装', download: '下载', home: 'Klaw 主页', langAria: '选择语言' },
    hero: {
      badgeNew: '互动 3D', badgeVer: 'v3.0.0 · Koke Edition',
      titleA: '一场小小的仪式', titleB: '就在每次敲击里。',
      lead: '认识 Koke，一位把打字变成静心的苔玉森林精灵。二十种触感、自然与乐器声音，一处安静的输入天地。',
      dl: '立即下载', more: '看看新变化',
      m1: '永久免费', m2: 'macOS 14 及以上', m3: 'Apple silicon', m4: '100% 本机运行',
      scroll: '滚动旋转 MacBook',
      macAria: '可交互的 3D MacBook Pro 14 英寸 M5，正在显示 Klaw v3.0.0 播放页面、Matcha Linear 和 Koke。'
    },
    ui: {
      greeting: '晚上好', matcha: 'Matcha Linear', tabPlay: '播放', tabSounds: '声音', tabSettings: '设置', tabTune: '调音',
      keyboardMeta: '键盘 · 22 键', preview: '试听', touchKeys: '试着按一下', live: '实时', typing: '在这里输入…',
      libraryTitle: '声音库', voices: '20 种声音', all: '全部', keyboards: '键盘', mouse: '鼠标', nature: '自然', instruments: '乐器',
      tuneKicker: '正在播放', volume: '音量', tone: '音色', deep: '低沉', bright: '明亮',
      layersTitle: '叠加你的氛围', layersBadge: '实时混音',
      layerMouse: '点击与滚轮', layerRain: '雨声环境音', layerStream: '溪流环境音', layerWind: '微风环境音',
      mix: 'Matcha + Kumo + Ame rain 播放中',
      quietStatus: '麦克风正在使用', quietHeading: '安静模式已开启', quietBody: '通话进行时，Klaw 会自动轻声退场。',
      autoQuiet: '通话时自动安静', autoQuietSub: '当其他应用使用麦克风时', mouseSounds: '鼠标声音', mouseSub: '点击与滚轮', launchLogin: '登录时启动', launchSub: '常驻菜单栏',
      language: '语言', appearance: '外观', light: '和纸浅色', dark: '墨色深色'
    },
    stats: { voices: '种声音等你探索', ambience: '段环境音循环', langs: '种应用语言', offline: '始终在本机运行' },
    story: { eyebrow: '三处安静升级', macAria: '可交互的 3D MacBook Pro 14 英寸 M5，旋转展示 Klaw 的声音库、调音室和安静模式设置。', p1: '声音', p2: '调音', p3: '安静' },
    f1: {
      kicker: '01 · 声音库', title: '每个按键，都有声音。',
      body: '十款键盘，从 Matcha Linear 到 Sumi Ink。鼠标也有 Kumo Click。四种自然气息与五件乐器，一键即得。',
      chip: '20 种声音 · 5 大分类'
    },
    f2: {
      kicker: '02 · 调音与叠加', title: '调出喜欢的氛围。',
      body: '用实时 EQ 调出恰到好处的音色，再在按键之下叠加轻柔的鼠标点击、雨声、溪流或微风。',
      chip: '实时 EQ · 鼠标 · 环境音'
    },
    f3: {
      kicker: '03 · 安静与个性', title: '该安静时，自然安静。',
      body: '通话使用麦克风时，Klaw 会悄悄淡出；它常驻菜单栏，支持四种语言，还能在和纸浅色与墨色深色之间自由切换。',
      chip: '自动安静 · 菜单栏 · 4 种语言'
    },
    cta: {
      eyebrow: 'Koke Edition · 版本 3.0.0',
      titleA: '把一份宁静', titleB: '带进你的键盘。',
      lead: '免费、开源，完全属于你。无需账号，没有订阅，也不上传云端。',
      priceLabel: '价格', price: '免费', priceNote: '永久免费，无需账号。',
      dl: '下载 macOS 版', github: '在 GitHub 查看源码',
      includes: 'Koke Edition 包含',
      i1: '20 种声音与鼠标图层', i2: '雨、溪流与微风环境音', i3: '通话时自动安静', i4: '和纸浅色与墨色深色主题', i5: '中文、英文、日文与泰文'
    },
    install: {
      eyebrow: '开始使用', title: '一分钟，在你的 Mac 上安家。', step1: '步骤 01', step2: '步骤 02', step3: '步骤 03',
      lead: '无需账号，没有设置向导。只有更安静的敲击。',
      s1t: '下载并解压', s1b: '打开 Klaw.app.zip，把 Klaw 拖进 Applications 文件夹。',
      s2t: '右键打开', s2b: '首次启动请选择“打开”。Klaw 采用临时签名，尚未公证。',
      s3t: '授予权限', s3b: '若要听到其他应用中的按键声，请允许辅助功能与输入监控。应用内试玩无需这些权限。',
      note: '需要 macOS 14 Sonoma 或更高版本，以及 Apple silicon。暂不提供 Windows 版。'
    },
    footer: {
      tagline: '献给 Mac 的一场安静仪式。', updated: '2026 年 12 月更新', releases: '版本发布', license: 'MIT 许可证', credits: '声音致谢',
      rights: '© 2026 Klaw。代码 MIT · 声音 CC0 · 字体 OFL。',
      top: '回到顶部'
    }
  };

  window.KLAW_I18N = { en: EN, th: TH, ja: JA, zh: ZH };
})();
