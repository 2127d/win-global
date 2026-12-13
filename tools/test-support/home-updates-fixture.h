// SPDX-License-Identifier: MIT
#include <QDBusMetaType>
struct HomeTestPixmap { int width = 0, height = 0; QByteArray bytes; };
Q_DECLARE_METATYPE(HomeTestPixmap)
QDBusArgument &operator<<(QDBusArgument &a, const HomeTestPixmap &v) { a.beginStructure(); a << v.width << v.height << v.bytes; a.endStructure(); return a; }
const QDBusArgument &operator>>(const QDBusArgument &a, HomeTestPixmap &v) { a.beginStructure(); a >> v.width >> v.height >> v.bytes; a.endStructure(); return a; }
struct HomeTestTooltip { QString icon; QList<HomeTestPixmap> pixmaps; QString title, detail; };
Q_DECLARE_METATYPE(HomeTestTooltip)
QDBusArgument &operator<<(QDBusArgument &a, const HomeTestTooltip &v) { a.beginStructure(); a << v.icon << v.pixmaps << v.title << v.detail; a.endStructure(); return a; }
const QDBusArgument &operator>>(const QDBusArgument &a, HomeTestTooltip &v) { a.beginStructure(); a >> v.icon >> v.pixmaps >> v.title >> v.detail; a.endStructure(); return a; }
class HomeUpdateFixture : public QDBusVirtualObject {
public:
    QString icon = QStringLiteral("update-high");
    bool present = true;
    QString introspect(const QString &) const override { return {}; }
    bool handleMessage(const QDBusMessage &message, const QDBusConnection &bus) override {
        if (message.member() == "Get") {
            const QStringList values = present ? QStringList{bus.baseService() + "/HomeTestNotifier"} : QStringList{};
            bus.send(message.createReply(QVariant::fromValue(QDBusVariant(values)))); return true;
        }
        if (message.member() == "GetAll") {
            HomeTestTooltip tooltip{QString(), {}, QStringLiteral("Updates"), QStringLiteral("<b>Security updates available</b>")};
            QVariantMap values{{"Id", "Discover Notifier_org.kde.DiscoverNotifier"}, {"IconName", icon},
                {"ToolTip", QVariant::fromValue(tooltip)}};
            bus.send(message.createReply(QVariant::fromValue(values))); return true;
        }
        return false;
    }
};
