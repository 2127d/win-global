// SPDX-License-Identifier: MIT
#pragma once
#include "../glass-material/glassrim.h"
#include <KWindowEffects>
#include <PlasmaQuick/AppletPopup>
#include <QFile>
#include <QFileSystemWatcher>
#include <QHash>
#include <cmath>
#include <QPointer>
#include <QSet>
#include <QSettings>
#include <QStandardPaths>
#include <QTimer>

// Active only for the lifetime of a transparent Sequoia tray popup.
// Both KWin blur providers consume the same per-island region. Only Liquid
// Glass needs the title opt-in and QML rims. Appearance Hub owns the provider.
class TrayGlass : public QObject
{
public:
    explicit TrayGlass(PlasmaQuick::AppletPopup *window) : popup(window)
    {
        const auto directory = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
        path = directory + QStringLiteral("/kwinrc");
        watcher.addPath(directory);
        debounce.setInterval(60);
        debounce.setSingleShot(true);
        connect(&watcher, &QFileSystemWatcher::directoryChanged, this, [this] { debounce.start(); });
        connect(&watcher, &QFileSystemWatcher::fileChanged, this, [this] { debounce.start(); });
        connect(&debounce, &QTimer::timeout, this, &TrayGlass::reload);
        // Follow scrolling, popup resizes and page switches in every material.
        connect(popup, &QQuickWindow::afterAnimating, this, &TrayGlass::refresh);
        reload();
    }

    ~TrayGlass() override
    {
        clearRims();
        restoreTitle();
    }

    void reapply()
    {
        // An empty enabled region means the ENTIRE window to KWin.
        if (popup) KWindowEffects::enableBlurBehind(popup, !mask.isEmpty(), mask);
    }

private:
    struct Island {
        QPointer<SequoiaGlass::Rim> rim;
        QRectF rect;
        qreal radius = 0;
        QRegion shape;
    };
    QPointer<PlasmaQuick::AppletPopup> popup;
    // A window-local opt-in for the KWin effect. Keep unrelated Plasma
    // surfaces and ordinary multi-rectangle blur masks on their existing path.
    const QString islandTitle = QStringLiteral("Sequoia Control Center");
    QString previousTitle;
    void restoreTitle()
    {
        if (popup && popup->title() == islandTitle && liquidGlass)
            popup->setTitle(previousTitle);
    }
    QString path;
    QFileSystemWatcher watcher;
    QTimer debounce;
    bool liquidGlass = false;
    QHash<QQuickItem *, Island> islands;
    QRegion mask;

    static void release(Island &island)
    {
        if (!island.rim) return;
        auto *surface = island.rim->parentItem();
        if (surface && surface->property("islandGlass").toBool())
            surface->setProperty("islandGlass", false);
        delete island.rim.data();
    }

    void clearRims()
    {
        for (auto &island : islands) release(island);
        islands.clear();
    }

    void reload()
    {
        if (!popup) return;
        // KConfig replaces kwinrc atomically. Reattach the file watch as needed.
        if (QFile::exists(path) && !watcher.files().contains(path)) watcher.addPath(path);
        const bool glass = QSettings(path, QSettings::IniFormat)
            .value(QStringLiteral("Plugins/sequoia_liquid_glass_v6Enabled"), false).toBool();
        if (glass == liquidGlass) {
            if (islands.isEmpty()) refresh();
            return;
        }
        if (glass) {
            previousTitle = popup->title();
            popup->setTitle(islandTitle);
        } else {
            restoreTitle();
            clearRims();
        }
        liquidGlass = glass;
        // The new provider needs the region even if no item moved.
        refresh();
        reapply();
    }

    void refresh()
    {
        if (!popup) return;
        QRegion region;
        QSet<QQuickItem *> visible;
        if (auto *root = popup->mainItem())
            collect(root, QRect(QPoint(), popup->size()), region, visible);
        for (auto it = islands.begin(); it != islands.end();) {
            if (visible.contains(it.key())) {
                ++it;
            } else {
                release(it.value());
                it = islands.erase(it);
            }
        }
        if (region != mask) {
            mask = region;
            reapply();
        }
    }

    void collect(QQuickItem *item, QRect clip, QRegion &region, QSet<QQuickItem *> &visible)
    {
        if (!item->isVisible() || item->opacity() <= 0) return;
        if (item->clip()) {
            clip &= item->mapRectToScene(item->clipRect()).toRect();
            if (clip.isEmpty()) return;
        }
        // Surface.qml supplies these properties for ControlGlassSurface,
        // DetailSurface and GlassActionSurface. Skip nested controls: their
        // parent island already has a continuous glass backdrop.
        if (item->property("glass").toBool() && item->property("stateColor").isValid()
                && item->property("radius").isValid()) {
            if (item->size().isEmpty()) return;
            const auto rect = item->mapRectToScene(item->boundingRect());
            if (rect.isEmpty() || !rect.intersects(clip)) return;
            const auto radius = qBound(0., item->property("radius").toReal(),
                                       qMin(item->width(), item->height()) / 2);
            visible.insert(item);
            auto &island = islands[item];
            if (liquidGlass && !island.rim) {
                island.rim = new SequoiaGlass::Rim(item);
                island.rim->setObjectName(QStringLiteral("sequoiaIslandRim"));
                island.rim->setZ(1);
                // Keep the system rim-intensity setting, but let the shader
                // supply the directional specular edge.
                island.rim->setOpacity(0.32);
                if (item->property("islandGlass").isValid())
                    item->setProperty("islandGlass", true);
                island.rect = {};
            }
            if (island.rim) island.rim->setSize(item->size());
            if (island.rect != rect || island.radius != radius) {
                island.rect = rect;
                island.radius = radius;
                if (island.rim) island.rim->setProperty("radius", radius);
                // Sample circular coverage at pixel centers. Symmetric spans
                // avoid polygon faceting and preserve the radius through the
                // integer Wayland region, including fractional QML positions.
                const QRect box = rect.toRect();
                const qreal r = qMin(radius * qMin(rect.width()/item->width(), rect.height()/item->height()),
                                     0.5 * qMin(box.width(), box.height()));
                island.shape = {};
                for (int y = 0; y < box.height(); ++y) {
                    const qreal dy = qMax(0., r - qMin(y, box.height() - 1 - y) - 0.5);
                    const int inset = qRound(r - std::sqrt(qMax(0., r*r - dy*dy)));
                    island.shape |= QRect(box.x() + inset, box.y() + y, box.width() - 2 * inset, 1);
                }
            }
            region |= island.shape.intersected(clip);
            return;
        }
        for (auto *child : item->childItems()) collect(child, clip, region, visible);
    }
};
