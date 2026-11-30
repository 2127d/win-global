// SPDX-License-Identifier: MIT
// Run only in plasmawindowed with disposable XDG directories.
#include <QApplication>
#include <QQuickItem>
#include <QQuickWindow>
#include <QQmlExpression>
#include <QQmlContext>
#include <QTimer>
#include <QTest>
#include <QExposeEvent>
#include <QRegion>
#include <dlfcn.h>
#include <cstdlib>

// Observe and forward real compositor requests from the style under test.
namespace KWindowEffects {
void enableBlurBehind(QWindow *window, bool enabled, const QRegion &region) {
    using Function = void (*)(QWindow *, bool, const QRegion &);
    static auto original = reinterpret_cast<Function>(dlsym(RTLD_NEXT, "_ZN14KWindowEffects16enableBlurBehindEP7QWindowbRK7QRegion"));
    window->setProperty("testBlurEnabled", enabled);
    window->setProperty("testBlurRegion", QVariant::fromValue(region));
    window->setProperty("testBlurRequests", window->property("testBlurRequests").toInt() + 1);
    if (!original) { fprintf(stderr, "FAIL: native blur implementation unavailable\n"); std::_Exit(2); }
    original(window, enabled, region);
}
}

static void require(bool ok, const char *message) {
    if (!ok) { fprintf(stderr, "FAIL: %s\n", message); std::_Exit(2); }
}
static QVariant eval(QObject *object, const QString &code) {
    QQmlExpression expression(qmlContext(object), object, code);
    const auto value = expression.evaluate();
    if (expression.hasError()) fprintf(stderr, "%s\n", qPrintable(expression.error().toString()));
    require(!expression.hasError(), "QML expression");
    return value;
}
static QQuickItem *named(QQuickItem *item, const QString &name) {
    if (item->objectName() == name) return item;
    for (auto child : item->childItems()) if (auto found = named(child, name)) return found;
    return nullptr;
}
static QQuickItem *selectedGlow(QQuickItem *item) {
    if (item->objectName() == "sequoiaStartSettingsSelection" && item->property("selected").toBool()) return item;
    for (auto child : item->childItems()) if (auto found = selectedGlow(child)) return found;
    return nullptr;
}
static void start() {
    QTimer::singleShot(1800, qApp, [] {
        QQuickItem *launcher = nullptr;
        for (auto window : QGuiApplication::allWindows()) {
            auto view = qobject_cast<QQuickWindow *>(window);
            if (view && (launcher = named(view->contentItem(), "sequoiaStartMenu"))) break;
        }
        require(launcher, "Start Menu loaded");
        eval(launcher, "Plasmoid.internalAction('configure').trigger()");
        QTest::qWait(1000);
        QQuickWindow *view = nullptr;
        QQuickItem *settings = nullptr;
        for (auto window : QGuiApplication::allWindows()) {
            auto candidate = qobject_cast<QQuickWindow *>(window);
            if (candidate && (settings = named(candidate->contentItem(), "sequoiaStartSettings"))) {
                view = candidate;
                break;
            }
        }
        require(settings && view, "floating settings frame installed");
        view->resize(960, 820);
        QTest::qWait(400);
        if (qEnvironmentVariable("QT_STYLE_OVERRIDE") == "SequoiaEleven") {
            require(view->property("testBlurEnabled").toBool(), "settings client area requests compositor blur");
            require(view->property("testBlurRegion").value<QRegion>().isEmpty(), "blur covers the whole transparent client surface");
            const int requests = view->property("testBlurRequests").toInt();
            QExposeEvent expose(QRegion(view->geometry()));
            QCoreApplication::sendEvent(view, &expose);
            QTest::qWait(150);
            require(view->property("testBlurRequests").toInt() > requests, "blur reapplied on exposure");
            // ConfigView destroys itself when hidden; exposure is the native
            // surface-lifecycle path we can exercise without closing this form.
            fprintf(stderr, "PASS: compositor blur across transparent settings body and reapplication on exposure\n");
        }
        const auto output = qEnvironmentVariable("SEQUOIA_START_SETTINGS_CAPTURE");
        auto sidebar = named(view->contentItem(), "sequoiaStartSettingsSidebar");
        auto card = named(view->contentItem(), "sequoiaStartSettingsContentSurface");
        require(sidebar && card && sidebar->x() > 0 && sidebar->y() > 0
            && card->x() > sidebar->x() + sidebar->width(), "floating islands have margins and a gap");
        require(view->color().alpha() == 0 && settings->property("color").value<QColor>()
            == eval(settings, "Kirigami.Theme.backgroundColor").value<QColor>(), "canvas matches window material");
        require(eval(settings, "applicationWindow().footer.mapToItem(null, 0, 0).y + applicationWindow().footer.height < height").toBool(),
            "footer buttons stay inside the content island");
        auto firstSelection = selectedGlow(sidebar);
        require(firstSelection, "selected category has a glow");
        auto glow = named(firstSelection, "sequoiaStartSettingsSelectionGlow");
        require(glow && glow->width() < sidebar->width() - 24, "glow stays narrower than the sidebar");
        const auto accent = firstSelection->property("accentColor").value<QColor>();
        eval(firstSelection, "Kirigami.Theme.highlightColor = '#d64c91'");
        require(firstSelection->property("accentColor").value<QColor>() == QColor("#d64c91"), "glow follows live accent color");
        eval(firstSelection, QStringLiteral("Kirigami.Theme.highlightColor = '%1'").arg(accent.name(QColor::HexArgb)));
        require(view->grabWindow().save(output + "-general.png"), "save general preview");
        eval(settings, "applicationWindow().pageStack.currentItem.cfg_showRecommended = !Plasmoid.configuration.showRecommended");
        require(eval(settings, "isConfigurationChanged()").toBool(), "settings edits detected");
        eval(settings, "applyAction.trigger()");
        require(!eval(settings, "isConfigurationChanged()").toBool(), "Apply saves settings");
        eval(settings, "applicationWindow().pageStack.currentItem.cfg_showRecommended = !Plasmoid.configuration.showRecommended; categories.openCategory(configDialog.configModel.get(1))");
        require(eval(settings, "messageDialog.visible").toBool(), "unsaved-change prompt opens");
        eval(settings, "messageDialog.close()");
        require(eval(settings, "isConfigurationChanged()").toBool(), "cancel preserves edits");
        eval(settings, "categories.openCategory(configDialog.configModel.get(1)); messageDialog.discarded()");
        QTest::qWait(700);
        require(eval(settings, "'cfg_favorites' in applicationWindow().pageStack.currentItem").toBool(), "Pinned apps loads after discard");
        require(selectedGlow(sidebar) && selectedGlow(sidebar) != firstSelection
            && !firstSelection->property("selected").toBool(), "glow moves to the selected page");
        require(view->grabWindow().save(output + "-pinned.png"), "save pinned preview");
        eval(settings, "open(configDialog.configModel.get(2))");
        QTest::qWait(250);
        require(eval(settings, "'cfg_animationsEnabled' in applicationWindow().pageStack.currentItem").toBool(), "Animations loads");
        require(view->grabWindow().save(output + "-animations.png"), "save animation preview");
        eval(settings, "open(globalConfigModel.get(0))");
        QTest::qWait(250);
        require(view->grabWindow().save(output + "-shortcuts.png"), "save shortcuts preview");
        eval(settings, "open({source: Qt.resolvedUrl('AboutPlugin.qml')})");
        QTest::qWait(250);
        require(eval(settings, "applicationWindow().isAboutPage").toBool(), "About loads");
        require(named(view->contentItem(), "sequoiaStartSettingsContentSurface") == card, "frame survives page changes");
        eval(settings, "open(configDialog.configModel.get(0))");
        view->resize(view->minimumWidth(), view->minimumHeight());
        QTest::qWait(300);
        require(sidebar->height() > 0 && card->width() > 0 && card->height() > 0, "minimum-size layout remains usable");
        require(view->grabWindow().save(output + "-small.png"), "save small preview");
        fprintf(stderr, "PASS: floating settings islands, compact accent glow and page selection, window palette, footer, all pages, Apply and unsaved-change cancel/discard, minimum size\n");
        std::_Exit(0);
    });
}
Q_COREAPP_STARTUP_FUNCTION(start)
