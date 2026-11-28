// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <QObject>
#include <QFileSystemWatcher>
#include <QSettings>
#include <QFileInfo>
#include <QStandardPaths>
#include <QTimer>
class ComponentDesktopState : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString material READ material NOTIFY changed)
public:
    explicit ComponentDesktopState(QObject *parent=nullptr):QObject(parent) {
        m_directory=QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
        m_debounce.setSingleShot(true);m_debounce.setInterval(100);
        connect(&m_watcher,&QFileSystemWatcher::directoryChanged,&m_debounce,qOverload<>(&QTimer::start));
        connect(&m_watcher,&QFileSystemWatcher::fileChanged,&m_debounce,qOverload<>(&QTimer::start));
        connect(&m_debounce,&QTimer::timeout,this,&ComponentDesktopState::reload);
        m_watcher.addPath(m_directory);reload();
    }
    QString material() const{return m_material;}
Q_SIGNALS:
    void changed();
private:
    void reload() {
        for(const auto &name:{"kdeglobals","kwinrc"}) {
            const auto path=m_directory+QLatin1Char('/')+QLatin1String(name);
            if(QFileInfo::exists(path) && !m_watcher.files().contains(path))m_watcher.addPath(path);
        }
        QSettings colors(m_directory+QStringLiteral("/kdeglobals"),QSettings::IniFormat);
        QSettings kwin(m_directory+QStringLiteral("/kwinrc"),QSettings::IniFormat);
        auto channels=colors.value(QStringLiteral("Colors:Window/BackgroundNormal")).toStringList();
        if(channels.size()==1)channels=channels.front().split(QLatin1Char(','));
        const bool transparent=channels.size()>3 && channels[3].toInt()<255;
        const auto next=!transparent ? QStringLiteral("solid") : kwin.value(QStringLiteral("Plugins/sequoia_liquid_glass_v6Enabled"),false).toBool() ? QStringLiteral("glass") : QStringLiteral("transparent");
        if(next!=m_material){m_material=next;Q_EMIT changed();}
    }
    QString m_directory;
    QString m_material=QStringLiteral("solid");
    QFileSystemWatcher m_watcher;
    QTimer m_debounce;
};
