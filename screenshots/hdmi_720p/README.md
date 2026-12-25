# 720p HDMI output

What the KC705 sends to the monitor: the 320x200 frame scaled 3x to 960x600, centred in 1280x720 with black borders, through the palette and BT.601 YCbCr 4:2:2 path, decoded back to RGB. These were made with tools/render_hdmi_720p.py, whose model matched the RTL simulation on every HDMI word of a frame.

| File | Source frame |
|---|---|
| [01_title_screen_720p.png](01_title_screen_720p.png) | [menus/01_title_screen.png](../menus/01_title_screen.png) |
| [02_imps_and_zombies_720p.png](02_imps_and_zombies_720p.png) | [gameplay/imps_and_zombies.png](../gameplay/imps_and_zombies.png) |
| [03_stairway_kill_720p.png](03_stairway_kill_720p.png) | [gameplay/stairway_combat.png](../gameplay/stairway_combat.png) |
| [04_automap_720p.png](04_automap_720p.png) | [gameplay/automap.png](../gameplay/automap.png) |
