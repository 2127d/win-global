// SPDX-License-Identifier: MIT
#pragma once
#include <QMenu>
#include <QPainter>
#include <QStyleOptionMenuItem>

// Exercise the host's actual style without relying on private menu markers.
inline bool hasMenuAccent(QMenu *menu)
{
    QStyleOptionMenuItem row;
    row.initFrom(menu);
    row.rect = QRect(0, 8, menu->width(), 28);
    row.menuItemType = QStyleOptionMenuItem::Normal;
    row.state = QStyle::State_Enabled | QStyle::State_Selected;
    row.palette.setColor(QPalette::Highlight, QColor("#105cc0"));
    QImage image(menu->width(), 36, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    QPainter painter(&image);
    menu->style()->drawControl(QStyle::CE_MenuItem, &row, &painter, menu);
    painter.end();
    return image.pixelColor(menu->width() / 2, 21) == QColor("#105cc0")
        && image.pixelColor(9, 9).alpha() < 10 && image.pixelColor(12, 11).alpha() > 230;
}
