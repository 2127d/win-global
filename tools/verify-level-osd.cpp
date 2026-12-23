// SPDX-License-Identifier: MIT
// Exercise the real shell's OSD in verify-tray-popups.py's private session.
#include <QApplication>
#include <QDBusInterface>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTest>
#include <QTimer>
#include <cstdio>
#include <cstdlib>

static void check(bool ok, const char *message)
{
    if (ok) return;
    fprintf(stderr, "FAIL: %s\n", message);
    std::_Exit(1);
}

static void start()
{
    if (!qEnvironmentVariableIsSet("SEQUOIA_TRAY_POPUP_TEST")) return;
    QDBusConnection::sessionBus().registerService("org.kde.Solid.PowerManagement");
    QDBusConnection::sessionBus().registerService("org.bluez");
    QTimer::singleShot(5000, qApp, [] {
        QDBusInterface effects("org.kde.KWin", "/Effects", "org.kde.kwin.Effects");
        const QString glass = "sequoia_liquid_glass_v6";
        const bool lenses = qEnvironmentVariableIsSet("SEQUOIA_TEST_LENSES");
        if (lenses) {
            effects.call("unloadEffect", QString("blur"));
            effects.call("loadEffect", glass);
        }
        auto show = [&](QString method, QVariantList args, bool level) {
            auto msg = QDBusMessage::createMethodCall("org.kde.plasmashell", "/org/kde/osdService", "org.kde.osdService", method);
            msg.setArguments(args);
            check(QDBusConnection::sessionBus().call(msg).type() == QDBusMessage::ReplyMessage, "OSD service call");
            QTest::qWait(400);
            for (auto *w : QGuiApplication::allWindows()) {
                auto *win = qobject_cast<QQuickWindow *>(w);
                if (!win || !win->inherits("OsdWindow") || !win->isVisible()) continue;
                auto *content = qvariant_cast<QQuickItem *>(win->property("mainItem"));
                check(content && content->opacity() == (level ? 0 : 1), "Plasma content restored for text");
                QQuickItem *pill = nullptr;
                for (auto *item : win->contentItem()->childItems()) {
                    if (item->objectName() == "sequoiaLevelPill") pill = item;
                    if (item->inherits("PlasmaQuick::DialogBackground"))
                        check(item->opacity() == (level ? 0 : 1), "Plasma frame visibility");
                }
                check(pill && pill->isVisible() == level, "one level pill only for volume and brightness");
                if (level) {
                    check(pill->property("radius").toReal() == pill->height()/2, "full capsule ends");
                    if (lenses) {
                        auto *face = pill->findChild<QQuickItem *>("levelGlass");
                        check(face && face->isVisible() && face->property("color") == face->property("islandColor")
                              && pill->property("color").value<QColor>().alpha() == 0,
                              "single clock glass fill for the level indicator");
                        check(face->property("color").value<QColor>().alpha() == (face->property("dark").toBool() ? 71 : 84),
                              "level indicator matches the clock palette");
                    }
                    if (args.size() == 2) {
                        auto *fill = pill->findChild<QQuickItem *>("levelFill");
                        check(fill && qAbs(fill->width()/fill->parentItem()->width() - 0.8) < 0.01, "120 of 150 percent");
                    }
                }
                if (lenses) {
                    const auto info = effects.call("supportInformation", glass).arguments().value(0).toString().split('\n');
                    check(info.contains(QString("levelLensCount: %1").arg(level ? 1 : 0)), "KWin pill refraction mask");
                }
                return;
            }
            check(false, "visible OSD");
        };
        show("volumeChanged", {65}, true);
        show("volumeChanged", {120, 150}, true);
        show("volumeChanged", {0}, true);
        show("wifiEnabledChanged", {false}, false);
        show("brightnessChanged", {77}, true);
        show("keyboardBrightnessChanged", {50}, true);
        QTest::qWait(2100);
        for (auto *w : QGuiApplication::allWindows())
            check(!w->inherits("OsdWindow") || !w->isVisible(), "native timeout");
        show("volumeChanged", {30}, true);
        fprintf(stderr, "PASS: level OSD, boosted and muted volume, brightness, reuse and timeout\n");
        std::_Exit(0);
    });
}
Q_COREAPP_STARTUP_FUNCTION(start)
