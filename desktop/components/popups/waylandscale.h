// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <QWindow>
#include <qpa/qplatformwindow.h>

namespace SequoiaPopup
{
// Wayland anchors are local to the parent surface. Qt's window DPR includes
// the compositor buffer scale, which must not be applied a second time.
inline qreal surfaceScale(const QWindow *window)
{
    const auto *platform = window->handle();
    const qreal bufferScale = platform ? platform->devicePixelRatio() : 1.0;
    return bufferScale > 0 ? window->devicePixelRatio() / bufferScale : 1.0;
}

inline QRect surfaceRect(const QRect &rect, const QWindow *parent)
{
    const qreal scale = surfaceScale(parent);
    return QRect(rect.topLeft() * scale, rect.size() * scale);
}
}
