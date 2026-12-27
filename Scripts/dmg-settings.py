# dmgbuild settings for the SeaPort installer.
# Writes the Finder layout directly, so it works on headless CI (no AppleScript).
# Usage: dmgbuild -s Scripts/dmg-settings.py -D app=build/SeaPort.app \
#                 -D background=Scripts/dmg-background.png "SeaPort" out.dmg
import os.path

app = defines["app"]  # noqa: F821 (injected by dmgbuild)
app_name = os.path.basename(app)

format = "UDZO"
filesystem = "HFS+"
size = None

files = [app]
symlinks = {"Applications": "/Applications"}
hide_extensions = [app_name]

background = defines["background"]  # noqa: F821
window_rect = ((200, 120), (540, 380))
default_view = "icon-view"
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
icon_size = 128
text_size = 13
icon_locations = {
    app_name: (140, 180),
    "Applications": (400, 180),
}
