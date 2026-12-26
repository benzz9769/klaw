# Klaw Sound Credits

เสียงทั้งหมดในโฟลเดอร์นี้เป็นไฟล์เสียงคีย์บอร์ดที่นำมาจากแหล่ง open-source แล้วตัด/ปรับระดับเสียง/แปลงฟอร์แมตเพื่อใช้ใน Klaw (runtime ออฟไลน์) โดยให้เครดิตตามสิทธิ์ของต้นทาง

## แหล่งที่ใช้จริง

### 1) ArahKarya/thock
- ใช้ในแพ็ก: `creamy_thock`, `brown_tactile` (บางส่วน), `topre_depth`, `silent_cream`
- ไฟล์ต้นทาง: `src-tauri/sounds/thock/*`, `tactile/*`, `heavy/*`, `silent/*`
- สิทธิ์เสียง: CC0 1.0 (เสียงสังเคราะห์โดยผู้สร้างโปรเจกต์) / โค้ดโปรเจกต์ MIT
- แหล่งที่มา: https://github.com/ArahKarya/thock

### 2) gumruyanzh/keyslam-packs (MX Blue)
- ใช้ในแพ็ก: `cherry_blue`
- ไฟล์ต้นทาง: `examples/mx-blue/*.wav` (key-soft/medium/hard/slam, up, wide-*)
- สิทธิ์: CC0 1.0 (ตัดจาก Freesound CC0 โดย EricsSoundschmiede ตาม pack metadata)
- แหล่งที่มา: https://github.com/gumruyanzh/keyslam-packs

### 3) zordhalo/clatterbox (Tactile pack)
- ใช้ในแพ็ก: `brown_tactile` (down/up/enter/backspace variations)
- ไฟล์ต้นทาง: `src-tauri/resources/packs/tactile/*.mp3`
- สิทธิ์: CC0 (ตาม CREDITS ของแพ็กต้นทาง; เสียงจาก Freesound โดย StavSounds)
- แหล่งที่มา: https://github.com/zordhalo/clatterbox

## หมายเหตุ
- ไฟล์ถูกแปลงเป็น WAV 48kHz mono 16-bit, trim หัว/ท้าย, ปรับระดับเสียงให้ใกล้กัน และสร้าง variation บางส่วนด้วย pitch/volume เล็กน้อยจากไฟล์ต้นทางเดียวกัน
- ไม่ได้ใช้เสียงจากแหล่งที่สิทธิ์ไม่ชัดเจน (เช่น mechvibes-lofi-sounds ที่ไม่ระบุ license) และไม่ได้คัดลอกโค้ดจากโปรเจกต์ต้นทาง
- วันที่รวบรวม/สร้าง: 2026-12-26
