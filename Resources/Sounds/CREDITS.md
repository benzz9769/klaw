# Klaw Sound Credits (v3.2)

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

ใน v3.1.0 ไฟล์ `kumo_click` ถูกเพิ่มความดังด้วยเมคอัพเกนและพีคลิมิตเตอร์ที่เพดานประมาณ -1 dBFS สคริปต์: `scripts/boost_mouse_sounds.py`

## 3) ธรรมชาติ เครื่องดนตรี และบรรยากาศ (v3)

สร้างด้วยการสังเคราะห์คลื่นเสียงเองทั้งหมดใน `scripts/generate_sounds_v3.py`:

- ธรรมชาติ: `ame_rain`, `kawa_stream`, `kaze_wind`, `yuki_snow`
- เครื่องดนตรี: `koto`, `shamisen`, `fue`, `taiko`, `suzu`
- บรรยากาศ: `ambience/rain.wav`, `ambience/stream.wav`, `ambience/wind.wav`

## 4) ชุดใหม่ใน v3.2

สร้างด้วย `scripts/generate_sounds_v32.py` ไฟล์ชุดใหม่เก็บเป็น ALAC ในคอนเทนเนอร์ CAF ชุดเก่ายังเป็น WAV

### เมาส์เกมมิ่ง

ผสมคลิก CC0 จาก `scripts/vendor/arah/` กับชั้นเสียงที่สังเคราะห์เอง แล้วปรับ RMS และจำกัดพีคแบบเดียวกับ `scripts/boost_mouse_sounds.py`

| แพ็ก | แหล่ง | สิทธิ์ | สิ่งที่ทำ |
|---|---|---|---|
| `optical_snap` | ArahKarya/thock `clicky` mouse press/release + synthesis | CC0 1.0 + original MIT | กรองให้สั้น แห้ง แยกซ้าย/ขวา/ล้อ |
| `mechanical_crisp` | thock `thock` mouse + synthesis | CC0 1.0 + original MIT | เพิ่มจังหวะคลิกสองชั้น |
| `heavy_alloy` | thock `heavy` mouse + synthesis | CC0 1.0 + original MIT | เพิ่มเสียงโลหะสังเคราะห์ |
| `night_stealth` | thock `silent` mouse + synthesis | CC0 1.0 + original MIT | ลดความถี่สูงให้เงียบลง |
| `arcade_pulse` | synthesis ทั้งชุด โดยมีชั้นคลิก CC0 บาง ๆ | original MIT; click layer CC0 | คลื่นสี่เหลี่ยมแบบอาร์เคด |

### เมาส์เครื่องดนตรี

| แพ็ก | แหล่ง | ผู้สร้าง | สิทธิ์ | สิ่งที่ทำ |
|---|---|---|---|---|
| `kalimba_tap` | [VCSL Kalimba, Kenya](https://github.com/sgossner/VCSL/tree/master/Idiophones/Plucked%20Idiophones/Kalimba,%20Kenya) | Versilian Studios LLC | CC0 1.0 | ตัดให้สั้น แปลงเป็นโมโน 48 kHz แยกซ้าย ขวา และล้อ |
| `marimba_pop` | [VSCO 2 CE Marimba](https://github.com/sgossner/VSCO-2-CE/tree/master/Percussion/Marimba) | Versilian Studios / Sam Gossner | CC0 1.0 | ตัด ปรับระดับ และเลื่อนระดับเสียงบางโน้ต |
| `glass_harp_bells` | [VSCO 2 CE Glock](https://github.com/sgossner/VSCO-2-CE/tree/master/Percussion/Glock) | Versilian Studios / Sam Gossner; glock samples associated with Ivy Audio / Simon Dalzell where applicable | CC0 1.0 | ตัด ปรับระดับ และเลื่อนระดับเสียง |

VSCO 2 CE ขอให้ให้เครดิต Versilian Studios / Sam Gossner และ Ivy Audio / Simon Dalzell และไม่ขายตัวอย่างเสียงโดยตรง ดู [Readme.txt](https://github.com/sgossner/VSCO-2-CE/blob/master/Readme.txt) และ [LICENSE](https://github.com/sgossner/VSCO-2-CE/blob/master/LICENSE)

### คีย์บอร์ดพรีเมียม

| แพ็ก | แหล่ง | สิทธิ์ |
|---|---|---|
| `walnut_tactile` | thock `tactile` + `thock` และชั้นไม้สังเคราะห์ | CC0 1.0 + original MIT |
| `ivory_marbly` | thock `heavy` + synthesis | CC0 1.0 + original MIT |
| `aluminium_clack` | thock `clicky` + synthesis | CC0 1.0 + original MIT |
| `gasket_velvet` | thock `silent` + synthesis | CC0 1.0 + original MIT |
| `hall_effect` | thock `tactile` / `silent` + synthesis | CC0 1.0 + original MIT |

### เปียโน กีตาร์ ระนาดเอก

| แพ็ก | แหล่ง | ผู้สร้าง | สิทธิ์ | สิ่งที่ทำ |
|---|---|---|---|---|
| `upright_piano` | [VSCO 2 CE Upright Piano](https://github.com/sgossner/VSCO-2-CE/tree/master/Keys/Upright%20Piano) | Versilian Studios / Sam Gossner | CC0 1.0 | เลือกไดนามิกเบา ตัดหาง แปลงโมโน 48 kHz เลื่อนระดับเสียงให้ครบ 12 โน้ต และทำคอร์ด Space/Enter |
| `nylon_guitar` | [FreePats Spanish classical guitar](https://github.com/freepats/spanish-classical-guitar) | Roberto of FreePats, recorded 2008 | CC0 1.0 | แปลง FLAC เป็นโมโน 48 kHz ตัดหาง เลื่อนระดับเสียงเมื่อโน้ตต้นทางไม่ตรง และทำคอร์ด |
| `ranad_ek` | modal synthesis in `scripts/generate_sounds_v32.py` | Klaw project | original MIT | 14 ลูก × เบา/แรง ตามระบบ 7 เสียงเท่ากันโดยประมาณ (171.43 เซนต์) ไม่ได้ใช้ไฟล์บันทึกจากภาพยนตร์หรือคลิปที่มีลิขสิทธิ์ |

### ฉากระนาดเอก

| ไฟล์ | แหล่ง | สิทธิ์ |
|---|---|---|
| `cutscene/ranad_choed_solo.json` | ท่อนบรรเลงใหม่ที่แต่งจากสำนวนเพลงเชิด ไม่ได้ถอดทางเดี่ยวของภาพยนตร์โหมโรง และไม่ได้ใช้เสียงจากคลิปหรือแผ่นที่มีลิขสิทธิ์ | original MIT |
| `cutscene/voice_take1.wav`, `voice_take2.wav`, `voice_take3.wav` | เจ้าของคลังบันทึกเสียงเอง ประโยค “เรียกข้างั้นเหรอ” ต้นฉบับอยู่ที่ `scripts/vendor/voice/take1.m4a`, `take2.m4a`, `take3.m4a` | MIT, recorded by the repo owner |
| ค่าเริ่มต้นของฉาก | `voice_take2.wav` | take 2 มีฟอร์แมนต์ชัด เสียงพยัญชนะขึ้นชัด และพื้นเสียงเงียบกว่า take 1; take 3 สั้นและท้ายประโยคเบากว่า เมื่อเล่นซ้ำ แอปสุ่มใช้เทคอื่น |

การประมวลผลเสียงพูด: ตัดความเงียบ ลดเสียงรบกวนอย่างอ่อน ยกย่านต่ำเล็กน้อย ใส่หางห้องสั้น และปรับความดังประมาณ -16 LUFS โดยคงเสียงเดิมให้จำได้ สคริปต์: `scripts/process_voice_v32.py`

หากต้องการแทนที่เทคใดเทคหนึ่ง ให้วางไฟล์ WAV 48 kHz mono 16-bit ที่ `Resources/Sounds/cutscene/voice_take1.wav`, `voice_take2.wav` หรือ `voice_take3.wav` ความดังเป้าหมายประมาณ -16 LUFS และพีคไม่เกิน -1 dBFS

## ภาพมาสคอตและแบบหน้าจอ (v3.2 redesign)

ภาพด้านล่างเป็น generated artwork commissioned by the repo owner และเผยแพร่ภายใต้สัญญาอนุญาต MIT ของคลังนี้

| ไฟล์ | ใช้ทำอะไร |
|---|---|
| `assets/redesign/A_idle.jpg`, `A_listen.jpg`, `A_tap.jpg` | ท่าปกติของมาสคอตคีย์แคป ตัดพื้นหลังแล้วส่งออกที่ `Resources/Mascot/` |
| `assets/redesign/B_stance.jpg`, `B_strike.jpg`, `B_victory.jpg` | ท่าฮีโร่ตอนแปลงร่างในฉากระนาดเอก ตัดพื้นหลังแล้วส่งออกที่ `Resources/Mascot/` |
| `assets/redesign/concept_A_sheet.jpg`, `concept_B_sheet.jpg`, `dashboard_A_chosen.jpg` | แบบอ้างอิงทิศทางภาพ ไม่ได้ใช้เป็นหน้าจอจริง |
| `assets/redesign/old_v31_screenshot.png` | ภาพหน้าจอ v3.1 ที่ใช้อ้างอิงโทนอุ่นของแดชบอร์ด |

สคริปต์ตัดพื้นหลัง: `scripts/prepare_mascot_v32.py` ตาแคปซูลสีขาวถูกคงความทึบไว้ ไม่ได้ถูกเจาะเป็นพื้นหลัง

## หมายเหตุทางเทคนิค

- ชุดเดิมเป็น WAV 48 kHz mono 16-bit ชุดใหม่ใน v3.2 เป็น ALAC ในไฟล์ `.caf` เสียงพูดเป็น WAV เพื่อให้เจ้าของแทนที่ไฟล์ได้โดยตรง
- ไม่ใช้ Piper หรือเสียงสังเคราะห์ที่ห้ามใช้เชิงพาณิชย์
- ไม่ใช้เสียงจากภาพยนตร์ เกม หรือการบันทึกที่มีลิขสิทธิ์
- วันที่รวบรวม v3.2: 2027-01-02
