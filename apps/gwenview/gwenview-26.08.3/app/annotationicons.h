// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <QAction>
#include <QAbstractSpinBox>
#include <QApplication>
#include <QComboBox>
#include <QAbstractItemView>
#include <QDialog>
#include <QDialogButtonBox>
#include <QDoubleSpinBox>
#include <QFile>
#include <QGraphicsDropShadowEffect>
#include <QGraphicsView>
#include <QHash>
#include <QLabel>
#include <QLayout>
#include <QMenu>
#include <QPainter>
#include <QPainterPath>
#include <QPointer>
#include <QPushButton>
#include <QScrollArea>
#include <QScreen>
#include "floatingsurface.h"
#include "popupsurface.h"
#include <QSpinBox>
#include <QSvgRenderer>
#include <QTimer>
#include <QToolButton>
#include <QWidgetAction>

namespace Gwenview {
// One palette-aware family for the native annotation controls. Keep actions,
// shortcuts, menus, color swatches and sticker artwork owned by kImageAnnotator.
class AnnotationIcons : public QObject
{
public:
    explicit AnnotationIcons(QDialog *dialog) : QObject(dialog), mDialog(dialog)
    {
        setObjectName(QStringLiteral("annotationSoftIcons"));
        qApp->installEventFilter(this);
        refresh();
    }
protected:
    bool eventFilter(QObject *object, QEvent *event) override
    {
        auto widget = qobject_cast<QWidget *>(object);
        if (mRefreshing || !widget) return false;
        // QWidget::isAncestorOf stops at popup windows; QObject ownership also
        // includes the editor's menus and their custom rows.
        auto owner = object;
        while (owner && owner != mDialog) {
            auto menu = qobject_cast<QMenu *>(owner);
            if (menu && mColorMenus.contains(menu)) break;
            owner = owner->parent();
        }
        if (!owner) return false;
        // Replace only custom painting; native widgets still own all input,
        // selected values, signals and the custom-color dialog.
        if (event->type() == QEvent::Paint) {
            if (mTopMenus.contains(widget)) { paintToolbarMenu(widget); return true; }
            if (widget->inherits("kColorPicker::KColorPicker"))
                if (auto button = qobject_cast<QToolButton *>(widget)) roundColorPreview(button);
            if (widget->inherits("kImageAnnotator::ListMenuItem") && paintMenuRow(widget)) return true;
            if (widget->inherits("kColorPicker::AbstractPopupMenuButton")) {
                if (auto button = qobject_cast<QToolButton *>(widget)) { paintColorButton(button); return true; }
            }
        }
        if (event->type() == QEvent::Show && mTopMenus.contains(widget)) {
            QPointer<QWidget> popup(widget);
            QTimer::singleShot(0, this, [this, popup] { if (popup && popup->isVisible()) positionMenu(popup); });
        }
        switch (event->type()) {
        case QEvent::Show:
        case QEvent::PaletteChange:
        case QEvent::StyleChange:
        case QEvent::DevicePixelRatioChange:
        case QEvent::ActionChanged:
        case QEvent::ToolTipChange:
            if (!mPending) {
                mPending = true;
                QTimer::singleShot(0, this, [this] { mPending = false; refresh(); });
            }
            break;
        default: break;
        }
        return false;
    }
private:
    void positionMenu(QWidget *menu)
    {
        auto anchor = mMenuAnchors.value(menu);
        if (!anchor || !anchor->isVisible()) return;
        positionDropdown(menu, anchor, QMargins(6, 6, 6, 8), 10,
                         menu->objectName() == QLatin1String("annotationRemovalMenu"));
    }
    void paintToolbarMenu(QWidget *menu)
    {
        const QRectF bounds = QRectF(menu->rect()).adjusted(6, 6, -6, -8);
        const qreal radius = qMin(qreal(12), qMin(bounds.width(), bounds.height())/2);
        const qreal topLeft = qMin(qreal(5), radius);
        auto shape = [radius, topLeft](const QRectF &r) {
            QPainterPath path;
            path.moveTo(r.left()+topLeft, r.top()); path.lineTo(r.right()-radius, r.top());
            path.quadTo(r.right(), r.top(), r.right(), r.top()+radius);
            path.lineTo(r.right(), r.bottom()-radius); path.quadTo(r.right(), r.bottom(), r.right()-radius, r.bottom());
            path.lineTo(r.left()+radius, r.bottom()); path.quadTo(r.left(), r.bottom(), r.left(), r.bottom()-radius);
            path.lineTo(r.left(), r.top()+topLeft); path.quadTo(r.left(), r.top(), r.left()+topLeft, r.top());
            path.closeSubpath(); return path;
        };
        QPainter painter(menu);
        painter.setCompositionMode(QPainter::CompositionMode_Source); painter.fillRect(menu->rect(), Qt::transparent);
        painter.setCompositionMode(QPainter::CompositionMode_SourceOver);
        QColor color = menu->palette().color(QPalette::Window); color.setAlpha(255);
        const bool dark = color.lightness() < 128;
        const QString key = QStringLiteral("annotation-menu/%1/%2").arg(color.rgba()).arg(dark);
        paintSmoothSurface(painter, menu->rect(), key, [&](QPainter &smooth) {
            const auto surface = shape(bounds);
            smooth.setBrush(Qt::NoBrush);
            for (int spread = 6; spread >= 1; --spread) {
                smooth.setPen(QPen(QColor(0, 0, 0, dark ? 9 : 6), spread*2, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
                smooth.drawPath(shape(bounds.translated(0, 2)));
            }
            smooth.fillPath(surface, color);
            QLinearGradient rim(bounds.topLeft(), bounds.bottomLeft());
            rim.setColorAt(0, QColor(255, 255, 255, dark ? 65 : 170));
            rim.setColorAt(0.4, QColor(255, 255, 255, dark ? 20 : 70));
            rim.setColorAt(1, QColor(0, 0, 0, dark ? 100 : 45));
            smooth.setPen(QPen(QBrush(rim), 1)); smooth.drawPath(shape(bounds.adjusted(.5, .5, -.5, -.5)));
        });
        // This menu uses QAction rows rather than the native pickers' child
        // widgets. Paint their contents after replacing QMenu's surface.
        if (menu->objectName() == QLatin1String("annotationRemovalMenu")) {
            auto popup = qobject_cast<QMenu *>(menu);
            painter.setRenderHint(QPainter::Antialiasing);
            for (auto action : popup->actions()) {
                const QRect row = popup->actionGeometry(action).adjusted(3, 0, -3, 0);
                if (popup->activeAction() == action || action->isChecked()) {
                    QColor accent = menu->palette().color(QPalette::Highlight); accent.setAlpha(36);
                    painter.setPen(Qt::NoPen); painter.setBrush(accent);
                    painter.drawRoundedRect(row, 7, 7);
                }
                action->icon().paint(&painter, QRect(row.left()+7, row.center().y()-10, 20, 20));
                painter.setPen(menu->palette().color(QPalette::WindowText));
                painter.drawText(row.adjusted(34, 0, -28, 0), Qt::AlignLeft | Qt::AlignVCenter | Qt::TextHideMnemonic, action->text());
                if (action->isChecked()) icon(QStringLiteral("check")).paint(&painter,
                    QRect(row.right()-23, row.center().y()-8, 16, 16));
            }
        }
    }
    void softenButton(QAbstractButton *button)
    {
        // Limit this treatment to the editor's existing raised buttons.
        // Popup swatches, navigation arrows and the window close control keep
        // their specialized painting and hit targets.
        if (button->window() != mDialog || button->objectName() == QLatin1String("dialogCloseButton")) return;
        auto tool = qobject_cast<QToolButton *>(button);
        if (!tool && !qobject_cast<QPushButton *>(button)) return;
        auto parent = button->parentWidget();
        const bool sidebar = parent && parent->inherits("kImageAnnotator::ToolPicker");
        if (tool && ((!sidebar && tool->autoRaise()) || !parent || parent->inherits("kImageAnnotator::ZoomPicker"))) return;
        const QColor accent = mDialog->palette().color(QPalette::Highlight);
        if (!sidebar) {
            const QString style = QStringLiteral(
                "QToolButton, QPushButton { border: none; border-radius: 10px; background: palette(button); color: palette(button-text); padding: 6px; }"
                "QPushButton { padding: 7px 16px; }"
                "QToolButton:checked, QPushButton:default { background: rgba(%1,%2,%3,42); }"
                "QToolButton:hover, QPushButton:hover, QToolButton:focus, QPushButton:focus { background: rgba(%1,%2,%3,30); }"
                "QToolButton:pressed, QPushButton:pressed { background: rgba(%1,%2,%3,60); }"
                "QToolButton:disabled, QPushButton:disabled { color: palette(mid); }"
                "QToolButton::menu-indicator { image: none; width: 0px; height: 0px; }")
                .arg(accent.red()).arg(accent.green()).arg(accent.blue());
            if (button->styleSheet() != style) button->setStyleSheet(style);
        }
        addControlShadow(button, sidebar);
    }
    void softenNumericControl(QAbstractSpinBox *control)
    {
        if (control->window() != mDialog) return;
        const QColor accent = mDialog->palette().color(QPalette::Highlight);
        const QString theme = mDialog->palette().color(QPalette::Window).lightness() < 128 ? QStringLiteral("dark") : QStringLiteral("light");
        const QString style = QStringLiteral(
            "QSpinBox, QDoubleSpinBox { border: none; border-radius: 10px; background: palette(button); color: palette(button-text); padding: 0px 22px 0px 8px; }"
            "QSpinBox:focus, QDoubleSpinBox:focus { background: rgba(%1,%2,%3,24); }"
            "QSpinBox:disabled, QDoubleSpinBox:disabled { color: palette(mid); }"
            "QSpinBox::up-button, QDoubleSpinBox::up-button { subcontrol-origin: border; subcontrol-position: top right; width: 22px; height: 16px; border: none; border-top-right-radius: 10px; background: transparent; }"
            "QSpinBox::down-button, QDoubleSpinBox::down-button { subcontrol-origin: border; subcontrol-position: bottom right; width: 22px; height: 16px; border: none; border-bottom-right-radius: 10px; background: transparent; }"
            "QSpinBox::up-button:hover, QDoubleSpinBox::up-button:hover, QSpinBox::down-button:hover, QDoubleSpinBox::down-button:hover { background: rgba(%1,%2,%3,30); }"
            "QSpinBox::up-arrow, QDoubleSpinBox::up-arrow { image: url(:/annotation-icons/spin-up-%4.svg); width: 14px; height: 12px; }"
            "QSpinBox::down-arrow, QDoubleSpinBox::down-arrow { image: url(:/annotation-icons/spin-down-%4.svg); width: 14px; height: 12px; }"
            "QLineEdit { border: none; background: transparent; padding: 0px; }")
            .arg(accent.red()).arg(accent.green()).arg(accent.blue()).arg(theme);
        if (control->styleSheet() != style) control->setStyleSheet(style);
        QStringList values{control->text()};
        if (auto spin = qobject_cast<QSpinBox *>(control))
            for (int value : {spin->minimum(), spin->maximum()}) values << spin->prefix() + spin->locale().toString(value) + spin->suffix();
        if (auto spin = qobject_cast<QDoubleSpinBox *>(control))
            for (double value : {spin->minimum(), spin->maximum()}) values << spin->prefix() + spin->locale().toString(value, 'f', spin->decimals()) + spin->suffix();
        int textWidth = 0;
        for (const auto &value : values) textWidth = qMax(textWidth, control->fontMetrics().horizontalAdvance(value));
        // Reserve the native edit inset as well as the separate arrow column.
        control->setFixedSize(qMax(70, textWidth + 56), 34);
        addControlShadow(control);
    }
    void addControlShadow(QWidget *control, bool sidebar = false)
    {
        auto shadow = qobject_cast<QGraphicsDropShadowEffect *>(control->graphicsEffect());
        if (!shadow && !control->graphicsEffect()) {
            shadow = new QGraphicsDropShadowEffect(control);
            control->setGraphicsEffect(shadow);
        }
        if (shadow) {
            const bool dark = mDialog->palette().color(QPalette::Window).lightness() < 128;
            // Graphics-effect radii are in device pixels. Keep the soft halo
            // consistent on scaled displays, with almost no directional drop.
            const qreal scale = control->devicePixelRatioF();
            shadow->setBlurRadius((sidebar ? 14 : 18) * scale);
            shadow->setOffset(0, 0.5 * scale);
            shadow->setColor(QColor(0, 0, 0, dark ? 40 : 22));
        }
    }
    void paintSelection(QPainter &painter, QWidget *widget, bool selected, qreal radius)
    {
        QColor accent = widget->palette().color(QPalette::Highlight);
        QColor fill = accent; fill.setAlpha(selected ? 36 : 24);
        QColor edge = accent; edge.setAlpha(130);
        painter.setPen(selected ? QPen(edge, 1) : QPen(Qt::NoPen));
        painter.setBrush(selected || widget->underMouse() ? QBrush(fill) : QBrush(Qt::NoBrush));
        painter.drawRoundedRect(QRectF(widget->rect()).adjusted(.5, .5, -.5, -.5), radius, radius);
    }
    bool paintMenuRow(QWidget *row)
    {
        auto menu = row->parentWidget();
        auto button = menu ? qobject_cast<QToolButton *>(menu->parentWidget()) : nullptr;
        auto picker = button ? button->parentWidget() : nullptr;
        if (!picker || !menu->layout()) return false;
        // kImageAnnotator 0.7's private rows expose neither text nor checked
        // properties. Mirror its picker order and translation
        // contexts; the native button tooltip supplies the selected value.
        QList<QPair<const char *, const char *>> entries;
        const char *context = nullptr;
        if (picker->inherits("kImageAnnotator::BoolPicker")) {
            context = "kImageAnnotator::BoolPicker";
            entries = {{"Enabled", "check"}, {"Disabled", "circle-off"}};
        } else if (picker->inherits("kImageAnnotator::FillModePicker")) {
            context = "kImageAnnotator::FillModePicker";
            entries = {{"Border and Fill", "fill-solid"}, {"Border and No Fill", "fill-outline"}, {"No Border and No Fill", "circle-off"}};
        } else if (picker->inherits("kImageAnnotator::ImageEffectPicker")) {
            context = "kImageAnnotator::ImageEffectPicker";
            entries = {{"No Effect", "circle-off"}, {"Drop Shadow", "layers-2"}, {"Grayscale", "contrast"},
                       {"Invert Color", "sun-moon"}, {"Border", "square"}};
        }
        const int index = menu->layout()->indexOf(row);
        if (!context || index < 0 || index >= entries.size() || menu->layout()->count() != entries.size()) return false;
        const QString text = translated(context, entries[index].first);
        const QString glyph = QLatin1String(entries[index].second);
        QPainter painter(row); painter.setRenderHint(QPainter::Antialiasing);
        paintSelection(painter, row, button->toolTip() == text, 7);
        const QColor ink = row->palette().color(row->isEnabled() ? QPalette::Active : QPalette::Disabled, QPalette::WindowText);
        const QRect symbol(5, (row->height()-20)/2, 20, 20);
        if (glyph.startsWith(QLatin1String("fill-"))) {
            painter.setPen(QPen(ink, 1.8)); painter.setBrush(glyph == QLatin1String("fill-solid") ? QBrush(ink) : QBrush(Qt::NoBrush));
            painter.drawRoundedRect(QRectF(symbol).adjusted(2, 4, -2, -4), 2, 2);
        } else icon(glyph).paint(&painter, symbol);
        painter.setPen(ink);
        painter.drawText(row->rect().adjusted(31, 0, -5, 0), Qt::AlignLeft | Qt::AlignVCenter, text);
        row->setProperty("annotationRoundedRow", true);
        return true;
    }
    void paintColorButton(QToolButton *button)
    {
        QPainter painter(button); painter.setRenderHint(QPainter::Antialiasing);
        paintSelection(painter, button, button->isChecked(), button->width()/2.0);
        const QColor ink = button->palette().color(QPalette::ButtonText);
        if (button->inherits("kColorPicker::ColorDialogButton")) {
            painter.setPen(Qt::NoPen); painter.setBrush(ink);
            for (int offset : {-5, 0, 5}) painter.drawEllipse(QPointF(button->width()/2.0 + offset, button->height()/2.0), 1.4, 1.4);
        } else {
            // The native tooltip is the exact #RRGGBB/#AARRGGBB value, including alpha.
            const QColor color(button->toolTip());
            const QRectF swatch = QRectF(button->rect()).adjusted(5, 5, -5, -5);
            QPainterPath shape; shape.addEllipse(swatch);
            painter.save(); painter.setClipPath(shape);
            painter.fillRect(swatch, Qt::white);
            for (int y = 0; y < button->height(); y += 5)
                for (int x = 0; x < button->width(); x += 5)
                    if ((x/5 + y/5) % 2) painter.fillRect(QRect(x, y, 5, 5), QColor(180, 180, 180));
            painter.fillRect(swatch, color); painter.restore();
            QColor edge = ink; edge.setAlpha(80);
            painter.setPen(QPen(edge, 1)); painter.setBrush(Qt::NoBrush); painter.drawPath(shape);
        }
        button->setProperty("annotationRoundedSwatch", true);
    }
    void roundColorPreview(QToolButton *button)
    {
        const QString key = QString::number(button->icon().cacheKey()) + '/' + QString::number(mScale);
        if (button->property("annotationColorPreviewKey").toString() == key) return;
        const QSize size(20, 20);
        QPixmap preview(size * mScale); preview.setDevicePixelRatio(mScale); preview.fill(Qt::transparent);
        QPainter painter(&preview);
        painter.setRenderHint(QPainter::SmoothPixmapTransform);
        // Retain the native icon's checkerboard and alpha representation.
        painter.drawPixmap(QRect(QPoint(), size), button->icon().pixmap(size, mScale));
        QPixmap mask(size * mScale); mask.setDevicePixelRatio(mScale); mask.fill(Qt::transparent);
        QPainter maskPainter(&mask); maskPainter.setRenderHint(QPainter::Antialiasing);
        maskPainter.setPen(Qt::NoPen); maskPainter.setBrush(Qt::white);
        maskPainter.drawEllipse(QRectF(0, 0, 20, 20)); maskPainter.end();
        painter.setCompositionMode(QPainter::CompositionMode_DestinationIn);
        painter.drawPixmap(QPoint(), mask); painter.end();
        button->setIcon(QIcon(preview));
        button->setProperty("annotationColorPreviewKey", QString::number(button->icon().cacheKey()) + '/' + QString::number(mScale));
    }
    static QString translated(const char *context, const char *text)
    {
        return QCoreApplication::translate(context, text);
    }
    static QString toolIcon(QAction *action)
    {
        if (action->shortcut().count() != 1) return {};
        const auto key = action->shortcut()[0];
        if (key.keyboardModifiers() != Qt::NoModifier) return {};
        switch (key.key()) {
        case Qt::Key_S: return QStringLiteral("mouse-pointer-2");
        case Qt::Key_U: return QStringLiteral("copy");
        case Qt::Key_A: return QStringLiteral("arrow-up-right");
        case Qt::Key_D: return QStringLiteral("move-up-right");
        case Qt::Key_L: return QStringLiteral("slash");
        case Qt::Key_P: return QStringLiteral("pencil");
        case Qt::Key_M: return QStringLiteral("highlighter");
        case Qt::Key_J: return QStringLiteral("rectangle-horizontal");
        case Qt::Key_K: return QStringLiteral("circle");
        case Qt::Key_T: return QStringLiteral("type");
        case Qt::Key_C: return QStringLiteral("message-square-text");
        case Qt::Key_H: return QStringLiteral("message-square-text");
        case Qt::Key_N: return QStringLiteral("list-ordered");
        case Qt::Key_O: return QStringLiteral("message-square");
        case Qt::Key_W: return QStringLiteral("message-square");
        case Qt::Key_B: return QStringLiteral("blend");
        case Qt::Key_X: return QStringLiteral("grid-2x2");
        case Qt::Key_R: return QStringLiteral("shapes");
        case Qt::Key_E: return QStringLiteral("circle");
        case Qt::Key_I: return QStringLiteral("sticker");
        default: return {};
        }
    }
    QIcon icon(const QString &name)
    {
        if (mIcons.contains(name)) return mIcons.value(name);
        QByteArray source;
        if (name != QLatin1String("actual-size")) {
            QFile file(QStringLiteral(":/annotation-icons/%1.svg").arg(name));
            if (!file.open(QIODevice::ReadOnly)) return {};
            source = file.readAll(); source.replace("stroke-width=\"2\"", "stroke-width=\"1.8\"");
        }
        QIcon result;
        for (auto mode : {QIcon::Normal, QIcon::Active, QIcon::Disabled, QIcon::Selected}) {
            for (auto state : {QIcon::Off, QIcon::On}) {
                const QColor color = mDialog->palette().color(mode == QIcon::Disabled ? QPalette::Disabled : QPalette::Active,
                    (state == QIcon::On || mode == QIcon::Selected) && mode != QIcon::Disabled ? QPalette::Highlight : QPalette::ButtonText);
                QByteArray svg = source; svg.replace("currentColor", color.name().toUtf8());
                QSvgRenderer renderer(svg);
                for (int side : {20, 24, 32}) {
                    QPixmap pix(QSize(side, side) * mScale); pix.setDevicePixelRatio(mScale); pix.fill(Qt::transparent);
                    QPainter painter(&pix); painter.setRenderHint(QPainter::Antialiasing);
                    if (name == QLatin1String("actual-size")) {
                        QFont font = mDialog->font(); font.setPixelSize(qRound(side * 0.58)); font.setWeight(QFont::DemiBold);
                        painter.setFont(font); painter.setPen(color); painter.drawText(QRect(0, 0, side, side), Qt::AlignCenter, QStringLiteral("1:1"));
                    } else renderer.render(&painter, QRectF(0, 0, side, side));
                    painter.end(); result.addPixmap(pix, mode, state);
                }
            }
        }
        mIcons.insert(name, result); return result;
    }
    void apply(QAction *action, const QString &name)
    {
        if (name.isEmpty()) return;
        const QIcon glyph = icon(name);
        if (action->icon().cacheKey() != glyph.cacheKey()) action->setIcon(glyph);
        action->setProperty("annotationIconName", name);
        // The library's QWidgetAction menu rows cache pixmaps separately.
        if (auto custom = qobject_cast<QWidgetAction *>(action); custom && custom->defaultWidget())
            for (auto label : custom->defaultWidget()->findChildren<QLabel *>())
                if (!label->pixmap().isNull()) apply(label, name);
    }
    void apply(QLabel *label, const QString &name)
    {
        if (name.isEmpty()) return;
        const QIcon glyph = icon(name);
        const QString key = name + '/' + mPaletteKey;
        if (label->property("annotationIconKey").toString() == key) return;
        label->setPixmap(glyph.pixmap(QSize(20, 20), mScale));
        label->setProperty("annotationIconKey", key);
        label->setProperty("annotationIconName", name);
    }
    void apply(QToolButton *button, const QString &name)
    {
        if (name.isEmpty()) return;
        const QIcon glyph = icon(name);
        if (button->icon().cacheKey() != glyph.cacheKey()) button->setIcon(glyph);
        button->setProperty("annotationIconName", name);
    }
    QString settingLabel(QLabel *label)
    {
        auto parent = label->parentWidget();
        if (!parent) return {};
        if (parent->inherits("kImageAnnotator::ZoomPicker")) return QStringLiteral("zoom-in");
        if (parent->inherits("kImageAnnotator::ImageEffectPicker")) return QStringLiteral("sparkles");
        if (parent->inherits("kImageAnnotator::FillModePicker")) return QStringLiteral("paint-bucket");
        if (parent->inherits("kImageAnnotator::StickerPicker")) return QStringLiteral("sticker");
        const QList<QPair<const char *, const char *>> labels = {
            {"Color", "paintbrush"}, {"Text Color", "type"}, {"Width", "sliders-horizontal"},
            {"Number Seed", "hash"}, {"Obfuscation Factor", "grid-2x2"}, {"Item Shadow", "layers-2"},
            {"Scale", "scaling"}, {"Opacity", "circle-percent"}};
        for (const auto &entry : labels)
            if (label->toolTip() == translated("kImageAnnotator::AnnotationItemSettings", entry.first)) return QLatin1String(entry.second);
        return {};
    }
    void refresh()
    {
        mRefreshing = true;
        mScale = mDialog->devicePixelRatioF();
        const QString key = QString::number(mDialog->palette().cacheKey()) + '/' + QString::number(mScale);
        if (key != mPaletteKey) { mIcons.clear(); mPaletteKey = key; }
        auto widgets = mDialog->findChildren<QWidget *>();
        mTopMenus.clear(); mMenuAnchors.clear();
        for (auto action : mDialog->findChildren<QAction *>())
            apply(action, action->property("annotationToolbarIcon").toString());
        if (auto top = mDialog->findChild<QWidget *>(QStringLiteral("annotationItemSettings"))) {
            for (auto button : top->findChildren<QToolButton *>())
                if (button->menu()) { mTopMenus.append(button->menu()); mMenuAnchors.insert(button->menu(), button); }
            for (auto combo : top->findChildren<QComboBox *>()) {
                auto view = combo->view();
                auto popup = view->window();
                if (popup != mDialog) {
                    mTopMenus.append(popup); mMenuAnchors.insert(popup, combo);
                    view->setFrameShape(QFrame::NoFrame);
                }
            }
        }
        if (auto removal = mDialog->findChild<QToolButton *>(QStringLiteral("annotationRemovalTools"))) {
            mTopMenus.append(removal->menu()); mMenuAnchors.insert(removal->menu(), removal);
        }
        for (auto menu : mTopMenus) {
            if (!menu) continue;
            if (auto layout = menu->layout()) {
                if (!menu->property("annotationMenuMargins").isValid())
                    menu->setProperty("annotationMenuMargins", QVariant::fromValue(layout->contentsMargins()));
                const auto margins = menu->property("annotationMenuMargins").value<QMargins>();
                layout->setContentsMargins(margins.left()+6, margins.top()+6, margins.right()+6, margins.bottom()+8);
            } else menu->setContentsMargins(6, 6, 6, 8);
        }
        // kColorPicker 0.3 can create parentless menus. Discover them through
        // their buttons instead of changing the library's ownership.
        mColorMenus.clear();
        for (auto widget : widgets) {
            auto button = qobject_cast<QToolButton *>(widget);
            if (!button || !button->menu() || !button->menu()->inherits("kColorPicker::PopupMenu")) continue;
            mColorMenus.append(button->menu());
        }
        for (auto menu : mColorMenus) {
            if (!widgets.contains(menu)) widgets.append(menu);
            for (auto child : menu->findChildren<QWidget *>()) if (!widgets.contains(child)) widgets.append(child);
        }
        for (auto widget : widgets) {
            if (widget->inherits("kImageAnnotator::AnnotationView")) {
                if (auto view = qobject_cast<QGraphicsView *>(widget)) {
                    // Match the solid sidebar tool buttons. Keep this on the
                    // view so the backdrop never becomes part of the image.
                    QColor backdrop = widget->palette().color(QPalette::Base);
                    backdrop.setAlpha(255);
                    if (view->backgroundBrush() != QBrush(backdrop)) view->setBackgroundBrush(backdrop);
                }
            }
            if ((widget->inherits("kImageAnnotator::ListMenu") || widget->inherits("kColorPicker::PopupMenu")) && widget->layout()) {
                // Match the native menu's shadow gutter and inner padding.
                const int x = widget->style()->pixelMetric(QStyle::PM_MenuHMargin, nullptr, widget);
                const int y = widget->style()->pixelMetric(QStyle::PM_MenuVMargin, nullptr, widget);
                widget->layout()->setContentsMargins(x+6, y+6, x+6, y+8);
                widget->layout()->setSpacing(3);
            }
            if (widget->inherits("kImageAnnotator::ListMenuItem")) widget->clearMask();
            if (widget->inherits("kColorPicker::AbstractPopupMenuButton")) widget->setFixedSize(30, 30);
            if (widget->inherits("kImageAnnotator::ToolPicker")) {
                const QColor accent = mDialog->palette().color(QPalette::Active, QPalette::Highlight);
                const QString style = QStringLiteral("QToolButton { background: palette(base); border: none; border-radius: 10px; padding: 2px; margin: 3px; }"
                    "QToolButton[popupMode=\"1\"] { padding-right: 14px; }"
                    "QToolButton::menu-button { border: none; width: 12px; }"
                    "QToolButton:checked { background: rgba(%1,%2,%3,42); }"
                    "QToolButton:hover:!checked { background: rgba(%1,%2,%3,18); }"
                    "QToolButton:focus { background: rgba(%1,%2,%3,36); }"
                    "QToolButton:pressed { background: rgba(%1,%2,%3,52); }")
                    .arg(accent.red()).arg(accent.green()).arg(accent.blue());
                if (widget->styleSheet() != style) widget->setStyleSheet(style);
                widget->setFixedWidth(44);
                for (auto button : widget->findChildren<QToolButton *>(QString(), Qt::FindDirectChildrenOnly))
                    button->setFixedSize(44, 44);
                if (widget->layout()) {
                    widget->layout()->setContentsMargins(0, 0, 0, 0);
                    widget->setMinimumHeight(widget->layout()->heightForWidth(44));
                }
                if (auto parent = widget->parentWidget())
                    if (auto scroll = qobject_cast<QScrollArea *>(parent->parentWidget()))
                        scroll->setAlignment(Qt::AlignHCenter | Qt::AlignTop);
                for (auto action : widget->findChildren<QAction *>()) apply(action, toolIcon(action));
            } else if (widget->inherits("kImageAnnotator::ZoomPicker")) {
                for (auto action : widget->findChildren<QAction *>()) {
                    if (action->shortcut() == QKeySequence(Qt::CTRL | Qt::Key_0)) apply(action, QStringLiteral("actual-size"));
                    if (action->shortcut() == QKeySequence(Qt::CTRL | Qt::Key_F)) apply(action, QStringLiteral("scan"));
                }
            }
            if (auto label = qobject_cast<QLabel *>(widget)) apply(label, settingLabel(label));
            if (auto button = qobject_cast<QAbstractButton *>(widget)) softenButton(button);
            if (auto spin = qobject_cast<QAbstractSpinBox *>(widget)) softenNumericControl(spin);
            if (auto button = qobject_cast<QToolButton *>(widget)) {
                apply(button, button->property("annotationToolbarIcon").toString());
                if (button->inherits("kColorPicker::KColorPicker")) roundColorPreview(button);
                auto parent = button->parentWidget();
                if (!parent || !QByteArray(parent->metaObject()->className()).startsWith("kImageAnnotator::")) continue;
                button->setIconSize(QSize(20, 20));
                if (parent->inherits("kImageAnnotator::FontPicker")) {
                    for (const auto &entry : {qMakePair("Bold", "bold"), qMakePair("Italic", "italic"), qMakePair("Underline", "underline")})
                        if (button->toolTip() == translated("kImageAnnotator::FontPicker", entry.first)) apply(button, QLatin1String(entry.second));
                }
                if (parent->inherits("kImageAnnotator::BoolPicker"))
                    apply(button, button->toolTip() == translated("kImageAnnotator::BoolPicker", "Enabled") ? QStringLiteral("check") : QStringLiteral("circle-off"));
                if (parent->inherits("kImageAnnotator::ImageEffectPicker")) {
                    for (const auto &entry : {qMakePair("No Effect", "circle-off"), qMakePair("Drop Shadow", "layers-2"),
                         qMakePair("Grayscale", "contrast"), qMakePair("Invert Color", "sun-moon"), qMakePair("Border", "square")})
                        if (button->toolTip() == translated("kImageAnnotator::ImageEffectPicker", entry.first)) apply(button, QLatin1String(entry.second));
                }
            }
        }
        // QPushButton and QToolButton have different native size hints. Use
        // the history controls' height for the entire footer action row.
        auto footer = mDialog->findChild<QWidget *>(QStringLiteral("annotationFooter"));
        auto history = mDialog->findChild<QWidget *>(QStringLiteral("annotationHistoryControls"));
        auto undo = mDialog->findChild<QToolButton *>(QStringLiteral("annotationUndo"));
        if (footer && history && undo) {
            const int height = qMax(34, undo->sizeHint().height());
            for (auto button : history->findChildren<QToolButton *>()) button->setFixedHeight(height);
            if (auto buttons = footer->findChild<QDialogButtonBox *>())
                for (auto button : buttons->buttons()) button->setFixedHeight(height);
        }
        mRefreshing = false;
    }
    QDialog *mDialog;
    QList<QPointer<QMenu>> mColorMenus;
    QList<QPointer<QWidget>> mTopMenus;
    QHash<QWidget *, QPointer<QWidget>> mMenuAnchors;
    QHash<QString, QIcon> mIcons;
    QString mPaletteKey;
    qreal mScale = 1;
    bool mPending = false, mRefreshing = false;
};
} // namespace Gwenview
