// SPDX-License-Identifier: GPL-3.0-or-later
#include "scheduleweather.h"
#include <QCoreApplication>
#include <QTemporaryDir>
#include <QFile>
#include <QDir>
#include <QDateTime>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkProxy>
#include <QEventLoop>
#include <QTimer>
#include <cassert>

static void write(const QString &path, const QByteArray &data) {
    QDir().mkpath(QFileInfo(path).absolutePath());
    QFile file(path); assert(file.open(QIODevice::WriteOnly)); file.write(data);
}
int main(int argc, char **argv) {
    QTemporaryDir temp;
    qputenv("XDG_CONFIG_HOME", (temp.path()+"/config").toUtf8());
    qputenv("XDG_CACHE_HOME", (temp.path()+"/cache").toUtf8());
    QCoreApplication app(argc, argv);
    // No test request can leave the machine.
    QNetworkProxy::setApplicationProxy(QNetworkProxy(QNetworkProxy::HttpProxy, "127.0.0.1", 9));
    const QByteArray data=R"({"daily":{"time":["2026-11-16","2026-11-17","bad-date","2026-11-19"],"temperature_2m_max":[51,null,99,41],"temperature_2m_min":[32,20,90,29],"weather_code":[0,3,0,null],"precipitation_probability_max":[10,null,0,null]}})";
    const auto parsed=ScheduleWeather::parseForecast(data);
    assert(parsed.size()==2);
    assert(parsed.value("2026-11-16").toMap().value("temperature_2m_max").toDouble()==51);
    assert(!parsed.value("2026-11-19").toMap().contains("weather_code"));
    assert(!parsed.value("2026-11-19").toMap().contains("precipitation_probability_max"));
    assert(ScheduleWeather::parseForecast("not json").isEmpty());
    assert(ScheduleWeather::parseForecast(R"({"error":true})").isEmpty());
    write(temp.path()+"/config/kweather/kweatherrc", R"([General]
temperatureUnits=Fahrenheit
[WeatherLocations][second]
index=1
locationName=Second city
latitude=3
longitude=4
timezone=UTC
[WeatherLocations][first]
index=0
locationName=First city
latitude=1
longitude=2
timezone=UTC
[WeatherLocations][invalid]
latitude=bad
longitude=4
locationName=Invalid
)");
    QJsonObject cache{{"updated",QDateTime::currentDateTimeUtc().toString(Qt::ISODate)},
        {"response",QJsonDocument::fromJson(data).object()}};
    write(temp.path()+"/cache/sequoia-merkuro-weather/1.00000_2.00000_f.json",QJsonDocument(cache).toJson());
    // Expired data must not masquerade as today's forecast after switching.
    cache["updated"]=QDateTime::currentDateTimeUtc().addDays(-2).toString(Qt::ISODate);
    write(temp.path()+"/cache/sequoia-merkuro-weather/3.00000_4.00000_f.json",QJsonDocument(cache).toJson());
    ScheduleWeather weather;
    assert(weather.locations().size()==2);
    assert(weather.locations()[0].toMap().value("name")=="First city");
    assert(weather.temperatureUnit()==QString::fromUtf8("°F"));
    assert(weather.forecasts().size()==2);
    weather.setCurrentIndex(1);
    assert(weather.forecasts().isEmpty());
    weather.setCurrentIndex(0);
    QEventLoop loop;
    QObject::connect(&weather,&ScheduleWeather::changed,&loop,[&]{if(!weather.loading()) loop.quit();});
    QTimer::singleShot(5000,&loop,&QEventLoop::quit);
    loop.exec();
    assert(!weather.loading());
    assert(weather.forecasts().size()==2);
    assert(weather.status().contains("saved forecast"));
    ScheduleWeather restored;
    assert(restored.currentIndex()==0);
    qInfo("PASS: weather parsing, null fields, saved location order, units, switching, cache expiry, offline fallback and preference persistence");
}
