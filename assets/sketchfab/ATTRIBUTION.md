# Sketchfab attribution — res://assets/sketchfab/

License manifest for every model in this folder. Verified 2026-11-30 by
matching each local GLB's triangle + animation counts against the Sketchfab
API model record. Sketchfab GLBs carry no license field in their JSON, so
the match evidence below IS the verification. No manifest entry = unverified
= not used in any proof or build.

| File | Sketchfab title | Author | License | Source URL | Match evidence |
|---|---|---|---|---|---|
| `astronaut_7_tbdq.glb` | Astronaut | IvanPetrov | CC-BY | https://sketchfab.com/3d-models/astronaut-d5a16f7ec11c4b1d876059cbf6adbf56 | tris 10808 = API faceCount 10808, anims 0 = 0 |
| `space_survivor_26_sx66.glb` | space survivor | s.probka | CC-BY | https://sketchfab.com/3d-models/space-survivor-cd2576b76a0d4ff5a33e0806c25b86c8 | tris 1704 vs faceCount 1706, anims 2 = 2 |
| `free__atlanta_corperate_office_building_28_91yl.glb` | free__atlanta_corperate_office_building | SheN459 | CC-BY | https://sketchfab.com/3d-models/free--atlanta-corperate-office-building-6c166495fa164733a8fb5df007b4dbbd | tris 37290 = faceCount 37290, anims 0 = 0 |
| `cooper_1_vgg5.glb` | UNKNOWN — UNVERIFIED | unknown | unknown | — | tris 8476 matches NO candidate; NOT julien_hondaa's "Cooper" (4427 faces). Do not use. |
| `sol_x_forge7_v2.glb` | (not Sketchfab — Brett's own Blender build) | Brett / Cosmic Key | own IP | — | generator: Khronos glTF Blender I/O v4.2.83, 4 anims |

Corrections to the Nov 23 lane's header comment in `scene/sim/sketchfab_link.gd`:
- "Cooper — Julien Honda — CC-BY-SA-4.0" is WRONG for the file on disk (8476 vs 4427 tris).
- "Atlanta building — 99.Miles" is the WRONG AUTHOR — the file on disk is SheN459's model.
- Astronaut/IvanPetrov and space survivor/s.probka were correct and are now measurement-confirmed.

Workflow: `~/workspace/nomadz-0/sketchfab-retexture-workflow-2026-11-30.md`
