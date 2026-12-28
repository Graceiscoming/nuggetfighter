# Nugget Fighter

เกมไฟติ้ง 2.5D 5 ตัวละคร (นักเก็ต เฟรนช์ฟรายส์ น่องบิ๊ก วิงซ์ ไก่ป๊อบ) ทำด้วย Godot 4.8

สร้างโดย **Graceiscoming**

![นักเก็ต](art/renders/nugget_pose.png)

## วิธีเปิดเกม

1. ดาวน์โหลด [Godot 4.8](https://godotengine.org/download/archive/4.8-stable/) สำหรับ Windows
2. เปิด Godot แล้ว Import ไฟล์ `game/project.godot`
3. กด F5 เพื่อเล่น

สคริปต์ใน `tools/` ต้องมี Godot อยู่ที่ `tools/godot/` และสคริปต์ปั้นโมเดลใน `art/` ต้องมี Blender 5.2.6 อยู่ที่ `tools/blender/blender-5.2.6-windows-x64/` (ไม่ได้รวมไว้ใน repo นี้)

## โครงสร้างโปรเจกต์

- `game/scripts/moves.gd` ค่าทุกท่า (ความเร็ว ดาเมจ ระยะ) และโจทย์คอมโบ แก้ตรงนี้เพื่อจูนเกม
- `game/scripts/sim.gd` กติกาการต่อสู้ทั้งหมด 60 ครั้งต่อวินาที ไม่ผูกกับภาพ
- `game/scripts/bots.gd` บอทและตัวสาธิตคอมโบ
- `fighter_model.gd`, `stage.gd`, `fx.gd`, `hud.gd`, `main.gd` ตัวละคร ฉาก เอฟเฟกต์ หน้าจอ และลำดับเกม
- `game/models/*.glb` โมเดลตัวละคร ก๊อปมาจาก `art/models` ถ้าปั้นใหม่ต้องก๊อปทับแล้วสร้าง .exe ใหม่

คำสั่ง (Git Bash):

- `bash tools/test.sh` ทดสอบคอมโบ การ์ด บอท และหาคอมโบไม่รู้จบ
- `bash tools/build.sh` สร้าง .exe ใหม่
- `bash tools/shots.sh` เล่นเกมอัตโนมัติแล้วถ่ายภาพ (หน้าต่าง 3 บาน อยู่นอกจอ ไม่มีเสียง)
- `python tools/audio/make_audio.py game/audio` สร้างเสียงใหม่
- `bash tools/sheet.sh` ถ่ายภาพทุกท่าของทุกตัวรวมเป็นแผ่นเดียว

## โหมดผจญภัย
- กติกาอยู่ใน `game/scripts/adv.gd` (ไม่มีภาพ ทดสอบเดี่ยวๆ ได้) ภาพ/กล้อง/ปุ่ม/เซฟอยู่ใน `adv_view.gd` หน้าจอข้อมูลอยู่ใน `adv_hud.gd`
- ปรับมอนสเตอร์ ภารกิจ จุดเกิด และท่าที่ปลดล็อก ได้ที่ตารางบนสุดของ `adv.gd` และใน `adv_stages.gd`
- อาวุธ (ส้อม ตะหลิว มีดคู่) ปรับได้ที่ตาราง `WEAPONS` ใน `adv.gd` โมเดลอยู่ใน `Kit.weapon` กระเป๋าเปิดด้วยปุ่ม B
- `bash tools/test_adv.sh weapons` ให้บอทเล่นด่าน 2 ครบทุกตัวทุกอาวุธ, `bash tools/shots_adv.sh advbag advgear:nugget` ถ่ายภาพกระเป๋าและท่าถืออาวุธ
- เซฟ: `%APPDATA%/Godot/app_userdata/Nugget Fighter/adventure_<ตัวละคร>.json`
- `bash tools/test_adv.sh` ให้บอทเก่งและบอทมือใหม่เล่นจนจบด่านทั้ง 5 ตัว, `bash tools/shots_adv.sh` ถ่ายภาพ
- แผนที่ มอนสเตอร์แต่ละจุด และภารกิจของทุกด่านอยู่ใน `game/scripts/adv_stages.gd` ฉากของด่าน 2 คือ `_shelves` `_fridge` `_plate` ใน `adv_view.gd`
- `bash tools/test_adv.sh 2` ทดสอบเฉพาะด่าน 2, `bash tools/shots_adv.sh adv2 adv2boss` ถ่ายภาพเฉพาะด่าน 2
- ด่าน 3 คือ `_hearths` `_night` `_board` `_vent` ใน `adv_view.gd` ส่วนลำดับท่าและลูกน้องของบอสอยู่ใน `PATTERN` กับ `HELPERS` ใน `adv.gd`
- เพิ่มด่านใหม่: ต่อท้ายรายการใน `adv_stages.gd` แล้วเพิ่มช่องใน `progress` กับ `counts` ของ `adv.gd` และทำฉากใน `adv_view.gd`

## เครดิต

- ผู้สร้างเกม: Graceiscoming
- เกมเอนจิน: [Godot Engine](https://godotengine.org) (ไลเซนส์ MIT)
- โปรแกรมทำโมเดล: [Blender](https://www.blender.org)

ข้อความไลเซนส์อยู่ใน [CREDITS.md](CREDITS.md)

© 2026 Graceiscoming
