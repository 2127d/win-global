// SPDX-License-Identifier: GPL-2.0-or-later
#include "sequoiaelevenstyleconfig.h"
#include <QComboBox>
#include <QEvent>
#include <QFormLayout>
#include <QLabel>
#include <QListWidget>
#include <QPainter>
#include <QScrollArea>
#include <QTabBar>
#include <QStyledItemDelegate>
#include <QVBoxLayout>
#include <KLocalizedString>

namespace SequoiaEleven {
class GlassChoiceDelegate final : public QStyledItemDelegate {
public:
    using QStyledItemDelegate::QStyledItemDelegate;
    QSize sizeHint(const QStyleOptionViewItem &option, const QModelIndex &index) const override {
        auto size=QStyledItemDelegate::sizeHint(option,index);size.setHeight(qMax(36,size.height()+8));return size;
    }
    void paint(QPainter *painter,const QStyleOptionViewItem &option,const QModelIndex &index) const override {
        auto plain=option;
        if ((option.state & QStyle::State_Enabled) && (option.state & (QStyle::State_Selected | QStyle::State_MouseOver))) {
            painter->save();painter->setRenderHint(QPainter::Antialiasing);
            auto accent=option.palette.color(QPalette::Highlight);auto fill=accent;fill.setAlpha(52);
            auto edge=accent;edge.setAlpha(110);const auto rect=QRectF(option.rect).adjusted(3,2,-3,-2);
            painter->setPen(QPen(edge,1));painter->setBrush(fill);painter->drawRoundedRect(rect,13,13);
            QLinearGradient sheen(rect.topLeft(),rect.bottomLeft());sheen.setColorAt(0,QColor(255,255,255,70));sheen.setColorAt(.5,QColor(255,255,255,0));sheen.setColorAt(1,QColor(accent.red(),accent.green(),accent.blue(),28));
            painter->setPen(Qt::NoPen);painter->setBrush(sheen);painter->drawRoundedRect(rect.adjusted(1,1,-1,-1),12,12);painter->restore();
        }
        plain.state &= ~(QStyle::State_Selected | QStyle::State_MouseOver | QStyle::State_HasFocus);
        QStyledItemDelegate::paint(painter,plain,index);
    }
};
void StyleConfig::setupHub() {
    setObjectName(QStringLiteral("sequoiaStyleHub"));
    setMinimumSize(820,560);
    // Keep every existing page and its native settings lifecycle; replace only navigation.
    tabWidget->tabBar()->hide();tabWidget->setMaximumSize(QWIDGETSIZE_MAX,QWIDGETSIZE_MAX);
    auto outer=qobject_cast<QVBoxLayout*>(layout());outer->removeWidget(tabWidget);outer->setContentsMargins(12,12,12,12);outer->setSpacing(14);
    auto title=new QLabel(i18n("Sequoia Eleven"));title->setObjectName(QStringLiteral("hubTitle"));outer->insertWidget(0,title);
    auto subtitle=new QLabel(i18n("Application appearance, motion and surfaces"));subtitle->setObjectName(QStringLiteral("hubDescription"));outer->insertWidget(1,subtitle);
    auto body=new QHBoxLayout;body->setSpacing(16);
    auto navigation=new QListWidget;navigation->setObjectName(QStringLiteral("styleNavigation"));navigation->setFixedWidth(174);navigation->setSpacing(4);navigation->setFrameShape(QFrame::NoFrame);
    for(int i=0;i<tabWidget->count();++i) {
        const auto title=tabWidget->tabText(i);
        auto item=new QListWidgetItem(title,navigation);item->setSizeHint(QSize(150,38));
        item->setToolTip(title);
        auto page=tabWidget->widget(i);
        if(page->layout()) {page->layout()->setContentsMargins(20,18,20,18);page->layout()->setSpacing(14);}
    }
    connect(navigation,&QListWidget::currentRowChanged,tabWidget,&QTabWidget::setCurrentIndex);
    navigation->setCurrentRow(0);body->addWidget(navigation);body->addWidget(tabWidget,1);outer->addLayout(body,1);
    for(auto combo:findChildren<QComboBox *>()) combo->setItemDelegate(new GlassChoiceDelegate(combo));
    applyHubPalette();
}
void StyleConfig::applyHubPalette() {
    const auto accent=palette().color(QPalette::Highlight);
    auto muted=palette().color(QPalette::WindowText);muted.setAlpha(180);
    const auto mutedCss=QStringLiteral("rgba(%1,%2,%3,180)").arg(muted.red()).arg(muted.green()).arg(muted.blue());
    const auto tint=[&](int a){return QStringLiteral("rgba(%1,%2,%3,%4)").arg(accent.red()).arg(accent.green()).arg(accent.blue()).arg(a);};
    setStyleSheet(QStringLiteral(R"(
        QWidget#sequoiaStyleHub { background: palette(window); }
        QLabel#hubTitle { font-size: 22px; font-weight: 600; }
        QLabel#hubDescription { color: %4; }
        QListWidget#styleNavigation { background: palette(window); border: 1px solid palette(midlight); border-radius: 22px; padding: 8px; }
        QListWidget#styleNavigation::item { border-radius: 18px; padding-left: 10px; border: 1px solid transparent; }
        QListWidget#styleNavigation::item:selected { color: palette(text); border: 1px solid %1; background: qlineargradient(x1:0,y1:0,x2:0,y2:1,stop:0 %2,stop:0.5 %3,stop:1 %2); }
        QListWidget#styleNavigation::item:hover { background: %3; }
        QTabWidget::pane { border: 1px solid palette(midlight); border-radius: 22px; background: palette(window); }
        QGroupBox { border: 1px solid palette(midlight); border-radius: 16px; margin-top: 16px; padding: 16px 10px 10px; }
        QGroupBox::title { subcontrol-origin: margin; left: 14px; padding: 0 6px; }
        QComboBox { min-height: 28px; padding: 2px 10px; }
        QSpinBox { min-height: 28px; }
        QCheckBox { spacing: 10px; min-height: 28px; }
        QPushButton { min-height: 28px; }
    )").arg(tint(115),tint(65),tint(38),mutedCss));
}
void StyleConfig::changeEvent(QEvent *event) {
    QWidget::changeEvent(event);
    if(event->type()==QEvent::PaletteChange && !_updatingPalette) { _updatingPalette=true;applyHubPalette();_updatingPalette=false; }
}
}
