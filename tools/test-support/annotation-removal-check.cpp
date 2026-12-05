// SPDX-License-Identifier: GPL-2.0-or-later
#include <kImageAnnotator/KImageAnnotator.h>
#include <src/annotations/core/AnnotationArea.h>
#include <src/annotations/items/AnnotationPen.h>
#include <src/annotations/items/AnnotationImage.h>
#include <src/annotations/items/AnnotationSticker.h>
#include <src/annotations/items/AnnotationText.h>
#include <src/annotations/properties/AnnotationPathProperties.h>
#include <src/annotations/properties/AnnotationStickerProperties.h>
#include <QApplication>
#include <QGraphicsView>
#include <cstdio>
#include <cstdlib>
using namespace kImageAnnotator;
static void require(bool condition, const char *message) {
    if (!condition) { fprintf(stderr, "FAIL: %s\n", message); std::exit(1); }
}
static QPainterPath circle(const QPointF &point, qreal radius) {
    QPainterPath path; path.addEllipse(point, radius, radius); return path;
}
int main(int argc, char **argv) {
    QApplication app(argc, argv);
    KImageAnnotator editor;
    QPixmap base(240, 180); base.fill(Qt::white); editor.loadImage(base);
    auto area = editor.findChild<AnnotationArea *>();
    if (!area) for (auto view : editor.findChildren<QGraphicsView *>())
        if ((area = qobject_cast<AnnotationArea *>(view->scene()))) break;
    require(area, "native annotation area exists");
    auto properties = PathPropertiesPtr::create(QColor(Qt::red), 10);
    properties->setShadowEnabled(false); properties->setOpacity(1); properties->setSmoothPathEnabled(false);
    auto pen = new AnnotationPen(QPointF(30, 50), properties);
    pen->init(); pen->addPoint(QPointF(200, 50), false); pen->finish(); area->addAnnotationItem(pen);
    auto original = editor.image();
    require(original.pixelColor(110, 50).red() > 240 && original.pixelColor(110, 50).green() < 20, "native image export contains pen stroke");
    area->beginErasing(); area->eraseAnnotations(circle(QPointF(110, 50), 12)); area->endErasing();
    auto erased = editor.image();
    require(erased.pixelColor(110, 50) == QColor(Qt::white) && erased.pixelColor(50, 50).green() < 20,
            "saved image contains erased gap and preserves remaining stroke");
    editor.undoAction()->trigger(); require(editor.image() == original, "eraser undo restores exact exported pixels");
    editor.redoAction()->trigger(); require(editor.image() == erased, "eraser redo restores exact exported pixels");
    const auto mask = pen->eraseMask();
    pen->setPosition(pen->position()+QPointF(0, 40));
    require(!pen->shape().contains(QPointF(110, 90)) && pen->shape().contains(QPointF(50, 90)), "erased gap follows moved stroke");
    pen->scale(0.8, 1.0);
    const auto mappedHole = pen->eraseTransform().map(mask).boundingRect().center();
    require(!pen->shape().contains(mappedHole), "erased gap follows resized stroke");
    auto duplicate = new AnnotationPen(*pen); duplicate->init();
    require(duplicate->eraseMask() == mask && duplicate->shape() == pen->shape(), "duplicating a stroke preserves its erasure");
    delete duplicate;
    pen->setPosition(pen->position()-QPointF(0,40));
    area->beginErasing(); area->eraseAnnotations(circle(QPointF(45,50),8)); area->endErasing(true);
    require(pen->eraseMask() == mask, "canceling an eraser gesture restores the previous mask");
    editor.undoAction()->trigger();
    const auto withoutMask = pen->shape();
    // A miss must leave redo available and not create an empty command.
    area->beginErasing(); area->eraseAnnotations(circle(QPointF(220,160),5)); area->endErasing();
    require(editor.redoAction()->isEnabled() && pen->shape() == withoutMask, "erasing empty space leaves history intact");
    editor.redoAction()->trigger();
    area->removeAnnotationAt(QPointF(45,50)); require(!pen->scene(), "Scissors removes the complete stroke");
    editor.undoAction()->trigger(); require(pen->scene() == area && pen->eraseMask() == mask, "undo restores a cut element and its erasure");

    QPixmap tile(60,60); tile.fill(Qt::blue);
    auto imageProperties = PropertiesPtr::create(QColor(Qt::blue), 0);
    imageProperties->setOpacity(1); imageProperties->setShadowEnabled(false);
    auto image = new AnnotationImage(QPointF(120,100), tile, imageProperties); image->init(); area->addAnnotationItem(image);
    area->beginErasing(); area->eraseAnnotations(circle(QPointF(150,130),10)); area->endErasing();
    auto imageErased = editor.image();
    require(imageErased.pixelColor(150,130) == QColor(Qt::white) && imageErased.pixelColor(130,110) == QColor(Qt::blue),
            "eraser clips inserted image pixels without erasing the underlying photograph");
    auto stickerProperties = StickerPropertiesPtr::create();
    stickerProperties->setColor(Qt::black); stickerProperties->setTextColor(Qt::black); stickerProperties->setWidth(0);
    stickerProperties->setOpacity(1); stickerProperties->setShadowEnabled(false); stickerProperties->setFillType(FillModes::BorderAndFill);
    stickerProperties->setScaling(1); stickerProperties->setPath(QStringLiteral(":/stickers/grinning_face_with_big_eyes.svg"));
    auto sticker = new AnnotationSticker(QPointF(60,125), stickerProperties); sticker->init(); area->addAnnotationItem(sticker);
    const auto center = sticker->boundingRect().center();
    area->beginErasing(); area->eraseAnnotations(circle(center,8)); area->endErasing();
    require(editor.image().pixelColor(center.toPoint()) == QColor(Qt::white), "eraser clips sticker artwork in saved image");
    KImageAnnotator textEditor; textEditor.loadImage(base);
    AnnotationArea *textArea = nullptr;
    for (auto view : textEditor.findChildren<QGraphicsView *>())
        if ((textArea = qobject_cast<AnnotationArea *>(view->scene()))) break;
    require(textArea, "text test has a native area");
    auto textProperties = TextPropertiesPtr::create(QColor(Qt::black), 0);
    textProperties->setOpacity(1); textProperties->setShadowEnabled(false);
    textProperties->setTextColor(Qt::black); textProperties->setFillType(FillModes::NoBorderAndNoFill);
    QFont font; font.setPixelSize(32); textProperties->setFont(font);
    auto text = new AnnotationText(QPointF(20,20), textProperties); text->init(); textArea->addAnnotationItem(text);
    TextHandlerItem *handler = nullptr;
    for (auto child : text->childItems()) if ((handler = dynamic_cast<TextHandlerItem *>(child))) break;
    require(handler, "native text child exists"); handler->setPlainText(QStringLiteral("HELLO")); text->disableEditing();
    const auto textOriginal = textEditor.image();
    QPainterPath textCut; textCut.addRect(QRectF(20,20,50,60));
    textArea->beginErasing(); textArea->eraseAnnotations(textCut); textArea->endErasing();
    const auto textErased = textEditor.image();
    int changedText = 0, retainedText = 0;
    for (int y=20; y<80; ++y) for (int x=20; x<170; ++x) {
        if (x<69) {
            if (textOriginal.pixelColor(x,y) != QColor(Qt::white)) ++changedText;
            require(textErased.pixelColor(x,y) == QColor(Qt::white), "erasure clips native child text during image export");
        } else if (x>71 && textErased.pixelColor(x,y) != QColor(Qt::white)) ++retainedText;
    }
    require(changedText>0 && retainedText>0, "text eraser removes some letters and preserves the rest");
    textEditor.undoAction()->trigger(); require(textEditor.image() == textOriginal, "text erasure undo restores exported pixels");
    fprintf(stderr,"PASS: removal export, move, resize, duplicate, cancel, miss, cut, image, sticker and text regressions\n");
}
