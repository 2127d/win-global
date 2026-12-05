// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <config-gwenview.h>
#ifdef KIMAGEANNOTATOR_FOUND
#include <kColorPicker/KColorPicker.h>
#endif
#include <QColorDialog>
#include <QGridLayout>
#include <QMenu>
#include <QPointer>
#include <QTimer>
#include <QToolButton>
#include <KLocalizedString>

namespace Gwenview {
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
