// SPDX-License-Identifier: MIT
// Loaded only into the isolated Plasma shell by verify-desktop-menus.py.
#include <QApplication>
#include <QDBusInterface>
#include <QMenu>
#include "menu-accent.h"
#include <QTimer>
#include <QTest>
#include <QWindow>
#include <QStyle>
#include <QEvent>
#include <cstdlib>
static void require(bool value, const char *message) {
    if (!value) { fprintf(stderr, "FAIL: %s\n", message); std::_Exit(2); }
}
#include "gwenview-menu-input.h"
class MenuEvents : public QObject {
public:
    int resizes = 0, hides = 0, paints = 0;
    explicit MenuEvents(QMenu *menu) { menu->installEventFilter(this); }
    bool eventFilter(QObject *, QEvent *event) override {
        if (event->type() == QEvent::Resize) ++resizes;
        if (event->type() == QEvent::Hide) ++hides;
        if (event->type() == QEvent::Paint) ++paints;
        return false;
    }
};
static void checkMenuRim(QMenu *menu) {
    QDBusInterface effects("org.kde.KWin", "/Effects", "org.kde.kwin.Effects");
    require(effects.property("loadedEffects").toStringList().contains("sequoia_liquid_glass_v6"),
            "Liquid Glass must be loaded for the menu rim check");
    const QImage frame = gwenviewCompositorCapture();
    const QRect rect = menu->geometry();
    require(frame.rect().contains(rect), "menu is visible in the compositor capture");
    // A second bevel produces a trough six pixels inside the top edge.
    // Sample the straight middle half, away from the outline, corners and text.
    int shadow = 0;
    const int samples = rect.width() / 2;
    for (int i = 0; i < samples; ++i) {
        const int x = rect.left() + rect.width() / 4 + i;
        const auto luminance = [&](int depth) { return qGray(frame.pixel(x, rect.top() + depth)); };
        shadow += (luminance(3) + luminance(10)) / 2 - luminance(6);
    }
    fprintf(stderr, "POPUP FRAME: mean inset shadow %.2f\n", double(shadow) / samples);
    require(shadow < 4 * samples, "Liquid Glass menu has a second inset bevel");
}
static void updateOpenMenu(QMenu *menu) {
    MenuEvents events(menu);
    const QSize original = menu->size();
    QList<QAction *> additions;
    for (int i = 0; i < 4; ++i)
        additions << menu->addAction(QStringLiteral("Dynamically discovered context action %1").arg(i));
    require(menu->size() == original, "live menu retains geometry until action batch completes");
    QTest::qWait(150);
    require(menu->isVisible() && !events.hides, "live action discovery keeps the native popup mapped");
    require(events.resizes == 1 && events.paints > 0, "live action batch resizes once and paints its final contents");
    require(menu->width() > original.width(), "live menu grows to fit discovered actions");
    events.resizes = 0; events.paints = 0;
    for (auto action : additions) { menu->removeAction(action); delete action; }
    QTest::qWait(150);
    require(menu->size() == original && events.resizes == 1 && events.paints > 0,
            "live menu shrinks back and redraws without intermediate resizes");
    require(menu->isVisible() && !events.hides, "live updates preserve native popup grab");
}
static void startDesktopMenuCheck() {
    if (!qEnvironmentVariableIsSet("SEQUOIA_DESKTOP_MENU_CHECK")) return;
    QTimer::singleShot(5000, qApp, [] {
        GwenviewMenuInput input;
        int levels = 0;
        for (const QPoint point : {QPoint(400, 350), QPoint(1550, 350)}) {
            input.move(point, 1); QTest::qWait(120);
            ei_device_button_button(input.buttons, 0x111, true);
            ei_device_frame(input.buttons, ei_now(input.context)); input.dispatch(); QTest::qWait(60);
            ei_device_button_button(input.buttons, 0x111, false);
            ei_device_frame(input.buttons, ei_now(input.context)); input.dispatch(); QTest::qWait(450);
            auto menu = qobject_cast<QMenu *>(QApplication::activePopupWidget());
            require(menu && menu->style()->property("sequoiaSharedMenus").toBool(), "desktop right click uses shared native menu style");
            require(hasMenuAccent(menu), "desktop uses rounded accent rows");
            if (qEnvironmentVariableIsSet("SEQUOIA_CHECK_MENU_RIM")) checkMenuRim(menu);
            updateOpenMenu(menu);
            QList<QMenu *> chain{menu};
            for (int depth = 0; depth < 2; ++depth) {
                QAction *branch = nullptr;
                for (auto action : menu->actions()) {
                    if (!action->isEnabled() || !action->menu()) continue;
                    if (!branch || action->text().contains("Icons")) branch = action;
                }
                if (!branch) break;
                menu->setActiveAction(branch); QTest::keyClick(menu, Qt::Key_Right); QTest::qWait(250);
                auto child = branch->menu(); require(child->isVisible(), "desktop submenu opens");
                require(hasMenuAccent(child), "nested desktop menu inherits accent rows");
                updateOpenMenu(child);
                const QRect parentRect = menu->geometry(), childRect = child->geometry();
                const int gap = qMax(childRect.left()-parentRect.right()-1, parentRect.left()-childRect.right()-1);
                fprintf(stderr, "DESKTOP GAP: %d at depth %d (%d,%d,%d,%d -> %d,%d,%d,%d)\n", gap, depth,
                    parentRect.x(),parentRect.y(),parentRect.width(),parentRect.height(),childRect.x(),childRect.y(),childRect.width(),childRect.height());
                require(gap >= 6, "desktop cascading menus have separated surfaces, including edge flips");
                for (auto ancestor : chain)
                    require(!childRect.intersects(ancestor->geometry()), "nested desktop submenu avoids every ancestor menu");
                ++levels; chain << child; menu = child;
            }
            require(gwenviewCompositorCapture().save(qEnvironmentVariable("SEQUOIA_DESKTOP_MENU_CAPTURE") + QString::number(point.x()) + ".png"), "capture desktop menu chain");
            for (auto it = chain.crbegin(); it != chain.crend(); ++it) { QTest::keyClick(*it, Qt::Key_Escape); QTest::qWait(40); }
        }
        require(levels >= 2, "desktop menu branches were exercised");
        fprintf(stderr, "PASS: actual Plasma desktop right-click menus, live action updates, nested submenu spacing and screen-edge flips\n");
        std::_Exit(0);
    });
}
Q_COREAPP_STARTUP_FUNCTION(startDesktopMenuCheck)
