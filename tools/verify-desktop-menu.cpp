// SPDX-License-Identifier: MIT
#include <QApplication>
#include <QQuickItem>
#include <QQuickWindow>
#include <QQmlExpression>
#include <QQmlContext>
#include <QMetaProperty>
#include <QTimer>
#include <QTest>
#include <QProcess>
#include <QProcessEnvironment>
#include <QMenu>
#include "test-support/menu-accent.h"
#include <QStyle>
#include <QStyleFactory>
#include <QDesktopServices>
#include <QStandardPaths>
#include <QUrl>
#include <cstdlib>

class FolderUrlReceiver : public QObject {
    Q_OBJECT
public:
    QList<QUrl> urls;
public slots:
    void open(const QUrl &url) { urls.append(url); }
};

static void require(bool ok, const char *message) {
    if (!ok) { fprintf(stderr, "FAIL: %s\n", message); std::_Exit(2); }
}
static QVariant eval(QObject *object, const QString &code) {
    QQmlExpression expression(qmlContext(object), object, code);
    auto value = expression.evaluate();
    if (expression.hasError()) fprintf(stderr, "%s\n", qPrintable(expression.error().toString()));
    require(!expression.hasError(), "QML expression");
    return value;
}
static QQuickItem *named(QQuickItem *root, const QString &name) {
    if (root->objectName() == name) return root;
    for (auto child : root->childItems()) if (auto found = named(child, name)) return found;
    return nullptr;
}
static void dump(QQuickItem *item, int depth = 0) {
    fprintf(stderr, "%*s%s %s %gx%g visible=%d\n", depth, "", item->metaObject()->className(),
        qPrintable(item->objectName()), item->width(), item->height(), item->isVisible());
    if (item->property("text").isValid()) fprintf(stderr, "TEXT: %s\n", qPrintable(item->property("text").toString()));
    for (auto child : item->childItems()) dump(child, depth + 1);
}
static void start() {
    QTimer::singleShot(8000, qApp, [] {
        QQuickItem *root = nullptr;
        for (auto window : QGuiApplication::allWindows()) {
            if (auto view = qobject_cast<QQuickWindow *>(window)) {
                root = named(view->contentItem(), "sequoiaDesktopMenu");
                if (root) break;
            }
        }
        if (!root) {
            for (auto window : QGuiApplication::allWindows()) {
                fprintf(stderr, "Window %s %s\n", window->metaObject()->className(), qPrintable(window->title()));
                window->dumpObjectTree();
                if (auto view = qobject_cast<QQuickWindow *>(window)) dump(view->contentItem());
            }
        }
        require(root, "desktop menu loaded in Plasma");
        // The offscreen applet host normally has its own application name.
        QCoreApplication::setApplicationName("plasmashell");
        auto style = QStyleFactory::create("SequoiaEleven");
        require(style, "Sequoia application style is installed");
        QApplication::setStyle(style);
        QQuickItem *titleRoot = nullptr;
        for (auto window : QGuiApplication::allWindows()) {
            if (auto view = qobject_cast<QQuickWindow *>(window)) {
                titleRoot = named(view->contentItem(), "sequoiaWindowTitle");
                if (titleRoot) break;
            }
        }
        require(root->property("desktopActive").toBool(), "desktop menu visible without active application");
        if (eval(root, "fullRepresentationItem.count").toInt() != 4) dump(root);
        require(eval(root, "fullRepresentationItem.count === 4").toBool(), "four top-level menus");
        auto button = named(root, "desktopMenuButton-0");
        require(button && button->width() > 20, "Plasma menu button has usable geometry");
        auto pill = named(button, "desktopMenuHighlight");
        require(pill && pill->width() == button->width() - 2
                && pill->height() == qMin(button->height() - 4, button->property("implicitContentHeight").toReal() + 8),
                "desktop category uses Global Menu pill margins");
        // Synthetic QTest events do not carry a compositor-issued input serial.
        // Exercise popup interaction offscreen, and real task focus on Wayland.
        if (!qEnvironmentVariableIsSet("SEQUOIA_DESKTOP_MENU_NATIVE")) {
            QTest::mouseClick(root->window(), Qt::LeftButton, Qt::NoModifier,
                button->mapToScene(QPointF(button->width()/2, button->height()/2)).toPoint());
            QTest::qWait(250);
            require(eval(root, "popupOpen").toBool(), "Plasma menu opens");
            auto menu = qobject_cast<QMenu *>(QApplication::activePopupWidget());
            require(menu && menu->actions().size() == 4, "native QMenu contains all menu rows");
            require(hasMenuAccent(menu), "widget uses desktop accent rows");
            auto highlight = named(button, "desktopMenuHighlight");
            require(highlight && highlight->isVisible() && highlight->antialiasing()
                    && highlight->property("radius").toReal() == highlight->height() / 2, "active panel pill is antialiased");
            menu->setActiveAction(menu->actions().first());
            require(menu->style() == QApplication::style(), "menu inherits the application style");
            require(!eval(root, "popup.preferSeamlessEdges").toBool(), "menu uses a floating frame");
            require(menu->grab().save(qEnvironmentVariable("SEQUOIA_DESKTOP_MENU_CAPTURE") + "-plasma.png"), "native popup preview saved");
            // Trigger the actual restart item, then cancel: never restart a user's shell in a test.
            QTest::mouseClick(menu, Qt::LeftButton, Qt::NoModifier,
                              menu->actionGeometry(menu->actions().last()).center());
            QTest::qWait(250);
            require(eval(root, "messageDialog.visible && confirmRestart").toBool(), "restart requires confirmation");
            eval(root, "messageDialog.visible = false");
            QTest::qWait(400);
            for (int i = 1; i < 4; ++i) {
                eval(root, QString("fullRepresentationItem.openMenu(%1)").arg(i));
                QTest::qWait(150);
                require(eval(root, QString("popupOpen && menuIndex === %1").arg(i)).toBool(), "menu opens");
                menu = qobject_cast<QMenu *>(QApplication::activePopupWidget());
                require(menu && menu->actions().size() == (i == 1 ? 5 : i == 2 ? 6 : 2), "native menu rows update when changing menus");
                require(hasMenuAccent(menu), "reused menu keeps desktop accent rows");
                QTest::keyClick(menu, Qt::Key_Escape);
                QTest::qWait(200);
                require(!eval(root, "popupOpen").toBool(), "Escape dismisses native popup");
            }
            require(eval(root, "shellQuote(\"a'b\")").toString() == QString::fromLatin1("'a'\\''b'"), "command quoting");
            FolderUrlReceiver receiver;
            QDesktopServices::setUrlHandler("file", &receiver, "open");
            QDesktopServices::setUrlHandler("trash", &receiver, "open");
            const QList<QStandardPaths::StandardLocation> locations = {
                QStandardPaths::HomeLocation, QStandardPaths::DesktopLocation,
                QStandardPaths::DocumentsLocation, QStandardPaths::DownloadLocation
            };
            // Click every Go destination and capture the URL handed to the desktop,
            // without launching file-manager windows in the user's session.
            for (int i = 0; i < 5; ++i) {
                eval(root, "fullRepresentationItem.openMenu(2)");
                QTest::qWait(150);
                menu = qobject_cast<QMenu *>(QApplication::activePopupWidget());
                require(menu && menu->actions().size() == 6, "Go menu opens with all destinations");
                QTest::mouseClick(menu, Qt::LeftButton, Qt::NoModifier,
                    menu->actionGeometry(menu->actions().at(i < 4 ? i : 5)).center());
                QTest::qWait(150);
                require(receiver.urls.size() == i + 1, "Go entry hands its URL to the desktop");
                const auto expected = i < 4
                    ? QUrl::fromLocalFile(QStandardPaths::writableLocation(locations.at(i)))
                    : QUrl(QStringLiteral("trash:/"));
                require(receiver.urls.last() == expected, "Go entry opens the configured destination without corrupting its URL");
            }
            QDesktopServices::unsetUrlHandler("file");
            QDesktopServices::unsetUrlHandler("trash");
            fprintf(stderr, "PASS: Home, Desktop, Documents, Downloads and Trash dispatch the correct URLs\n");
            fprintf(stderr, "PASS: four menus load and open; restart confirmation cancels safely\n");
        }
        if (qEnvironmentVariableIsSet("SEQUOIA_DESKTOP_MENU_NATIVE")) {
            require(titleRoot && named(root, "sequoiaWindowTitle") == titleRoot, "window title is inside the desktop menu");
            require(eval(titleRoot, "!plasmoid.configuration.showIcon && !plasmoid.configuration.boldFont && plasmoid.configuration.style === 2").toBool(),
                    "Window Title Fork settings migrated into the combined widget");
            eval(root, "activate({action: 'restart'})");
            QTest::qWait(500);
            auto confirmation = qobject_cast<QQuickWindow *>(eval(root, "messageDialog").value<QObject *>());
            require(confirmation && confirmation->isVisible(), "restart confirmation appears on Wayland");
            const int panelBottom = root->window()->y() + root->window()->mask().boundingRect().bottom() + 1;
            const int gap = confirmation->y() - panelBottom;
            fprintf(stderr, "Confirmation y=%d panel bottom=%d gap=%d margin=%d\n", confirmation->y(), panelBottom, gap,
                    confirmation->property("margin").toInt());
            require(gap >= 24, "restart confirmation is separated from the panel by at least 24 pixels");
            require(eval(root, "messageDialog.borders === (Qt.TopEdge | Qt.BottomEdge | Qt.LeftEdge | Qt.RightEdge)").toBool(),
                    "confirmation retains all four borders");
            require(confirmation->grabWindow().save(qEnvironmentVariable("SEQUOIA_DESKTOP_MENU_CAPTURE") + "-confirmation.png"),
                    "confirmation preview saved");
            QTest::keyClick(confirmation, Qt::Key_Escape);
            QTest::qWait(200);
            require(!confirmation->isVisible(), "Escape dismisses restart confirmation");
            fprintf(stderr, "PASS: restart confirmation floats %d pixels below the panel and Escape cancels safely\n", gap);
            QProcess client;
            auto env = QProcessEnvironment::systemEnvironment();
            env.remove("LD_PRELOAD");
            client.setProcessEnvironment(env);
            client.start("python3", {"-c", "from PySide6.QtWidgets import QApplication, QWidget; "
                "a=QApplication([]); w=QWidget(); w.setWindowTitle('Desktop menu focus test'); "
                "w.resize(400,300); w.show(); w.activateWindow(); a.exec()"});
            require(client.waitForStarted(), "test application launched");
            for (int i=0; i<50 && !root->property("applicationActive").toBool(); ++i) QTest::qWait(100);
            QTest::qWait(250);
            require(!root->property("desktopActive").toBool(), "menu hidden for application without exported menus");
            require(titleRoot->property("existsWindowActive").toBool(), "active application title is shown");
            require(root->property("titleVisible").toBool() && titleRoot->isVisible() && titleRoot->width() > 20,
                    "combined widget remains visible and sized for an active window");
            require(!named(root, "desktopMenuBar")->isVisible(), "desktop menu buttons hidden while window title is shown");
            require(!titleRoot->property("firstTitleText").toString().isEmpty(), "application name rendered");
            require(titleRoot->property("lastTitleText").toString().contains("Desktop menu focus test"), "window title rendered separately");
            eval(titleRoot, "plasmoid.configuration.showOnlyOnMaximize = true");
            QTest::qWait(150);
            require(!root->property("titleVisible").toBool() && !root->property("desktopActive").toBool(),
                    "maximized-only filter does not expose desktop menus over an active app");
            eval(titleRoot, "plasmoid.configuration.showOnlyOnMaximize = false; taskController.refreshActiveTask()");
            QTest::qWait(150);
            const auto titleCenter = titleRoot->mapToScene(QPointF(titleRoot->width()/2, titleRoot->height()/2)).toPoint();
            QTest::mouseDClick(root->window(), Qt::LeftButton, Qt::NoModifier, titleCenter);
            for (int i=0; i<30 && !titleRoot->property("isActiveWindowMaximized").toBool(); ++i) QTest::qWait(100);
            require(titleRoot->property("isActiveWindowMaximized").toBool(), "integrated maximize action controls the window");
            QTest::mouseDClick(root->window(), Qt::LeftButton, Qt::NoModifier, titleCenter);
            for (int i=0; i<30 && titleRoot->property("isActiveWindowMaximized").toBool(); ++i) QTest::qWait(100);
            require(!titleRoot->property("isActiveWindowMaximized").toBool(), "integrated restore action controls the window");
            eval(root, "tasks.requestToggleMinimized(tasks.activeTask)");
            for (int i=0; i<50 && !root->property("desktopActive").toBool(); ++i) QTest::qWait(100);
            require(root->property("desktopActive").toBool(), "desktop activation restores menu with application still open");
            require(!titleRoot->property("existsWindowActive").toBool(), "minimizing clears application title without a desktop click");
            eval(titleRoot, "taskController.activateNextPrevTask(true)");
            for (int i=0; i<30 && !titleRoot->property("existsWindowActive").toBool(); ++i) QTest::qWait(100);
            require(titleRoot->property("existsWindowActive").toBool(), "cycle action restores a minimized task");
            QTest::mouseClick(root->window(), Qt::MiddleButton, Qt::NoModifier,
                titleRoot->mapToScene(QPointF(titleRoot->width()/2, titleRoot->height()/2)).toPoint());
            for (int i=0; i<30 && client.state()!=QProcess::NotRunning; ++i) QTest::qWait(100);
            require(client.state()==QProcess::NotRunning, "middle-click title closes the test window");
            fprintf(stderr, "PASS: migrated title settings; focus, double-click maximize/restore, minimize, cycling and middle-click close\n");
            // Reproduce a compositor/model transition which still marks the
            // minimized task active. Neither widget may display it.
            eval(root, "const fake = Qt.createQmlObject('import QtQml.Models; ListModel {}', root); fake.append({IsActive:true, IsMinimized:false}); windows.model = fake");
            QTest::qWait(100);
            require(!root->property("desktopActive").toBool(), "fixture represents an active window");
            eval(root, "windows.model.setProperty(0, 'IsMinimized', true)");
            QTest::qWait(100);
            require(root->property("desktopActive").toBool(), "stale active flag on minimized window does not hide desktop menu");
            eval(root, "windows.model = tasks");
            eval(titleRoot, "taskController.activeTaskItem = Qt.createQmlObject('import QtQuick; Item { property bool isActive:true; property bool isMinimized:true; property bool isMaximized:false; property string appName: \"Hidden\"; property string title: \"Hidden\" }', root)");
            require(!titleRoot->property("existsWindowActive").toBool(), "title rejects a minimized task with a stale active flag");
            eval(titleRoot, "taskController.activeTaskItem.destroy(); taskController.activeTaskItem = null");
            fprintf(stderr, "PASS: combined widget rejects stale active flags on minimized windows\n");
            auto panel = root->window();
            require(panel->grabWindow().save(qEnvironmentVariable("SEQUOIA_DESKTOP_MENU_CAPTURE") + ".png"), "panel preview saved");
            // Exercise the real scripting API used by Configure Desktop.
            eval(root, "configureDesktop()");
            QTest::qWait(1000);
            require(!eval(root, "messageDialog.visible").toBool(), "desktop settings action succeeds");
            bool configFound = false;
            for (auto window : QGuiApplication::allWindows()) {
                if (QByteArray(window->metaObject()->className()).contains("DesktopView") || window == panel) continue;
                if (window->isVisible() && window->title().contains("Desktop")) configFound = true;
            }
            require(configFound, "desktop configuration window opens");
            fprintf(stderr, "PASS: desktop settings opens for the panel's screen\n");
        }
        if (!qEnvironmentVariableIsSet("SEQUOIA_DESKTOP_MENU_NATIVE")) {
            for (const auto name : {"ConfigAppearance", "ConfigBehavior"}) {
                auto page = qobject_cast<QQuickItem *>(eval(root, QString(
                    "Qt.createComponent(Qt.resolvedUrl('config/%1.qml')).createObject(root)").arg(name)).value<QObject *>());
                require(page, "window title settings page loads");
                for (int i=0; i<page->metaObject()->propertyCount(); ++i) {
                    const auto property = page->metaObject()->property(i);
                    const QByteArray key(property.name());
                    if (key.startsWith("cfg_")) {
                        const auto value = eval(root, QString("Plasmoid.configuration['%1']").arg(QString::fromUtf8(key.mid(4))));
                        require(property.write(page, value), "title setting round-trip");
                    }
                }
                QQuickWindow settings;
                settings.resize(900, 1100);
                page->setParentItem(settings.contentItem());
                page->setSize(settings.size());
                settings.show();
                QTest::qWait(150);
                require(settings.grabWindow().save(qEnvironmentVariable("SEQUOIA_DESKTOP_MENU_CAPTURE") + "-" + name + ".png"),
                        "title settings preview saved");
                delete page;
            }
            fprintf(stderr, "PASS: both integrated window-title settings pages load and round-trip settings\n");
        }
        qApp->quit();
    });
}
Q_COREAPP_STARTUP_FUNCTION(start)
#include "verify-desktop-menu.moc"
