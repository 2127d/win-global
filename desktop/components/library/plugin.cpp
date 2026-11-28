// SPDX-License-Identifier: GPL-2.0-or-later
#include "IslandRim.h"
#include "ActionIcon.h"
#include "RoundedPreview.h"
#include "DesktopState.h"
#include <QQmlEngine>
#include <QQmlExtensionPlugin>
class SequoiaComponentsPlugin : public QQmlExtensionPlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
public:
    void registerTypes(const char *uri) override {
        qmlRegisterSingletonType<ComponentDesktopState>(uri, 1, 0, "Desktop", [](QQmlEngine *, QJSEngine *) -> QObject * { return new ComponentDesktopState; });
        qmlRegisterType<ComponentRoundedPreview>(uri, 1, 0, "NativeRoundedPreview");
        qmlRegisterType<ComponentActionIcon>(uri, 1, 0, "NativeActionIcon");
        qmlRegisterType<SequoiaGlass::Rim>(uri, 1, 0, "NativeRim");
        qmlRegisterType<ComponentIslandRim>(uri, 1, 0, "NativeIslandRim");
    }
};
#include "plugin.moc"
