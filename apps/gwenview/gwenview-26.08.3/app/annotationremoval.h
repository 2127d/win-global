// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <config-gwenview.h>
#ifdef KIMAGEANNOTATOR_FOUND
#include <src/annotations/core/AnnotationArea.h>
#include <src/widgets/CustomToolButtonAction.h>
#include <QActionGroup>
#include <QGraphicsView>
#include <QHBoxLayout>
#include <QLabel>
#include <QMouseEvent>
#include <QPainterPathStroker>
#include <QSpinBox>
#include <QToolButton>
#include <QTimer>
#include <KLocalizedString>

namespace Gwenview {
class AnnotationRemoval : public QObject
{
public:
    AnnotationRemoval(QWidget *canvas, QWidget *settings) : QObject(canvas), mCanvas(canvas), mItemSettings(settings)
    {
        QWidget *picker = nullptr;
        for (auto widget : canvas->window()->findChildren<QWidget *>())
            if (widget->inherits("kImageAnnotator::ToolPicker")) { picker = widget; break; }
        for (auto view : canvas->findChildren<QGraphicsView *>())
            if (view->inherits("kImageAnnotator::AnnotationView")) { mView = view; break; }
        mArea = mView ? qobject_cast<kImageAnnotator::AnnotationArea *>(mView->scene()) : nullptr;
        if (!picker || !mArea) return;
        for (auto action : picker->findChildren<QAction *>()) {
            if (action->shortcut() == QKeySequence(Qt::Key_S)) mPointer = action;
            connect(action, &QAction::triggered, this, [this] { if (!mSwitching) deactivate(); });
        }
        if (!mPointer) return;
        mButton = new QToolButton(picker);
        mButton->setObjectName(QStringLiteral("annotationRemovalTools"));
        mButton->setText(i18n("Removal Tools")); mButton->setAccessibleName(mButton->text());
        mButton->setToolTip(i18n("Removal Tools: Eraser"));
        mButton->setProperty("annotationToolbarIcon", QStringLiteral("eraser"));
        mButton->setCheckable(true); mButton->setFocusPolicy(Qt::TabFocus);
        mButton->setPopupMode(QToolButton::MenuButtonPopup);
        auto menu = new QMenu(mButton); menu->setObjectName(QStringLiteral("annotationRemovalMenu"));
        menu->setTitle(i18n("Removal Tools")); mButton->setMenu(menu);
        auto group = new QActionGroup(menu); group->setExclusive(true);
        auto add = [&](const QString &name, const QString &glyph, bool scissors) {
            auto action = new kImageAnnotator::CustomToolButtonAction(menu);
            action->setText(name); action->setToolTip(name);
            action->setIcon(QIcon(QStringLiteral(":/annotation-icons/%1.svg").arg(glyph)));
            action->updateDefaultWidget(); menu->addAction(action);
            action->setCheckable(true); group->addAction(action);
            action->setObjectName(scissors ? QStringLiteral("annotationScissors") : QStringLiteral("annotationEraser"));
            action->setProperty("annotationToolbarIcon", glyph);
            connect(action, &QAction::triggered, this, [this, scissors] { activate(scissors); });
            return action;
        };
        add(i18n("Eraser"), QStringLiteral("eraser"), false)->setChecked(true);
        add(i18n("Scissors"), QStringLiteral("scissors"), true);
        connect(mButton, &QToolButton::clicked, this, [this] { activate(mScissors); });
        picker->layout()->addWidget(mButton);

        mSettings = new QWidget(settings->parentWidget()); mSettings->setObjectName(QStringLiteral("annotationRemovalSettings"));
        auto row = new QHBoxLayout(mSettings); row->setContentsMargins(0, 0, 0, 0); row->setSpacing(8);
        mSizeLabel = new QLabel(i18n("Eraser size"), mSettings); row->addWidget(mSizeLabel);
        mSize = new QSpinBox(mSettings); mSize->setObjectName(QStringLiteral("annotationEraserSize"));
        mSize->setRange(4, 128); mSize->setValue(24); mSize->setSuffix(i18n(" px")); mSize->setAccessibleName(mSizeLabel->text());
        mSizeLabel->setBuddy(mSize); row->addWidget(mSize);
        mHint = new QLabel(mSettings); row->addWidget(mHint);
        if (auto layout = qobject_cast<QBoxLayout *>(settings->parentWidget()->layout())) layout->insertWidget(1, mSettings);
        mSettings->hide();
        connect(mSize, &QSpinBox::valueChanged, this, [this] { updateCursor(); });
        mView->viewport()->installEventFilter(this); mView->installEventFilter(this);
        // Pointer is the editor default; Eraser is only the removal group's default.
        mPointer->trigger();
    }
protected:
    bool eventFilter(QObject *object, QEvent *event) override
    {
        if (!mActive) return false;
        if (event->type() == QEvent::KeyPress) {
            auto key = static_cast<QKeyEvent *>(event);
            if (key->key() == Qt::Key_Escape) {
                finish(true); mPointer->trigger(); return true;
            }
            if (key->matches(QKeySequence::Undo) || key->matches(QKeySequence::Redo)) finish(false);
        }
        if (event->type() == QEvent::Hide) finish(true);
        if (object != mView->viewport()) return false;
        if (event->type() == QEvent::Wheel) {
            QTimer::singleShot(0, this, [this] { updateCursor(); }); return false;
        }
        if (event->type() == QEvent::MouseButtonPress || event->type() == QEvent::MouseButtonDblClick) {
            auto mouse = static_cast<QMouseEvent *>(event);
            if (mouse->button() != Qt::LeftButton) return false;
            mView->setFocus();
            const auto point = mView->mapToScene(mouse->position().toPoint());
            if (mScissors) mArea->removeAnnotationAt(point);
            else { mArea->beginErasing(); mDrawing = true; mLast = point; eraseTo(point); }
            return true;
        }
        if (event->type() == QEvent::MouseMove) {
            auto mouse = static_cast<QMouseEvent *>(event);
            if (mDrawing) eraseTo(mView->mapToScene(mouse->position().toPoint()));
            updateCursor(); return true;
        }
        if (event->type() == QEvent::MouseButtonRelease) {
            auto mouse = static_cast<QMouseEvent *>(event);
            if (mouse->button() == Qt::LeftButton) { finish(false); return true; }
        }
        return false;
    }
private:
    void activate(bool scissors)
    {
        finish(false);
        mSwitching = true; mPointer->trigger(); mPointer->setChecked(false); mSwitching = false;
        mScissors = scissors; mActive = true;
        mButton->setChecked(true);
        mButton->setProperty("annotationToolbarIcon", scissors ? QStringLiteral("scissors") : QStringLiteral("eraser"));
        mButton->setToolTip(scissors ? i18n("Removal Tools: Scissors") : i18n("Removal Tools: Eraser"));
        mCanvas->setProperty("annotationRemovalActive", true);
        mItemSettings->hide(); mSettings->show();
        mSize->setVisible(!scissors); mSizeLabel->setVisible(!scissors);
        mHint->setText(scissors ? i18n("Click an annotation to remove it") : i18n("Drag to erase parts of annotations"));
        updateCursor();
    }
    void deactivate()
    {
        finish(false); mActive = false;
        if (!mButton) return;
        mButton->setChecked(false); mSettings->hide(); mItemSettings->show();
        mCanvas->setProperty("annotationRemovalActive", false);
        mView->viewport()->unsetCursor();
    }
    void finish(bool cancel)
    {
        if (!mDrawing) return;
        mDrawing = false; mArea->endErasing(cancel);
    }
    void eraseTo(const QPointF &point)
    {
        const qreal radius = mSize->value() / 2.0;
        QPainterPath path; path.moveTo(mLast); path.lineTo(point);
        QPainterPathStroker stroke; stroke.setWidth(radius * 2); stroke.setCapStyle(Qt::RoundCap); stroke.setJoinStyle(Qt::RoundJoin);
        auto brush = stroke.createStroke(path);
        brush.addEllipse(point, radius, radius);
        mArea->eraseAnnotations(brush); mLast = point;
    }
    void updateCursor()
    {
        if (!mActive) return;
        if (mScissors) { mView->viewport()->setCursor(Qt::CrossCursor); return; }
        const int diameter = qBound(4, qRound(mSize->value() * mView->transform().m11()), 128);
        const int side = diameter + 6; const qreal dpr = mView->devicePixelRatioF();
        if (diameter == mCursorDiameter && dpr == mCursorScale) {
            mView->viewport()->setCursor(mEraserCursor); return;
        }
        mCursorDiameter = diameter; mCursorScale = dpr;
        QPixmap pix(QSize(side, side) * dpr); pix.setDevicePixelRatio(dpr); pix.fill(Qt::transparent);
        QPainter painter(&pix); painter.setRenderHint(QPainter::Antialiasing);
        painter.setBrush(Qt::NoBrush); painter.setPen(QPen(Qt::black, 3));
        painter.drawEllipse(QRectF(3, 3, diameter, diameter));
        painter.setPen(QPen(Qt::white, 1)); painter.drawEllipse(QRectF(3, 3, diameter, diameter));
        painter.end(); mEraserCursor = QCursor(pix, side/2, side/2); mView->viewport()->setCursor(mEraserCursor);
    }
    QWidget *mCanvas, *mItemSettings, *mSettings = nullptr;
    QGraphicsView *mView = nullptr;
    kImageAnnotator::AnnotationArea *mArea = nullptr;
    QToolButton *mButton = nullptr;
    QAction *mPointer = nullptr;
    QLabel *mSizeLabel = nullptr, *mHint = nullptr;
    QSpinBox *mSize = nullptr;
    bool mActive = false, mScissors = false, mDrawing = false, mSwitching = false;
    QPointF mLast;
    QCursor mEraserCursor;
    int mCursorDiameter = 0;
    qreal mCursorScale = 0;
};
}
#endif
