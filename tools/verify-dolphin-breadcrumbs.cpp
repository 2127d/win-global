// SPDX-License-Identifier: MIT
// Exercise real KIO breadcrumb widgets through the compiled Sequoia style.
#include <QApplication>
#include <QStyleFactory>
#include <QStyle>
#include <QVBoxLayout>
#include <QMainWindow>
#include <QToolBar>
#include <QSplitter>
#include <QPainter>
#include <QStyleOptionToolBar>
#include <QImage>
#include <QFile>
#include <QFileInfo>
#include <QDir>
#include <QLineEdit>
#include <QAbstractButton>
#include <QTest>
#include <KUrlNavigator>
#include <cstdio>
#include <cstdlib>
class DolphinUrlNavigator: public KUrlNavigator {
 Q_OBJECT
public: DolphinUrlNavigator(QWidget *parent):KUrlNavigator(nullptr,QUrl::fromLocalFile(qEnvironmentVariable("BREADCRUMB_TEST_PATH")),parent) {setShowFullPath(true);}
};
static void require(bool passed,const char *message) {if(!passed){fprintf(stderr,"FAIL: %s\n",message);std::exit(1);}}
// Exercise Dolphin's extra sidebar-alignment widgets as well as KIO alone.
static void checkToolbar(int width)
{
    QMainWindow window;
    auto *bar = window.addToolBar("Navigation");
    bar->setIconSize(QSize(22, 22));
    auto *back = bar->addAction(bar->style()->standardIcon(QStyle::SP_ArrowBack), "Back");
    auto *splitter = new QSplitter;
    auto *pane = new QWidget;
    auto *layout = new QHBoxLayout(pane);
    layout->setContentsMargins(0, 0, 0, 0);
    layout->setSpacing(0);
    auto *spacer = new QWidget;
    spacer->setMinimumWidth(67);
    layout->addWidget(spacer);
    auto *path = new DolphinUrlNavigator(pane);
    path->setMinimumWidth(100);
    layout->addWidget(path);
    splitter->addWidget(pane);
    bar->addWidget(splitter);
    bar->addAction(bar->style()->standardIcon(QStyle::SP_FileDialogContentsView), "Find");
    window.resize(width, 240);
    window.show();
    QTest::qWait(30);

    auto background = [&] {
        QStyleOptionToolBar option;
        option.initFrom(bar);
        QImage image(bar->size(), QImage::Format_ARGB32_Premultiplied);
        image.fill(Qt::transparent);
        QPainter painter(&image);
        bar->style()->drawControl(QStyle::CE_ToolBar, &option, &painter, bar);
        painter.end();
        return image;
    };
    require(path->isVisible() && spacer->isHidden(), "path consumes sidebar alignment gap");
    require(path->contentsMargins().left() > 0 && path->contentsMargins().right() > 0, "path icons inset");
    auto image = background();
    const auto pathCenter = path->mapTo(bar, path->rect().center());
    const auto backCenter = bar->actionGeometry(back).center();
    // Compare the flat part of each surface, avoiding shadow and edge
    // antialiasing differences between a circle and a long capsule.
    const auto button = bar->actionGeometry(back);
    const auto alpha = image.pixelColor(backCenter).alpha();
    require(alpha > 0 && image.pixelColor(pathCenter).alpha() == alpha, "same path and action material");
    for (int y : {button.top() - 3, button.bottom() + 3}) {
        require(image.pixelColor(pathCenter.x(), y).alpha() >= alpha, "full-height path surface");
    }
    for (int y : {button.top() - 7, button.bottom() + 7}) {
        require(image.pixelColor(pathCenter.x(), y).alpha() < alpha, "path stays within pill height");
    }
    path->setUrlEditable(true);
    QTest::qWait(20);
    require(background().pixelColor(pathCenter).alpha() == 0, "no second capsule behind editor");
    path->setUrlEditable(false);
    QTest::qWait(20);
    require(background().pixelColor(pathCenter).alpha() > 0, "path surface restored after editing");
    bar->style()->unpolish(path);
    bar->style()->unpolish(spacer);
    require(!spacer->isHidden() && path->contentsMargins().isNull() && path->minimumWidth() == 100,
            "original navigator layout restored");
}
int main(int argc,char**argv){
 QApplication app(argc,argv);app.setApplicationName("dolphin");app.setStyle(QStyleFactory::create("SequoiaEleven"));
 require(app.style()->objectName().contains("sequoia",Qt::CaseInsensitive),"Sequoia style loaded");
 QFile maps("/proc/self/maps");require(maps.open(QIODevice::ReadOnly),"read loaded libraries");
 require(maps.readAll().contains(qgetenv("BREADCRUMB_EXPECT_PLUGIN")),"expected style binary loaded");
 const bool dark=argc>2 && QByteArray(argv[2])=="dark";
 const int width=argc>3?atoi(argv[3]):700;
 const QColor window(dark?"#24262b":"#f2f3f5"),text(dark?"#f2f3f5":"#24262b");
 QPalette pal;for(auto group:{QPalette::Active,QPalette::Inactive,QPalette::Disabled}){
  pal.setColor(group,QPalette::Window,window);pal.setColor(group,QPalette::Base,dark?QColor("#1d1f23"):Qt::white);
  pal.setColor(group,QPalette::Text,text);pal.setColor(group,QPalette::WindowText,text);pal.setColor(group,QPalette::Button,window);pal.setColor(group,QPalette::ButtonText,text);pal.setColor(group,QPalette::Highlight,QColor("#9f81da"));
 }
 app.setPalette(pal);QWidget host;host.setAutoFillBackground(true);host.setFocusPolicy(Qt::StrongFocus);
 auto *layout=new QVBoxLayout(&host);layout->setContentsMargins(14,14,14,14);
 auto *nav=new DolphinUrlNavigator(&host);layout->addWidget(nav);host.resize(width,68);host.show();host.setFocus();QTest::qWait(60);
 const auto prefix=QString::fromLocal8Bit(argv[1]);
 auto capture=[&](QString suffix){auto image=host.grab().toImage();require(image.save(prefix+suffix+".png"),"save preview");return image;};
 auto checkCorners=[&](const QImage &image){const auto rect=nav->geometry();const qreal scale=image.devicePixelRatio();
  // Check inside the frame too. A square panel fill can miss the outermost pixel.
  for(auto bounds:{rect,rect.adjusted(3,3,-3,-3)})
  for(auto point:{bounds.topLeft(),bounds.topRight(),bounds.bottomLeft(),bounds.bottomRight()}){
   const auto color=image.pixelColor(qRound(point.x()*scale),qRound(point.y()*scale));
   require(color==image.pixelColor(qRound(3*scale),qRound(3*scale)),"corners expose surrounding toolbar");
  }
 };
 auto normal=capture("-breadcrumb");checkCorners(normal);
 // The quiet surface must still be visible when the bar has no focus.
 auto rect=nav->geometry();auto scale=normal.devicePixelRatio();
 require(normal.pixelColor(qRound((rect.right()-35)*scale),qRound(rect.center().y()*scale))!=window,"breadcrumb surface has contrast");
 int hovered=0;for(auto *button:nav->findChildren<QAbstractButton*>())if(button->isVisible()){
  QTest::mouseMove(button,button->rect().center());QTest::qWait(5);checkCorners(host.grab().toImage());++hovered;
 }
 require(hovered>0,"hovered real breadcrumb controls");capture("-hover");
 if(width>=650){bool clicked=false;for(auto *button:nav->findChildren<QAbstractButton*>())if(button->isVisible() && button->text().contains("Documents")){
  QTest::mouseClick(button,Qt::LeftButton);QTest::qWait(20);clicked=true;break;
 }require(clicked && nav->locationUrl().toLocalFile()==QFileInfo(qEnvironmentVariable("BREADCRUMB_TEST_PATH")).dir().absolutePath(),"breadcrumb click still navigates");}
 nav->setUrlEditable(true);QTest::qWait(20);auto *edit=nav->findChild<QLineEdit*>();require(edit && edit->isVisible(),"editable path visible");edit->setFocus();QTest::qWait(20);capture("-editable");
 edit->selectAll();QTest::keyClicks(edit,"/tmp");QTest::keyClick(edit,Qt::Key_Return);QTest::qWait(40);
 require(nav->locationUrl().toLocalFile().startsWith("/tmp"),"keyboard path navigation works");
 nav->setUrlEditable(false);host.setFocus();QTest::qWait(20);checkCorners(host.grab().toImage());
 require(!nav->isUrlEditable(),"return to breadcrumb mode");
 checkToolbar(width);
 printf("PASS %s width=%d DPR=%.2f: rounded surface, %d hovered controls, editing and navigation\n",dark?"dark":"light",width,scale,hovered);
 return 0;
}
#include "main.moc"
