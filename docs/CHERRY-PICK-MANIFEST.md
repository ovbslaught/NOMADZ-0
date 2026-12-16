# Cherry-pick manifest — NOMADZ-0 -> New Game Project
Copy never move. Source untouched.

2026-12-10
1. Norfolk Bayview graybox
   - Source: VM nomadz-0/norfolk-greybox/data/processed/bayview-heightmap-4m.png (USGS 1M DEM, 4m, 678x599, -3..14m, 2710x2396m)
   - Brought: assets/norfolk/bayview-heightmap.png 110,924 B (8-bit from his 16-bit, source kept), scripts/norfolk_graybox.gd, norfolk_graybox.tscn
   - Still in source for later pieces: Ocean View + Naval heightmaps, OSM buildings/streets, 4 USGS GeoTIFFs
2. Nebula sky
   - Source: Documents/NOMADZ-0/shaders/star_sky.gdshader 2,027 B
   - Brought: shaders/star_sky.gdshader 2,027 B SHA256 40D061DB601879595161C1F72BC322AB5643CF04A34BC774AB51B6EE6B37D16B (src=dst), no textures/dependencies
   - Not brought yet: nebula-skybox-16k.zip 54,119,001 B (heavy, later)

3. GDLLM Agentic Harness 1.7.1 (MIT, Exonfang) - Brett dropped in + enabled 2026-12-10 ~15:21
   - Source on disk: Documents/NOMADZ-0/addons/gdllm-godot-agentic-harness 174 files
   - In project: addons/gdllm-godot-agentic-harness 174 files, hash-same 172, diff 2, extra 0
   - plugin.cfg SHA256 DE05C9FFA45D61577DEF43EDD2D71FF5DD5DDCCE4207FEC519A321D8B50AF151
   - Swallowtail compact JSON proof 2026-12-10: {"scene_path":"res://norfolk_graybox.tscn","valid":true,"issue_count":0,"source":"disk","size":997,"nodes":["NorfolkGraybox:Node3D","WorldEnvironment","Sun:DirectionalLight3D","Camera3D","BayviewTerrain:MeshInstance3D"]}

## Norfolk scale + characters (2026-12-10)
- SCALE TRUTH: real meters. Bayview 2,710 x 2,396 m, heights x5, humans ~1.8 m. Terrain NOT shrunk — editor camera 1,700 m back made player invisible. Select Player/Sol, press F to frame.
- Coat guy = player skin: bk_assets cyberpunk rigged (BlendKit, Brett imported), 1.81 m, capsule mesh hidden, collision/controller kept, spawn (0,9.5,-590), anims Hard stand/Walk/Run/T_pose.
- Sol = space suit version, beside coat guy at (2.5,8.4,-590): assets/characters/space_survivor.glb, copied (never moved) from NOMADZ-0 assets/space_survivor.glb, 520,272 B, SHA256 2396b4cd21b58ba36435c6bc333334f206923b6d4f9e7c2cc3a854a1897c4ff9 both sides. Rigged, idle + run_fwd, scale 0.54 = 1.86 m.
- Heavier spaceman still in NOMADZ-0: assets/roster/mercenary_astronaut/astronaut.fbx 58,653,744 B + Mixamo Idle/Walk/Running. Not imported — freeze risk, Brett's call.

## CORRECTION Sol suit (2026-12-10, Brett live)
- space_survivor = space chick, WRONG. Removed from Norfolk scene.
- Wanted: Iron Man body, helmet OFF, Cope/Sol head on. PRIVATE BUILD ONLY. De-IP repaint/reskin before anything ships — never ship as Iron Man.
- Honest file state: NOMADZ-0 assets/PLAYER-1/models/bleeding_edge/iron_man.obj 1,240,135 B, unrigged, 3 material groups only, helmet NOT a separate mesh, no head bone. Cope_Head.glb in library is byte-identical to Ironman_Chassis.glb (SHA256 34c1ce30...) — mislabel, not a head. PC Cope.obj missing (only .mtl/.import).
- Real head source: VM cooper_1_vgg5.glb, MAT_CHAR_Cooper_Head mesh separate, unrigged.
- So head swap = Blender mesh surgery + rig, not an editor hide/attach. Not faked.
- Rust/Lua/C: black box direct later, no addons dump now.

## Character roster (2026-12-10 ~16:20 EST)
- Assets2Godot v0.11.0 already present+enabled; direct PC-local copy used, no install/dump.
- assets/characters/roster/: player.glb 23,844,032 B sha256 16b783ec2e19245d034326d401796b9bd2635de75f4e38917854316abeee4f9c (no textures, provenance unknown/private); tantalus-pilot-02.glb 13,777,012 B sha256 5b5bc8c1e2c83a8f1268024f845f9bafd51ae675c8849c5a98eece0b6624116f (only zip entry, walk only); characters_male_base_mesh.glb 93,600 B sha256 6613d99f2905f0493112e185cd156ef8023f0a6cc07d33aaa2dbb227ac80c688 (no anims). Copy never move; source=dest.
- Roster Tab/Back(4), not R3: Coat Guy, Player Rig, Tantalus, Male Base, Ball Character (bk_assets rigged 359 joints). space_survivor deliberately out. Scene 6,088->6,307 B, valid 0 issues, scripts compile, GLBs imported. NOT play-tested; restart scene; AABB/yaw/feet/Switch Pro unproven.
