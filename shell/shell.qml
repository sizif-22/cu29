// The cu29 desktop. Start: qs    Restart: Super + Shift + B
import QtQuick
import Quickshell

ShellRoot {
    Variants {
        model: Quickshell.screens
        Scope {
            id: perScreen
            required property var modelData
            readonly property bool filled: Niri.filled(modelData)
            Wallpaper { screen: perScreen.modelData }
            Desk { screen: perScreen.modelData }
            Bar { id: bar; screen: perScreen.modelData; edge: top; filled: perScreen.filled }
            MediaPill { id: song; bar: bar }
            MediaPanel { screen: perScreen.modelData; centerX: (perScreen.modelData.width - bar.width) / 2 - 6 - panelWidth / 2; fromX: (perScreen.modelData.width - bar.width) / 2 - 6 - song.width / 2 }
            Dock { id: dock; screen: perScreen.modelData; edge: bottom; filled: perScreen.filled }
            DayPanel { screen: perScreen.modelData; fromX: bar.clockX }
            IslandPanel { home: perScreen.modelData; barWidth: bar.width; barShown: bar.visible }
            WifiPanel { screen: perScreen.modelData; centerX: bar.wifiX }
            SoundPanel { screen: perScreen.modelData; centerX: bar.soundX }
            EmojiPanel { screen: perScreen.modelData }
            SetupsPanel { screen: perScreen.modelData }
            CalcPanel { screen: perScreen.modelData }
            ScreensPanel { screen: perScreen.modelData }
            LazyLoader { active: Screens.mirror === perScreen.modelData.name; Mirror { screen: perScreen.modelData } }
            TabsPanel { screen: perScreen.modelData; centerX: bar.menuX }
            MenuPanel { screen: perScreen.modelData; centerX: bar.menuX }
            Edge { id: top; screen: perScreen.modelData; active: perScreen.filled; anchors.top: true; implicitWidth: bar.implicitWidth }
            Edge { id: bottom; screen: perScreen.modelData; active: perScreen.filled; anchors.bottom: true; implicitWidth: dock.implicitWidth }
        }
    }
    AppsScreen {}
    AppMenu {}
    Notices {}
    Popups {}
}
