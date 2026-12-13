// SPDX-License-Identifier: GPL-2.0-or-later
#include "HomeUpdates.h"
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusArgument>
#include <QDBusVariant>
#include <QProcess>
#include <QStandardPaths>
#include <QTextDocument>
#include <KLocalizedString>

HomeUpdates::HomeUpdates(QObject *parent) : QObject(parent)
{
    setObjectName(QStringLiteral("homeUpdates"));
    unavailable();
    m_timer.setInterval(15000);
    connect(&m_timer, &QTimer::timeout, this, &HomeUpdates::refresh);
}

bool HomeUpdates::available() const { return !QStandardPaths::findExecutable(QStringLiteral("plasma-discover")).isEmpty(); }

void HomeUpdates::setActive(bool active)
{
    if (m_active == active) return;
    m_active = active;
    if (active) { m_timer.start(); refresh(); } else m_timer.stop();
    Q_EMIT activeChanged();
}

void HomeUpdates::unavailable()
{
    m_state = QStringLiteral("unknown");
    m_summary = i18n("Check for updates");
    m_detail = i18n("Open Discover to check your system and apps. Update status is not available yet.");
}

void HomeUpdates::refresh()
{
    if (m_refreshing) return;
    m_refreshing = true;
    m_found = false;
    m_pending = 0;
    const int generation = ++m_generation;
    Q_EMIT changed();
    auto request = QDBusMessage::createMethodCall(QStringLiteral("org.kde.StatusNotifierWatcher"),
        QStringLiteral("/StatusNotifierWatcher"), QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"));
    request << QStringLiteral("org.kde.StatusNotifierWatcher") << QStringLiteral("RegisteredStatusNotifierItems");
    auto watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(request, 3000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, generation](QDBusPendingCallWatcher *call) {
        const QDBusPendingReply<QDBusVariant> reply = *call;
        call->deleteLater();
        if (generation != m_generation) return;
        const QStringList endpoints = reply.isError() ? QStringList{} : qdbus_cast<QStringList>(reply.value().variant());
        m_pending = endpoints.size();
        if (endpoints.isEmpty()) { unavailable(); m_refreshing = false; Q_EMIT changed(); }
        for (const auto &endpoint : endpoints) readItem(endpoint, generation);
    });
}

void HomeUpdates::readItem(const QString &endpoint, int generation)
{
    const int slash = endpoint.indexOf(QLatin1Char('/'));
    const QString service = slash < 0 ? endpoint : endpoint.left(slash);
    const QString path = slash < 0 ? QStringLiteral("/StatusNotifierItem") : endpoint.mid(slash);
    auto request = QDBusMessage::createMethodCall(service, path, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("GetAll"));
    request << QStringLiteral("org.kde.StatusNotifierItem");
    auto watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(request, 3000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, generation](QDBusPendingCallWatcher *call) {
        const QDBusPendingReply<QVariantMap> reply = *call;
        call->deleteLater();
        if (generation != m_generation) return;
        const auto values = reply.isError() ? QVariantMap{} : reply.value();
        if (values.value(QStringLiteral("Id")).toString().startsWith(QLatin1String("Discover Notifier"))) {
            m_found = true;
            const QString icon = values.value(QStringLiteral("IconName")).toString();
            QString title, description;
            const auto tooltip = values.value(QStringLiteral("ToolTip"));
            if (tooltip.metaType() == QMetaType::fromType<QDBusArgument>()) {
                const auto data = qvariant_cast<QDBusArgument>(tooltip);
                QString unused; data.beginStructure(); data >> unused;
                data.beginArray();
                while (!data.atEnd()) { int width, height; QByteArray pixels; data.beginStructure(); data >> width >> height >> pixels; data.endStructure(); }
                data.endArray(); data >> title >> description; data.endStructure();
            }
            QTextDocument text; text.setHtml(description);
            m_detail = text.toPlainText().trimmed();
            if (icon.contains(QLatin1String("reboot")) || icon.contains(QLatin1String("restart"))) {
                m_state = QStringLiteral("restart"); m_summary = i18n("Restart required");
            } else if (icon == QLatin1String("update-none")) {
                m_state = QStringLiteral("current"); m_summary = i18n("You’re up to date");
            } else if (icon == QLatin1String("update-low") || icon == QLatin1String("update-medium") || icon == QLatin1String("update-high")) {
                m_state = QStringLiteral("available");
                m_summary = icon == QLatin1String("update-high") ? i18n("Important updates available") : i18n("Updates available");
            } else {
                m_state = QStringLiteral("reported"); m_summary = title.isEmpty() ? i18n("Software updates") : title;
            }
            if (m_detail.isEmpty()) m_detail = i18n("Open Discover to review the latest update information.");
            m_error.clear();
        }
        if (--m_pending == 0) {
            if (!m_found) unavailable();
            m_refreshing = false;
            Q_EMIT changed();
        }
    });
}

void HomeUpdates::openUpdater()
{
    const QString executable = QStandardPaths::findExecutable(QStringLiteral("plasma-discover"));
    if (executable.isEmpty() || !QProcess::startDetached(executable, {QStringLiteral("--mode"), QStringLiteral("Update")}))
        m_error = i18n("Could not open Discover. Install or open your software updater to review updates.");
    else m_error.clear();
    Q_EMIT changed();
}
