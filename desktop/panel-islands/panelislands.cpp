// SPDX-License-Identifier: MIT
#include <KWindowEffects>
#include <Plasma/Containment>
#include <Plasma/Theme>
#include <PlasmaQuick/AppletPopup>
#include <PlasmaQuick/AppletQuickItem>
#include "trayglass.h"
#include <QGuiApplication>
#include <QPointer>
#include <QQmlExtensionPlugin>
#include <QScopedValueRollback>
#include <QQuickWindow>
#include <memory>

using PlasmaQuick::AppletPopup;

// Plasma 6 AppletPopup has only Standard and Solid. Its outer frame is a
// sibling of mainItem. Keep all control backgrounds and their bindings intact.
class ClearFrame : public QObject
{
    Q_OBJECT
public:
    ClearFrame(AppletPopup *popup, QQuickItem *frame, QObject *parent)
        : QObject(parent), popup(popup), frame(frame), opacity(frame->opacity()), borders(popup->borders()), glass(popup)
    {
        frame->setOpacity(0);
        // Plasma places the one-pixel panel separator in the applet content,
        // outside DialogBackground. Preserve its QML visibility binding.
        if (auto *root = popup->mainItem()) {
            for (auto *item : root->childItems()) {
                if (item->property("imagePath").toString() == QStringLiteral("widgets/line")) {
                    separator = item;
                    separatorOpacity = item->opacity();
                    item->setOpacity(0);
                    break;
                }
            }
        }
        connect(popup, &AppletPopup::bordersChanged, this, [this] {
            if (!changing) {
                borders = this->popup->borders();
                clearBorders();
            }
        });
        // Plasma reapplies the full blur region after resize/theme changes.
        connect(frame, SIGNAL(maskChanged()), this, SLOT(updateEffects()));
        clearBorders();
    }
    ~ClearFrame() override
    {
        if (separator) separator->setOpacity(separatorOpacity);
        if (!popup || !frame) return;
        disconnect(popup, nullptr, this, nullptr);
        disconnect(frame, nullptr, this, nullptr);
        frame->setOpacity(opacity);
        popup->setBorders(borders);
        Plasma::Theme theme;
        KWindowEffects::enableBlurBehind(popup, theme.blurBehindEnabled(), popup->mask());
        KWindowEffects::enableBackgroundContrast(popup, theme.backgroundContrastEnabled(),
            theme.backgroundContrast(), theme.backgroundIntensity(), theme.backgroundSaturation(), popup->mask());
    }
    void clearBorders()
    {
        QScopedValueRollback<bool> guard(changing, true);
        popup->setBorders({});
        updateEffects();
    }
private Q_SLOTS:
    void updateEffects()
    {
        if (!popup) return;
        glass.reapply();
        KWindowEffects::enableBackgroundContrast(popup, false);
    }
private:
    QPointer<AppletPopup> popup;
    QPointer<QQuickItem> frame;
    QPointer<QQuickItem> separator;
    qreal separatorOpacity = 1;
    qreal opacity;
    Qt::Edges borders;
    bool changing = false;
    TrayGlass glass;
};

// One session per panel. A second copy of the toggle shares the first
// one's state and cannot accidentally save NoBackground as the original.
class PanelMode : public QObject
{
    Q_OBJECT
public:
    PanelMode(Plasma::Containment *panel, QQuickWindow *window)
        : panel(panel), window(window) {}
    ~PanelMode() override { setActive(false); }
    bool active = false;
    void setActive(bool enable)
    {
        if (active == enable) return;
        active = enable;
        if (enable) {
            original = panel->backgroundHints();
            panel->setBackgroundHints(Plasma::Types::NoBackground);
            qGuiApp->installEventFilter(this);
            for (auto w : QGuiApplication::allWindows())
                if (w->isVisible()) inspect(w);
        } else {
            if (qGuiApp) qGuiApp->removeEventFilter(this);
            for (auto w : frames.keys()) restore(w);
            if (panel && panel->backgroundHints() == Plasma::Types::NoBackground)
                panel->setBackgroundHints(original);
        }
        Q_EMIT changed();
    }
    QPointer<Plasma::Containment> panel;
    QPointer<QQuickWindow> window;
Q_SIGNALS:
    void changed();
private:
    Plasma::Types::BackgroundHints original;
    QHash<QWindow *, ClearFrame *> frames;

    void restore(QWindow *w)
    {
        if (auto guard = frames.take(w)) {
            disconnect(w, nullptr, this, nullptr);
            delete guard;
        }
    }
    void inspect(QWindow *w)
    {
        if (!window || frames.contains(w)) return;
        auto *popup = qobject_cast<AppletPopup *>(w);
        if (!popup || !popup->visualParent() || popup->visualParent()->window() != window) return;
        // The Sequoia tray owns one shared AppletPopup for the dashboard and
        // its detail pages. A standalone copy of the same widget is unrelated.
        auto *owner = qobject_cast<PlasmaQuick::AppletQuickItem *>(popup->appletInterface());
        auto *applet = owner ? owner->applet() : nullptr;
        if (!applet) return;
        const auto trayId = QStringLiteral("org.sequoia.systemtray");
        if (applet->pluginName() != trayId &&
            (!applet->containment() || applet->containment()->pluginName() != trayId)) return;

        ClearFrame *guard = nullptr;
        for (auto *item : popup->contentItem()->childItems()) {
            if (item != popup->mainItem() && item->inherits("PlasmaQuick::DialogBackground")) {
                guard = new ClearFrame(popup, item, this);
                break;
            }
        }
        if (!guard) return;
        frames.insert(w, guard);
        connect(w, &QObject::destroyed, this, [this, w] { delete frames.take(w); });
    }
    bool eventFilter(QObject *obj, QEvent *event) override
    {
        if (event->type() == QEvent::Show || event->type() == QEvent::Hide) {
            if (auto *w = qobject_cast<QWindow *>(obj)) {
                if (event->type() == QEvent::Show) inspect(w);
                else restore(w);
            }
        }
        return false;
    }
};

class PanelController : public QObject
{
    Q_OBJECT
    Q_PROPERTY(PlasmaQuick::AppletQuickItem *anchor MEMBER anchor NOTIFY anchorChanged)
    Q_PROPERTY(bool active READ active NOTIFY activeChanged)
public:
    PanelController()
    {
        connect(this, &PanelController::anchorChanged, this, [this] {
            if (!anchor || !anchor->applet()) return;
            connect(anchor, &QQuickItem::windowChanged, this, &PanelController::sync);
            connect(anchor->applet(), &Plasma::Applet::containmentChanged, this, &PanelController::sync);
            connect(anchor->applet(), &Plasma::Applet::destroyedChanged, this, &PanelController::sync);
            sync();
        });
    }
    ~PanelController() override
    {
        if (mode) disconnect(mode.get(), nullptr, this, nullptr);
    }
    bool active() const { return mode && mode->active; }
    Q_INVOKABLE void toggle() { if (mode) mode->setActive(!mode->active); }
Q_SIGNALS:
    void anchorChanged();
    void activeChanged();
    void saveState(bool enabled);
private:
    PlasmaQuick::AppletQuickItem *anchor = nullptr;
    std::shared_ptr<PanelMode> mode;
    void sync()
    {
        auto *applet = anchor->applet();
        auto *panel = applet && !applet->destroyed() ? applet->containment() : nullptr;
        auto *window = anchor->window();
        if (mode && mode->panel == panel && mode->window == window && panel && window) return;
        if (mode) disconnect(mode.get(), nullptr, this, nullptr);
        mode.reset();
        if (panel && window && (panel->containmentType() == Plasma::Containment::Panel
                            || panel->containmentType() == Plasma::Containment::CustomPanel)) {
            static QHash<QQuickWindow *, std::weak_ptr<PanelMode>> modes;
            mode = modes.value(window).lock();
            if (!mode || mode->panel != panel) {
                mode = std::make_shared<PanelMode>(panel, window);
                modes.insert(window, mode);
                connect(mode.get(), &QObject::destroyed, [window] {
                    if (modes.value(window).expired()) modes.remove(window);
                });
                mode->setActive(anchor->property("savedIslands").toBool());
            } else {
                Q_EMIT saveState(mode->active);
            }
            connect(mode.get(), &PanelMode::changed, this, [this] {
                Q_EMIT activeChanged();
                Q_EMIT saveState(active());
            });
        }
        Q_EMIT activeChanged();
    }
};

class PanelIslandsPlugin : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
public:
    void registerTypes(const char *uri) override { qmlRegisterType<PanelController>(uri, 1, 0, "PanelController"); }
};
#include "panelislands.moc"
