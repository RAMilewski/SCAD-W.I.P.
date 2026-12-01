"""Throwaway: measure the main window's fixed top/bottom bands at several sizes.
Reads a COPY of the real settings (scratch dir); writes nothing back."""
import sys, tempfile
from PySide6.QtCore import QTimer, QPoint
from PySide6.QtGui import QSurfaceFormat
from PySide6.QtWidgets import QApplication, QToolBar, QDockWidget

fmt = QSurfaceFormat()
fmt.setVersion(3, 3)
fmt.setProfile(QSurfaceFormat.OpenGLContextProfile.CoreProfile)
fmt.setDepthBufferSize(24)
fmt.setSamples(4)
QSurfaceFormat.setDefaultFormat(fmt)

app = QApplication(sys.argv)
app.setApplicationName("BelfrySCAD")

from belfryscad.settings import use_scratch_settings
print("scratch settings:", use_scratch_settings(tempfile.mkdtemp(prefix="bands_"), seed=True))

from belfryscad.window.main_window import MainWindow
win = MainWindow()
win.persist_settings = False
win.skip_unsaved_prompts = True
win.move(150, 130)
win.show()

sizes = [(1920, 1080), (1600, 900), (1280, 720)]

def r(g):
    return f"x={g.x():4d} y={g.y():4d} w={g.width():4d} h={g.height():4d}"

def measure(w, h):
    print(f"\n=== requested {w}x{h}; actual window rect {win.width()}x{win.height()}"
          f"  (frame {win.frameGeometry().width()}x{win.frameGeometry().height()}, dpr {win.devicePixelRatioF()})")
    for tb in win.findChildren(QToolBar):
        if tb.parent() is win:
            print(f"  toolbar {tb.objectName():16s} visible={tb.isVisible()!s:5s} area={win.toolBarArea(tb).name:22s} {r(tb.geometry())}")
    vp = win._viewport
    top = vp.mapTo(win, QPoint(0, 0)).y()
    print(f"  viewport  top={top}  {vp.width()}x{vp.height()}  left={vp.mapTo(win, QPoint(0,0)).x()}")
    for d in win.findChildren(QDockWidget):
        if d.isVisible() and not d.isFloating():
            p = d.mapTo(win, QPoint(0, 0))
            print(f"  dock {d.objectName() or d.windowTitle():20s} x={p.x():4d} y={p.y():4d} w={d.width():4d} h={d.height():4d}")
    sb = win.statusBar()
    print(f"  statusbar {r(sb.geometry())} visible={sb.isVisible()}")
    bottom = win.height() - (top + vp.height())
    print(f"  ==> TOP band = {top}   MIDDLE = {vp.height()}   BOTTOM band = {bottom}   (sum {top + vp.height() + bottom})")

def step(i=0):
    if i > 0:
        measure(*sizes[i - 1])
    if i == len(sizes):
        win.close()
        app.quit()
        return
    win.resize(*sizes[i])
    QTimer.singleShot(1200, lambda: step(i + 1))

QTimer.singleShot(1500, step)
app.exec()
