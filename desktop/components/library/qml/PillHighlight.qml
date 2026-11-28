// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick

// Pill-shaped version of the shared glass menu highlight. This is also the
// selected background already used by sidebar navigation; keep one source.
MenuHighlight {
    objectName: "sequoiaPillHighlight"
    radius: height / 2
}
