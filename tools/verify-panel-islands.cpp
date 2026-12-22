// SPDX-License-Identifier: MIT
// Loaded by verify-tray-popups.py only in a private Plasma session.
#include <QApplication>
#include <QDBusConnection>
#include <QDBusInterface>
#include <QDir>
#include <QPointer>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QSettings>
#include <QStandardPaths>
#include <QTest>
#include <QTimer>
#include <cstdlib>

static QList<QQuickItem *> items(QQuickItem *root)
{
    QList<QQuickItem *> out{root};
    for (qsizetype i = 0; i < out.size(); ++i) out.append(out[i]->childItems());
    return out;
}

static void check(bool ok, const char *message)
{
    fprintf(stderr, "%s: %s\n", ok ? "PASS" : "FAIL", message);
    if (!ok) std::_Exit(2);
}

static void click(QQuickItem *item)
{
    QTest::mouseClick(item->window(), Qt::LeftButton, Qt::NoModifier,
                      item->mapToScene(item->boundingRect().center()).toPoint());
    QTest::qWait(500);
}

static QQuickWindow *popup()
{
    for (auto *w : QGuiApplication::allWindows())
        if (w->isVisible() && w->inherits("PlasmaQuick::AppletPopup")) return qobject_cast<QQuickWindow *>(w);
    return nullptr;
}

static void checkDirectBrightness(QQuickItem *tray)
{
    QQuickItem *brightness = nullptr;
    for (auto *item : items(tray))
        if (item->property("itemId").toString() == "org.sequoia.brightness" && item->isVisible())
            brightness = item;
    check(brightness, "brightness icon visible on the panel");
    QTest::mouseClick(tray->window(), Qt::LeftButton, Qt::NoModifier,
                      brightness->mapToScene(brightness->boundingRect().center()).toPoint());
    QPointer<QQuickItem> navigation;
    for (int i = 0; i < 24; ++i) {
        QTest::qWait(10);
        auto *window = popup();
        if (!window) continue;
        if (!navigation) {
            for (auto *item : items(window->contentItem()))
                if (item->objectName() == "controlNavigation") navigation = item;
        }
        if (!navigation || navigation->property("currentIndex").toInt() != 2
            || navigation->property("busy").toBool() || navigation->opacity() != 1)
            check(false, "brightness must appear without a dashboard slide or fade");
    }
    check(navigation && popup(), "brightness opens directly in island mode");
    click(brightness);
    check(!popup(), "brightness button closes its popup");
}

// Sample painted frames, not just settled sizes. The old popup constraints
// left the destination's footer at the previous page's height during a switch.
static void checkPanelSwitches(QQuickItem *tray, QQuickItem *dashboard)
{
    auto *window = dashboard->window();
    auto *state = tray->property("systemTrayState").value<QObject *>();
    int frames = 0;
    const auto connection = QObject::connect(window, &QQuickWindow::beforeSynchronizing, window, [&] {
        // Direct connection while the GUI thread is blocked at scene synchronization.
        const QSize target(qRound(dashboard->property("targetWidth").toDouble()),
                           qRound(dashboard->property("targetHeight").toDouble()));
        if (dashboard->size().toSize() != target)
            check(false, "destination rendered with stale popup dimensions");
        ++frames;
    }, Qt::DirectConnection);
    for (const auto name : {"notifications", "weather", "notifications", "weather",
                            "battery", "networkmanagement", "devicenotifier", "brightness",
                            "devicenotifier", "networkmanagement", "battery"}) {
        const QString id = QStringLiteral("org.sequoia.") + name;
        QQuickItem *icon = nullptr;
        for (auto *item : items(tray))
            if (item->isVisible() && item->property("itemId").toString() == id) icon = item;
        check(icon, qPrintable(id));
        QTest::mouseClick(tray->window(), Qt::LeftButton, Qt::NoModifier,
                          icon->mapToScene(icon->boundingRect().center()).toPoint());
        QTest::qWait(75);
        auto *active = state->property("activeApplet").value<QObject *>();
        auto *applet = active ? active->property("_plasma_applet").value<QObject *>() : nullptr;
        check(popup() == window && applet && applet->property("pluginName").toString() == id,
              "rapid panel switch selects the requested widget in the same popup");
        if (id == QStringLiteral("org.sequoia.brightness")) {
            // Reopen on another widget before Plasma's 100 ms visibility sync.
            QTest::mouseClick(tray->window(), Qt::LeftButton, Qt::NoModifier,
                              icon->mapToScene(icon->boundingRect().center()).toPoint());
            QTest::qWait(30);
            check(!popup(), "second click closes the selected widget");
        }
    }
    QMetaObject::invokeMethod(dashboard, "goHome");
    QTest::qWait(300);
    QObject::disconnect(connection);
    check(frames > 0 && dashboard->property("compactDashboard").toBool(),
          "rapid switches and Back keep island geometry synchronized");
}

static int rimCount(QQuickWindow *popup)
{
    int count = 0;
    for (auto *item : items(popup->contentItem()))
        if (item->objectName() == "sequoiaIslandRim" && item->isVisible()) ++count;
    return count;
}

static void setGlass(bool enabled)
{
    QSettings config(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation)
                         + "/kwinrc", QSettings::IniFormat);
    config.setValue("Plugins/blurEnabled", !enabled);
    config.setValue("Plugins/sequoia_liquid_glass_v6Enabled", enabled);
    config.sync();
    QTest::qWait(450);
}

static void start()
{
    if (!qEnvironmentVariableIsSet("SEQUOIA_TRAY_POPUP_TEST")) return;
    qunsetenv("LD_PRELOAD");
    qunsetenv("SEQUOIA_TRAY_POPUP_TEST");
    check(qEnvironmentVariable("WAYLAND_DISPLAY") == "tray-test" &&
          QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) == QDir::homePath() + "/config",
          "private KWin and configuration for material changes");
    QDBusConnection::sessionBus().registerService("org.kde.Solid.PowerManagement");
    QDBusConnection::sessionBus().registerService("org.bluez");
    QTimer::singleShot(4000, qApp, [] {
        QQuickItem *tray = nullptr, *expander = nullptr, *button = nullptr, *other = nullptr, *toggle = nullptr;
        for (auto *w : QGuiApplication::allWindows()) {
            if (auto *q = qobject_cast<QQuickWindow *>(w)) {
                for (auto *p : items(q->contentItem()))
                    if (p->property("systemTrayState").isValid()) tray = p;
            }
        }
        check(tray, "found Sequoia tray");
        auto *panel = tray->window();
        for (auto *w : QGuiApplication::allWindows()) {
            if (auto *q = qobject_cast<QQuickWindow *>(w)) {
                for (auto *p : items(q->contentItem())) {
                    if (p->objectName() == "islandsButton") {
                        if (q == panel) button = p;
                        else other = p;
                    }
                    if (q == panel && p->objectName() == "sequoiaPanelIslands") toggle = p;
                    auto *ctx = QQmlEngine::contextForObject(p);
                    if (q == panel && ctx && ctx->baseUrl().fileName() == "ExpanderArrow.qml" && p->isVisible())
                        expander = p;
                }
            }
        }
        check(button && toggle && other && expander, "two panel toggles and Control Center loaded");
        QQuickItem *clock = nullptr;
        for (auto *item : items(panel->contentItem())) {
            auto *applet = item->property("_plasma_applet").value<QObject *>();
            if (applet && applet->property("pluginName").toString() == "org.kde.plasma.digitalclock")
                clock = item;
        }
        check(clock, "found independent Plasma clock on the tray panel");
        const int initial = panel->property("backgroundHints").toInt();
        check(initial != 0 && other->window()->property("backgroundHints").toInt() == 0,
              "restored saved mode on the second panel only");
        click(other);
        const int second = other->window()->property("backgroundHints").toInt();
        check(second != 0, "second panel restored its original background");
        click(button);
        check(toggle->property("islands").toBool() && toggle->property("savedIslands").toBool(),
              "click enabled and saved island mode");
        check(panel->property("backgroundHints").toInt() == 0 &&
              other->window()->property("backgroundHints").toInt() == second, "independent transparent panel");
        auto image = panel->grabWindow();
        check(!image.isNull() && image.pixelColor(image.width() / 2, image.height() / 2).alpha() == 0,
              "empty panel area is fully transparent");
        click(clock);
        auto *calendar = popup();
        check(calendar, "opened the independent clock calendar");
        bool framed = false;
        for (auto *item : calendar->contentItem()->childItems())
            if (item->inherits("PlasmaQuick::DialogBackground") && item->opacity() == 1) framed = true;
        check(framed && calendar->property("borders").toInt() != 0, "unrelated popup keeps its background and shadow");
        click(clock);
        checkDirectBrightness(tray);
        click(expander);
        auto *pop = popup();
        check(pop, "Control Center opened");
        QPointer<QQuickItem> frame;
        for (auto *item : pop->contentItem()->childItems())
            if (item->inherits("PlasmaQuick::DialogBackground")) frame = item;
        check(frame && frame->opacity() == 0 && pop->property("borders").toInt() == 0,
              "outer frame and shadow suppressed");
        auto clear = pop->grabWindow();
        check(clear.pixelColor(clear.width() / 2, 0).alpha() == 0, "no panel seam above the floating header");
        int clearPixels = 0, paintedPixels = 0;
        for (int y = 0; y < clear.height(); ++y) {
            for (int x = 0; x < clear.width(); ++x) {
                int alpha = clear.pixelColor(x, y).alpha();
                clearPixels += alpha == 0;
                paintedPixels += alpha > 100;
            }
        }
        const auto pixels = clear.width() * clear.height();
        fprintf(stderr, "Popup pixels %d of %d transparent, %d painted\n", clearPixels, pixels, paintedPixels);
        if (qEnvironmentVariableIsSet("SEQUOIA_ISLANDS_CAPTURE")) clear.save(qEnvironmentVariable("SEQUOIA_ISLANDS_CAPTURE"));
        check(pixels && clearPixels > pixels / 10 && paintedPixels > pixels / 4, "transparent gaps and painted pills");
        check(!rimCount(pop), "no Liquid Glass rims in standard mode");
        QDBusInterface effects("org.kde.KWin", "/Effects", "org.kde.kwin.Effects");
        const QString glassId = "sequoia_liquid_glass_v6";
        if (effects.property("listOfEffects").toStringList().contains(glassId)) {
            effects.call("unloadEffect", QString("blur"));
            effects.call("loadEffect", glassId);
            check(effects.call("isEffectLoaded", glassId).arguments().value(0).toBool(),
                  "private KWin loaded Sequoia Liquid Glass");
        }
        auto checkLenses = [&](int expected) {
            if (!qEnvironmentVariableIsSet("SEQUOIA_TEST_LENSES")) return;
            const QString info = effects.call("supportInformation", glassId).arguments().value(0).toString();
            fprintf(stderr, "Effect information: %s\n", qPrintable(info));
            const auto lines = info.split('\n');
            check(lines.contains("islandShaderReady: true"), "independent lens shader is available");
            check(lines.contains(QString("islandLensCount: %1").arg(expected)),
                  "compositor lens count matches the individual visible tray islands");
        };
        setGlass(true);
        checkLenses(8);
        fprintf(stderr, "Dashboard rims: %d\n", rimCount(pop));
        check(rimCount(pop) >= 6 && frame->opacity() == 0, "Liquid Glass follows visible islands on an open tray");
        if (qEnvironmentVariableIsSet("SEQUOIA_ISLANDS_GLASS")) pop->grabWindow().save(qEnvironmentVariable("SEQUOIA_ISLANDS_GLASS"));
        QQuickItem *dashboard = nullptr;
        for (auto *item : items(pop->contentItem()))
            if (item->objectName() == "sequoiaControlCenter") dashboard = item;
        check(dashboard, "found Control Center");
        check(dashboard->size().toSize() == QSize(297, 351),
              "dashboard uses its configured size instead of the saved shared popup size");
        checkPanelSwitches(tray, dashboard);
        check(dashboard && QMetaObject::invokeMethod(dashboard, "openApplet", Q_ARG(QVariant, QVariant("org.sequoia.volume"))),
              "requested volume detail page");
        QTest::qWait(600);
        fprintf(stderr, "Volume rims: %d\n", rimCount(pop));
        check(!dashboard->property("compactDashboard").toBool() && popup() == pop &&
              frame->opacity() == 0 && rimCount(pop) > 0, "tray detail page keeps its own glass surfaces");
        checkLenses(rimCount(pop));
        auto verifyTransition = [pop] {
            QQuickItem *navigation = nullptr;
            for (auto *item : items(pop->contentItem()))
                if (item->objectName() == "controlNavigation") navigation = item;
            check(navigation && navigation->property("stationary").toBool(), "stationary island navigation");
            for (int i = 0; i < 10; ++i) {
                QTest::qWait(20);
                if (navigation->property("busy").toBool()) check(false, "overlapping page masks");
            }
            QTest::qWait(300);
        };
        QMetaObject::invokeMethod(dashboard, "goHome");
        verifyTransition();
        check(rimCount(pop) >= 6, "glass returns to dashboard after navigation");
        QMetaObject::invokeMethod(dashboard, "openApplet", Q_ARG(QVariant, QVariant("org.sequoia.battery")));
        verifyTransition();
        QRectF header, mode, sleep, scroll;
        for (auto *item : items(pop->contentItem())) {
            if (!item->isVisible()) continue;
            const auto bounds = item->mapRectToScene(item->boundingRect());
            const auto name = item->objectName();
            if (name == "sequoiaIslandRim" && (header.isEmpty() || bounds.y() < header.y())) header = bounds;
            if (name == "powerModeCard") mode = bounds;
            if (name == "powerSleepCard") sleep = bounds;
            if (name == "powerScroll") scroll = bounds;
        }
        check(!header.isEmpty() && !mode.isEmpty() && !sleep.isEmpty() &&
              header.left() == mode.left() && header.right() == mode.right() &&
              header.left() == sleep.left() && header.right() == sleep.right(),
              "both Power Management cards align with the header");
        check(scroll.bottom() >= sleep.bottom(), "power footer does not clip the last card");
        checkLenses(rimCount(pop));
        QMetaObject::invokeMethod(dashboard, "openApplet", Q_ARG(QVariant, QVariant("org.sequoia.mediacontroller")));
        verifyTransition();
        QRectF mediaHeader;
        QList<QRectF> mediaRows;
        for (auto *item : items(pop->contentItem())) {
            if (!item->isVisible()) continue;
            const auto bounds = item->mapRectToScene(item->boundingRect());
            const auto name = item->objectName();
            if (name == "sequoiaIslandRim" && (mediaHeader.isEmpty() || bounds.y() < mediaHeader.y()))
                mediaHeader = bounds;
            if (name == "mediaArtworkCard" || name == "mediaTrackCard" || name == "mediaTransportCard" ||
                name == "mediaPlayerTabs") mediaRows.append(bounds);
        }
        check(!mediaHeader.isEmpty() && mediaRows.size() >= 3, "found the media header and player cards");
        for (const auto &row : mediaRows) {
            fprintf(stderr, "Media header %.1f..%.1f, row %.1f..%.1f\n",
                    mediaHeader.left(), mediaHeader.right(), row.left(), row.right());
            check(row.left() == mediaHeader.left() && row.right() == mediaHeader.right(),
                  "media row aligns with both header edges");
        }
        checkLenses(rimCount(pop));
        QMetaObject::invokeMethod(dashboard, "goHome");
        verifyTransition();
        setGlass(false);
        checkLenses(0);
        check(!rimCount(pop) && frame->opacity() == 0, "switching back to standard mode removes glass only");
        setGlass(true);
        check(rimCount(pop) >= 6, "repeated Liquid Glass switch");
        click(expander);
        check(!popup() && !rimCount(pop), "closing tray clears glass");
        click(clock);
        check(popup() && popup()->property("borders").toInt() != 0 && !rimCount(popup()),
              "independent clock stays framed with glass enabled");
        click(clock);
        checkDirectBrightness(tray);
        click(expander);
        checkLenses(8);
        check(popup() == pop && rimCount(pop) == 8 && frame && frame->opacity() == 0,
              "opening tray with glass already enabled restores all eight islands");
        click(button);
        check(!rimCount(pop), "no leftover rims on exit");
        check(!toggle->property("islands").toBool() && initial == panel->property("backgroundHints").toInt(),
              "restored panel on second click");
        check(frame && frame->opacity() == 1, "restored Control Center frame");
        if (!popup()) click(expander);
        check(popup() && frame && frame->opacity() == 1, "normal Control Center opens again");
        auto normal = popup()->grabWindow();
        check(normal.size() == clear.size() && normal.pixelColor(normal.width()/2, 8).alpha() > 0,
              "restored sheet keeps original dimensions");
        if (qEnvironmentVariableIsSet("SEQUOIA_ISLANDS_NORMAL")) normal.save(qEnvironmentVariable("SEQUOIA_ISLANDS_NORMAL"));
        click(button);
        check(toggle->property("islands").toBool(), "enabled again before removal");
        QDBusInterface bus("org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell");
        bus.call("evaluateScript", "panelById(1).widgetById(3).remove()");
        QTest::qWait(900);
        check(panel->property("backgroundHints").toInt() == initial, "panel islands removal restores background");
        std::_Exit(0);
    });
}
Q_COREAPP_STARTUP_FUNCTION(start)
