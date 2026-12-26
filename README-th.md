# Klaw (v2 — ASMR Switch Edition)

แอป macOS สำหรับเล่นเสียงคีย์บอร์ดเชิงกลแบบ ASMR แบบเรียลไทม์ (ทำงานในเครื่อง 100% ไม่ส่งข้อมูลออกเน็ต)

- ดาวน์โหลด: https://github.com/benzz9769/klaw/releases/latest/download/Klaw.app.zip
- หน้าเว็บ: https://benzz9769.github.io/klaw/
- Source: https://github.com/benzz9769/klaw

## สิ่งที่เปลี่ยนใน v2
- เสียงสวิตช์เชิงกลจากแหล่ง open-source (CC0 / CC BY) 5 ชุด พร้อมเสียงกดลง+ปล่อย (press/release)
- ทำงานเบื้องหลังได้: ปิดหน้าต่างแล้วยังเล่นเสียงต่อ มีไอคอนเมนูบาร์ (เปิดหน้าต่าง, ปิดเสียงชั่วคราว, เลือกชุดเสียง, ตั้งค่า, เริ่มเมื่อเปิดเครื่อง, ออกจาก Klaw)
- UI พรีเมียม glass/aurora ใหม่, ฟอนต์ไทย Anuphan (OFL), แอนิเมชันนุ่ม และรองรับ Reduced Motion
- ไอคอนแอป keycap ใหม่ (สร้างด้วยสคริปต์)

## ชุดเสียง (ค่าเริ่มต้น: Creamy Thock)
| ชุด | สไตล์ | แหล่ง/สิทธิ์ |
|---|---|---|
| Creamy Thock | Linear / Thock นุ่มทุ้ม | ArahKarya/thock (CC0) |
| Cherry MX Blue | Clicky คมชัด | keyslam-packs mx-blue (CC0, Freesound/EricsSoundschmiede) |
| MX Brown Tactile | Tactile กำลังดี | zordhalo/clatterbox tactile (CC0) + ArahKarya/thock tactile (CC0) |
| Topre Deep | Thock/Deep แน่น | ArahKarya/thock heavy (CC0) |
| Silent ASMR | Silent/Linear เบา | ArahKarya/thock silent (CC0) |

รายละเอียดเครดิตเต็ม: `Resources/Sounds/CREDITS.md`

## เปิดใช้งาน
1. เปิด `/Applications/Klaw.app` (หรือดับเบิลคลิก)
2. ถ้า macOS บล็อกการเปิด ให้คลิกขวา > Open ครั้งแรก

## วิธีใช้
- **แท็บ เล่นเสียง:** พิมพ์ในช่องทดสอบเพื่อได้ยินเสียงทันที, กดแป้นจำลองได้, ดูคลื่นตอบสนองและสถิติ
- **แท็บ ชุดเสียง:** เลือกชุดสวิตช์ กด "ลองฟัง"/"ใช้ชุดนี้" (จำค่าไว้)
- **แท็บ ตั้งค่า:** เปิด/ปิดฟังทั่วเครื่อง, เล่นเมื่อกดค้าง, เสียงปุ่มพิเศษ, เสียงปล่อยปุ่ม, ปรับความดัง (บันทึกอัตโนมัติ)
- **เมนูบาร์:** ปิดหน้าต่างแล้ว Klaw ยังทำงานต่อ กดไอคอน keycap ที่แถบเมนูบาร์เพื่อควบคุม/เปิดหน้าต่างกลับ

## สิทธิ์เพื่อให้ฟังเสียงนอกแอป
แอปใช้ `NSEvent` global monitor จึงต้องอนุญาต Accessibility / Input Monitoring:
1. กด "เปิดการตั้งค่า Accessibility" ในแท็บตั้งค่า (แอปจะเรียก prompt และเปิดหน้าตั้งค่า)
2. ใน System Settings > Privacy & Security > Accessibility เปิดสวิตช์ให้ `Klaw`
3. ถ้าระบบขอ Input Monitoring ให้เปิดด้วย
4. กลับมาแอปแล้วกด "ตรวจสถานะใหม่"

**ถ้ายังไม่อนุญาต:** ยังเล่นเสียงในแท็บ "เล่นเสียง" (ในแอป) ได้ตามปกติ

## Build ใหม่
```bash
git clone https://github.com/benzz9769/klaw.git
cd klaw
bash scripts/build.sh
```
ต้องมี Command Line Tools (swiftc) บน macOS 14+ (arm64) และ `ffmpeg` (ถ้าจะสร้างเสียงใหม่)

## สร้างเสียง/ไอคอนใหม่
- เสียง: `python3 scripts/build_packs.py` (ต้องมี ffmpeg และ source repos ใน /tmp/klaw-src ตามสคริปต์) ดูเครดิตใน `Resources/Sounds/CREDITS.md`
- ไอคอน: `python3 scripts/make_icon.py` (สร้าง iconset + master + icns ด้วย `iconutil`)

## โครงสร้าง
- `Sources/main.swift` — แอป Swift (หน้าต่าง, WebView bridge, AVAudioEngine, key monitor, menu bar, background)
- `Resources/index.html` — UI
- `Resources/Sounds/<pack>/` — ไฟล์เสียง .wav
- `Resources/Fonts/` — Anuphan (OFL)
- `Resources/AppIcon.icns` — ไอคอน
- `scripts/build.sh`, `scripts/make_icon.py`
- `dist/Klaw.app.zip` — ไฟล์ zip เวอร์ชันล่าสุด

## หมายเหตุ
- ทำงานออฟไลน์ 100% ไม่เก็บข้อมูลการพิมพ์ เก็บแค่ค่าตั้งค่าใน UserDefaults
- เสียง/ฟอนต์เป็นทรัพยากร open-source ตามเครดิตที่ระบุ
- ทดสอบบน macOS 27.2.1 (arm64), Swift 6.4.2
