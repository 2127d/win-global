
import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
         name: i18n("Window Title")
         icon: "preferences-desktop-display-color"
         source: "config/ConfigAppearance.qml"
    }
    ConfigCategory {
         name: i18n("Window Behavior")
         icon: "preferences-desktop"
         source: "config/ConfigBehavior.qml"
    }
}
