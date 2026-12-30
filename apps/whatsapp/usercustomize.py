"""Copper for WhatsApp (ZapZap): the slim bar on top, and the chat list for the right-click menu in the dock.

Python loads this file by itself because PYTHONPATH points at its folder. It changes ZapZap's own optional
title bar (system/csr). If anything here no longer fits a new version, ZapZap's normal bar is used.
"""
import importlib.abc
import importlib.machinery
import json
import os
import sys

TARGET = "zapzap.ui.components.client_side_window"
HEIGHT = 34
BAR, INK, DIM, COPPER = "#1b1613", "#ece5df", "#aca199", "#dc7c3f"
REST, AWAY, HOVER, CLOSE, MARK = "#c9b3a2", "#75675d", "#f7dcc0", "#8fc6ea", "#1b1613"
LOGO = (
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="%s" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">'
    '<path d="M5.500 5h13A1.800 1.800 0 0 1 20.300 6.800v8A1.800 1.800 0 0 1 18.500 16.600H11.500L7 20.500V16.600H5.500A1.800 1.800 0 0 1 3.700 14.800v-8A1.800 1.800 0 0 1 5.500 5z"/></svg>'
)

# Newest chats: those with new messages first. Names and counts only, no messages. Archived and locked chats stay out.
CHATS = """(() => {
  const all = require("WAWebChatCollection").ChatCollection.getModelsArray(), G = require("WAWebChatGetters");
  const ask = (f, c, d) => { try { return f(c) ?? d; } catch (e) { return d; } };
  const list = all.filter(c => !ask(G.getArchive, c, false) && !ask(G.getIsLocked, c, false) && !ask(G.getIsNewsletter, c, false) && !ask(G.getIsBroadcast, c, false) && c.t)
    .sort((a, b) => b.t - a.t).map(c => ({
      id: c.id._serialized, name: String(c.formattedTitle || c.title || c.name || ""), unread: Math.max(0, c.unreadCount | 0), marked: c.unreadCount < 0,
      time: c.t, muted: ask(G.getMuteExpiration, c, 0) !== 0, group: !!ask(G.getIsGroup, c, false) }));
  const news = list.filter(c => c.unread || c.marked);
  return { waiting: news.filter(c => !c.muted).length, chats: [...news.slice(0, 5), ...list.filter(c => !c.unread && !c.marked).slice(0, 5)] };
})()"""
OPEN = """(id => {
  const chat = require("WAWebChatCollection").ChatCollection.getModelsArray().find(c => c.id._serialized === id);
  if (chat) require("WAWebCmd").Cmd.openChatBottom({ chat });
  return !!chat;
})(%s)"""


def bridge():
    """Answers the dock through a socket that only this user can open."""
    from PyQt6.QtCore import QObject, QTimer
    from PyQt6.QtNetwork import QLocalServer
    from PyQt6.QtWidgets import QApplication

    class Bridge(QObject):
        def __init__(self, parent):
            super().__init__(parent)
            path = os.path.join(os.environ["XDG_RUNTIME_DIR"], "app", os.environ.get("FLATPAK_ID", "com.rtosta.zapzap"), "cu29.sock")
            QLocalServer.removeServer(path)
            self.server = QLocalServer(self)
            self.server.setSocketOptions(QLocalServer.SocketOption.UserAccessOption)
            self.server.newConnection.connect(self.welcome)
            self.guests, self.waiting = [], -1
            if not self.server.listen(path):
                print("cu29 chats:", self.server.errorString(), file=sys.stderr)
            self.timer = QTimer(self, interval=2000)
            self.timer.timeout.connect(self.look)
            self.timer.start()

        def home(self):
            return next((w for w in QApplication.allWidgets() if hasattr(w, "browser") and hasattr(w, "restore_window")), None)

        def view(self):
            home = self.home()
            return home.browser.current_webview() if home else None

        def tell(self, what, guests=None):
            for g in guests or self.guests:
                g.write(json.dumps(what).encode() + b"\n")
                g.flush()

        def look(self):
            # The page writes the number of chats with new messages in its title: (3) WhatsApp
            view = self.view() if self.guests else None
            if view is None:
                return
            n = int("".join(c for c in view.title() if c.isdigit()) or 0)
            if n != self.waiting:
                self.waiting = n
                self.tell({"waiting": n})

        def welcome(self):
            while guest := self.server.nextPendingConnection():
                self.guests.append(guest)
                self.waiting = -1
                guest.readyRead.connect(lambda g=guest: self.hear(g))
                guest.disconnected.connect(lambda g=guest: (g in self.guests and self.guests.remove(g), g.deleteLater()))

        def hear(self, guest):
            while guest.canReadLine():
                try:
                    self.do(guest, json.loads(bytes(guest.readLine())))
                except Exception as e:
                    print("cu29 chats:", repr(e), file=sys.stderr)

        def do(self, guest, ask):
            view, what = self.view(), ask.get("do")
            if view is None:
                return
            if what == "list":
                view.page().runJavaScript(CHATS, lambda got: guest in self.guests and self.tell(got or {"chats": []}, [guest]))
                return
            if what == "open":
                view.page().runJavaScript(OPEN % json.dumps(str(ask["id"])))
            elif what == "new":
                self.home().new_chat()
            self.home().restore_window()

    app = QApplication.instance()
    app.cu29 = Bridge(app)


def dress(m):
    from PyQt6.QtCore import QByteArray, QEvent, QPointF, QRectF, Qt, QTimer
    from PyQt6.QtGui import QColor, QFont, QPainter, QPen
    from PyQt6.QtSvg import QSvgRenderer
    from PyQt6.QtWidgets import QAbstractButton

    class Dot(QAbstractButton):
        def __init__(self, bar, kind, name):
            super().__init__(bar)
            self.kind = kind
            self.setFixedSize(28, 28)
            self.setFocusPolicy(Qt.FocusPolicy.NoFocus)
            self.setAttribute(Qt.WidgetAttribute.WA_Hover)
            self.setAccessibleName(name)

        def paintEvent(self, _event):
            p = QPainter(self)
            p.setRenderHint(QPainter.RenderHint.Antialiasing)
            c = QPointF(self.width() / 2, self.height() / 2)
            if self.underMouse() or self.isDown():
                p.setPen(Qt.PenStyle.NoPen)
                p.setBrush(QColor(CLOSE if self.kind == "close" else HOVER))
                p.drawEllipse(c, 11, 11)
                p.setPen(QPen(QColor(MARK), 1.8, cap=Qt.PenCapStyle.RoundCap, join=Qt.PenJoinStyle.RoundJoin))
                p.setBrush(Qt.BrushStyle.NoBrush)
                if self.kind == "minimize":
                    p.drawLine(c + QPointF(-4, 0), c + QPointF(4, 0))
                elif self.kind == "maximize":
                    p.drawRoundedRect(QRectF(c.x() - 4, c.y() - 4, 8, 8), 1.5, 1.5)
                else:
                    p.drawLine(c + QPointF(-3.5, -3.5), c + QPointF(3.5, 3.5))
                    p.drawLine(c + QPointF(3.5, -3.5), c + QPointF(-3.5, 3.5))
                return
            tone = QColor(REST if self.window().isActiveWindow() else AWAY)
            if self.kind == "maximize":
                p.setPen(QPen(tone, 2.5))
                p.drawRoundedRect(QRectF(c.x() - 5.75, c.y() - 5.75, 11.5, 11.5), 4, 4)
                return
            p.setPen(Qt.PenStyle.NoPen)
            p.setBrush(tone)
            if self.kind == "minimize":
                p.drawRoundedRect(QRectF(c.x() - 8, c.y() - 2.5, 16, 5), 2.5, 2.5)
            else:
                p.drawEllipse(c, 7, 7)

    class Bar(m._TitleBar):
        dressed = False

        def __init__(self, *args, **kwargs):
            super().__init__(*args, **kwargs)
            for old in (self.minimize_button, self.maximize_button, self.close_button, self.title_label):
                self.layout.removeWidget(old)
                old.hide()
                old.deleteLater()
            self.setFixedHeight(HEIGHT)
            self.minimize_button = Dot(self, "minimize", "Minimize")
            self.maximize_button = Dot(self, "maximize", "Maximize")
            self.close_button = Dot(self, "close", "Close")
            self.minimize_button.clicked.connect(self.host_window.showMinimized)
            self.maximize_button.clicked.connect(self.toggle_maximize)
            self.close_button.clicked.connect(self.host_window.close)
            while self.layout.count():
                self.layout.takeAt(0)
            self.layout.setContentsMargins(14, 0, 10, 0)
            self.layout.setSpacing(3)
            self.layout.addStretch()
            for b in (self.minimize_button, self.maximize_button, self.close_button):
                self.layout.addWidget(b)
            self.logo = QSvgRenderer(QByteArray((LOGO % COPPER).encode()), self)
            self.dressed = True

        def _rebuild_layout(self):
            if not self.dressed:
                super()._rebuild_layout()

        def _apply_button_theme(self):
            if not self.dressed:
                super()._apply_button_theme()

        def _apply_button_visibility(self):
            if not self.dressed:
                super()._apply_button_visibility()

        def paintEvent(self, _event):
            p = QPainter(self)
            p.setRenderHint(QPainter.RenderHint.Antialiasing)
            p.fillRect(self.rect(), QColor(BAR))
            self.logo.render(p, QRectF(15, (HEIGHT - 18) / 2, 18, 18))
            font = QFont("IBM Plex Sans")
            font.setPixelSize(14)
            font.setWeight(QFont.Weight.Medium)
            p.setFont(font)
            p.setPen(QColor(INK if self.window().isActiveWindow() else DIM))
            p.drawText(QRectF(42, 0, 300, HEIGHT), Qt.AlignmentFlag.AlignVCenter, "WhatsApp")

    started = []

    def chats():
        try:
            bridge()
        except Exception as e:
            print("cu29 chats:", repr(e), file=sys.stderr)

    window = m.ClientSideWindow
    first, handles, change = window.__init__, window._update_resize_handle_geometry, window.changeEvent

    def init(self, *args, **kwargs):
        first(self, *args, **kwargs)
        self.layout().setContentsMargins(0, 0, 0, 0)
        if not started:
            started.append(True)
            QTimer.singleShot(0, chats)

    def changed(self, event):
        change(self, event)
        if event.type() == QEvent.Type.ActivationChange:
            self.title_bar.update()

    m._TitleBar = Bar
    window.__init__ = init
    window._update_resize_handle_geometry = lambda self, _margin: handles(self, 4)
    window.changeEvent = changed


class Dresser(importlib.abc.MetaPathFinder):
    """Waits for ZapZap to load its bar, then changes it."""

    def find_spec(self, name, path, _target=None):
        if name != TARGET:
            return None
        sys.meta_path.remove(self)
        spec = importlib.machinery.PathFinder.find_spec(name, path)
        if spec and spec.loader:
            load = spec.loader.exec_module

            def exec_module(module):
                load(module)
                try:
                    dress(module)
                except Exception as e:
                    print("copper bar:", repr(e), file=sys.stderr)

            spec.loader.exec_module = exec_module
        return spec


sys.meta_path.insert(0, Dresser())
