"""dmgbuild -s settings.py -D app=<Moodiary.app> -D background=<background.png> Moodiary out.dmg

background.png and background@2x.png are rendered from background.svg with rsvg-convert (-z 2 for @2x).
"""

import os.path

app = defines["app"]  # noqa: F821
name = os.path.basename(app)

format = "ULMO"
filesystem = "APFS"
files = [app]
symlinks = {"Applications": "/Applications"}
icon = os.path.join(app, "Contents/Resources/Moodiary.icns")

background = defines["background"]  # noqa: F821  (dmgbuild adds @2x itself)
window_rect = ((240, 200), (660, 420))
default_view = "icon-view"
show_status_bar = show_tab_view = show_toolbar = show_pathbar = show_sidebar = False
icon_size = 128
text_size = 13
icon_locations = {name: (164, 181), "Applications": (496, 181)}
