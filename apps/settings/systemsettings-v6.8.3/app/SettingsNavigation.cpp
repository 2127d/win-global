// SPDX-License-Identifier: GPL-2.0-or-later
#include "SettingsNavigation.h"
#include "SidebarMode.h"
#include "MenuItem.h"
#include <KCModuleData>
#include <KLocalizedString>
#include <KPluginMetaData>
#include <KSharedConfig>
#include <KConfigGroup>
#include <KUser>
#include <QRegularExpression>
#include <algorithm>

SettingsNavigation::SettingsNavigation(MenuItem *root, SidebarMode *sidebar)
    : QObject(sidebar), m_sidebar(sidebar)
{
    setObjectName(QStringLiteral("settingsNavigation"));
    auto group = [this](const char *id, const QString &name, const QString &description, const char *icon) {
        m_groups.append(QVariantMap{{QStringLiteral("id"), QString::fromLatin1(id)},
                                  {QStringLiteral("name"), name}, {QStringLiteral("description"), description},
                                  {QStringLiteral("icon"), QString::fromLatin1(icon)}});
    };
    group("appearance", i18n("Appearance"), i18n("Wallpaper, colors, themes, and fonts"), "preferences-desktop-theme-global");
    group("desktop", i18n("Workspace"), i18n("Windows, shortcuts, notifications, and applications"), "preferences-desktop");
    group("devices", i18n("Devices"), i18n("Displays, sound, input devices, and Bluetooth"), "preferences-devices");
    group("network", i18n("Internet & Network"), i18n("Connections, online accounts, and sharing"), "preferences-system-network");
    group("power", i18n("Power & Battery"), i18n("Energy use, sleep, and power saving"), "preferences-system-power-management");
    group("system", i18n("System"), i18n("Accounts, language, and system information"), "preferences-system");
    group("accessibility", i18n("Accessibility"), i18n("Tools for vision, hearing, and interaction"), "preferences-desktop-accessibility");
    group("privacy", i18n("Privacy & Security"), i18n("Screen locking, permissions, and privacy"), "security-high");
    collect(root);
    const auto home = KSharedConfig::openConfig()->group(QStringLiteral("Home"));
    m_pins = home.readEntry("Pinned", QStringList{QStringLiteral("kcm_screenlocker"), QStringLiteral("kcm_kscreen"),
        QStringLiteral("kcm_pulseaudio"), QStringLiteral("kcm_powerdevilprofilesconfig")});
    m_pins.removeDuplicates();
    m_rememberRecent = home.readEntry("RememberRecent", true);
    if (m_rememberRecent) m_recent = home.readEntry("Recent", QStringList{});
    m_recent.removeDuplicates();
    m_recent = m_recent.mid(0, 4);
    std::sort(m_catalog.begin(), m_catalog.end(), [](const QVariant &a, const QVariant &b) {
        return QString::localeAwareCompare(a.toMap().value(QStringLiteral("name")).toString(),
                                          b.toMap().value(QStringLiteral("name")).toString()) < 0;
    });
    for (auto &entry : m_groups) {
        auto map = entry.toMap();
        int count = 0;
        for (const auto &module : m_catalog) {
            count += module.toMap().value(QStringLiteral("group")) == map.value(QStringLiteral("id"));
        }
        static const QHash<QString, QString> symbols{{QStringLiteral("appearance"), QStringLiteral("palette")}, {QStringLiteral("desktop"), QStringLiteral("workspace")}, {QStringLiteral("devices"), QStringLiteral("keyboard")}, {QStringLiteral("power"), QStringLiteral("battery")}, {QStringLiteral("system"), QStringLiteral("settings-solid")}, {QStringLiteral("privacy"), QStringLiteral("shield")}};
        const QString id = map.value(QStringLiteral("id")).toString();
        map.insert(QStringLiteral("glyph"), symbols.value(id, id));
        map.insert(QStringLiteral("count"), count);
        entry = map;
    }
}

QString SettingsNavigation::groupFor(MenuItem *item) const
{
    const QString id = item->metaData().pluginId();
    if (QStringList{QStringLiteral("kcm_screenlocker"), QStringLiteral("kcm_kwallet5"), QStringLiteral("kcm_app-permissions"),
        QStringLiteral("kcm_recentFiles"), QStringLiteral("kcm_feedback"), QStringLiteral("kcm_firewall"),
        QStringLiteral("kcm_kwinxwayland")}.contains(id)) return QStringLiteral("privacy");
    // Only a few cross-category destinations need explicit placement. Everything
    // else follows KDE's metadata, including modules added by distributions.
    if (id == QLatin1String("kcm_pulseaudio") || id == QLatin1String("kcm_nighttime")) return QStringLiteral("devices");
    if (id == QLatin1String("kcm_keys") || id == QLatin1String("kcm_kwinscreenedges")
        || id == QLatin1String("kcm_kwintouchscreen") || id == QLatin1String("kcm_autostart")
        || id == QLatin1String("kcm_smserver")) return QStringLiteral("desktop");
    if (id == QLatin1String("kcm_krdpserver") || id == QLatin1String("kcm_webshortcuts")) return QStringLiteral("network");
    if (id == QLatin1String("kcm_access")) return QStringLiteral("accessibility");
    if (id.contains(QLatin1String("power")) || id == QLatin1String("kcm_energyinfo")) return QStringLiteral("power");
    if (id == QLatin1String("kcm_bluetooth") || id == QLatin1String("kcm_printer_manager")) return QStringLiteral("devices");
    if (id == QLatin1String("kcm_wallpaper") || id == QLatin1String("kcm_splashscreen")) return QStringLiteral("appearance");
    QStringList categories;
    for (auto current = item; current; current = current->parent()) categories << current->category();
    categories << item->metaData().value(QStringLiteral("X-KDE-System-Settings-Parent-Category"))
               << item->metaData().value(QStringLiteral("X-KDE-System-Settings-Parent-Category-V2"));
    const QString path = categories.join(QLatin1Char('/'));
    if (path.contains(QLatin1String("privacy")) || path.contains(QLatin1String("security"))) return QStringLiteral("privacy");
    if (path.contains(QLatin1String("appearance"))) return QStringLiteral("appearance");
    if (path.contains(QLatin1String("display")) || path.contains(QLatin1String("multimedia"))) return QStringLiteral("devices");
    if (path.contains(QLatin1String("network"))) return QStringLiteral("network");
    if (path.contains(QLatin1String("input")) || path.contains(QLatin1String("keyboard"))
        || path.contains(QLatin1String("hardware"))) return QStringLiteral("devices");
    if (path.contains(QLatin1String("workspace")) || path.contains(QLatin1String("applications"))) return QStringLiteral("desktop");
    return QStringLiteral("system");
}

void SettingsNavigation::collect(MenuItem *item)
{
    // Category owners also exist as real leaf modules; collect the leaves so
    // their child pages remain individually reachable and are not duplicated.
    const auto metadata = item->metaData();
    if (!item->menu() && metadata.isValid() && !metadata.isHidden() && !m_items.contains(metadata.pluginId())) {
        const QString group = groupFor(item);
        QString groupName;
        for (const auto &entry : m_groups) {
            if (entry.toMap().value(QStringLiteral("id")).toString() == group)
                groupName = entry.toMap().value(QStringLiteral("name")).toString();
        }
        m_items.insert(metadata.pluginId(), item);
        if (item->moduleData()) {
            connect(item->moduleData(), &KCModuleData::relevantChanged, this, &SettingsNavigation::refresh);
        }
        m_catalog.append(QVariantMap{{QStringLiteral("id"), metadata.pluginId()},
                                    {QStringLiteral("name"), item->name()},
                                    {QStringLiteral("description"), item->comment()},
                                    {QStringLiteral("icon"), item->iconName()},
                                    {QStringLiteral("group"), group},
                                    {QStringLiteral("groupName"), groupName},
                                    {QStringLiteral("keywords"), item->keywords().join(QLatin1Char(' '))}});
    }
    for (auto child : item->children()) collect(child);
}

QVariantList SettingsNavigation::entries() const
{
    QVariantList result;
    const auto terms = m_query.simplified().split(QLatin1Char(' '), Qt::SkipEmptyParts);
    for (const auto &entry : m_catalog) {
        auto map = entry.toMap();
        auto item = m_items.value(map.value(QStringLiteral("id")).toString());
        map.insert(QStringLiteral("changedFromDefault"), item->showDefaultIndicator());
        if (terms.isEmpty() && m_group != QLatin1String("all") && !m_showIrrelevant && item->moduleData() && !item->moduleData()->isRelevant()) continue;
        if (terms.isEmpty() && m_group != QLatin1String("all") && map.value(QStringLiteral("group")).toString() != m_group) continue;
        const QString haystack = map.value(QStringLiteral("name")).toString() + QLatin1Char(' ')
            + map.value(QStringLiteral("description")).toString() + QLatin1Char(' ')
            + map.value(QStringLiteral("keywords")).toString() + QLatin1Char(' ')
            + map.value(QStringLiteral("id")).toString();
        if (std::all_of(terms.begin(), terms.end(), [&haystack](const QString &term) { return haystack.contains(term, Qt::CaseInsensitive); }))
            result.append(map);
    }
    return result;
}

QString SettingsNavigation::title() const
{
    if (!m_query.isEmpty()) return i18n("Search Results");
    if (m_group == QLatin1String("all")) return i18n("All Settings");
    for (const auto &entry : m_groups) {
        const auto map = entry.toMap();
        if (map.value(QStringLiteral("id")).toString() == m_group) return map.value(QStringLiteral("name")).toString();
    }
    return i18n("Make yourself at home");
}

QString SettingsNavigation::description() const
{
    if (!m_query.isEmpty()) return i18np("%1 matching settings page", "%1 matching settings pages", entries().size());
    if (m_group == QLatin1String("all")) return i18n("Every available settings page, in one place.");
    for (const auto &entry : m_groups) {
        const auto map = entry.toMap();
        if (map.value(QStringLiteral("id")).toString() == m_group) return map.value(QStringLiteral("description")).toString();
    }
    return i18n("Choose an area to personalize your computer.");
}

bool SettingsNavigation::browse(const QString &group)
{
    if (group == QLatin1String("display")) return browse(QStringLiteral("devices"));
    bool valid = group == QLatin1String("home") || group == QLatin1String("all");
    for (const auto &entry : m_groups) valid |= entry.toMap().value(QStringLiteral("id")).toString() == group;
    if (!valid || !m_sidebar->showOverview()) return false;
    m_group = group;
    m_query.clear();
    m_moduleOpen = false;
    Q_EMIT entriesChanged();
    Q_EMIT changed();
    return true;
}

bool SettingsNavigation::search(const QString &query)
{
    if (query == m_query && !m_moduleOpen) return true;
    if (!m_sidebar->showOverview()) return false;
    m_query = query;
    m_moduleOpen = false;
    Q_EMIT entriesChanged();
    Q_EMIT changed();
    return true;
}

bool SettingsNavigation::back()
{
    if (m_moduleOpen) {
        if (!m_sidebar->showOverview()) return false;
        m_moduleOpen = false;
        Q_EMIT changed();
        return true;
    }
    return browse(QStringLiteral("home"));
}

void SettingsNavigation::open(const QString &id)
{
    if (m_items.contains(id)) m_sidebar->openNavigationItem(m_items.value(id));
}

void SettingsNavigation::moduleLoaded(const QString &id)
{
    if (m_rememberRecent && m_items.contains(id)) {
        m_recent.removeAll(id);
        m_recent.prepend(id);
        m_recent = m_recent.mid(0, 4);
        saveHome();
    }
    m_currentModule = id;
    m_moduleOpen = true;
    if (home() && m_items.contains(id)) {
        m_group = groupFor(m_items.value(id));
        Q_EMIT entriesChanged();
    }
    Q_EMIT changed();
}

QString SettingsNavigation::userName() const
{
    const KUser user;
    const QString name = user.property(KUser::FullName).toString().trimmed();
    return name.isEmpty() ? user.loginName() : name;
}

QVariantList SettingsNavigation::homeEntries(const QStringList &ids) const
{
    QVariantList result;
    for (const auto &id : ids) {
        for (const auto &entry : m_catalog) {
            if (entry.toMap().value(QStringLiteral("id")).toString() == id) { result.append(entry); break; }
        }
    }
    return result;
}

QVariantList SettingsNavigation::pinnedEntries() const { return homeEntries(m_pins); }
QVariantList SettingsNavigation::recentEntries() const { return homeEntries(m_recent); }

void SettingsNavigation::saveHome()
{
    auto config = KSharedConfig::openConfig();
    auto home = config->group(QStringLiteral("Home"));
    home.writeEntry("Pinned", m_pins);
    home.writeEntry("RememberRecent", m_rememberRecent);
    home.writeEntry("Recent", m_rememberRecent ? m_recent : QStringList{});
    config->sync();
    Q_EMIT homeChanged();
}

void SettingsNavigation::setPinned(const QString &id, bool pinned)
{
    if (!m_items.contains(id) || m_pins.contains(id) == pinned) return;
    if (pinned) m_pins.append(id); else m_pins.removeAll(id);
    saveHome();
}

void SettingsNavigation::clearRecent() { m_recent.clear(); saveHome(); }
void SettingsNavigation::setRememberRecent(bool remember)
{
    if (m_rememberRecent == remember) return;
    m_rememberRecent = remember;
    if (!remember) m_recent.clear();
    saveHome();
}
