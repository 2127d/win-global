// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <QQuickPaintedItem>
#include <QImageReader>
#include <QPainter>
#include <QPainterPath>
#include <QUrl>

// Local theme artwork, clipped as one antialiased surface in both renderers.
class ComponentRoundedPreview : public QQuickPaintedItem {
    Q_OBJECT
    Q_PROPERTY(QUrl source READ source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(QUrl secondarySource READ secondarySource WRITE setSecondarySource NOTIFY sourceChanged)
    Q_PROPERTY(QSize sourceSize READ sourceSize WRITE setSourceSize NOTIFY sourceChanged)
    Q_PROPERTY(qreal radius READ radius WRITE setRadius NOTIFY appearanceChanged)
    Q_PROPERTY(QColor backgroundColor READ backgroundColor WRITE setBackgroundColor NOTIFY appearanceChanged)
    Q_PROPERTY(bool ready READ ready NOTIFY sourceChanged)
public:
    explicit ComponentRoundedPreview(QQuickItem *parent=nullptr) : QQuickPaintedItem(parent) { setAntialiasing(true); }
    QUrl source() const { return m_source; }
    QUrl secondarySource() const { return m_secondary; }
    QSize sourceSize() const { return m_sourceSize; }
    void setSourceSize(const QSize &value) { if(value==m_sourceSize)return; m_sourceSize=value; m_image=read(m_source); m_secondImage=read(m_secondary); update(); Q_EMIT sourceChanged(); }
    qreal radius() const { return m_radius; }
    QColor backgroundColor() const { return m_background; }
    bool ready() const { return !m_image.isNull(); }
    void setSource(const QUrl &value) { if(value==m_source)return; m_source=value; m_image=read(value); update(); Q_EMIT sourceChanged(); }
    void setSecondarySource(const QUrl &value) { if(value==m_secondary)return; m_secondary=value; m_secondImage=read(value); update(); Q_EMIT sourceChanged(); }
    void setRadius(qreal value) { value=qMax(0.,value); if(value==m_radius)return; m_radius=value; update(); Q_EMIT appearanceChanged(); }
    void setBackgroundColor(const QColor &value) { if(value==m_background)return; m_background=value; update(); Q_EMIT appearanceChanged(); }
    void paint(QPainter *painter) override {
        if(width()<=0 || height()<=0)return;
        painter->setRenderHint(QPainter::Antialiasing);
        painter->setRenderHint(QPainter::SmoothPixmapTransform);
        QPainterPath outer; outer.addRoundedRect(boundingRect(),m_radius,m_radius);
        painter->fillPath(outer,m_background);
        draw(painter,m_image,outer,false);
        if(!m_secondImage.isNull())draw(painter,m_secondImage,outer,true);
    }
Q_SIGNALS:
    void sourceChanged();
    void appearanceChanged();
private:
    QImage read(const QUrl &url) const {
        const QString path=url.isLocalFile() ? url.toLocalFile() : url.scheme()==QLatin1String("qrc") ? QLatin1Char(':')+url.path() : url.scheme().isEmpty() && url.path().startsWith(QLatin1Char('/')) ? url.path() : QString();
        if(path.isEmpty())return {};
        QImageReader reader(path);reader.setAutoTransform(true);
        const QSize original=reader.size();
        if(original.isValid() && m_sourceSize.isValid() && (original.width()>m_sourceSize.width() || original.height()>m_sourceSize.height())) reader.setScaledSize(original.scaled(m_sourceSize,Qt::KeepAspectRatio));
        return reader.read();
    }
    void draw(QPainter *painter,const QImage &image,const QPainterPath &outer,bool second) {
        if(image.isNull())return;
        const QSizeF size=QSizeF(image.size()).scaled(boundingRect().size(),Qt::KeepAspectRatio);
        const QRectF destination(QPointF((width()-size.width())/2,(height()-size.height())/2),size);
        QPainterPath rounded;rounded.addRoundedRect(destination,m_radius,m_radius);
        auto shape=outer.intersected(rounded);
        if(second){QPainterPath half;half.addRect(QRectF(width()/2,0,width()/2,height()));shape=shape.intersected(half);}
        QBrush brush(image);QTransform transform;
        transform.translate(destination.x(),destination.y());transform.scale(destination.width()/image.width(),destination.height()/image.height());brush.setTransform(transform);
        painter->fillPath(shape,brush);
    }
    QSize m_sourceSize{1600,1000};
    QUrl m_source,m_secondary;
    QImage m_image,m_secondImage;
    QColor m_background=Qt::transparent;
    qreal m_radius=12;
};
