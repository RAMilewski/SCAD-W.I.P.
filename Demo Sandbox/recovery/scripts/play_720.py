"""Throwaway: play Demo Sandbox/RtC_Auto.demo at 1280x720 (size line changed in
memory only), with a scratch copy of the settings so nothing is saved back."""
import re, tempfile
from PySide6.QtCore import QTimer
from PySide6.QtGui import QSurfaceFormat
from PySide6.QtWidgets import QApplication

SANDBOX = "/Users/ram/Repositories/BelfrySCAD_Dev/Demo Sandbox"
fmt = QSurfaceFormat(); fmt.setVersion(3, 3)
fmt.setProfile(QSurfaceFormat.OpenGLContextProfile.CoreProfile)
fmt.setDepthBufferSize(24); fmt.setSamples(4)
QSurfaceFormat.setDefaultFormat(fmt)
app = QApplication([]); app.setApplicationName("BelfrySCAD")

from belfryscad.settings import use_scratch_settings
use_scratch_settings(tempfile.mkdtemp(prefix="play720_"), seed=True)
from belfryscad.window.main_window import MainWindow
from belfryscad.window import demo_player as dp

text = open(f"{SANDBOX}/RtC_Auto.demo", encoding="utf-8").read()
text, n = re.subn(r"(?im)^@mainwin size .*$", "@mainwin size 1280 720", text)
assert n == 1, n

win = MainWindow(); win.persist_settings = False; win.skip_unsaved_prompts = True
win.show()

def go():
    win._demo_player = dp.DemoPlayer(win, dp.parse(text), SANDBOX)
    win._demo_player.start()
QTimer.singleShot(1000, go)
app.exec()
from belfryscad.main import hard_exit; hard_exit(0)
