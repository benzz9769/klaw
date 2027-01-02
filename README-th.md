# Klaw — v3.2.0

<p align="center">
  <img src="assets/brand/klaw-icon-master-1024.png" width="180" alt="ไอคอนแอป Klaw เป็นคีย์แคปสีดำมีตาสีขาวสองข้าง">
</p>

<p align="center">
  <strong>พิธีเล็ก ๆ ในทุกการกดปุ่ม</strong><br>
  แอปสำหรับ macOS และ Windows ที่เปลี่ยนเสียงคีย์บอร์ด เมาส์ ธรรมชาติ และเครื่องดนตรีให้เป็น ASMR ในธีมมินิมอลญี่ปุ่น ทำงานในเครื่อง 100%
</p>

<p align="center">
  <a href="https://github.com/benzz9769/klaw/releases/latest/download/Klaw.app.zip"><strong>ดาวน์โหลด Klaw v3.2.0 สำหรับ macOS</strong></a>
  &nbsp;·&nbsp; <a href="https://github.com/benzz9769/klaw/releases/latest/download/Klaw-win-x64.zip"><strong>ดาวน์โหลดสำหรับ Windows</strong></a>
  &nbsp;·&nbsp; <a href="https://benzz9769.github.io/klaw/">หน้าเว็บ</a>
  &nbsp;·&nbsp; <a href="README.md">English</a>
</p>

<p align="center">
  <img src="screenshots/01-play.jpg" width="780" alt="หน้าเล่นเสียง Klaw v3.0.0 กับชุด Matcha Linear และ Koke">
</p>

## มีอะไรใหม่ใน v3.2.0

- **เสียงใหม่ 16 ชุด:** เมาส์เกมมิ่ง 5 ชุด แยกคลิกซ้าย คลิกขวา และล้อ, เมาส์เครื่องดนตรี 3 ชุด, คีย์บอร์ดพรีเมียม 5 ชุด, เปียโน กีตาร์ และระนาดเอก ใช้เฉพาะ CC0 หรือเสียงที่สังเคราะห์เอง ดู [Resources/Sounds/CREDITS.md](Resources/Sounds/CREDITS.md)
- **ความดังแยกกัน:** แถบเสียงคีย์บอร์ดและเมาส์วางคู่กันบนหน้าหลัก
- **หน้าต่างกะทัดรัด:** 740 × 500 pt ผู้ใช้เดิมถูกปรับขนาดครั้งเดียว แล้วจำขนาดที่ปรับเอง
- **มาสคอตคีย์แคป:** คีย์แคปสีดำเงา ตาแคปซูลขาว อยู่บนหน้าเล่น และยุบลงเล็กน้อยเมื่อกดปุ่ม แต่ละชุดแต่งสีภาพย่อคีย์แคป
- **แดชบอร์ดโทนอุ่น:** 740 × 500 pt ใช้แสงถ่านแบบ v3.1 การ์ดฝ้า ชื่อเสียงแบบเซริฟ และป้าย Premium สีทอง
- ของเดิมจาก v3.1 ยังอยู่: คลิกเมาส์ดังขึ้น, เงียบระหว่างสาย, ตัวอัปเดตจาก GitHub Releases และไอคอนคีย์แคป

## มีอะไรใหม่ใน v3.1.0

- **เสียงเมาส์ดังขึ้น:** ปรับเกนของ Kumo Click แล้วจำกัดพีคไม่ให้แตก และมีสไลเดอร์ความดังเมาส์แยกในหน้าตั้งค่า
- **เงียบระหว่างสาย:** เปิดเป็นค่าเริ่มต้น เมื่อแอปอื่นใช้ไมโครโฟน หรือ FaceTime/โทรศัพท์กำลังสาย Klaw จะเงียบ แล้วเปิดเสียงกลับหลังวางสาย เสียงของ Klaw เองไม่ถูกนับว่าเป็นสาย
- **อัปเดต:** มีปุ่ม **ตรวจหาอัปเดต** ในหน้าตั้งค่า แอปอ่าน GitHub Releases ของ `benzz9769/klaw` ถ้ามี `Klaw.app.zip` ที่ใหม่กว่า จะดาวน์โหลด ติดตั้ง และเปิดใหม่ได้ ดู [docs/RELEASING.md](docs/RELEASING.md)
- **ไอคอนแอป:** ใช้ไอคอนคีย์แคปสีดำที่อนุมัติแล้ว ไฟล์ต้นฉบับอยู่ที่ `assets/brand/klaw-icon-master-1024.png`

Klaw 3.0.0 อัปเดตตัวเองไม่ได้ เพราะเวอร์ชันนั้นไม่ได้ตรวจ GitHub ต้องติดตั้ง 3.1.0 ด้วยมือหนึ่งครั้ง หลังจากนั้นจึงใช้ปุ่มตรวจหาอัปเดตได้

## มีอะไรใหม่ใน v3.0.0 — Koke Edition

- **มินิมอลญี่ปุ่น:** ธีมกระดาษวาชิอุ่นเปิดมาเป็นค่าเริ่มต้น มีโหมดซูมืด 20 ชุดสีตามเสียง และไอคอนแอป Koke ใหม่
- **เสียง 20 แบบ ใน 5 หมวด:** คีย์บอร์ด 10, เมาส์ 1, ธรรมชาติ 4 และเครื่องดนตรี 5
- **เสียงเมาส์ Kumo Click:** คลิกซ้าย/ขวาและล้อเมาส์ เปิดได้จากหน้าเล่น หน้าตั้งค่า หรือการ์ดเมาส์ในคลังเสียง
- **ปรับเสียงสด:** สไลเดอร์ความดังหลัก และโทนเสียงจากทุ้มถึงใส ปรับ EQ ของเอนจินเสียงจริงทันที
- **เสียงบรรยากาศ:** ฝน (`Ame Rain`), ลำธาร (`Kawa Stream`) และสายลม (`Kaze Wind`) เล่นซ้อนใต้เสียงคีย์ได้ พร้อมความดังแยก
- **เงียบอัตโนมัติเมื่อมีสาย:** เมื่อแอปอื่นเริ่มใช้ไมโครโฟน Klaw จะค่อย ๆ เบาลงและแสดงสถานะเงียบ พร้อมปุ่มปิดเสียงเอง
- **4 ภาษาในแอป:** ไทย, English, 日本語, 中文 เลือกได้ใน Settings โดยไม่ต้องเปิดใหม่
- **เปลี่ยนหน้านุ่ม ๆ:** หน้าเล่น เสียง และตั้งค่า เลื่อนเป็นรางแนวนอน รองรับล้อเมาส์และการปัดสองนิ้ว พร้อมสีแบรนด์ที่เปลี่ยนตามเสียง
- **Koke ขยับตามจังหวะ:** มาสคอตตอบสนองเมื่อกดคีย์ ฟังตัวอย่าง หรือเปลี่ยนเสียง
- **ออฟไลน์ทั้งหมด:** ไม่มีบัญชี ไม่ส่งข้อมูลออกเน็ต ไม่เก็บประวัติการพิมพ์ เก็บเฉพาะค่าตั้งค่าในเครื่อง

<p align="center">
  <img src="screenshots/02-sound-library.jpg" width="48%" alt="คลังเสียง 20 แบบของ Klaw">
  <img src="screenshots/04-dark-koto.jpg" width="48%" alt="Klaw โหมดมืดกับชุดเสียง Koto">
</p>

## เสียงทั้ง 20 แบบ

| หมวด | รายชื่อ |
|---|---|
| คีย์บอร์ด 10 | Creamy Thock, Cherry Blue, MX Brown Tactile, Topre Deep, Silent ASMR, Matcha Linear, Sakura Clicky, Sumi Ink, Take Bamboo, Washi Origami |
| เมาส์ 1 | Kumo Click (คลิกและล้อเมาส์) |
| ธรรมชาติ 4 | Ame Rain, Kawa Stream, Kaze Wind, Yuki Snow |
| เครื่องดนตรี 5 | Koto, Shamisen, Fue, Taiko, Suzu (เสียงโน้ตตามบันได Yo: D E G A B) |

แหล่งที่มาและสิทธิ์อยู่ใน [Resources/Sounds/CREDITS.md](Resources/Sounds/CREDITS.md)

**หมายเหตุความโปร่งใสเรื่องเสียง:** เสียงธรรมชาติ เครื่องดนตรี และบรรยากาศทั้ง 9 แบบสร้างจากการสังเคราะห์คลื่นเสียงออฟไลน์ ไม่ใช่ไฟล์อัดจากธรรมชาติหรือเครื่องดนตรีจริง ส่วนคีย์บอร์ดชุดใหม่ 5 ชุดและเสียงเมาส์ดัดแปลงจากไฟล์ CC0 ของ ArahKarya/thock และคีย์บอร์ดเดิม 5 ชุดยังใช้ไฟล์ CC0 เดิม ควรลองฟังด้วยหูก่อนนำไปใช้งานจริง

## ดาวน์โหลดและติดตั้ง

**ความต้องการระบบสำหรับ macOS:** macOS 14 Sonoma ขึ้นไป · Apple silicon (M1 หรือใหม่กว่า) · สถาปัตยกรรม arm64 · [Klaw.app.zip](https://github.com/benzz9769/klaw/releases/latest/download/Klaw.app.zip) (21 MB)

1. ดาวน์โหลด **Klaw.app.zip** แล้วแตกไฟล์
2. ลาก **Klaw.app** ไปไว้ใน **Applications** ถ้ามีตัวเดิมให้เลือก Replace
3. เปิดครั้งแรกด้วยการ **คลิกขวา → Open** เพราะแอปใช้ลายเซ็นชั่วคราว ยังไม่ได้ตรวจรับรองกับ Apple หากระบบถามให้ไปที่ **System Settings → Privacy & Security → Open Anyway**
4. หากต้องการให้ได้ยินเสียงคีย์และเสียงเมาส์จากแอปอื่น ให้อนุญาต Klaw ใน **System Settings → Privacy & Security → Accessibility** และ **Input Monitoring** แล้วกลับมากดปุ่มตรวจสถานะในแอป การฟังตัวอย่างในหน้าเล่นใช้ได้แม้ยังไม่อนุญาต

**ความต้องการระบบสำหรับ Windows:** Windows 10 หรือ 11 · PC สถาปัตยกรรม x64 · Microsoft Edge WebView2 Runtime (มีมาให้แล้วในเครื่อง Windows 10/11 ส่วนใหญ่) · [Klaw-win-x64.zip](https://github.com/benzz9769/klaw/releases/latest/download/Klaw-win-x64.zip) (82 MB)

1. ดาวน์โหลด **Klaw-win-x64.zip** แล้วแตกไฟล์ทั้งโฟลเดอร์ โดยให้ `Resources` อยู่ข้าง ๆ `Klaw.exe`
2. ดับเบิลคลิก **Klaw.exe** หาก SmartScreen เตือนว่าไม่รู้จักผู้เผยแพร่ ให้กด **More info → Run anyway** (ไฟล์ยังไม่ได้ลงลายเซ็นดิจิทัล)
3. Klaw เวอร์ชัน Windows หน้าตาและการทำงานเหมือนเวอร์ชัน macOS (หน้าต่าง 740 × 500, 36 เสียง, ความดังคีย์บอร์ด/เมาส์แยกกัน, บรรยากาศ, ปรับโทนเสียง, เงียบระหว่างสาย, 4 ภาษา, ไอคอนถาดระบบ, อัปเดตในแอป) ไม่ต้องตั้งสิทธิ์ Accessibility เพิ่ม ฟังเสียงทั่วเครื่องได้ทันที
4. หากต้องการได้ยินเสียงขณะเล่นเกมหรือแอปที่รันสิทธิ์ผู้ดูแลระบบ ให้ออกจาก Klaw ที่ถาดระบบ แล้วเปิดใหม่ด้วยเมนู **เรียกใช้ในโหมดผู้ดูแลระบบ**
5. การกดปิดหน้าต่างจะซ่อนไว้ที่ถาดระบบ คลิกขวาที่ไอคอน Klaw เพื่อเปลี่ยนชุดเสียง เปิด/ปิดการฟัง เริ่มทำงานเมื่อเปิดเครื่อง ตรวจหาอัปเดต หรือออกจากแอป

## หน้าเว็บ GitHub Pages

เว็บ **https://benzz9769.github.io/klaw/** เป็นหน้าเล่าเรื่องมินิมอลญี่ปุ่นที่ขับเคลื่อนด้วยโมเดล **MacBook Pro 14 นิ้ว M5 แบบ 3D จริง** ในเบราว์เซอร์:

- **Hero แบบ 3D มีชีวิต:** เรนเดอร์โมเดลจริงด้วย **Three.js r188** พร้อมแสงสตูดิโอและตอบสนองการขยับเมาส์ ไม่มีลายน้ำ Ultramock หรือภาพแมคแบบแบนแล้ว
- **เลื่อนแล้วแมคหมุน:** เมื่อเข้าสู่ช่วง Story ที่ปักหน้าจอไว้ การเลื่อนจะหมุน MacBook ผ่าน 3 ฟีเจอร์ เริ่มจากมุมซ้ายสามส่วน กับหน้าจอ Sound library แล้วหันขวาเป็น Tune studio โทนเข้ม ก่อนหมุนรอบตัวเต็มรอบกลับมาที่ Quiet settings โดยการ์ดคำอธิบายและแถบความคืบหน้าเคลื่อนไปพร้อมกัน
- **หน้าจอเปลี่ยนสด:** shader ของหน้าจอ crossfade ภาพ UI ต้นฉบับของ Klaw 4 ภาพ (Play, Sound library, Tune, Quiet) ระหว่างหมุน ส่วนหน้า Hero จะลอยเบา ๆ และขยับตามเมาส์
- **เปิดมาเป็นภาษาอังกฤษ** ครั้งแรก และสลับได้ทันทีเป็น **ไทย / 日本語 / 中文** โดยจำภาษาไว้ในเครื่อง (ภาพหน้าจอภายในโมเดลเป็นภาษาอังกฤษ)
- สร้างด้วย HTML, **Tailwind CSS 3.4**, **GSAP 3.15 + ScrollTrigger**, **Three.js r188**, ฟอนต์ Inter และ Anuphan ที่โฮสต์เอง ไม่พึ่ง CDN และไม่มีสคริปต์ติดตาม
- **มี fallback ครบ:** ภาพ poster WebP แบบโปร่งใสแสดงทันทีระหว่างโหลด และคงอยู่เมื่อเปิดโหมดลดการเคลื่อนไหว ปิด JavaScript เครื่องไม่รองรับ WebGL หรือโหลดโมเดลไม่สำเร็จ การ์ดฟีเจอร์ยังอ่านได้ครบ

**โมเดล 3D:** [MacBook Pro 14-inch M5](https://sketchfab.com/3d-models/macbook-pro-14-inch-m5-652a992f4f244122ae251f9cbb81da1e) โดย **Apple User (@apple-user)** บน Sketchfab ดาวน์โหลดผ่านบัญชีที่ล็อกอินไว้ ไฟล์ต้นฉบับ 10.7 MB ถูกบีบอัดเป็น GLB 1.59 MB ด้วยพื้นผิว WebP, quantization และ Meshopt ดูเครดิตและเงื่อนไขใน [`docs/assets/models/CREDITS.md`](docs/assets/models/CREDITS.md)

ไฟล์เว็บอยู่ใน [`docs/`](docs/) ซอร์ส CSS อยู่ที่ [`site-src/site.css`](site-src/site.css) ซอร์สฉาก 3D อยู่ที่ [`site-src/macbook3d.js`](site-src/macbook3d.js) และข้อความสี่ภาษาอยู่ที่ [`docs/assets/i18n.js`](docs/assets/i18n.js)

```bash
# สร้างทั้ง CSS และสคริปต์ Three.js ใหม่
npm install
npm run build:css
npm run build:js
# หรือ bash scripts/build-site.sh
# เปิดเซิร์ฟเวอร์ทดสอบในเครื่อง
python3 -m http.server 8765 --directory docs
```

## Build แอปจากซอร์ส

ต้องมี Xcode Command Line Tools (Swift) และ macOS 14 ขึ้นไป:

```bash
git clone https://github.com/benzz9769/klaw.git
cd klaw
bash scripts/build.sh
open dist/Klaw.app
```

สคริปต์จะคอมไพล์ `Sources/main.swift` สำหรับ arm64 คัดลอก `Resources/` ทั้งเสียง 20 ชุดและบรรยากาศ แล้วเซ็นชื่อแบบ ad-hoc ให้

เครื่องมือเสริม:

- สร้างเสียงชุดใหม่และบรรยากาศด้วย `python3 scripts/generate_sounds_v3.py` (Python 3 + numpy) โดยอ่านไฟล์อ้างอิง CC0 จาก `scripts/vendor/arah/`
- สร้างไอคอน Koke จาก SVG มาสคอตด้วย `node scripts/make_icon_v3.js` (Playwright Core + Chrome) แล้วต่อด้วย `python3 scripts/build_iconset_v3.py` (Pillow + `iconutil`)

### build เวอร์ชัน Windows จากซอร์ส

ต้องมี .NET 8 SDK บน Windows 10/11 x64 โปรเจกต์ใช้ C# WinForms + WebView2 + NAudio และใช้ `Resources/index.html` ชุดเดียวกับแอป macOS ผ่าน shim จึงได้หน้าตาเหมือนกันทุกปุ่ม

```powershell
dotnet publish windows/Klaw/Klaw.csproj -c Release -r win-x64 --self-contained true `
  -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true `
  -p:EnableCompressionInSingleFile=true -p:DebugType=none -o dist/win/Klaw-win-x64
dist/win/Klaw-win-x64/Klaw.exe
```

`.github/workflows/build-windows.yml` จะรัน `Klaw.exe --selftest` (ตรวจไฟล์เสียง ถอดรหัส WAV, มิกเซอร์/EQ, ตรวจจับสาย และอัปเดต) กับ `Klaw.exe --smoke` (เปิด WebView2 จริง ทดสอบ UI, shim, ตัวดักฟังอินพุต และกด Preview) แล้วแพ็กเป็น `dist/Klaw-win-x64.zip` หากสั่ง workflow ด้วย `release_tag=v3.2.0` จะอัปโหลดไฟล์ไปแนบกับ release เดิมโดยไม่แตะ `Klaw.app.zip`

## โครงสร้างโปรเจกต์

| Path | หน้าที่ |
|---|---|
| `Sources/main.swift` | แอป native, เมนูบาร์, ตัวจับคีย์/เมาส์, เอนจินเสียง, EQ, บรรยากาศ, auto-quiet |
| `windows/Klaw/` | พอร์ต Windows: หน้าต่าง WinForms, ตัวโฮสต์ WebView2 และ `AppShim.js`, มิกเซอร์ NAudio, ตัวดักฟังอินพุต, ตรวจสาย, อัปเดต, `--selftest` / `--smoke` |
| `.github/workflows/build-windows.yml` | build `Klaw-win-x64.zip`, รัน self-test และ GUI smoke test, อัปโหลดไฟล์แนบ release |
| `Resources/index.html` | UI ในแอป, Koke SVG, 20 ธีม, สี่ภาษา, สะพาน WebKit |
| `Resources/Sounds/` | 20 ชุดเสียง, `ambience/`, `manifest.json`, `CREDITS.md` |
| `docs/` | หน้าเว็บ GitHub Pages ที่เผยแพร่จริง |
| `docs/assets/models/` | โมเดล MacBook Pro 14 นิ้ว M5 แบบบีบอัด ภาพหน้าจอ 4 ภาพ, poster โปร่งใส และเครดิต |
| `site-src/site.css` | ซอร์ส Tailwind และระบบดีไซน์ของหน้าเว็บ v3 |
| `site-src/macbook3d.js`, `scripts/build_3d.mjs` | ซอร์สฉาก Three.js และตัว bundle ด้วย esbuild |
| `scripts/` | build แอป, สร้างเสียง, สร้างไอคอน, build เว็บ |
| `screenshots/` | ภาพหน้าจอ v3 ที่ใช้ใน README |
| `dist/Klaw.app.zip` | ไฟล์ติดตั้งที่ตรงกับ release v3.0.0 |

## เครดิตและสัญญาอนุญาต

- โค้ด Klaw, UI ต้นฉบับ และ artwork ของ Koke: [MIT License](LICENSE) © 2026 benzz9769
- เสียง: CC0 และการสังเคราะห์ต้นฉบับ ดูแหล่งที่มาและการดัดแปลงใน [Resources/Sounds/CREDITS.md](Resources/Sounds/CREDITS.md)
- โมเดล MacBook Pro 14 นิ้ว M5: โดย **Apple User (@apple-user)** บน [Sketchfab](https://sketchfab.com/3d-models/macbook-pro-14-inch-m5-652a992f4f244122ae251f9cbb81da1e) ปรับเป็น WebP/quantize/Meshopt และเปลี่ยน shader หน้าจอเป็น UI ของ Klaw ภายใต้ลิขสิทธิ์ Free Standard ของหน้าโมเดล ดู `docs/assets/models/CREDITS.md`
- Three.js r188 และ Meshopt decoder รวมมาในโปรเจกต์ภายใต้ MIT (`docs/assets/vendor/THREE-LICENSE.txt`, `docs/assets/vendor/MESHOPT-LICENSE.md`)
- ฟอนต์ Anuphan ในแอป และ Inter บนเว็บ: SIL Open Font License 1.1 (`Resources/Fonts/OFL.txt`, `docs/fonts/Inter-OFL.txt`)
- GSAP และ ScrollTrigger รวมมาในโปรเจกต์ภายใต้ลิขสิทธิ์มาตรฐานของ GreenSock ดู `docs/assets/vendor/GSAP-README.md` และ https://gsap.com/standard-license
- Tailwind CSS ใช้เป็นเครื่องมือ build ภายใต้ MIT License

## ลิงก์

- เว็บไซต์: https://benzz9769.github.io/klaw/
- ซอร์สโค้ด: https://github.com/benzz9769/klaw
- Releases: https://github.com/benzz9769/klaw/releases
- แจ้งปัญหา: https://github.com/benzz9769/klaw/issues
- เอกสารภาษาอังกฤษ: [README.md](README.md)
