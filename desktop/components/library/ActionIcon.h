// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <QQuickPaintedItem>
#include <QIcon>
#include <QPainter>
// Action glyphs preserve the icon theme's silhouette, with explicit palette ink.
// This also supports light and dark specimens in the same application window.
class ComponentActionIcon : public QQuickPaintedItem {
    Q_OBJECT
    Q_PROPERTY(QString name READ name WRITE setName NOTIFY nameChanged)
    Q_PROPERTY(QColor color READ color WRITE setColor NOTIFY colorChanged)
public:
    explicit ComponentActionIcon(QQuickItem *parent=nullptr):QQuickPaintedItem(parent){setAntialiasing(true);}
    QString name() const{return m_name;}
    QColor color() const{return m_color;}
    void setName(const QString &v){if(v==m_name)return;m_name=v;update();Q_EMIT nameChanged();}
    void setColor(const QColor &v){if(v==m_color)return;m_color=v;update();Q_EMIT colorChanged();}
    void paint(QPainter *painter) override {
        auto image=QIcon::fromTheme(m_name).pixmap(QSize(qMax(1,qRound(width()*2)),qMax(1,qRound(height()*2)))).toImage().convertToFormat(QImage::Format_ARGB32_Premultiplied);
        if(image.isNull())return;
        QPainter ink(&image);ink.setCompositionMode(QPainter::CompositionMode_SourceIn);ink.fillRect(image.rect(),m_color);ink.end();
        painter->setRenderHint(QPainter::SmoothPixmapTransform);painter->drawImage(boundingRect(),image);
    }
Q_SIGNALS:
    void nameChanged();
    void colorChanged();
private:
    QString m_name;
    QColor m_color=Qt::black;
};
