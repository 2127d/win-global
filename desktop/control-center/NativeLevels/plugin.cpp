// SPDX-License-Identifier: MIT
#include <KWindowEffects>
#include <QGuiApplication>
#include <QPointer>
#include <QQmlComponent>
#include <QQmlExtensionPlugin>
#include <QQuickItem>
#include <QQuickWindow>

// Keep Plasma's actual OSD window, D-Bus service, output selection, timer,
// accessible names and input transparency. Plasma reuses a window, including
// for unrelated text notifications, and can show several displays at once.
class LevelSurface : public QObject
{
    Q_OBJECT
public:
    LevelSurface(QQuickWindow *window, QQuickItem *frame, QQuickItem *content,
                 QQuickItem *pill, QObject *owner)
        : QObject(owner), window(window), frame(frame), content(content), pill(pill)
    {
        pill->setParent(this);
        pill->setParentItem(window->contentItem());
        connect(window, &QObject::destroyed, this, &QObject::deleteLater);
        connect(window, &QQuickWindow::afterAnimating, this, &LevelSurface::refresh);
        // Plasma reapplies its own mask when the frame or theme changes.
        connect(frame, SIGNAL(maskChanged()), this, SLOT(invalidate()));
        refresh();
    }

    ~LevelSurface() override
    {
        restore();
        if (window) window->setProperty("_sequoiaLevelSurface", false);
    }

private:
    QPointer<QQuickWindow> window;
    QPointer<QQuickItem> frame, content, pill;
    QString oldTitle;
    qreal oldFrame = 1, oldContent = 1;
    bool active = false;
    QRect rect;

    void restore()
    {
        if (!active || !window || !frame || !content) return;
        active = false;
        frame->setOpacity(oldFrame);
        content->setOpacity(oldContent);
        window->setTitle(oldTitle);
        rect = {};
        // Let Plasma restore its current theme's blur and contrast.
        QMetaObject::invokeMethod(frame, "maskChanged");
    }

private Q_SLOTS:
    void invalidate() { rect = {}; }
    void refresh()
    {
        if (!window || !frame || !content || !pill) return;
        if (!pill->property("handlesLevel").toBool()) {
            restore();
            return;
        }
        if (!active) {
            oldTitle = window->title();
            oldFrame = frame->opacity();
            oldContent = content->opacity();
            active = true;
            frame->setOpacity(0);
            content->setOpacity(0);
            window->setTitle(QStringLiteral("Sequoia Level OSD"));
        }
        const QRect next = pill->mapRectToScene(pill->boundingRect()).toRect();
        if (next.isEmpty() || next == rect) return;
        rect = next;
        // Integer scanlines describe the same capsule as the QML face.
        // KWin fits a continuous lens to this region, including at HiDPI.
        const int diameter = qMin(rect.width(), rect.height());
        const QRect cap(rect.topLeft(), QSize(diameter, diameter));
        const QRegion end(cap, QRegion::Ellipse);
        QRegion region = end | end.translated(rect.width() - diameter, 0);
        region |= rect.adjusted(diameter / 2, 0, -diameter / 2, 0);
        KWindowEffects::enableBackgroundContrast(window, false);
        KWindowEffects::enableBlurBehind(window, true, region);
    }
};

class LevelOsd : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QQmlComponent *delegate MEMBER delegate REQUIRED)
public:
    LevelOsd() { qGuiApp->installEventFilter(this); }
    ~LevelOsd() override { if (qGuiApp) qGuiApp->removeEventFilter(this); }
private:
    QQmlComponent *delegate = nullptr;
    bool eventFilter(QObject *object, QEvent *event) override
    {
        if (event->type() != QEvent::Show || !object->inherits("OsdWindow")
            || !delegate || object->property("_sequoiaLevelSurface").toBool()) return false;
        auto *window = qobject_cast<QQuickWindow *>(object);
        auto *content = qvariant_cast<QQuickItem *>(object->property("mainItem"));
        if (!window || !content || !object->property("icon").isValid()) return false;
        for (auto *item : window->contentItem()->childItems()) {
            if (!item->inherits("PlasmaQuick::DialogBackground")) continue;
            auto *pill = qobject_cast<QQuickItem *>(delegate->createWithInitialProperties(
                {{QStringLiteral("osd"), QVariant::fromValue(window)}}, delegate->creationContext()));
            if (!pill) {
                qWarning() << "Sequoia level indicator:" << delegate->errors();
                return false;
            }
            window->setProperty("_sequoiaLevelSurface", true);
            new LevelSurface(window, item, content, pill, this);
            break;
        }
        return false;
    }
};

class LevelsPlugin : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
public:
    void registerTypes(const char *uri) override { qmlRegisterType<LevelOsd>(uri, 1, 0, "LevelOsd"); }
};
#include "plugin.moc"
