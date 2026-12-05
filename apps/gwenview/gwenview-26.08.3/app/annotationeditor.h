// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include "annotationicons.h"
#include "annotationhistory.h"
#include "annotationemojis.h"
#include "annotationremoval.h"
#include "annotationcolorpicker.h"
#include <lib/sequoiadesign.h>
#include <QDialog>
#include <QElapsedTimer>
#include <cstdio>
#include <QDialogButtonBox>
#include <QDockWidget>
#include <QMainWindow>
#include <QGraphicsView>
#include <QPainter>
#include <QPainterPath>
#include <QScrollArea>
#include <QScrollBar>
#include <QScreen>
#include <QToolButton>
#include <QVBoxLayout>

namespace Gwenview {
class AnnotationSidebar : public QWidget
{
public:
    using QWidget::QWidget;
protected:
    void paintEvent(QPaintEvent *) override
    {
        QPainter painter(this); painter.setRenderHint(QPainter::Antialiasing);
        const qreal r = Sequoia::SurfaceRadius;
        QPainterPath shape;
        shape.moveTo(r, 0); shape.lineTo(width(), 0); shape.lineTo(width(), height());
        shape.lineTo(r, height()); shape.quadTo(0, height(), 0, height() - r);
        shape.lineTo(0, r); shape.quadTo(0, 0, r, 0);
        QColor fill = Sequoia::tint(palette().color(QPalette::Window), palette().color(QPalette::AlternateBase), 0.55);
        if (palette().color(QPalette::Window).lightness() >= 128)
            fill = Sequoia::tint(palette().color(QPalette::Window), QColor(139, 155, 178), 0.30);
        fill.setAlpha(255); painter.fillPath(shape, fill);
    }
};

inline void connectAnnotationFit(QDialog *dialog, QWidget *settings, QWidget *canvas)
{
    for (auto action : settings->findChildren<QAction *>()) {
        if (!action->parent() || !action->parent()->inherits("kImageAnnotator::ZoomPicker")
            || action->shortcut() != QKeySequence(Qt::CTRL | Qt::Key_F)) continue;
        action->setObjectName(QStringLiteral("annotationFitImage"));
        QObject::connect(action, &QAction::triggered, dialog, [dialog, canvas] {
            // Run after the native Fit action has updated the image transform.
            QTimer::singleShot(0, dialog, [dialog, canvas] {
                QGraphicsView *view = nullptr;
                for (auto candidate : canvas->findChildren<QGraphicsView *>())
                    if (candidate->inherits("kImageAnnotator::AnnotationView")) view = candidate;
                if (!view || !view->scene() || view->sceneRect().isEmpty()) return;
                const QSizeF image = view->transform().mapRect(view->sceneRect()).size();
                const QSize chrome = dialog->size() - view->viewport()->size();
                const QRect available = dialog->screen()->availableGeometry().adjusted(12, 12, -12, -12);
                QSize target(qCeil(image.width()) + chrome.width() + 4, qCeil(image.height()) + chrome.height() + 4);
                target = target.boundedTo(dialog->size());
                target = target.expandedTo(dialog->minimumSize().expandedTo(dialog->minimumSizeHint())).boundedTo(available.size());
                QRect bounds(QPoint(), target); bounds.moveCenter(dialog->geometry().center());
                bounds.moveLeft(qBound(available.left(), bounds.left(), available.right()-target.width()+1));
                bounds.moveTop(qBound(available.top(), bounds.top(), available.bottom()-target.height()+1));
                if (dialog->isMaximized()) dialog->showNormal();
                dialog->setGeometry(bounds);
                QTimer::singleShot(0, dialog, [view] { view->centerOn(view->sceneRect().center()); });
            });
        });
    }
}

// Keep every native control and signal connection. Only the dock contents move;
// the annotator still owns its canvas, editing modes, undo stack and image data.
inline void arrangeAnnotationEditor(QDialog *dialog)
{
    if (dialog->property("annotationEditorLayout").toBool()) return;
    QWidget *annotator = nullptr;
    for (auto child : dialog->findChildren<QWidget *>())
        if (child->inherits("kImageAnnotator::KImageAnnotator")) { annotator = child; break; }
    if (!annotator) return;
    QDockWidget *tools = nullptr, *items = nullptr, *general = nullptr, *image = nullptr;
    for (auto dock : annotator->findChildren<QDockWidget *>()) {
        const auto content = dock->widget();
        if (!content) continue;
        if (content->inherits("kImageAnnotator::AnnotationToolSelection")) tools = dock;
        if (content->inherits("kImageAnnotator::AnnotationItemSettings")) items = dock;
        if (content->inherits("kImageAnnotator::AnnotationGeneralSettings")) general = dock;
        if (content->inherits("kImageAnnotator::AnnotationImageSettings")) image = dock;
    }
    auto buttons = dialog->findChild<QDialogButtonBox *>(QString(), Qt::FindDirectChildrenOnly);
    auto main = tools ? qobject_cast<QMainWindow *>(tools->parentWidget()) : nullptr;
    if (!tools || !items || !general || !image || !main || !buttons) return;
    dialog->setProperty("annotationEditorLayout", true);
    auto detach = [main](QDockWidget *dock, Qt::DockWidgetArea area) {
        // Going through the native docking API sets picker orientation too.
        main->addDockWidget(area, dock);
        QWidget *content = dock->widget();
        content->setParent(nullptr);
        dock->setWidget(nullptr);
        main->removeDockWidget(dock); dock->hide();
        content->setContentsMargins(0, 0, 0, 0);
        if (auto layout = qobject_cast<QBoxLayout *>(content->layout())) {
            layout->setContentsMargins(0, 0, 0, 0);
            layout->setSpacing(6);
            layout->setAlignment(area == Qt::LeftDockWidgetArea ? Qt::AlignTop | Qt::AlignHCenter : Qt::AlignLeft | Qt::AlignVCenter);
        }
        for (auto button : content->findChildren<QToolButton *>()) button->setIconSize(QSize(20, 20));
        return content;
    };
    auto toolContent = detach(tools, Qt::LeftDockWidgetArea);
    auto itemContent = detach(items, Qt::TopDockWidgetArea);
    auto generalContent = detach(general, Qt::BottomDockWidgetArea);
    auto imageContent = detach(image, Qt::BottomDockWidgetArea);

    delete dialog->layout();
    auto root = new QHBoxLayout(dialog); root->setContentsMargins(0, 0, 0, 0); root->setSpacing(0);
    auto sidebar = new AnnotationSidebar(dialog); sidebar->setObjectName(QStringLiteral("annotationSidebar"));
    sidebar->setFixedWidth(72);
    auto side = new QVBoxLayout(sidebar); side->setContentsMargins(4, 8, 4, 8); side->setSpacing(8);
    auto header = new QWidget(sidebar); header->setObjectName(QStringLiteral("annotationSidebarHeader"));
    header->setFixedHeight(36);
    auto closeLayout = new QHBoxLayout(header); closeLayout->setContentsMargins(0, 0, 0, 0); closeLayout->setAlignment(Qt::AlignCenter);
    side->addWidget(header);
    auto toolScroll = new QScrollArea(sidebar); toolScroll->setObjectName(QStringLiteral("annotationToolScroll"));
    toolScroll->setFrameShape(QFrame::NoFrame); toolScroll->setWidgetResizable(true);
    toolScroll->setHorizontalScrollBarPolicy(Qt::ScrollBarAlwaysOff);
    toolScroll->setAutoFillBackground(false); toolScroll->viewport()->setAutoFillBackground(false);
    toolContent->setMinimumWidth(0); toolContent->setMaximumWidth(64);
    if (toolContent->layout()) toolContent->setMinimumHeight(toolContent->layout()->totalHeightForWidth(60));
    toolScroll->setWidget(toolContent); side->addWidget(toolScroll, 1);
    root->addWidget(sidebar);
    auto workspace = new QWidget(dialog); workspace->setObjectName(QStringLiteral("annotationWorkspace"));
    auto column = new QVBoxLayout(workspace); column->setContentsMargins(0, 0, 0, 0); column->setSpacing(0);
    auto strip = [](QWidget *content, QWidget *parent, const QString &name) {
        auto scroll = new QScrollArea(parent); scroll->setObjectName(name);
        scroll->setFrameShape(QFrame::NoFrame); scroll->setWidgetResizable(true);
        scroll->setVerticalScrollBarPolicy(Qt::ScrollBarAlwaysOff);
        scroll->setAutoFillBackground(false); scroll->viewport()->setAutoFillBackground(false);
        auto padding = new QWidget;
        padding->setProperty("dialogDragHandle", true);
        auto row = new QHBoxLayout(padding); row->setContentsMargins(10, 8, 10, 8);
        row->setSizeConstraint(QLayout::SetMinimumSize);
        row->addWidget(content); row->addStretch();
        padding->setMinimumWidth(padding->minimumSizeHint().width());
        scroll->setWidget(padding); scroll->setFixedHeight(60);
        QObject::connect(scroll->horizontalScrollBar(), &QScrollBar::rangeChanged, scroll, [scroll](int minimum, int maximum) {
            scroll->setFixedHeight(60 + (maximum > minimum ? scroll->horizontalScrollBar()->sizeHint().height() : 0));
        });
        return scroll;
    };
    column->addWidget(strip(itemContent, workspace, QStringLiteral("annotationItemSettings")));
    annotator->setObjectName(QStringLiteral("annotationCanvas"));
    annotator->setMinimumSize(0, 0); annotator->setSizePolicy(QSizePolicy::Expanding, QSizePolicy::Expanding);
    if (annotator->layout()) annotator->layout()->setContentsMargins(0, 0, 0, 0);
    main->setContentsMargins(0, 0, 0, 0);
    main->setDockOptions(QMainWindow::DockOptions());
    for (auto view : annotator->findChildren<QGraphicsView *>()) view->setFrameShape(QFrame::NoFrame);
    column->addWidget(annotator, 1);
    auto footer = new QWidget(workspace); footer->setObjectName(QStringLiteral("annotationFooter"));
    auto bottom = new QHBoxLayout(footer); bottom->setContentsMargins(0, 0, 12, 0); bottom->setSpacing(8);
    auto settings = new QWidget;
    auto settingsRow = new QHBoxLayout(settings); settingsRow->setContentsMargins(0, 0, 0, 0); settingsRow->setSpacing(24);
    settingsRow->addWidget(generalContent); settingsRow->addWidget(imageContent);
    if (auto history = annotationHistoryControls(annotator, settings)) settingsRow->addWidget(history);
    settingsRow->addStretch();
    bottom->addWidget(strip(settings, footer, QStringLiteral("annotationBottomSettings")), 1);
    bottom->addWidget(buttons);
    column->addWidget(footer);
    root->addWidget(workspace, 1);
    dialog->setMinimumSize(400, 320);
    dialog->resize(1100, 760);
    connectAnnotationFit(dialog, generalContent, annotator);
#ifdef KIMAGEANNOTATOR_FOUND
    new AnnotationRemoval(annotator, itemContent);
#endif
    QElapsedTimer profile; profile.start();
    new AnnotationEmojiPicker(annotator);
    if (qEnvironmentVariableIsSet("SEQUOIA_ANNOTATION_PROFILE")) fprintf(stderr, "ANNOTATION PROFILE emoji setup: %lld ms\n", static_cast<long long>(profile.elapsed()));
    profile.restart();
    new AnnotationColorPicker(annotator);
    new AnnotationIcons(dialog);
    if (qEnvironmentVariableIsSet("SEQUOIA_ANNOTATION_PROFILE")) fprintf(stderr, "ANNOTATION PROFILE initial styling: %lld ms; widgets: %lld\n", static_cast<long long>(profile.elapsed()), static_cast<long long>(dialog->findChildren<QWidget *>().size()));
}
} // namespace Gwenview
