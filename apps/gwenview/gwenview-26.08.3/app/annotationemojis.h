// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <config-gwenview.h>
#include <QAbstractListModel>
#include <QCache>
#include <QFile>
#include <QGridLayout>
#include <QGraphicsOpacityEffect>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QKeyEvent>
#include <QLabel>
#include <QLineEdit>
#include <QMenu>
#include <QListView>
#include <QSignalBlocker>
#include <QStyledItemDelegate>
#include <QPainter>
#include <QAbstractScrollArea>
#include <QScrollBar>
#include <QTimer>
#include <QToolButton>
#include <QVBoxLayout>
#include <KLocalizedString>
#ifdef KIMAGEANNOTATOR_FOUND
#include <kImageAnnotator/KImageAnnotator.h>
#endif

namespace Gwenview {
// Fade the actual viewport content, preserving translucent menu materials.
class AnnotationEmojiFade : public QObject
{
public:
    explicit AnnotationEmojiFade(QAbstractScrollArea *scroll) : QObject(scroll), mScroll(scroll)
    {
        mEffect = new QGraphicsOpacityEffect(scroll->viewport());
        mEffect->setOpacity(1);
        scroll->viewport()->setGraphicsEffect(mEffect);
        scroll->viewport()->installEventFilter(this);
        connect(scroll->verticalScrollBar(), &QScrollBar::valueChanged, this, [this] { updateMask(); });
        connect(scroll->verticalScrollBar(), &QScrollBar::rangeChanged, this, [this] { updateMask(); });
        updateMask();
    }
protected:
    bool eventFilter(QObject *, QEvent *event) override
    {
        if (event->type() == QEvent::Resize || event->type() == QEvent::Show) updateMask();
        return false;
    }
private:
    void updateMask()
    {
        const auto bar = mScroll->verticalScrollBar();
        const int height = qMax(1, mScroll->viewport()->height());
        const int top = qMin(qMin(28, height/3), bar->value()-bar->minimum());
        const int bottom = qMin(qMin(28, height/3), bar->maximum()-bar->value());
        mEffect->setEnabled(top > 0 || bottom > 0);
        QLinearGradient mask(0, 0, 0, height);
        mask.setColorAt(0, QColor(0, 0, 0, top ? 0 : 255));
        if (top) mask.setColorAt(qreal(top)/height, Qt::black);
        if (bottom) mask.setColorAt(1.0-qreal(bottom)/height, Qt::black);
        mask.setColorAt(1, QColor(0, 0, 0, bottom ? 0 : 255));
        mEffect->setOpacityMask(QBrush(mask));
    }
    QAbstractScrollArea *mScroll;
    QGraphicsOpacityEffect *mEffect;
};

class AnnotationEmojiMenu : public QMenu
{
public:
    using QMenu::QMenu;
    QSize sizeHint() const override { return QSize(396, 440); }
};
// Metadata is cheap; SVG icons are loaded only for visible cells and retained
// in a bounded cache. No QWidget is constructed for each catalog entry.
class AnnotationEmojiModel : public QAbstractListModel
{
public:
    struct Entry { QString name, keywords, path; QIcon icon; };
    explicit AnnotationEmojiModel(QGridLayout *defaults, QObject *parent) : QAbstractListModel(parent)
    {
        for (int i = 0; i < defaults->count(); ++i) {
            auto button = qobject_cast<QToolButton *>(defaults->itemAt(i)->widget());
            mEntries.append({button->toolTip(), button->toolTip(), {}, button->icon()});
        }
        // Reopening Annotate reuses parsed metadata, but no editor widgets.
        static const QList<Entry> catalog = [] {
            QList<Entry> result;
            QFile file(QStringLiteral(":/annotation-emoji/catalog.json"));
            if (!file.open(QIODevice::ReadOnly)) return result;
            const auto entries = QJsonDocument::fromJson(file.readAll()).object().value(QStringLiteral("entries")).toArray();
            result.reserve(entries.size());
            for (const auto value : entries) {
                const auto entry = value.toObject();
                const auto name = entry.value(QStringLiteral("name")).toString();
                result.append({name, name + ' ' + entry.value(QStringLiteral("category")).toString()
                    + ' ' + entry.value(QStringLiteral("emoji")).toString(),
                    QStringLiteral(":/annotation-emoji/") + entry.value(QStringLiteral("file")).toString(), {}});
            }
            return result;
        }();
        mEntries.append(catalog);
        filter({});
    }
    int rowCount(const QModelIndex &parent = {}) const override { return parent.isValid() ? 0 : mVisible.size(); }
    QVariant data(const QModelIndex &index, int role) const override
    {
        if (!index.isValid() || index.row() >= mVisible.size()) return {};
        const int row = mVisible[index.row()];
        const auto &entry = mEntries[row];
        if (role == Qt::ToolTipRole || role == Qt::AccessibleTextRole) return entry.name;
        if (role == Qt::UserRole) return row;
        if (role == Qt::DecorationRole) {
            if (entry.path.isEmpty()) return entry.icon;
            auto icon = mIcons.object(row);
            if (!icon) { icon = new QIcon(entry.path); mIcons.insert(row, icon); }
            return *icon;
        }
        return {};
    }
    const Entry &entry(int row) const { return mEntries[row]; }
    QModelIndex visibleIndex(int row) const { return index(mVisible.indexOf(row)); }
    void filter(const QString &query)
    {
        beginResetModel(); mVisible.clear();
        const auto words = query.simplified().split(' ', Qt::SkipEmptyParts);
        for (int i = 0; i < mEntries.size(); ++i) {
            bool match = true;
            for (const auto &word : words)
                if (!mEntries[i].keywords.contains(word, Qt::CaseInsensitive)) { match = false; break; }
            if (match) mVisible.append(i);
        }
        endResetModel();
    }
private:
    QList<Entry> mEntries;
    QList<int> mVisible;
    mutable QCache<int, QIcon> mIcons{128};
};

class AnnotationEmojiDelegate : public QStyledItemDelegate
{
public:
    using QStyledItemDelegate::QStyledItemDelegate;
    QSize sizeHint(const QStyleOptionViewItem &, const QModelIndex &) const override { return QSize(44, 44); }
    void paint(QPainter *painter, const QStyleOptionViewItem &option, const QModelIndex &index) const override
    {
        painter->save(); painter->setRenderHint(QPainter::Antialiasing);
        const bool selected = option.state & QStyle::State_Selected;
        const bool active = selected || (option.state & (QStyle::State_MouseOver | QStyle::State_HasFocus));
        QColor fill = option.palette.color(QPalette::Highlight); fill.setAlpha(selected ? 48 : 26);
        QColor edge = option.palette.color(QPalette::Highlight); edge.setAlpha(120);
        painter->setPen(selected ? QPen(edge, 1) : QPen(Qt::NoPen));
        painter->setBrush(active ? QBrush(fill) : QBrush(Qt::NoBrush));
        painter->drawRoundedRect(QRectF(option.rect).adjusted(3, 3, -3, -3), 9, 9);
        qvariant_cast<QIcon>(index.data(Qt::DecorationRole)).paint(painter,
            QRect(option.rect.center() - QPoint(14, 14), QSize(28, 28)));
        painter->restore();
    }
};

class AnnotationEmojiPicker : public QObject
{
public:
    explicit AnnotationEmojiPicker(QWidget *canvas) : QObject(canvas)
    {
#ifdef KIMAGEANNOTATOR_FOUND
        mAnnotator = qobject_cast<kImageAnnotator::KImageAnnotator *>(canvas);
        if (!mAnnotator) return;
        for (auto button : canvas->window()->findChildren<QToolButton *>())
            if (button->parentWidget()->inherits("kImageAnnotator::StickerPicker") && button->menu()) { mPicker = button; break; }
        if (!mPicker) return;
        mGrid = qobject_cast<QGridLayout *>(mPicker->menu()->layout());
        if (!mGrid) return;
        mDefaults = mGrid->count();
        mModel = new AnnotationEmojiModel(mGrid, this);
        // The original hidden menu retains native values and selection signals.
        // Only defaults and stickers actually used in this editor need buttons.
        mMenu = new AnnotationEmojiMenu(mPicker);
        mPicker->setMenu(mMenu);
        mMenu->setObjectName(QStringLiteral("annotationEmojiMenu"));
        mMenu->setFixedSize(396, 440);
        auto column = new QVBoxLayout(mMenu); column->setContentsMargins(12, 12, 12, 12); column->setSpacing(8);
        mSearch = new QLineEdit(mMenu); mSearch->setObjectName(QStringLiteral("annotationEmojiSearch"));
        mSearch->setPlaceholderText(i18n("Search emoji…")); mSearch->setAccessibleName(i18n("Search emoji"));
        mSearch->setClearButtonEnabled(true); mSearch->setFixedHeight(34); mSearch->installEventFilter(this);
        column->addWidget(mSearch);
        mView = new QListView(mMenu); mView->setObjectName(QStringLiteral("annotationEmojiScroll"));
        mView->setAccessibleName(i18n("Emoji"));
        mView->setModel(mModel); mView->setItemDelegate(new AnnotationEmojiDelegate(mView));
        mView->setViewMode(QListView::IconMode); mView->setResizeMode(QListView::Adjust);
        mView->setMovement(QListView::Static); mView->setUniformItemSizes(true);
        mView->setGridSize(QSize(44, 44)); mView->setIconSize(QSize(28, 28));
        mView->setSelectionMode(QAbstractItemView::SingleSelection);
        mView->setEditTriggers(QAbstractItemView::NoEditTriggers); mView->setMouseTracking(true);
        mView->setVerticalScrollMode(QAbstractItemView::ScrollPerPixel);
        mView->setFrameShape(QFrame::NoFrame); mView->setHorizontalScrollBarPolicy(Qt::ScrollBarAlwaysOff);
        mView->setAutoFillBackground(false); mView->viewport()->setAutoFillBackground(false);
        mView->installEventFilter(this); column->addWidget(mView, 1);
        connect(mView, &QListView::clicked, this, [this](const QModelIndex &index) { select(index); });
        new AnnotationEmojiFade(mView);
        mCount = new QLabel(mMenu); mCount->setObjectName(QStringLiteral("annotationEmojiCount")); column->addWidget(mCount);
        auto credit = new QLabel(QStringLiteral("<a href=\"https://github.com/jdecked/twemoji\">Twemoji</a> · <a href=\"https://creativecommons.org/licenses/by/4.0/\">CC BY 4.0</a>"), mMenu);
        credit->setOpenExternalLinks(true); column->addWidget(credit);
        mFilter.setSingleShot(true); mFilter.setInterval(100);
        connect(mSearch, &QLineEdit::textChanged, this, [this] { mFilter.start(); });
        connect(&mFilter, &QTimer::timeout, this, [this] { filter(); });
        connect(mMenu, &QMenu::aboutToShow, this, [this] {
            syncSelection();
            QTimer::singleShot(0, this, [this] { mSearch->setFocus(); mSearch->selectAll(); });
        });
        filter();
#endif
    }
protected:
    bool eventFilter(QObject *object, QEvent *event) override
    {
        if (event->type() == QEvent::KeyPress) {
            const auto key = static_cast<QKeyEvent *>(event)->key();
            if (key == Qt::Key_Escape) { mMenu->close(); return true; }
            if (object == mView && (key == Qt::Key_Return || key == Qt::Key_Enter || key == Qt::Key_Space)) {
                select(mView->currentIndex()); return true;
            }
            if (object == mSearch && (key == Qt::Key_Return || key == Qt::Key_Enter || key == Qt::Key_Down)) {
                mFilter.stop(); filter();
                if (mModel->rowCount()) {
                    const auto first = mModel->index(0);
                    if (key == Qt::Key_Down) { mView->setCurrentIndex(first); mView->setFocus(); }
                    else select(first);
                }
                return true;
            }
        }
        return false;
    }
private:
    void select(const QModelIndex &index)
    {
#ifdef KIMAGEANNOTATOR_FOUND
        if (!index.isValid()) return;
        const int row = index.data(Qt::UserRole).toInt();
        int nativeIndex = row;
        if (row >= mDefaults) {
            if (!mUsedRows.contains(row)) {
                mUsedRows.append(row);
                QStringList paths;
                for (const int used : mUsedRows) paths.append(mModel->entry(used).path);
                // Rebuilding the small native pool selects its first default.
                // Suppress that transient change so the edited item gets exactly
                // one final sticker change and one corresponding undo command.
                const QSignalBlocker blocker(mPicker->parentWidget());
                mAnnotator->setStickers(paths, true);
                for (int i = 0; i < mUsedRows.size(); ++i) {
                    auto button = qobject_cast<QToolButton *>(mGrid->itemAt(mDefaults+i)->widget());
                    button->setToolTip(mModel->entry(mUsedRows[i]).name);
                }
            }
            nativeIndex = mDefaults + mUsedRows.indexOf(row);
        }
        auto button = qobject_cast<QToolButton *>(mGrid->itemAt(nativeIndex)->widget());
        button->click(); mMenu->close();
#endif
    }
    void syncSelection()
    {
        for (int i = 0; i < mGrid->count(); ++i) {
            auto button = qobject_cast<QToolButton *>(mGrid->itemAt(i)->widget());
            if (!button->isChecked()) continue;
            const int row = i < mDefaults ? i : mUsedRows[i-mDefaults];
            mView->setCurrentIndex(mModel->visibleIndex(row));
            break;
        }
    }
    void filter()
    {
        mModel->filter(mSearch->text());
        mCount->setText(mModel->rowCount() ? i18n("%1 emoji", mModel->rowCount()) : i18n("No matching emoji"));
        syncSelection(); mView->verticalScrollBar()->setValue(0);
    }
#ifdef KIMAGEANNOTATOR_FOUND
    kImageAnnotator::KImageAnnotator *mAnnotator = nullptr;
#endif
    QToolButton *mPicker = nullptr;
    QMenu *mMenu = nullptr;
    QGridLayout *mGrid = nullptr;
    QLineEdit *mSearch = nullptr;
    QListView *mView = nullptr;
    AnnotationEmojiModel *mModel = nullptr;
    QLabel *mCount = nullptr;
    QList<int> mUsedRows;
    int mDefaults = 0;
    QTimer mFilter;
};
} // namespace Gwenview
