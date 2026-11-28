// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QObject>
#include <QVariant>
#include <QNetworkAccessManager>
#include <QPointer>
#include <QNetworkReply>
#include <QDateTime>

class ScheduleWeather : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList locations READ locations NOTIFY changed)
    Q_PROPERTY(int currentIndex READ currentIndex WRITE setCurrentIndex NOTIFY changed)
    Q_PROPERTY(QVariantMap forecasts READ forecasts NOTIFY changed)
    Q_PROPERTY(QString temperatureUnit READ temperatureUnit NOTIFY changed)
    Q_PROPERTY(QString status READ status NOTIFY changed)
    Q_PROPERTY(bool loading READ loading NOTIFY changed)
public:
    explicit ScheduleWeather(QObject *parent = nullptr);
    QVariantList locations() const { return m_locations; }
    int currentIndex() const { return m_index; }
    QVariantMap forecasts() const { return m_forecasts; }
    QString temperatureUnit() const { return m_fahrenheit ? QStringLiteral("°F") : QStringLiteral("°C"); }
    QString status() const { return m_status; }
    bool loading() const { return m_reply; }
    void setCurrentIndex(int index);
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void reloadLocations();
    // Shared parser keeps null and malformed provider values out of the UI.
    static QVariantMap parseForecast(const QByteArray &json);
signals:
    void changed();
private:
    void cancel();
    QString cachePath() const;
    void loadCache();
    QVariantList m_locations;
    QVariantMap m_forecasts;
    int m_index = -1;
    bool m_fahrenheit = false;
    QString m_status;
    QDateTime m_updated;
    QNetworkAccessManager m_network;
    QPointer<QNetworkReply> m_reply;
};
