// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <QObject>
#include <QTimer>

// Reuse Discover's aggregate status instead of running competing package,
// Flatpak and firmware transactions from System Settings.
class HomeUpdates : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString state READ state NOTIFY changed)
    Q_PROPERTY(QString summary READ summary NOTIFY changed)
    Q_PROPERTY(QString detail READ detail NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)
    Q_PROPERTY(bool refreshing READ refreshing NOTIFY changed)
    Q_PROPERTY(bool available READ available CONSTANT)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
public:
    explicit HomeUpdates(QObject *parent);
    QString state() const { return m_state; }
    QString summary() const { return m_summary; }
    QString detail() const { return m_detail; }
    QString error() const { return m_error; }
    bool refreshing() const { return m_refreshing; }
    bool available() const;
    bool active() const { return m_active; }
    void setActive(bool active);
    Q_INVOKABLE void openUpdater();
public Q_SLOTS:
    void refresh();
Q_SIGNALS:
    void changed();
    void activeChanged();
private:
    void unavailable();
    void readItem(const QString &endpoint, int generation);
    QTimer m_timer;
    QString m_state = QStringLiteral("unknown");
    QString m_summary;
    QString m_detail;
    QString m_error;
    bool m_active = false;
    bool m_refreshing = false;
    bool m_found = false;
    int m_pending = 0;
    int m_generation = 0;
};
