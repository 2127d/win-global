// SPDX-License-Identifier: MIT
import QtQuick
import org.kde.plasma.extras as PlasmaExtras

PlasmaExtras.Menu {
    id: menu
    property QtObject sequoiaLifetime: DetailPopupLifetime {
        // QMenuProxy has no backing QMenu until its first open.
        popup: menu.status === PlasmaExtras.Menu.Closed ? null : menu
        owner: menu.visualParent
    }
}
