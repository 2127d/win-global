// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <QColor>
#include <QDir>
#include <QSettings>
#include <QStandardPaths>
#include <QVariant>
#include <QSet>

// Catalog-only, read-only snapshot. Applying KDE schemes belongs to the host KCM.
inline QVariantMap colorSettingsSnapshot()
{
    // Qt maps the INI [General] section to its root key namespace.
    QSettings settings(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/kdeglobals", QSettings::IniFormat);
    auto color = [&](const QString &key, const QString &fallback) {
        const auto value = settings.value(key);
        const auto parts = value.toStringList();
        if (parts.size() >= 3 && (parts.size() < 4 || parts[3].toInt() > 0)) return QColor(parts[0].toInt(), parts[1].toInt(), parts[2].toInt()).name();
        const QColor parsed(value.toString());
        return parsed.isValid() && parsed.alpha() > 0 ? parsed.name() : fallback;
    };
    QVariantList schemes;
    QSet<QString> seen;
    // A missing explicit ColorScheme is presented honestly: a palette may be custom.
    QString selected = settings.value("ColorScheme").toString();
    for (const auto &path : QStandardPaths::standardLocations(QStandardPaths::GenericDataLocation)) {
        QDir directory(path + "/color-schemes");
        for (const auto &file : directory.entryInfoList({"*.colors"}, QDir::Files, QDir::Name)) {
            const QString key = file.completeBaseName();
            if (seen.contains(key)) continue;
            seen.insert(key);
            QSettings scheme(file.absoluteFilePath(), QSettings::IniFormat);
            schemes.append(QVariantMap{{"name", scheme.value("Name", key)}, {"value", key}});
        }
    }
    if (!seen.contains(selected)) schemes.prepend(QVariantMap{{"name", selected.isEmpty() ? "Current palette (custom)" : selected}, {"value", selected}});
    const QString accent = color("AccentColor", "");
    const QString source = settings.value("accentColorFromWallpaper", false).toBool() ? "wallpaper" : accent.isEmpty() ? "scheme" : "custom";
    return {{"schemes", schemes}, {"scheme", selected}, {"source", source},
        {"custom", source == "custom" ? accent : color("LastUsedCustomAccentColor", "#0055ff")}};
}
