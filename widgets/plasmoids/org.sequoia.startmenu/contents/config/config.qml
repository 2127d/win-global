import org.kde.plasma.configuration
import "../ui" as Sequoia

ConfigModel {
    // Keep the frame alive across applet, shortcuts and About pages.
    readonly property Sequoia.SettingsFrame settingsFrame: Sequoia.SettingsFrame {}

    ConfigCategory { name: i18n("Start menu"); icon: "start-here-kde"; source: "ConfigGeneral.qml" }
    ConfigCategory { name: i18n("Pinned apps"); icon: "pin"; source: "ConfigPinned.qml" }
    ConfigCategory { name: i18n("Animations"); icon: "preferences-desktop-effects"; source: "ConfigAnimations.qml" }
}
