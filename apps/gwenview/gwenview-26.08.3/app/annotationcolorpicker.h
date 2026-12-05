// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <config-gwenview.h>
#ifdef KIMAGEANNOTATOR_FOUND
#include <kColorPicker/KColorPicker.h>
#endif
#include <QColorDialog>
#include <QGridLayout>
#include <QMenu>
#include <QPainter>
#include <QPainterPath>
#include <QPointer>
#include <QTimer>
#include <QToolButton>
#include <KLocalizedString>
#if __has_include(<private/qcolorwell_p.h>)
#include <private/qcolorwell_p.h>
#endif

namespace Gwenview {
#if __has_include(<private/qcolorwell_p.h>)
// Change only painting: Qt retains its grid geometry, keyboard focus, drag and
// drop, accessibility and custom-color storage. Older Qt keeps native swatches.
class AnnotationColorSwatches : public QObject
{
public:
    explicit AnnotationColorSwatches(QColorDialog *chooser) : QObject(chooser)
    {
        for (auto widget : chooser->findChildren<QWidget *>())
            if (widget->inherits("QColorWell")) widget->installEventFilter(this);
    }
protected:
    bool eventFilter(QObject *object, QEvent *event) override
    {
        if (event->type() != QEvent::Paint) return false;
        auto well = static_cast<QColorWell *>(object);
        QPainter painter(well);
        painter.setRenderHint(QPainter::Antialiasing);
        for (int row = 0; row < well->numRows(); ++row) {
            for (int column = 0; column < well->numCols(); ++column) {
                const QRect cell = well->cellGeometry(row, column);
                const qreal diameter = qMin(cell.width(), cell.height()) - 8;
                const QRectF circle(cell.x()+(cell.width()-diameter)/2., cell.y()+(cell.height()-diameter)/2., diameter, diameter);
                const QColor color = QColor::fromRgba(well->rgbValues()[well->index(row, column)]);
                painter.save();
                QPainterPath clip; clip.addEllipse(circle);
                painter.setClipPath(clip);
                if (color.alpha() < 255) {
                    painter.fillRect(circle, QColor(245,245,245));
                    for (int y=0; y<diameter; y+=4)
                        for (int x=0; x<diameter; x+=4)
                            if ((x/4+y/4)%2) painter.fillRect(QRectF(circle.x()+x,circle.y()+y,4,4), QColor(190,190,190));
                }
                painter.fillPath(clip, color);
                painter.restore();
                QColor edge = well->palette().color(QPalette::WindowText); edge.setAlpha(65);
                painter.setPen(QPen(edge, .75)); painter.setBrush(Qt::NoBrush); painter.drawEllipse(circle);
                const bool selected = row == well->selectedRow() && column == well->selectedColumn();
                const bool focused = well->hasFocus() && row == well->currentRow() && column == well->currentColumn();
                if (selected || focused) {
                    QPen ring(well->palette().color(QPalette::Highlight), 1.5);
                    if (focused && !selected) ring.setStyle(Qt::DotLine);
                    painter.setPen(ring); painter.drawEllipse(circle.adjusted(-2,-2,2,2));
                }
            }
        }
        return true;
    }
};
#endif

// Commit the chosen color through the native palette only when accepted, so
// cancellation preserves both the current color and the selected annotation.
class AnnotationColorPicker : public QObject
{
public:
    explicit AnnotationColorPicker(QWidget *canvas) : QObject(canvas), mDialog(canvas->window())
    {
#ifdef KIMAGEANNOTATOR_FOUND
        for (auto button : mDialog->findChildren<QToolButton *>()) {
            auto picker = qobject_cast<kColorPicker::KColorPicker *>(button);
            auto menu = button->menu();
            if (!picker || !menu) continue;
            auto grid = qobject_cast<QGridLayout *>(menu->layout());
            if (!grid) continue;
            auto pick = new QToolButton(menu);
            pick->setObjectName(QStringLiteral("annotationPickColor"));
            pick->setText(i18n("Pick Color…")); pick->setAccessibleName(i18n("Choose a custom color"));
            pick->setToolTip(i18n("Choose any color or enter a hex value"));
            pick->setProperty("annotationToolbarIcon", QStringLiteral("palette"));
            pick->setToolButtonStyle(Qt::ToolButtonTextBesideIcon);
            pick->setSizePolicy(QSizePolicy::Expanding, QSizePolicy::Fixed); pick->setMinimumHeight(32);
            pick->setAutoRaise(true); pick->setFocusPolicy(Qt::StrongFocus);
            auto place = [grid, pick] {
                grid->removeWidget(pick);
                int lastRow = 0;
                for (int i=0; i<grid->count(); ++i) {
                    int row, column, rows, columns; grid->getItemPosition(i, &row, &column, &rows, &columns);
                    lastRow = qMax(lastRow, row+rows);
                }
                grid->addWidget(pick, lastRow, 0, 1, 4);
            };
            place();
            connect(menu, &QMenu::aboutToShow, this, place);
            connect(pick, &QToolButton::clicked, this, [this, menu, picker] {
                menu->close();
                QPointer<QMenu> palette(menu);
                const QColor current = picker->color();
                QTimer::singleShot(0, this, [this, palette, current] {
                    if (!palette || !mDialog || !mDialog->isVisible()) return;
                    auto chooser = new QColorDialog(mDialog);
                    chooser->setObjectName(QStringLiteral("annotationColorChooser"));
                    chooser->setWindowTitle(i18n("Choose Color"));
                    chooser->setOptions(QColorDialog::DontUseNativeDialog | QColorDialog::ShowAlphaChannel);
                    chooser->setCurrentColor(current);
#if __has_include(<private/qcolorwell_p.h>)
                    new AnnotationColorSwatches(chooser);
#endif
                    chooser->setAttribute(Qt::WA_DeleteOnClose);
                    chooser->setWindowModality(Qt::WindowModal);
                    connect(chooser, &QColorDialog::colorSelected, this, [palette](const QColor &color) {
                        if (palette && color.isValid())
                            QMetaObject::invokeMethod(palette, "colorSelected", Qt::DirectConnection, Q_ARG(QColor, color));
                    });
                    chooser->open();
                });
            });
        }
#endif
    }
private:
    QPointer<QWidget> mDialog;
};
}
