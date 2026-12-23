// SPDX-License-Identifier: MIT
// Runs only inside verify-digital-clock.py's isolated Plasma session.
#include <QApplication>
#include <QAbstractItemModel>
#include <QQuickItem>
#include <QQuickWindow>
#include <QQmlExpression>
#include <QQmlContext>
#include <QTimer>
#include <QTest>
#include <QSignalSpy>
#include <QRegion>
#include <QPointer>
#include <dlfcn.h>
#include <notificationmanager/server.h>
#include <notificationmanager/notification.h>
#include <cstdlib>
// Observe the real style request and forward it to the native Wayland backend.
namespace KWindowEffects {
void enableBlurBehind(QWindow *window, bool enabled, const QRegion &region) {
    using Function = void (*)(QWindow *, bool, const QRegion &);
    static auto original = reinterpret_cast<Function>(dlsym(RTLD_NEXT, "_ZN14KWindowEffects16enableBlurBehindEP7QWindowbRK7QRegion"));
    if (window->objectName() == "sequoiaClockSidebar") {
        window->setProperty("testHeaderBlurEnabled", enabled);
        window->setProperty("testHeaderBlurRegion", QVariant::fromValue(region));
    }
    if (original) original(window, enabled, region);
}
}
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
        // Exercise both materials even in the private compositor without the effect.
        const bool glassActive = view->property("sidebarGlass").toBool();
        view->setProperty("sidebarGlass", true);
        auto surface = named(view, "sidebarGlassSurface");
        require(surface && surface->property("islandGlass").toBool()
                && named(view, "sidebarClockCard")->property("islandGlass").toBool()
                && named(view, "sidebarEmptyCard")->property("islandGlass").toBool(),
                "clock and notifications share Control Center's island material");
        auto batteries = named(view, "sidebarBatteryCard");
        require(batteries && batteries->property("islandGlass").toBool()
                && batteries->property("sequoiaSidebarBlur").toBool()
                && batteries->isVisible() == (batteries->property("deviceCount").toInt() > 0),
                "battery card uses sidebar glass and hides without devices");
        for (const char *name : {"sidebarSettingsButton", "sidebarCloseButton"}) {
            auto action = named(view, name);
            require(action, "sidebar header action exists");
            QTest::mouseMove(view, action->mapToScene(action->boundingRect().center()).toPoint());
            QTest::qWait(50);
            auto highlight = action->property("background").value<QQuickItem *>();
            require(highlight && highlight->isVisible() && highlight->property("islandGlass").toBool()
                    && !highlight->property("sequoiaSidebarBlur").toBool(),
                    "hover uses card material without a second blur mask");
            require(highlight->width() > 0 && highlight->width() == highlight->height()
                    && highlight->property("radius").toReal() * 2 == highlight->width(),
                    "header action has a circular highlight");
            QTest::mouseMove(view, QPoint(10, 100));
            QTest::qWait(50);
            require(!highlight->isVisible(), "header highlight clears on pointer exit");
        }
        fprintf(stderr, "PASS: round glass highlights on settings and close\n");
        view->setProperty("sidebarGlass", false);
        QTest::qWait(250);
        require(!named(view, "sidebarGlassSurface")
                && named(view, "sidebarClockCard")->property("color").value<QColor>().alphaF() > 0.6,
                "without Liquid Glass the denser sidebar surface returns");
        view->setProperty("sidebarGlass", glassActive);
        if (qEnvironmentVariable("QT_STYLE_OVERRIDE") == "SequoiaEleven") {
            const QRect header = view->property("sequoiaHeaderBlurRect").toRectF().toAlignedRect();
            const auto region = view->property("testHeaderBlurRegion").value<QRegion>();
            require(view->property("testHeaderBlurEnabled").toBool() && region.contains(header.center()),
                    "native header background blur enabled");
            require(!region.contains(header.topLeft()) && !region.contains(QPoint(header.center().x(), header.bottom() + 5)),
                    "header blur respects rounded corners and transparent gaps");
            auto emptyCard = named(view, "sidebarEmptyCard");
            require(emptyCard, "empty history card exists");
            const QRect emptyRect = emptyCard->mapRectToScene(emptyCard->boundingRect()).toAlignedRect();
            require(region.contains(emptyRect.center()) && !region.contains(emptyRect.topLeft()),
                    "caught-up card has rounded native background blur");
            auto calendarCard = named(view, "sidebarCalendarCard");
            auto clockCard = named(view, "sidebarClockCard");
            const QPoint calendarCenter = calendarCard->mapToScene(calendarCard->boundingRect().center()).toPoint();
            const QPoint clockCenter = clockCard->mapToScene(clockCard->boundingRect().center()).toPoint();
            require(region.contains(calendarCenter) && region.contains(clockCenter)
                    && !region.contains((calendarCenter + clockCenter) / 2),
                    "widget cards are blurred with a clear gap between columns");
        }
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
        // A separate view with Plasma's popup filters observes the shared model.
        auto popups = qobject_cast<QAbstractItemModel *>(eval(content,
            "Qt.createQmlObject('import org.kde.notificationmanager as N; N.Notifications { showExpired: false; showDismissed: false; showJobs: false }', sidebar)").value<QObject *>());
        require(popups, "popup model created");
        eval(content, "sidebar.opened = false");
        QList<uint> handoffIds;
        auto addHandoffNotification = [&] {
            NotificationManager::Notification notification;
            notification.setApplicationName("Handoff test");
            notification.setDesktopEntry("org.kde.kate");
            notification.setSummary("Actionable notification");
            notification.setTimeout(0);
            notification.setActions({"default", "Open", "test", "Test action"});
            handoffIds.append(NotificationManager::Server::self().add(notification));
        };
        for (int i = 0; i < 3; ++i) addHandoffNotification();
        QTest::qWait(150);
        require(popups->rowCount() == 3, "closed sidebar allows desktop popups");
        eval(content, "sidebar.opened = true");
        QTest::qWait(150);
        require(popups->rowCount() == 0, "opening sidebar hides existing popups including collapsed children");
        addHandoffNotification();
        QTest::qWait(150);
        require(popups->rowCount() == 0, "incoming notifications stay out of desktop popup model while open");
        require(eval(content, "popupHandoff.count === 4 && history.count > 0").toBool(), "handed off notifications remain in sidebar history");
        require(eval(content, "popupHandoff.data(popupHandoff.index(0, 0), Notifications.Notifications.HasDefaultActionRole)").toBool(), "handoff preserves notification actions");
        eval(content, "sidebar.opened = false");
        QTest::qWait(100);
        require(popups->rowCount() == 0, "closing sidebar does not replay old popups");
        addHandoffNotification();
        QTest::qWait(150);
        require(popups->rowCount() == 1, "desktop popups resume for new notifications after closing");
        for (uint id : handoffIds)
            NotificationManager::Server::self().closeNotification(id, NotificationManager::Server::CloseReason::DismissedByUser);
        QTest::qWait(100);
        delete popups;
        eval(content, "sidebar.opened = true");
        QTest::qWait(100);
        fprintf(stderr, "PASS: existing and incoming popup handoff, preserved history/actions, no replay, and popup resumption\n");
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
        auto notificationCard = named(view, "sidebarNotificationCard");
        require(notificationCard && notificationCard->property("color").value<QColor>().alpha() < 255,
                "notification cards use translucent glass");
        require(notificationCard->property("color").value<QColor>() == clock->property("color").value<QColor>(),
                "notifications and widgets share their glass material");
        if (qEnvironmentVariable("QT_STYLE_OVERRIDE") == "SequoiaEleven") {
            require(view->property("testHeaderBlurRegion").value<QRegion>().contains(
                        notificationCard->mapToScene(notificationCard->boundingRect().center()).toPoint()),
                    "notification card receives native blur");
        }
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
        if (qEnvironmentVariable("QT_STYLE_OVERRIDE") == "SequoiaEleven") {
            require(view->property("testHeaderBlurEnabled").toBool(), "visible cards retain blur when header scrolls away");
            auto timerCard = named(view, "sidebarTimerCard");
            require(view->property("testHeaderBlurRegion").value<QRegion>().contains(
                        timerCard->mapToScene(timerCard->boundingRect().center()).toPoint()),
                    "blur follows scrolled widget cards");
            eval(content, "cards.positionViewAtBeginning()");
            QTest::qWait(100);
            require(view->property("testHeaderBlurEnabled").toBool(), "header blur follows scrolling back into view");
            fprintf(stderr, "PASS: native header, caught-up, notification and widget blur, rounded regions, clear gaps, and scroll tracking\n");
        }
        eval(content, "cards.positionViewAtBeginning()");
        QTest::qWait(100);
        QPointer<QQuickItem> closingCard = qobject_cast<QQuickItem *>(
            eval(content, "cards.itemAtIndex(0)").value<QObject *>());
        require(closingCard, "notification delegate available for dismissal");
        const qreal initialX = closingCard->x();
        const int slideDuration = eval(content, "Kirigami.Units.longDuration").toInt();
        eval(closingCard, "history.close(history.index(notification.index, 0))");
        QTest::qWait(50 + slideDuration / 2);
        require(closingCard && closingCard->x() > initialX, "dismissed notification slides right before removal");
        QTest::qWait(slideDuration + 100);
        require(!closingCard || !closingCard->isVisible(), "dismissed notification leaves the sidebar");
        fprintf(stderr, "PASS: notification dismissal slides right before delegate removal\n");
        // Closing the collapsed group may have removed every previous notification.
        NotificationManager::Notification expired;
        expired.setApplicationName("Clear test");
        expired.setDesktopEntry("org.kde.kate");
        expired.setSummary("Expired notification");
        expired.setExpired(true);
        NotificationManager::Server::self().add(expired);
        QTest::qWait(400);
        eval(content, "cards.positionViewAtBeginning()");
        QTest::qWait(100);
        auto clear = named(view, "sidebarClearButton");
        require(clear && clear->isEnabled(), "clear available for expired notifications");
        const auto center = clear->mapToScene(clear->boundingRect().center()).toPoint();
        view->setProperty("sidebarGlass", true);
        QTest::mouseMove(view, center);
        QTest::qWait(100);
        auto pill = clear->property("background").value<QQuickItem *>();
        require(pill && pill->isVisible() && pill->property("islandGlass").toBool()
                && pill->width() > pill->height() && pill->property("radius").toReal() * 2 == pill->height(),
                "Clear has a pill-shaped glass highlight");
        QTest::mouseClick(view, Qt::LeftButton, Qt::NoModifier, center);
        view->setProperty("sidebarGlass", glassActive);
        QTest::qWait(slideDuration + 100);
        require(eval(content, "history.count === 0").toBool(), "clear removes expired notifications");
        require(!clear->isEnabled() && !pill->isVisible(), "empty history disables the Clear highlight");
        auto timer = named(view, "sidebarTimerCard");
        require(timer, "timer card loaded");
        QSignalSpy completed(timer, SIGNAL(finished()));
        QSignalSpy notified(&NotificationManager::Server::self(), &NotificationManager::Server::notificationAdded);
        eval(timer, "startTimer()");
        require(timer->property("timerState").toInt() == 0, "zero duration cannot start");
        auto secondsPicker = named(view, "sidebarTimerSeconds");
        secondsPicker->forceActiveFocus();
        QTest::keyClick(view, Qt::Key_Up);
        QTest::keyClick(view, Qt::Key_Up);
        require(timer->property("selectedSeconds").toInt() == 2, "timer picker keyboard input");
        auto action = named(view, "sidebarTimerAction");
        eval(action, "clicked()");
        require(timer->property("timerState").toInt() == 1, "start button starts timer");
        QTest::qWait(150);
        eval(action, "clicked()");
        require(timer->property("timerState").toInt() == 2, "immediate pause works");
        const double paused = timer->property("remainingMs").toDouble();
        require(paused > 1500 && paused < 2000, "timer starts immediately without entrance delay");
        QTest::qWait(200);
        require(timer->property("remainingMs").toDouble() == paused, "pause freezes deadline");
        eval(action, "clicked()");
        require(timer->property("timerState").toInt() == 1, "resume button resumes timer");
        eval(button, "root.setClockOpen(false)");
        const double frozenAngle = clock->property("secondsAngle").toDouble();
        QTest::qWait(2200);
        require(clock->property("secondsAngle").toDouble() == frozenAngle, "clock animation stops while sidebar hidden");
        require(timer->property("timerState").toInt() == 3 && completed.count() == 1 && notified.count() == 1,
                "timer completes and sends exactly one notification with sidebar closed");
        eval(timer, "updateRemaining()");
        require(completed.count() == 1, "completion is not repeated");
        eval(button, "root.setClockOpen(true)");
        QTest::qWait(200);
        eval(content, "cards.positionViewAtEnd()");
        QTest::qWait(150);
        require(clock->property("animationActive").toBool(), "clock resumes when shown");
        const double runningAngle = clock->property("secondsAngle").toDouble();
        QTest::qWait(80);
        require(clock->property("secondsAngle").toDouble() != runningAngle, "seconds trail advances");
        const int oldFormat = eval(button, "Plasmoid.configuration.use24hFormat").toInt();
        eval(button, "Plasmoid.configuration.use24hFormat = 2");
        require(eval(clock, "displayHour === appletInterface.currentTime.getHours()").toBool(), "clock follows 24-hour preference");
        eval(button, "Plasmoid.configuration.use24hFormat = 0");
        require(eval(clock, "displayHour === ((appletInterface.currentTime.getHours() + 11) % 12) + 1").toBool(), "clock follows 12-hour preference");
        eval(button, QStringLiteral("Plasmoid.configuration.use24hFormat = %1").arg(oldFormat));
        eval(action, "clicked()");
        require(timer->property("timerState").toInt() == 1, "finished timer can restart");
        eval(named(view, "sidebarTimerCancel"), "clicked()");
        require(timer->property("timerState").toInt() == 0, "reset returns to pickers");
        eval(timer, "startPreset(5)");
        require(timer->property("remainingMs").toInt() == 300000, "five-minute preset");
        QTest::qWait(200);
        require(view->grabWindow().save(output + "-timer-running.png"), "running timer preview saved");
        eval(timer, "cancelTimer(); selectedMinutes = 0; selectedSeconds = 0");
        eval(button, "Plasmoid.configuration.sidebarShowTimer = false");
        require(!timer->isVisible(), "timer visibility preference");
        eval(button, "Plasmoid.configuration.sidebarShowTimer = true");
        fprintf(stderr, "PASS: timer controls, keyboard pickers, presets, pause/resume, background completion notification, restart/reset, clock formats and hidden animation suspension\n");
        eval(button, "Plasmoid.configuration.sidebarShowBatteries = false");
        require(!named(view, "sidebarBatteryCard"), "battery card visibility preference");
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
