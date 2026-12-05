// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <QApplication>
#include <QGraphicsView>
#include <QGridLayout>
#include <QKeyEvent>
#include <QMenu>
#include <QMouseEvent>
#include <QPointer>
#include <QTimer>
#include <QToolButton>
#include <QtMath>
#include <KLocalizedString>

namespace Gwenview {
// Sample the rendered annotation view without activating its drawing tool or
// losing the current selection. Apply through the native palette's color signal.
class AnnotationColorPicker : public QObject
{
public:
    explicit AnnotationColorPicker(QWidget *canvas) : QObject(canvas), mDialog(canvas->window())
    {
        for (auto view : canvas->findChildren<QGraphicsView *>())
            if (view->inherits("kImageAnnotator::AnnotationView")) { mView = view; break; }
        if (!mView) return;
        for (auto button : mDialog->findChildren<QToolButton *>()) {
            auto menu = button->menu();
            if (!button->inherits("kColorPicker::KColorPicker") || !menu) continue;
            auto grid = qobject_cast<QGridLayout *>(menu->layout());
            if (!grid) continue;
            auto pick = new QToolButton(menu);
            pick->setObjectName(QStringLiteral("annotationPickColor"));
            pick->setText(i18n("Pick Color…")); pick->setAccessibleName(i18n("Pick color from image"));
            pick->setToolTip(i18n("Click the image to sample a color. Escape cancels."));
            pick->setProperty("annotationToolbarIcon", QStringLiteral("pipette"));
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
            connect(pick, &QToolButton::clicked, this, [this, menu] {
                menu->close();
                QPointer<QMenu> palette(menu);
                QTimer::singleShot(0, this, [this, palette] {
                    if (!palette || !mDialog->isVisible()) return;
                    stop(); mPalette = palette; mSampling = true;
                    mDialog->setProperty("annotationPickingColor", true);
                    mPreviousFocus = QApplication::focusWidget(); mView->setFocus();
                    QApplication::setOverrideCursor(Qt::CrossCursor);
                });
            });
        }
        qApp->installEventFilter(this);
    }
    ~AnnotationColorPicker() override { stop(); }
protected:
    bool eventFilter(QObject *object, QEvent *event) override
    {
        if (!mSampling) return false;
        if ((object == mDialog && (event->type() == QEvent::Hide || event->type() == QEvent::WindowDeactivate))
            || (event->type() == QEvent::KeyPress && static_cast<QKeyEvent *>(event)->key() == Qt::Key_Escape)) {
            stop(); return event->type() == QEvent::KeyPress;
        }
        if (event->type() == QEvent::KeyPress || event->type() == QEvent::ShortcutOverride) {
            // Keep tool shortcuts and undo from changing the canvas mid-pick.
            event->accept(); return true;
        }
        if (event->type() == QEvent::MouseMove || event->type() == QEvent::Wheel) return true;
        if (event->type() == QEvent::MouseButtonPress || event->type() == QEvent::MouseButtonDblClick) {
            auto mouse = static_cast<QMouseEvent *>(event);
            if (mouse->button() != Qt::LeftButton || object != mView->viewport()) { stop(); return true; }
            const auto point = mouse->position();
            const auto pixels = mView->viewport()->grab().toImage();
            const QPoint sample(qFloor(point.x()*pixels.devicePixelRatio()), qFloor(point.y()*pixels.devicePixelRatio()));
            mSample = pixels.rect().contains(sample) ? pixels.pixelColor(sample) : QColor();
            return true;
        }
        if (event->type() == QEvent::MouseButtonRelease) {
            const auto color = mSample;
            const auto palette = mPalette;
            stop();
            if (palette && color.isValid())
                QMetaObject::invokeMethod(palette, "colorSelected", Qt::DirectConnection, Q_ARG(QColor, color));
            return true;
        }
        return false;
    }
private:
    void stop()
    {
        if (!mSampling) return;
        mSampling = false; mSample = QColor();
        QApplication::restoreOverrideCursor();
        if (mDialog) mDialog->setProperty("annotationPickingColor", false);
        if (mPreviousFocus) mPreviousFocus->setFocus();
        mPreviousFocus.clear(); mPalette.clear();
    }
    QPointer<QWidget> mDialog, mPreviousFocus;
    QPointer<QGraphicsView> mView;
    QPointer<QMenu> mPalette;
    QColor mSample;
    bool mSampling = false;
};
}
