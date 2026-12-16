# POOP project setup — hoverboard in a clean project

All files are in Drive folder WORMHOLE-PRIME. Download and place into
`D:\WORMHOLE\POOP` keeping these exact paths (so the .tscn references resolve):

```
D:\WORMHOLE\POOP\playground\board\board.gd
D:\WORMHOLE\POOP\playground\board\board.tscn
D:\WORMHOLE\POOP\playground\board\board_test.tscn
D:\WORMHOLE\POOP\playground\board\deep_space_sky.gdshader
D:\WORMHOLE\POOP\playground\board\README.md
D:\WORMHOLE\POOP\playground\third_person\player.gd
D:\WORMHOLE\POOP\playground\third_person\third_person_camera.gd
D:\WORMHOLE\POOP\playground\third_person\models\silver_surfer\SilverSurfer.fbx
D:\WORMHOLE\POOP\playground\third_person\models\silver_surfer\textures\silver_surfer_GLOSS.png
D:\WORMHOLE\POOP\playground\third_person\models\silver_surfer\textures\silver_surfer_NORM.png
D:\WORMHOLE\POOP\playground\third_person\models\silver_surfer\textures\silver_surfer_board_GLOSS.png
D:\WORMHOLE\POOP\playground\third_person\models\silver_surfer\textures\silver_surfer_board_NORM.png
```

Drive file mapping (all in WORMHOLE-PRIME):
- board.gd -> 1vD2N_VhxNZBlov7vhwmgHYjVnGbhHuTk
- board.tscn -> 1Afho6xlplBKA1uUWfehxvhoQMLPoVuuo
- board_test.tscn -> 1B9nrqwfvxUtyGBodcyIyxAA8V4EBx0BQ
- deep_space_sky.gdshader -> 1h9ejGkaaHXWcWx730PqR_vvem9WPa40C
- README.md -> 1vROqM1SxCykG5zapC2lkv8RaGUdTu2Y4
- player.gd -> 1CnA_Ed-EYbijWTEa5NlS6I8Pj37nx5Qg
- third_person_camera.gd -> 1UpYY6-SVRTqOGeRjEEY8HPXwwuU7xDcT
- SilverSurfer.fbx -> 1IpU0NMFmyA3W42MxiWk4NaCE1sKRlXc2
- silver_surfer_GLOSS.png -> 18dGTxYvrabKHFjFUN-O6JT_gaJHJ7YIe
- silver_surfer_NORM.png -> 1_WG1Hu-skHKy9dARGKZTfKQ30MRuTZAo
- silver_surfer_board_GLOSS.png -> 19YOvt_XGtH0l3qeyXNRRAbK_G-IieXm-
- silver_surfer_board_NORM.png -> 1fTj9FM1otq9vUIqwvGT_ROgQas-F8hG0

## Input map

The board needs WASD + Space. File `POOP-inputmap.txt` (Drive ID
1G3gDu2cCmuWimBwfbPiiWPMEFumDoF7r) holds the `[input]` section.
Append its full contents to `D:\WORMHOLE\POOP\project.godot`
(replacing any existing `[input]` section if present).

## Run

1. Open D:\WORMHOLE\POOP in Godot 4.8, let it import.
2. Open playground/board/board_test.tscn.
3. Press play. W/S thrust, A/D steer, Space up, C down, Shift boost.
