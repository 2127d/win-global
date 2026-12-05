// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <lib/sequoiadesign.h>
#include <QAbstractScrollArea>
#include <QEvent>
#include <QPainter>
#include <QScrollBar>

namespace Gwenview {
// Siblings of the viewport stay fixed while its contents (and hover controls)
// scroll. Mouse events pass through to the native view underneath.
class ScrollEdgeFade : public QWidget
{
public:
    ScrollEdgeFade(QAbstractScrollArea *view, QWidget *page, bool top, const QString &namePrefix) : QWidget(view), mView(view), mPage(page), mTop(top)
    {
        setObjectName(namePrefix + (top ? QStringLiteral("TopFade") : QStringLiteral("BottomFade")));
        setAttribute(Qt::WA_TransparentForMouseEvents);
        setFocusPolicy(Qt::NoFocus);
        view->installEventFilter(this);
        view->viewport()->installEventFilter(this);
        page->installEventFilter(this);
        connect(view->verticalScrollBar(), &QScrollBar::valueChanged, this, [this] { sync(); });
        connect(view->verticalScrollBar(), &QScrollBar::rangeChanged, this, [this] { sync(); });
        sync();
    }
    void setActive(bool active) { mActive = active; sync(); }
protected:
    bool eventFilter(QObject *, QEvent *event) override
    {
        if (event->type() == QEvent::Resize || event->type() == QEvent::Move
            || event->type() == QEvent::Show || event->type() == QEvent::PaletteChange)
            sync();
        return false;
    }
    void paintEvent(QPaintEvent *) override
    {
        // Match the floating panel behind the transparent thumbnail viewport.
        QColor surface = Sequoia::tint(mPage->palette().color(QPalette::Window),
                                       mPage->palette().color(QPalette::AlternateBase), 0.55);
        surface.setAlpha(255);
        QColor clear = surface; clear.setAlpha(0);
        QLinearGradient fade(0, mTop ? 0 : height(), 0, mTop ? height() : 0);
        fade.setColorAt(0, surface);
        fade.setColorAt(1, clear);
        QPainter painter(this);
        painter.fillRect(rect(), fade);
    }
private:
    void sync()
    {
        const auto bar = mView->verticalScrollBar();
        const int remaining = mTop ? bar->value() - bar->minimum() : bar->maximum() - bar->value();
        const QRect viewport = mView->viewport()->geometry();
        const int depth = qMin(32, qMin(viewport.height() / 3, remaining));
        setGeometry(viewport.left(), mTop ? viewport.top() : viewport.bottom() - depth + 1, viewport.width(), depth);
        setVisible(mActive && depth > 0);
        raise();
        update();
    }
    QAbstractScrollArea *mView;
    QWidget *mPage;
    bool mTop;
    bool mActive = true;
};

} // namespace Gwenview
