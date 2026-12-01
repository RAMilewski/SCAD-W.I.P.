"""Throwaway: play a mini demo at W x H with overlays and grab the window.
usage: shoot.py W H new|old OUT.png   (old = the previous plain stretch)"""
import os, sys, tempfile, time
W, H, mode, out = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3], sys.argv[4]
SANDBOX = "/Users/ram/Repositories/BelfrySCAD_Dev/Demo Sandbox"

from PySide6.QtCore import QEventLoop, QTimer, Qt
from PySide6.QtGui import QSurfaceFormat
from PySide6.QtWidgets import QApplication
fmt = QSurfaceFormat(); fmt.setVersion(3, 3)
fmt.setProfile(QSurfaceFormat.OpenGLContextProfile.CoreProfile)
fmt.setDepthBufferSize(24); fmt.setSamples(4)
QSurfaceFormat.setDefaultFormat(fmt)
app = QApplication([]); app.setApplicationName("BelfrySCAD")

from belfryscad.settings import use_scratch_settings
use_scratch_settings(tempfile.mkdtemp(prefix="shoot_"), seed=True)
from belfryscad.window.main_window import MainWindow
from belfryscad.window import demo_player as dp
if mode == "old":
    dp._window_bands = lambda w: (0, 0)

def run(ms):
    loop = QEventLoop(); QTimer.singleShot(ms, loop.quit); loop.exec()

win = MainWindow(); win.persist_settings = False; win.skip_unsaved_prompts = True
win.move(150, 130); win.show(); run(800)

script = f"""@rate 400
@mainwin size {W} {H}
@pause 0.5
@view center
@view iso
@type cube(50);
@render
@view all
@pause 1
@super on RtC/Alignment.png
@super on RtC/Cube.png
@super on RtC/Origin_Arrow.png
@pause 6
"""
player = dp.DemoPlayer(win, dp.parse(script), SANDBOX)
win._demo_player = player

from PySide6.QtWidgets import QDockWidget
editor_dock = next(d for d in win.findChildren(QDockWidget) if d.objectName() == "EditorDock")

player.start()
t0 = time.monotonic()
docked = False
while time.monotonic() - t0 < 40:
    run(50)
    if not docked and win.width() == W and win.height() == H:
        run(300)
        red = round(900 * W / 1920)
        win.resizeDocks([editor_dock], [red - 5], Qt.Orientation.Horizontal)
        docked = True
    sup = win.findChildren(dp._Superimpose)
    if len(sup) == 3:
        run(700)
        break
vp = win._viewport
print(f"{mode} {W}x{H}: red line x={round(900 * W / 1920)}  viewport left={vp.mapTo(win, vp.rect().topLeft()).x()}"
      f"  bands={dp._window_bands(win)}")
win.grab().save(out)
player.stop()
from belfryscad.main import hard_exit; hard_exit(0)
