# Klaw Sound Credits (v3.0)

เสียงทั้งหมดทำงานออฟไลน์ในเครื่อง ไม่มีการสตรีมหรือส่งข้อมูลออกไป

## 1) ชุดคีย์บอร์ดเดิม 5 ชุด (ไม่ได้แก้ไขใน v3)

| แพ็ก | แหล่งที่มา | สิทธิ์ |
|---|---|---|
| `creamy_thock`, `brown_tactile`, `topre_depth`, `silent_cream` | [ArahKarya/thock](https://github.com/ArahKarya/thock) — `src-tauri/sounds/{thock,tactile,heavy,silent}` (ตัด/ปรับระดับ/ทำ variation) | เสียง CC0 1.0, โค้ด MIT |
| `cherry_blue` | [gumruyanzh/keyslam-packs](https://github.com/gumruyanzh/keyslam-packs) — `examples/mx-blue` | CC0 1.0 |
| `brown_tactile` | [zordhalo/clatterbox](https://github.com/zordhalo/clatterbox) — `src-tauri/resources/packs/tactile` (ผสมบางส่วน) | CC0 |

## 2) ชุดคีย์บอร์ดใหม่ 5 ชุด + เมาส์ (v3)

สร้างใหม่ offline ด้วย `scripts/generate_sounds_v3.py` โดยนำไฟล์ต้นฉบับ CC0 จาก ArahKarya/thock ที่คัดลอกไว้ใน `scripts/vendor/arah/` มาปรับ pitch, envelope, resonance และผสมเลเยอร์เสียงใหม่:

| แพ็ก | ไฟล์ต้นทางหลัก | แนวเสียง |
|---|---|---|
| `matcha_linear` | `tactile` | นุ่มนวล กลม ทุ้มเล็กน้อย |
| `sakura_clicky` | `clicky` | คลิกสว่าง เบา ใส |
| `sumi_ink` | `thock` + `heavy` | ทุ้มลึก นุ่ม แน่น |
| `take_bamboo` | `typewriter` | กลวง ๆ ไม้ไผ่ |
| `washi_origami` | `silent` + `clicky` | กระดาษนุ่ม แห้งเบา |
| `kumo_click` | `mouse_press` จาก `thock` | คลิกเมาส์นุ่ม + ล้อเมาส์สังเคราะห์ |

ใน v3.1.0 ไฟล์ `kumo_click` ถูกเพิ่มความดังด้วยเมคอัพเกนและพีคลิมิตเตอร์ที่เพดานประมาณ -1 dBFS โดยไม่ตัดคลื่นแบบ hard clip สคริปต์: `scripts/boost_mouse_sounds.py`

## 3) ธรรมชาติ เครื่องดนตรี และบรรยากาศ (v3)

สร้างด้วยการสังเคราะห์คลื่นเสียงเองทั้งหมดใน `scripts/generate_sounds_v3.py` ไม่ได้คัดลอกจากแหล่งบันทึกเสียงหรือไลบรารีใด:

- ธรรมชาติ: `ame_rain` (หยดน้ำ), `kawa_stream` (ฟองน้ำ/ลำธาร), `kaze_wind` (ลมพัด), `yuki_snow` (เสียงบดหิมะ)
- เครื่องดนตรี: `koto`, `shamisen`, `fue`, `taiko`, `suzu` — โน้ต 10 ระดับเรียงตามบันไดเสียง Yo (D E G A B) พร้อมเสียงพิเศษสำหรับ Space / Enter / Backspace / Modifier / Punct
- บรรยากาศพื้นหลัง: `ambience/rain.wav`, `ambience/stream.wav`, `ambience/wind.wav` — สเตอรีโอ 48 kHz วนซ้ำแบบ crossfade

## หมายเหตุทางเทคนิค

- ไฟล์เสียงแพ็กเป็น WAV 48 kHz mono 16-bit; ไฟล์บรรยากาศเป็น stereo 48 kHz 16-bit
- ไม่ได้ใช้เสียงจากแหล่งที่สิทธิ์ไม่ชัดเจน และไม่ได้คัดลอกโค้ดจากโปรเจกต์ต้นทาง
- วันที่สร้าง/รวบรวม v3: 2026-12-27
