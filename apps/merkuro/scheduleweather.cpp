// SPDX-License-Identifier: GPL-3.0-or-later
#include "scheduleweather.h"
#include <KConfig>
#include <KConfigGroup>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTimer>
#include <QUrlQuery>
#include <algorithm>
#include <cmath>

ScheduleWeather::ScheduleWeather(QObject *parent) : QObject(parent) {
    reloadLocations();
    auto timer = new QTimer(this);
    timer->setInterval(60 * 60 * 1000);
    connect(timer, &QTimer::timeout, this, &ScheduleWeather::refresh);
    timer->start();
}

void ScheduleWeather::cancel() {
    if (!m_reply) return;
    auto reply = m_reply.data();
    m_reply = nullptr;
    reply->disconnect(this);
    reply->abort();
    reply->deleteLater();
}

void ScheduleWeather::reloadLocations() {
    cancel();
    KConfig weather(QStringLiteral("kweather/kweatherrc"), KConfig::SimpleConfig);
    const auto units = weather.group(QStringLiteral("General")).readEntry("temperatureUnits", QString());
    m_fahrenheit = units == "Fahrenheit" || ((units.isEmpty() || units == "Use System Default")
        && QLocale().measurementSystem() == QLocale::ImperialUSSystem);
    KConfig preferences(QStringLiteral("sequoia-merkuro-weather"), KConfig::SimpleConfig);
    const auto selected = preferences.group("General").readEntry("location", QString());
    auto group = weather.group(QStringLiteral("WeatherLocations"));
    m_locations.clear();
    for (const auto &id : group.groupList()) {
        auto location = group.group(id);
        bool latValid = false, lonValid = false;
        const double lat = location.readEntry("latitude", QString()).toDouble(&latValid);
        const double lon = location.readEntry("longitude", QString()).toDouble(&lonValid);
        const auto name = location.readEntry("locationName", QString());
        if (!latValid || !lonValid || !std::isfinite(lat) || !std::isfinite(lon)
            || std::abs(lat) > 90 || std::abs(lon) > 180 || name.isEmpty()) continue;
        m_locations.append(QVariantMap{{"id", id}, {"name", name}, {"latitude", lat}, {"longitude", lon},
            {"timezone", location.readEntry("timezone", QStringLiteral("auto"))},
            {"order", location.readEntry("index", 999)}});
    }
    std::stable_sort(m_locations.begin(), m_locations.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value("order").toInt() < b.toMap().value("order").toInt();
    });
    m_index = m_locations.isEmpty() ? -1 : 0;
    for (int i = 0; i < m_locations.size(); ++i)
        if (m_locations[i].toMap().value("id").toString() == selected) m_index = i;
    m_forecasts.clear();
    m_updated = {};
    loadCache();
    refresh();
}

void ScheduleWeather::setCurrentIndex(int index) {
    if (index < 0 || index >= m_locations.size() || index == m_index) return;
    cancel();
    m_index = index;
    m_forecasts.clear();
    m_updated = {};
    KConfig preferences(QStringLiteral("sequoia-merkuro-weather"), KConfig::SimpleConfig);
    preferences.group("General").writeEntry("location", m_locations[index].toMap().value("id").toString());
    preferences.sync();
    loadCache();
    refresh();
}

QString ScheduleWeather::cachePath() const {
    if (m_index < 0) return {};
    const auto location = m_locations[m_index].toMap();
    const auto key = QString::number(location.value("latitude").toDouble(), 'f', 5) + "_"
        + QString::number(location.value("longitude").toDouble(), 'f', 5) + (m_fahrenheit ? "_f" : "_c");
    return QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation)
        + "/sequoia-merkuro-weather/" + key + ".json";
}

void ScheduleWeather::loadCache() {
    QFile file(cachePath());
    if (m_index < 0 || !file.open(QIODevice::ReadOnly)) return;
    auto cache = QJsonDocument::fromJson(file.readAll()).object();
    const auto timestamp = QDateTime::fromString(cache.value("updated").toString(), Qt::ISODate);
    if (!timestamp.isValid() || timestamp.secsTo(QDateTime::currentDateTimeUtc()) > 24 * 3600) return;
    m_forecasts = parseForecast(QJsonDocument(cache.value("response").toObject()).toJson());
    m_updated = timestamp;
}

QVariantMap ScheduleWeather::parseForecast(const QByteArray &json) {
    const auto daily = QJsonDocument::fromJson(json).object().value("daily").toObject();
    const auto dates = daily.value("time").toArray();
    QVariantMap result;
    for (int i = 0; i < dates.size(); ++i) {
        const auto date = QDate::fromString(dates[i].toString(), Qt::ISODate);
        if (!date.isValid()) continue;
        QVariantMap row;
        for (const auto &key : {"temperature_2m_max", "temperature_2m_min", "precipitation_probability_max", "weather_code"}) {
            const auto values = daily.value(QLatin1String(key)).toArray();
            if (i < values.size() && values[i].isDouble() && std::isfinite(values[i].toDouble()))
                row.insert(QLatin1String(key), values[i].toDouble());
        }
        if (row.contains("temperature_2m_max") && row.contains("temperature_2m_min"))
            result.insert(date.toString(Qt::ISODate), row);
    }
    return result;
}

void ScheduleWeather::refresh() {
    if (m_reply) return;
    if (m_index < 0) {
        m_status = tr("Add a location in Weather, then refresh here.");
        emit changed();
        return;
    }
    const auto location = m_locations[m_index].toMap();
    QUrl url(QStringLiteral("https://api.open-meteo.com/v1/forecast"));
    QUrlQuery query;
    query.addQueryItem("latitude", QString::number(location.value("latitude").toDouble(), 'f', 5));
    query.addQueryItem("longitude", QString::number(location.value("longitude").toDouble(), 'f', 5));
    query.addQueryItem("timezone", location.value("timezone").toString());
    query.addQueryItem("forecast_days", "16");
    query.addQueryItem("temperature_unit", m_fahrenheit ? "fahrenheit" : "celsius");
    query.addQueryItem("daily", "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max");
    url.setQuery(query);
    QNetworkRequest request(url);
    request.setTransferTimeout(15000);
    request.setHeader(QNetworkRequest::UserAgentHeader, "SequoiaMerkuro/1.0");
    m_reply = m_network.get(request);
    m_status = m_forecasts.isEmpty() ? tr("Loading forecast…") : tr("Updating saved forecast…");
    emit changed();
    connect(m_reply, &QNetworkReply::finished, this, [this] {
        auto reply = m_reply.data();
        m_reply = nullptr;
        const auto bytes = reply->readAll();
        const auto parsed = parseForecast(bytes);
        if (reply->error() != QNetworkReply::NoError || parsed.isEmpty()) {
            if (!m_updated.isValid() || m_updated.secsTo(QDateTime::currentDateTimeUtc()) > 24 * 3600)
                m_forecasts.clear();
            m_status = m_forecasts.isEmpty() ? tr("Forecast unavailable. Try refreshing.")
                : tr("Offline · showing a saved forecast from the last 24 hours");
        } else {
            m_forecasts = parsed;
            m_updated = QDateTime::currentDateTimeUtc();
            m_status = tr("Updated %1 · up to 16 days ahead").arg(QLocale().toString(QTime::currentTime(), QLocale::ShortFormat));
            const auto path = cachePath();
            QDir().mkpath(QFileInfo(path).absolutePath());
            QSaveFile file(path);
            if (file.open(QIODevice::WriteOnly)) {
                const QJsonObject cache{{"updated", QDateTime::currentDateTimeUtc().toString(Qt::ISODate)},
                    {"response", QJsonDocument::fromJson(bytes).object()}};
                file.write(QJsonDocument(cache).toJson());
                file.commit();
            }
        }
        reply->deleteLater();
        emit changed();
    });
}
