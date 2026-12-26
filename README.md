# Klaw

<p align="center">
  <img src="Resources/IconSources/keycap-master-1024.png" width="160" alt="Klaw icon — keycap">
</p>

<p align="center">
  <strong>เสียงสวิตช์คีย์บอร์ดเชิงกลแบบ ASMR สำหรับ Mac</strong><br>
  Mechanical-switch / ASMR keyboard sounds for macOS — 100% offline.
</p>

<p align="center">
  <a href="https://github.com/benzz9769/klaw/releases/latest/download/Klaw.app.zip"><strong>ดาวน์โหลด Klaw v2.0.0 (macOS)</strong></a>
  · <a href="https://benzz9769.github.io/klaw/">หน้าเว็บดาวน์โหลด</a>
  · <a href="README-th.md">คู่มือภาษาไทย</a>
</p>

<p align="center">
  <img src="screenshots/01-play.png" width="760" alt="Klaw app screenshot">
</p>

## ฟีเจอร์
- **5 ชุดเสียงสวิตช์เชิงกล/ASMR (CC0)** — Creamy Thock, Cherry MX Blue, MX Brown Tactile, Topre Deep, Silent ASMR (มีเสียงกดลง+ปล่อย)
- **ทำงานเบื้องหลังได้** — ปิดหน้าต่างแล้วยังเล่นเสียงต่อ พร้อมไอคอนเมนูบาร์ keycap (เปิด/ปิดเสียง/เลือกแพ็ก/ออก)
- **UI แบบ aurora glass** — ดีไซน์กระจกพรีเมียม ฟอนต์ไทย Anuphan (OFL) แอนิเมชันนุ่ม และรองรับ Reduced Motion
- **ไอคอน keycap ใหม่** — สร้างด้วยสคริปต์
- **100% ออฟไลน์** — ไม่ส่งข้อมูลออกเน็ต ไม่เก็บข้อมูลการพิมพ์ (เก็บแค่ค่าตั้งค่าในเครื่อง)

## ดาวน์โหลดและติดตั้ง
**ความต้องการระบบ:** macOS 14 (Sonoma) ขึ้นไป · Apple silicon (M1 หรือใหม่กว่า)  
> เวอร์ชันนี้ยังไม่มี build สำหรับ Windows

1. ดาวน์โหลด [`Klaw.app.zip`](https://github.com/benzz9769/klaw/releases/latest/download/Klaw.app.zip) แล้วแตกไฟล์
2. ลาก `Klaw.app` ไปใส่โฟลเดอร์ `Applications` (ถ้ามีตัวเดิมให้เลือก Replace)
3. เปิดครั้งแรก: คลิกขวาที่แอป > **Open** (หรือไปที่ System Settings > Privacy & Security แล้วกด **Open Anyway**) เพราะแอปยังไม่ได้ notarize (ad-hoc signed)
4. เพื่อให้เล่นเสียงนอกแอปได้: ไปที่ System Settings > Privacy & Security > **Accessibility** และ **Input Monitoring** แล้วเปิดให้ `Klaw` จากนั้นกลับมาแอปกด “ตรวจสถานะสิทธิ์ใหม่”

ถ้ายังไม่อนุญาตสิทธิ์ แอปยังเล่นเสียงในแท็บ “เล่นเสียง” (ในแอป) ได้ตามปกติ

## Build จากซอร์ส
```bash
git clone https://github.com/benzz9769/klaw.git
cd klaw
bash scripts/build.sh
# ได้แอปที่ dist/Klaw.app
```
ต้องมี Command Line Tools (`swiftc`) บน macOS 14+ (arm64)

## เครดิต / License
- โค้ดและ UI/ไอคอนต้นฉบับ: [MIT License](LICENSE) © 2026 benzz9769
- เสียงใน `Resources/Sounds/`: CC0 (ดูรายละเอียดแหล่งที่มาใน [Resources/Sounds/CREDITS.md](Resources/Sounds/CREDITS.md))
- ฟอนต์ Anuphan: SIL Open Font License 1.1 (ดู [Resources/Fonts/OFL.txt](Resources/Fonts/OFL.txt))

## ลิงก์
- เว็บไซต์: https://benzz9769.github.io/klaw/
- Source: https://github.com/benzz9769/klaw
- Issues: https://github.com/benzz9769/klaw/issues
- Releases: https://github.com/benzz9769/klaw/releases
