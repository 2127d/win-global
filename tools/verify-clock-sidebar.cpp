// SPDX-License-Identifier: MIT
// Runs only inside verify-digital-clock.py's isolated Plasma session.
#include <QApplication>
#include <QQuickItem>
#include <QQuickWindow>
#include <QQmlExpression>
#include <QQmlContext>
#include <QTimer>
#include <QTest>
#include <notificationmanager/server.h>
#include <notificationmanager/notification.h>
#include <cstdlib>
static void require(bool ok, const char *message) {
    if (!ok) { fprintf(stderr, "FAIL: %s\n", message); std::_Exit(2); }
}
static QVariant eval(QObject *object, const QString &code) {
    QQmlExpression expression(qmlContext(object), object, code);
    auto result = expression.evaluate();
    if (expression.hasError()) fprintf(stderr, "%s\n", qPrintable(expression.error().toString()));
    require(!expression.hasError(), "QML expression");
    return result;
}
static QQuickItem *named(QQuickWindow *window, const QString &name) {
    QList<QQuickItem *> items{window->contentItem()};
    for (int i = 0; i < items.size(); ++i) {
        if (items[i]->objectName() == name) return items[i];
        items.append(items[i]->childItems());
    }
    return nullptr;
}
static void start() {
    QTimer::singleShot(2200, qApp, [] {
        QQuickItem *button = nullptr;
        for (auto window : QGuiApplication::allWindows()) {
            auto view = qobject_cast<QQuickWindow *>(window);
            if (view && (button = named(view, "digital-clock-compactrepresentation"))) break;
        }
        require(button, "compact clock loaded");
        require(eval(button, "Plasmoid.configuration.useSidebar").toBool(), "sidebar is default");
        eval(button, "Plasmoid.configuration.pin = true; root.setClockOpen(true); root.sidebar.availableRect = Qt.rect(0, 0, 1280, 900)");
        QTest::qWait(1300);
        QQuickWindow *view = nullptr;
        for (auto window : QGuiApplication::allWindows())
            if (window->objectName() == "sequoiaClockSidebar") view = qobject_cast<QQuickWindow *>(window);
        require(view && view->isVisible(), "clock opens sidebar");
        auto content = named(view, "sidebarContent");
        auto scroll = named(view, "sidebarScroll");
        require(content && scroll, "scrolling sidebar loaded");
        require(eval(named(view, "sidebarMonthView"), "selectedYear === new Date().getFullYear() && currentDate.getMonth() === new Date().getMonth()").toBool(), "calendar initialized to current month");
        require(view->width() == 400 && view->height() == 876, "sidebar fills available screen height");
        require(eval(content, "sidebar.backgroundHints === PlasmaCore.Dialog.NoBackground").toBool(), "no shared background");
        require(eval(content, "Math.abs(sidebar.x + sidebar.width + 12 - sidebar.availableRect.x - sidebar.availableRect.width) < 2").toBool(), "right edge placement");
        require(named(view, "sidebarClockCard") && named(view, "sidebarCalendarCard") && named(view, "sidebarScheduleCard"), "widget cards loaded");
        auto month = named(view, "sidebarMonthView");
        const int initialMonth = eval(month, "selectedMonth").toInt();
        eval(month, "changeMonth(1)");
        require(eval(month, "selectedMonth").toInt() == initialMonth % 12 + 1, "compact calendar next month");
        eval(month, "changeMonth(-1)");
        QTest::qWait(150);
        require(eval(month, "selectedMonth").toInt() == initialMonth, "compact calendar previous month");
        auto day = named(view, "sidebarDay-15");
        require(day, "compact calendar date exists");
        QTest::mouseClick(view, Qt::LeftButton, Qt::NoModifier,
            day->mapToScene(QPointF(day->width()/2, day->height()/2)).toPoint());
        require(eval(month, "currentDate.getDate() === 15").toBool(), "date click selects schedule day");
        eval(month, "currentDate = today");
        // A private local notification server supplies real grouping and action roles.
        require(NotificationManager::Server::self().init(), "private notification server");
        for (int i = 0; i < 3; ++i) {
            NotificationManager::Notification notification;
            notification.setApplicationName("Sidebar test");
            notification.setDesktopEntry("org.kde.kate");
            notification.setApplicationIconName("kate");
            notification.setSummary(QStringLiteral("Notification %1").arg(i + 1));
            notification.setBody("A real notification model fixture for grouping and smooth scrolling.");
            notification.setExpired(true);
            NotificationManager::Server::self().add(notification);
        }
        QTest::qWait(700);
        require(eval(content, "history.count >= 2").toBool(), "notifications visible in shared model");
        const int collapsedCount = eval(content, "history.count").toInt();
        eval(content, "history.setData(history.index(0, 0), true, Notifications.Notifications.IsGroupExpandedRole)");
        QTest::qWait(350);
        require(eval(content, "history.count").toInt() > collapsedCount, "notification group expands");
        eval(content, "history.collapseAllGroups()");
        QTest::qWait(350);
        require(eval(content, "history.count").toInt() == collapsedCount, "notification group collapses");
        require(eval(content, "cards.contentHeight > cards.height").toBool(), "sidebar scrolls when cards exceed screen");
        auto clock = named(view, "sidebarClockCard");
        auto calendar = named(view, "sidebarCalendarCard");
        require(qAbs(clock->width() - clock->height()) < 1 && qAbs(calendar->width() - calendar->height()) < 1,
                "clock and calendar are square");
        require(qAbs(clock->y() - calendar->y()) < 1 && clock->x() - calendar->x() - calendar->width() >= 17,
                "calendar and clock share a row with breathing room");
        const auto output = qEnvironmentVariable("SEQUOIA_CLOCK_CAPTURE");
        require(view->grabWindow().save(output + ".png"), "sidebar preview saved");
        eval(content, "cards.positionViewAtEnd()");
        QTest::qWait(400);
        require(eval(content, "cards.contentY > cards.originY").toBool(), "can scroll to schedule");
        require(view->grabWindow().save(output + "-scrolled.png"), "scrolled preview saved");
        if (qEnvironmentVariable("QT_QUICK_BACKEND") != "software") {
            const auto frame = view->grabWindow();
            require(frame.pixelColor(frame.width()/2, 5).alpha() < frame.pixelColor(frame.width()/2, 40).alpha(), "top edge fades to transparent pixels");
        }
        eval(content, "history.clear(Notifications.Notifications.ClearExpired)");
        QTest::qWait(200);
        require(eval(content, "history.count === 0").toBool(), "clear removes expired notifications");
        eval(button, "Plasmoid.configuration.sidebarShowClock = false; Plasmoid.configuration.sidebarShowCalendar = false; Plasmoid.configuration.sidebarShowSchedule = false");
        require(!named(view, "sidebarClockCard")->isVisible() && !named(view, "sidebarCalendarCard")->isVisible(), "widget visibility settings apply");
        QTest::keyClick(view, Qt::Key_Escape);
        QTest::qWait(250);
        require(!view->isVisible(), "Escape closes sidebar");
        eval(button, "root.expanded = true");
        QTest::qWait(250);
        require(!eval(button, "root.expanded").toBool(), "keyboard activation suppresses classic popup");
        require(view->isVisible(), "sidebar reopens");
        eval(button, "root.setClockOpen(false)");
        require(!view->isVisible(), "clock toggle closes sidebar");
        eval(button, "Plasmoid.internalAction('configure').trigger()");
        QTest::qWait(1000);
        QQuickItem *settings = nullptr;
        for (auto window : QGuiApplication::allWindows()) {
            auto candidate = qobject_cast<QQuickWindow *>(window);
            if (candidate && (settings = named(candidate, "sequoiaClockSettings"))) break;
        }
        require(settings, "clock settings loaded");
        eval(settings, "open(configDialog.configModel.get(3))");
        QTest::qWait(400);
        require(eval(settings, "'cfg_useSidebar' in applicationWindow().pageStack.currentItem").toBool(), "sidebar settings page loaded");
        eval(settings, "applicationWindow().pageStack.currentItem.cfg_useSidebar = false; applyAction.trigger()");
        require(!eval(button, "Plasmoid.configuration.useSidebar").toBool(), "sidebar preference saves");
        eval(button, "root.expanded = true");
        QTest::qWait(250);
        require(eval(button, "root.expanded").toBool() && !view->isVisible(), "disabling sidebar restores calendar popup");
        fprintf(stderr, "PASS: sidebar settings and classic calendar fallback\n");
        fprintf(stderr, "PASS: default sidebar, right edge placement, transparent window, widget settings, real notification grouping/clear, scrolling, Escape and clock toggle\n");
        std::_Exit(0);
    });
}
Q_COREAPP_STARTUP_FUNCTION(start)
