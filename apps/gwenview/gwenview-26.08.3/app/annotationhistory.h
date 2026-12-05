// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <config-gwenview.h>
#include <QAction>
#include <QApplication>
#include <QGraphicsObject>
#include <QGraphicsScene>
#include <QGraphicsSceneMouseEvent>
#include <QGraphicsView>
#include <QHBoxLayout>
#include <QToolButton>
#include <KLocalizedString>
#ifdef KIMAGEANNOTATOR_FOUND
#include <kImageAnnotator/KImageAnnotator.h>
#endif

namespace Gwenview {
inline QWidget *annotationHistoryControls(QWidget *canvas, QWidget *parent)
{
#ifdef KIMAGEANNOTATOR_FOUND
    auto annotator = qobject_cast<kImageAnnotator::KImageAnnotator *>(canvas);
    if (!annotator) return nullptr;
    QGraphicsView *view = nullptr;
    for (auto candidate : canvas->findChildren<QGraphicsView *>())
        if (candidate->inherits("kImageAnnotator::AnnotationView")) { view = candidate; break; }
    if (!view || !view->scene()) return nullptr;
    auto scene = view->scene();
    auto controls = new QWidget(parent);
    controls->setObjectName(QStringLiteral("annotationHistoryControls"));
    auto row = new QHBoxLayout(controls); row->setContentsMargins(0, 0, 0, 0); row->setSpacing(6);
    auto makeButton = [controls, row](const QString &name, const QString &text, const QString &glyph) {
        auto button = new QToolButton(controls); button->setObjectName(name);
        button->setText(text); button->setAccessibleName(text); button->setToolTip(text);
        button->setToolButtonStyle(Qt::ToolButtonTextBesideIcon); button->setIconSize(QSize(20, 20));
        button->setProperty("annotationToolbarIcon", glyph);
        button->setMinimumHeight(34); row->addWidget(button); return button;
    };
    auto undo = makeButton(QStringLiteral("annotationUndo"), i18n("Undo"), QStringLiteral("undo-2"));
    auto redo = makeButton(QStringLiteral("annotationRedo"), i18n("Redo"), QStringLiteral("redo-2"));
    auto clear = makeButton(QStringLiteral("annotationClear"), i18n("Clear"), QStringLiteral("eraser"));
    clear->setToolTip(i18n("Clear all annotations"));
    for (auto pair : {qMakePair(undo, annotator->undoAction()), qMakePair(redo, annotator->redoAction())}) {
        auto button = pair.first; auto action = pair.second;
        button->setEnabled(action->isEnabled());
        QObject::connect(action, &QAction::changed, button, [button, action] { button->setEnabled(action->isEnabled()); });
        QObject::connect(button, &QToolButton::clicked, action, &QAction::trigger);
    }
    auto hasAnnotations = [scene] {
        for (auto item : scene->items())
            if (auto object = item->toGraphicsObject(); object && object->inherits("kImageAnnotator::AbstractAnnotationItem")) return true;
        return false;
    };
    clear->setEnabled(hasAnnotations());
    QObject::connect(scene, &QGraphicsScene::changed, clear, [clear, hasAnnotations] { clear->setEnabled(hasAnnotations()); });
    QObject::connect(clear, &QToolButton::clicked, controls, [canvas, scene, view, hasAnnotations] {
        if (!hasAnnotations()) return;
        QAction *select = nullptr, *previous = nullptr;
        for (auto action : canvas->window()->findChildren<QAction *>()) {
            if (!action->parent() || !action->parent()->inherits("kImageAnnotator::ToolPicker")) continue;
            if (action->shortcut() == QKeySequence(Qt::Key_S)) select = action;
            if (action->isChecked()) previous = action;
        }
        if (!select || scene->metaObject()->indexOfSlot("deleteSelectedItems()") < 0) return;
        select->trigger();
        // kImageAnnotator 0.7 has no public clear/select-all API. Its selection
        // rectangle includes every annotation (even outside the viewport) and
        // its native delete slot records a single undoable DeleteCommand.
        const QRectF bounds = scene->itemsBoundingRect().adjusted(-20, -20, 20, 20);
        auto send = [scene, view, bounds](QEvent::Type type, QPointF position, Qt::MouseButtons buttons) {
            QGraphicsSceneMouseEvent event(type);
            event.setWidget(view->viewport()); event.setScenePos(position); event.setPos(position);
            event.setButtonDownScenePos(Qt::LeftButton, bounds.topLeft());
            event.setLastScenePos(bounds.topLeft()); event.setButtons(buttons);
            event.setButton(type == QEvent::GraphicsSceneMouseMove ? Qt::NoButton : Qt::LeftButton);
            QApplication::sendEvent(scene, &event);
        };
        send(QEvent::GraphicsSceneMousePress, bounds.topLeft(), Qt::LeftButton);
        send(QEvent::GraphicsSceneMouseMove, bounds.bottomRight(), Qt::LeftButton);
        send(QEvent::GraphicsSceneMouseRelease, bounds.bottomRight(), Qt::NoButton);
        QMetaObject::invokeMethod(scene, "deleteSelectedItems", Qt::DirectConnection);
        if (previous && previous != select) previous->trigger();
    });
    return controls;
#else
    Q_UNUSED(canvas)
    Q_UNUSED(parent)
    return nullptr;
#endif
}
} // namespace Gwenview
