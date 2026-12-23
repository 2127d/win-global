// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <lib/sequoiadesign.h>
#include <QAbstractButton>
#include <QApplication>
#include <QGraphicsDropShadowEffect>
#include <QPointer>
#include <QTimer>
#include <QPainter>
#include <QProxyStyle>
#include <QStyleOption>
#include <QVariantAnimation>

namespace Gwenview {
inline bool isDockedStatusControl(const QWidget *widget)
{
    for (auto ancestor = widget; ancestor && !ancestor->isWindow(); ancestor = ancestor->parentWidget())
        if (ancestor->objectName() == QLatin1String("imageToolbarControls"))
            return ancestor->property("gwenviewDockedControls").toBool();
    return false;
}
inline bool isMainToolbar(const QWidget *widget)
{
    return widget && widget->inherits("QToolBar") && widget->objectName() == QLatin1String("mainToolBar");
}
inline bool isMainToolbarButton(const QWidget *widget)
{
    return widget && widget->inherits("QToolButton") && isMainToolbar(widget->parentWidget());
}
class ControlFeedback : public QObject
{
public:
    explicit ControlFeedback(QWidget *widget) : QObject(widget), mWidget(widget)
    {
        setObjectName(QStringLiteral("sequoiaControlFeedback"));
        mAnimation = new QVariantAnimation(this);
        mAnimation->setDuration(Sequoia::ShortDuration);
        connect(mAnimation, &QVariantAnimation::valueChanged, this, [this](const QVariant &value) {
            mValue = value.toReal(); mWidget->update();
        });
        widget->setAttribute(Qt::WA_Hover); widget->installEventFilter(this);
        scheduleShadowUpdate();
    }
    qreal value() const { return mValue; }
protected:
    bool eventFilter(QObject *, QEvent *event) override
    {
        if (event->type() == QEvent::Enter || event->type() == QEvent::Leave || event->type() == QEvent::EnabledChange) {
            const qreal target = event->type() != QEvent::Leave && mWidget->isEnabled() && mWidget->underMouse() ? 1 : 0;
            mAnimation->stop();
            if (mWidget->style()->styleHint(QStyle::SH_Widget_Animation_Duration, nullptr, mWidget) == 0) {
                mValue = target; mWidget->update();
            } else {
                mAnimation->setStartValue(mValue); mAnimation->setEndValue(target); mAnimation->start();
            }
        }
        if (event->type() == QEvent::Show || event->type() == QEvent::ParentChange
            || event->type() == QEvent::StyleChange || event->type() == QEvent::PaletteChange
            || event->type() == QEvent::ScreenChangeInternal || event->type() == QEvent::DevicePixelRatioChange)
            scheduleShadowUpdate();
        return false;
    }
private:
    void scheduleShadowUpdate()
    {
        if (mShadowPending) return;
        mShadowPending = true;
        QTimer::singleShot(0, this, [this] {
            mShadowPending = false;
            const bool raised = (mWidget->inherits("QToolButton") || mWidget->inherits("QComboBox"))
                && (isMainToolbarButton(mWidget) || isDockedStatusControl(mWidget));
            if (raised && !mShadow && !mWidget->graphicsEffect()) {
                mShadow = new QGraphicsDropShadowEffect(mWidget);
                mShadow->setObjectName(QStringLiteral("viewerControlShadow"));
                mWidget->setGraphicsEffect(mShadow);
            }
            if (!mShadow) return;
            mShadow->setEnabled(raised);
            if (!raised) return; // Floating groups already paint their own shadows.
            // Match the annotation editor's broad, faint halo, in device pixels.
            const qreal scale = mWidget->devicePixelRatioF();
            const bool dark = mWidget->palette().color(QPalette::Window).lightness() < 128;
            mShadow->setBlurRadius(18 * scale);
            mShadow->setOffset(0, .5 * scale);
            mShadow->setColor(QColor(0, 0, 0, dark ? 40 : 22));
        });
    }
    QPointer<QGraphicsDropShadowEffect> mShadow;
    bool mShadowPending = false;
    QWidget *mWidget;
    QVariantAnimation *mAnimation;
    qreal mValue = 0;
};

// Weather's palette, radii and control states, with KDE still supplying labels,
// sizing, accessibility, shortcut handling and all complex-control hit testing.
class SequoiaWidgetStyle : public QProxyStyle
{
public:
    explicit SequoiaWidgetStyle(const QString &base) : QProxyStyle(base) {
        setObjectName(base);
        setProperty("sequoiaSharedMenus", baseStyle()->property("sequoiaSharedMenus"));
    }
    void polish(QWidget *widget) override
    {
        QProxyStyle::polish(widget);
        if (isPickerControl(widget)) return;
        if ((qobject_cast<QAbstractButton *>(widget) || widget->inherits("QLineEdit") || widget->inherits("QComboBox") || widget->inherits("QAbstractSpinBox"))
            && !widget->findChild<QObject *>(QStringLiteral("sequoiaControlFeedback"), Qt::FindDirectChildrenOnly))
            new ControlFeedback(widget);
    }
    int pixelMetric(PixelMetric metric, const QStyleOption *option = nullptr, const QWidget *widget = nullptr) const override
    {
        if (metric == PM_ToolBarItemSpacing && widget && widget->objectName() == QLatin1String("mainToolBar")) return 6;
        if (widget && widget->inherits("QCheckBox")) {
            if (metric == PM_IndicatorWidth) return 38;
            if (metric == PM_IndicatorHeight) return 22;
        }
        return QProxyStyle::pixelMetric(metric, option, widget);
    }
    QSize sizeFromContents(ContentsType type, const QStyleOption *option, const QSize &size, const QWidget *widget = nullptr) const override
    {
        QSize result = QProxyStyle::sizeFromContents(type, option, size, widget);
        if (type == CT_ToolButton && (isMainToolbarButton(widget) || isDockedStatusControl(widget))) {
            result.setHeight(qMax(Sequoia::ToolbarControlHeight, result.height()));
            const auto button = qstyleoption_cast<const QStyleOptionToolButton *>(option);
            const bool iconOnly = button && (button->toolButtonStyle == Qt::ToolButtonIconOnly || button->text.isEmpty());
            if (iconOnly && !(button->features & QStyleOptionToolButton::MenuButtonPopup))
                result.setWidth(qMax(result.height(), size.width() + 8));
            else
                result.rwidth() += isMainToolbarButton(widget) ? 16 : 8;
            result.setWidth(qMax(result.width(), result.height()));
        }
        if (type == CT_CheckBox && widget && widget->inherits("QCheckBox")) {
            // The base desktop style uses a compact indicator in its label
            // metrics. Reserve the extra space for Weather's 38px switch.
            result.rwidth() += 18; result.setHeight(qMax(24, result.height()));
        }
        if ((type == CT_ToolButton || type == CT_ComboBox || type == CT_Slider || type == CT_CheckBox)
            && isDockedStatusControl(widget))
            result.setHeight(qMax(Sequoia::ToolbarControlHeight, result.height()));
        return result;
    }
    QRect subElementRect(SubElement element, const QStyleOption *option, const QWidget *widget = nullptr) const override
    {
        if (widget && widget->inherits("QCheckBox")) {
            if (element == SE_CheckBoxIndicator)
                return visualRect(option->direction, option->rect, QRect(option->rect.left(), option->rect.center().y() - 10, 38, 22));
            if (element == SE_CheckBoxContents || element == SE_CheckBoxFocusRect)
                return visualRect(option->direction, option->rect, option->rect.adjusted(46, 0, 0, 0));
            if (element == SE_CheckBoxClickRect) return option->rect;
        }
        return QProxyStyle::subElementRect(element, option, widget);
    }
    void drawPrimitive(PrimitiveElement element, const QStyleOption *option, QPainter *painter, const QWidget *widget = nullptr) const override
    {
        if (isPickerControl(widget)) return QProxyStyle::drawPrimitive(element, option, painter, widget);
        if (element == PE_PanelToolBar && isMainToolbar(widget)) return;
        if (element == PE_PanelButtonCommand || element == PE_PanelButtonTool) {
            panel(option, painter, widget, false, element == PE_PanelButtonTool && (option->state & State_AutoRaise)); return;
        }
        if (element == PE_PanelLineEdit || element == PE_FrameLineEdit) {
            if (auto frame = qstyleoption_cast<const QStyleOptionFrame *>(option); frame && frame->lineWidth == 0) return;
            panel(option, painter, widget, true); return;
        }
        if (element == PE_IndicatorCheckBox && widget && widget->inherits("QCheckBox")) {
            painter->save(); painter->setRenderHint(QPainter::Antialiasing);
            const QRectF track = QRectF(option->rect).adjusted(1, 1, -1, -1);
            const bool checked = option->state & State_On, partial = option->state & State_NoChange;
            QColor fill = checked || partial ? option->palette.color(QPalette::Highlight) : Sequoia::alpha(option->palette.color(QPalette::WindowText), 0.20);
            if (!(option->state & State_Enabled)) fill.setAlphaF(0.35);
            painter->setPen(Qt::NoPen); painter->setBrush(fill); painter->drawRoundedRect(track, track.height()/2, track.height()/2);
            const bool right = checked != (option->direction == Qt::RightToLeft);
            const qreal radius = track.height()/2 - 2;
            const QPointF center(partial ? track.center().x() : right ? track.right() - radius - 2 : track.left() + radius + 2, track.center().y());
            painter->setBrush(Qt::white); painter->drawEllipse(center, radius, radius);
            if (option->state & State_HasFocus) {
                painter->setBrush(Qt::NoBrush); painter->setPen(QPen(option->palette.color(QPalette::Highlight), 2));
                painter->drawRoundedRect(QRectF(option->rect), 11, 11);
            }
            painter->restore(); return;
        }
        QProxyStyle::drawPrimitive(element, option, painter, widget);
    }
    void drawControl(ControlElement element, const QStyleOption *option, QPainter *painter, const QWidget *widget = nullptr) const override
    {
        if (isPickerControl(widget)) return QProxyStyle::drawControl(element, option, painter, widget);
        // The buttons supply their own pill surfaces; leave the space between
        // them on the window background instead of painting a toolbar island.
        if (element == CE_ToolBar && isMainToolbar(widget)) return;
        if (element == CE_CheckBox && widget && widget->inherits("QCheckBox")) {
            if (auto button = qstyleoption_cast<const QStyleOptionButton *>(option)) {
                auto indicator = *button; indicator.rect = subElementRect(SE_CheckBoxIndicator, option, widget);
                drawPrimitive(PE_IndicatorCheckBox, &indicator, painter, widget);
                auto label = *button; label.rect = subElementRect(SE_CheckBoxContents, option, widget);
                QProxyStyle::drawControl(CE_CheckBoxLabel, &label, painter, widget); return;
            }
        }
        if (element == CE_PushButton) {
            if (auto button = qstyleoption_cast<const QStyleOptionButton *>(option)) {
                panel(option, painter, widget, false, button->features & QStyleOptionButton::Flat,
                      button->features & QStyleOptionButton::DefaultButton);
                auto label = *button; label.state &= ~(State_HasFocus | State_On | State_Sunken);
                QProxyStyle::drawControl(CE_PushButtonLabel, &label, painter, widget); return;
            }
        }
        if (element == CE_MenuItem && !property("sequoiaSharedMenus").toBool()) {
            if (auto item = qstyleoption_cast<const QStyleOptionMenuItem *>(option)) {
                auto copy = *item;
                if (item->state & State_Selected) {
                    painter->save(); painter->setRenderHint(QPainter::Antialiasing);
                    painter->setPen(Qt::NoPen); painter->setBrush(Sequoia::alpha(item->palette.color(QPalette::Highlight), 0.14));
                    painter->drawRoundedRect(QRectF(item->rect).adjusted(1, 1, -1, -1), Sequoia::RowRadius, Sequoia::RowRadius);
                    painter->restore(); copy.state &= ~State_Selected;
                }
                QProxyStyle::drawControl(element, &copy, painter, widget); return;
            }
        }
        if (element == CE_ComboBoxLabel) {
            if (auto combo = qstyleoption_cast<const QStyleOptionComboBox *>(option)) {
                auto label = *combo; label.state &= ~(State_HasFocus | State_On | State_Sunken);
                QProxyStyle::drawControl(element, &label, painter, widget); return;
            }
        }
        QProxyStyle::drawControl(element, option, painter, widget);
    }
    void drawComplexControl(ComplexControl control, const QStyleOptionComplex *option, QPainter *painter, const QWidget *widget = nullptr) const override
    {
        if (isPickerControl(widget)) return QProxyStyle::drawComplexControl(control, option, painter, widget);
        if (control == CC_ComboBox) {
            if (auto combo = qstyleoption_cast<const QStyleOptionComboBox *>(option)) {
                panel(option, painter, widget, combo->editable);
                auto arrow = *combo; arrow.subControls = SC_ComboBoxArrow; arrow.state &= ~(State_HasFocus | State_On | State_Sunken);
                QProxyStyle::drawComplexControl(control, &arrow, painter, widget); return;
            }
        }
        if (control == CC_SpinBox) {
            if (auto spin = qstyleoption_cast<const QStyleOptionSpinBox *>(option)) {
                panel(option, painter, widget, true);
                auto arrows = *spin; arrows.subControls &= ~SC_SpinBoxFrame;
                QProxyStyle::drawComplexControl(control, &arrows, painter, widget); return;
            }
        }
        if (control == CC_ToolButton) {
            if (auto button = qstyleoption_cast<const QStyleOptionToolButton *>(option)) {
                const bool flat = button->state & State_AutoRaise;
                panel(option, painter, widget, false, flat);
                auto label = *button; label.state &= ~(State_HasFocus | State_On | State_Sunken);
                label.rect = subControlRect(CC_ToolButton, option, SC_ToolButton, widget);
                QProxyStyle::drawControl(CE_ToolButtonLabel, &label, painter, widget);
                if (button->features & QStyleOptionToolButton::MenuButtonPopup) {
                    QStyleOption arrow; arrow.rect = subControlRect(CC_ToolButton, option, SC_ToolButtonMenu, widget).adjusted(3, 3, -3, -3);
                    arrow.palette = option->palette; arrow.state = option->state;
                    QProxyStyle::drawPrimitive(PE_IndicatorArrowDown, &arrow, painter, widget);
                }
                return;
            }
        }
        QProxyStyle::drawComplexControl(control, option, painter, widget);
    }
private:
    // Let the platform style paint the chooser once, including its fields
    // and toolbar. Gwenview's own buttons keep their existing treatment.
    static bool isPickerControl(const QWidget *widget)
    {
        return widget && widget->window()->property("gwenviewNativeFilePicker").toBool();
    }
    void panel(const QStyleOption *option, QPainter *painter, const QWidget *widget, bool field, bool flat = false, bool primary = false) const
    {
        const bool toolbarPill = isMainToolbarButton(widget) || isDockedStatusControl(widget);
        if (toolbarPill) flat = false;
        const bool enabled = option->state & State_Enabled, pressed = enabled && !field && (option->state & State_Sunken);
        const bool selected = primary || (option->state & State_On);
        qreal hover = enabled && (option->state & State_MouseOver) ? 1 : 0;
        if (widget) if (auto feedback = static_cast<ControlFeedback *>(widget->findChild<QObject *>(QStringLiteral("sequoiaControlFeedback"), Qt::FindDirectChildrenOnly))) hover = feedback->value();
        const auto palette = option->palette;
        QColor fill = field || toolbarPill ? palette.color(QPalette::Base) : palette.color(QPalette::Window);
        if (toolbarPill) {
            fill = palette.color(QPalette::Button);
            fill.setAlpha(255);
        }
        if (flat) fill = Qt::transparent;
        const QColor ink = palette.color(QPalette::WindowText);
        if (selected) fill = Sequoia::tint(palette.color(QPalette::Window), palette.color(QPalette::Highlight), 0.16);
        else if (flat) fill = Sequoia::alpha(ink, pressed ? 0.14 : 0.08 * hover);
        else fill = Sequoia::tint(fill, ink, pressed ? 0.10 : 0.04 * hover);
        const bool focus = enabled && (option->state & State_HasFocus);
        if (toolbarPill && focus) fill = Sequoia::tint(fill, palette.color(QPalette::Highlight), 0.18);
        if (!enabled) fill.setAlphaF(fill.alphaF() * 0.55);
        const QRectF rect = QRectF(option->rect).adjusted(1, 1, -1, -1);
        const qreal radius = toolbarPill ? rect.height()/2 : qMin(Sequoia::ControlRadius, rect.height()/2);
        painter->save(); painter->setRenderHint(QPainter::Antialiasing);
        painter->setPen(toolbarPill ? QPen(Qt::NoPen) : focus ? QPen(palette.color(QPalette::Highlight), 2) : flat ? QPen(Qt::NoPen) : QPen(Sequoia::border(palette), 1));
        painter->setBrush(fill); painter->drawRoundedRect(rect, radius, radius); painter->restore();
    }
};

// KDE can replace QApplication's style when the desktop appearance changes.
// Keep this observer outside the style's lifetime so the app's pill controls
// survive that replacement while inheriting the newly selected desktop style.
class SequoiaWidgetStyleManager : public QObject
{
public:
    explicit SequoiaWidgetStyleManager(QApplication *app) : QObject(app)
    {
        app->installEventFilter(this);
        ensureStyle();
    }
protected:
    bool eventFilter(QObject *, QEvent *event) override
    {
        if ((event->type() == QEvent::StyleChange || event->type() == QEvent::ApplicationPaletteChange)
            && !mPending && !dynamic_cast<SequoiaWidgetStyle *>(qApp->style())) {
            mPending = true;
            // Let Qt finish unpolishing/repolishing widgets before installing
            // the proxy. A synchronous setStyle here would reenter that work.
            QTimer::singleShot(0, this, [this] {
                mPending = false;
                ensureStyle();
            });
        }
        return false;
    }
private:
    void ensureStyle()
    {
        if (!dynamic_cast<SequoiaWidgetStyle *>(qApp->style()))
            qApp->setStyle(new SequoiaWidgetStyle(qApp->style()->objectName()));
    }
    bool mPending = false;
};
}
