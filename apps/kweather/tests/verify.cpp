// SPDX-License-Identifier: MIT
#include <QApplication>
#include <QQuickWindow>
#include <QQuickItem>
#include <QQmlContext>
#include <QQmlExpression>
#include <QTimer>
#include <QTest>
#include <QDir>
#include <QFile>
#include <QNetworkProxy>
#include <QJsonDocument>
#include <QJsonObject>
#include <QCryptographicHash>
#include <QIcon>
#include <QSettings>
#include <cstdlib>
static void check(bool ok,const char *message) { if(!ok) {qCritical("FAIL: %s",message);std::_Exit(2);} }
static QVariant eval(QObject *object,const QString &code) {
    QQmlExpression e(qmlContext(object),object,code);auto result=e.evaluate();
    if(e.hasError()) qWarning()<<e.error();check(!e.hasError(),"QML expression");return result;
}
static QQuickItem *find(QQuickItem *item,const QString &name) {
    if(item->objectName()==name)return item;
    for(auto child:item->childItems())if(auto found=find(child,name))return found;
    return nullptr;
}
static void click(QQuickItem *item) {
    check(item && item->isVisible(),"click target visible");
    QTest::mouseClick(item->window(),Qt::LeftButton,Qt::NoModifier,item->mapToScene(QPointF(item->width()/2,item->height()/2)).toPoint());QTest::qWait(200);
}
static QQuickItem *findInWindows(const QString &name) {
    const auto visibleItem=[](auto &&self,QQuickItem *item,const QString &target)->QQuickItem* {
        if(!item->isVisible())return nullptr;
        if(item->objectName()==target)return item;
        for(auto child:item->childItems())if(auto found=self(self,child,target))return found;
        return nullptr;
    };
    for(auto w:QGuiApplication::allWindows())if(auto window=qobject_cast<QQuickWindow*>(w))
        if(window->isVisible())if(auto item=visibleItem(visibleItem,window->contentItem(),name))return item;
    return nullptr;
}
static void checkCardTransparency(QQuickItem *dashboard) {
    auto slider=findInWindows("weatherCardTransparency");
    auto hero=find(dashboard,"weatherHero");
    auto refresh=find(dashboard,"weatherRefresh");
    check(slider && hero && refresh,"card transparency setting and forecast are available");
    const auto style=eval(dashboard,"settingsModel.forecastStyle").toString();
    const int dynamicDefault=eval(dashboard,"settingsModel.cardTransparency").toInt();
    const int flatDefault=eval(dashboard,"settingsModel.flatCardTransparency").toInt();
    const auto controlOpacity=refresh->property("glassOpacity");
    auto rimSettings=eval(dashboard,"Qt.createQmlObject('import QtQml; import org.sequoia.glass as Glass; QtObject { readonly property real value: Glass.Settings.intensity }',this)").value<QObject*>();
    check(rimSettings,"shared rim setting is available");
    const auto rim=rimSettings->property("value");
    auto prism=findInWindows("weatherPrismaticGlass");
    check(prism,"prismatic preview switch is available");
    const bool initialPrism=eval(dashboard,"settingsModel.prismaticGlass").toBool();
    const auto originalFill=hero->property("fillOpacity");
    prism->forceActiveFocus();QTest::qWait(50);
    QTest::keyClick(prism->window(),Qt::Key_Space);QTest::qWait(100);
    check(hero->property("prismatic").toBool()!=initialPrism,"preview switch updates the glass material live");
    check(hero->property("fillOpacity")==originalFill && rimSettings->property("value")==rim,"preview preserves transparency and rim preferences");
    QSettings previewSaved(qEnvironmentVariable("XDG_CONFIG_HOME")+"/kweather/kweatherrc",QSettings::IniFormat);
    check(previewSaved.value("prismaticGlass",false).toBool()!=initialPrism,"preview choice is saved");
    QTest::keyClick(prism->window(),Qt::Key_Space);QTest::qWait(100);
    check(hero->property("prismatic").toBool()==initialPrism,"preview can be reversed immediately");
    for(const auto mode:{"Dynamic","Flat"}) {
        eval(dashboard,QString("settingsModel.forecastStyle='%1'").arg(mode));QTest::qWait(100);
        slider->forceActiveFocus();QTest::qWait(50);
        const int initial=slider->property("value").toInt();
        QTest::keyClick(slider->window(),Qt::Key_Right);QTest::qWait(60);
        check(slider->property("value").toInt()==initial+1,"card transparency supports keyboard adjustment");
        QSettings saved(qEnvironmentVariable("XDG_CONFIG_HOME")+"/kweather/kweatherrc",QSettings::IniFormat);
        const QString key=QString(mode)=="Dynamic"?"cardTransparency":"flatCardTransparency";
        check(saved.value(key).toInt()==initial+1,"card transparency persists for the current forecast style");
        check(qAbs(hero->property("fillOpacity").toDouble()-(1-(initial+1)/100.))<.001,"keyboard adjustment updates card material live");
        QTest::mouseClick(slider->window(),Qt::LeftButton,Qt::NoModifier,slider->mapToScene(QPointF(slider->width()*.65,slider->height()/2)).toPoint());QTest::qWait(100);
        check(slider->property("value").toInt()!=initial+1,"card transparency supports pointer adjustment");
        check(qAbs(hero->property("fillOpacity").toDouble()-(1-slider->property("value").toDouble()/100.))<.001,"pointer adjustment updates card material live");
        check(rimSettings->property("value")==rim && refresh->property("glassOpacity")==controlOpacity,"card transparency leaves rims and toolbar glass unchanged");
        const int persisted=slider->property("value").toInt();
        saved.sync();
        check(saved.value(key).toInt()==persisted,"pointer adjustment also persists on disk");
        eval(dashboard,QString("settingsModel.forecastStyle='%1'").arg(QString(mode)=="Dynamic"?"Flat":"Dynamic"));QTest::qWait(50);
        eval(dashboard,QString("settingsModel.forecastStyle='%1'").arg(mode));QTest::qWait(50);
        check(slider->property("value").toInt()==persisted,"switching forecast styles restores each slider value");
    }
    eval(dashboard,QString("settingsModel.cardTransparency=%1;settingsModel.flatCardTransparency=%2;settingsModel.forecastStyle='%3';settingsModel.save()").arg(dynamicDefault).arg(flatDefault).arg(style));
    QTest::qWait(100);
    delete rimSettings;
}
static void checkDesktopHeader(const QString &closeName,const QString &titleName) {
    auto close=findInWindows(closeName);auto title=findInWindows(titleName);
    check(close && title,"desktop title and traffic-light close button are visible");
    check(qAbs(title->x()+title->width()/2-title->parentItem()->width()/2)<.1 && eval(title,"horizontalAlignment===Text.AlignHCenter").toBool(),"desktop title is centered independently of the close control");
    check(close->x()<title->x(),"traffic-light close control is on the left");
    QTest::mouseMove(close->window(),QPoint(5,5));QTest::qWait(30);
    check(!close->property("crossVisible").toBool(),"traffic light hides its cross at rest");
    QTest::mouseMove(close->window(),close->mapToScene(QPointF(close->width()/2,close->height()/2)).toPoint());QTest::qWait(30);
    check(close->property("crossVisible").toBool(),"traffic light reveals its cross on hover");
    QTest::mouseMove(close->window(),QPoint(5,5));QTest::qWait(30);
}
static void checkActionResources() {
    QFile manifest(":/sequoia-weather/action-icons.json");
    check(manifest.open(QIODevice::ReadOnly),"bundled action icon manifest");
    const auto hashes=QJsonDocument::fromJson(manifest.readAll()).object()["sha256"].toObject();
    check(hashes.size()>=20,"complete rounded action icon bundle");
    for(auto it=hashes.begin();it!=hashes.end();++it) {
        const QString path=":/sequoia-weather/actions/"+it.key();
        QFile svg(path);check(svg.open(QIODevice::ReadOnly),"action SVG resource exists");
        check(QCryptographicHash::hash(svg.readAll(),QCryptographicHash::Sha256).toHex()==it.value().toString().toLatin1(),"action SVG matches reviewed artwork");
        check(!QIcon(path).pixmap(24,24).isNull(),"action SVG renders without the desktop icon theme");
    }
}
static void checkStylePill(QQuickItem *dashboard) {
    auto pill=find(dashboard,"weatherStylePill");check(pill,"style pill exists");
    for(const auto name:{"weatherRefresh","weatherSettings"}) {
        auto button=find(dashboard,name);check(button,"floating toolbar action exists");
        check(button->property("floating").toBool() && eval(button,"background.radius===background.height/2 && width>=height").toBool(),"toolbar actions use rounded capsule surfaces");
    }
    for(const auto name:{"weatherSidebarIcon","weatherDayIcon0","weatherHourIcon0"}) {
        if(!dashboard->property("hasWeather").toBool() && QString(name)!="weatherSidebarIcon")continue;
        auto icon=find(dashboard,name);check(icon,"foreground weather symbol exists");
        check(icon->property("isMask").toBool() && icon->property("color").value<QColor>()==dashboard->property("ink").value<QColor>(),"small weather symbols follow the active mode's foreground color");
    }
    auto hero=find(dashboard,"weatherHero");
    check(!find(hero,"weatherCardShadow") && !hero->property("shadow").toBool(),"weather cards do not cast boxy shadows");
    auto libraryPanel=find(hero,"weatherLibraryPanel");
    check(libraryPanel && libraryPanel->isVisible(),"forecast cards use the shared Appearance Hub panel");
    check(eval(hero,"tint === theme.windowColor").toBool(),"card tint follows the shared light/dark palette");
    if (qEnvironmentVariable("WEATHER_MATERIAL") == "glass") {
        auto rim = find(libraryPanel, "panelGlassRim");
        check(rim && rim->isVisible() && eval(libraryPanel, "border.width === 0").toBool(),
              "glass forecast card uses the shared rim without a second outline");
    } else {
        check(eval(libraryPanel,"border.width === 1 && border.color.a > .09").toBool(),"shared card edge remains visible without a shadow");
    }
    check(qAbs(pill->property("radius").toDouble()-pill->height()/2)<.01,"style selector has full capsule radius");
    for(const auto name:{"weatherFlatStyle","weatherDynamicStyle"}) {
        auto button=find(dashboard,name);
        check(eval(button,"background.radius===background.height/2").toBool(),"style segments have full capsule radius");
        check(button->x()>=0 && button->x()+button->width()<=pill->width(),"style segment fits capsule");
    }
    check(find(dashboard,"weatherFlatStyle")->property("checked").toBool()!=find(dashboard,"weatherDynamicStyle")->property("checked").toBool(),"exactly one style is selected");
    QTest::qWait(pill->property("slideDuration").toInt()+40);
    auto selection=find(dashboard,"weatherStyleSelection");check(selection,"shared sliding selection exists");
    auto active=find(dashboard,dashboard->property("dynamic").toBool()?"weatherDynamicStyle":"weatherFlatStyle");
    check(qAbs(selection->mapToScene(QPointF()).x()-active->mapToScene(QPointF()).x())<.1 && qAbs(selection->width()-active->width())<.1,"sliding selection settles on the active button");
}
static void checkLocationSelection(QQuickItem *dashboard) {
    auto cities=find(dashboard,"weatherCities");
    auto selection=find(dashboard,"weatherLocationSelection");
    check(cities && selection,"shared location glass highlight exists");
    const qreal start=selection->y();
    eval(dashboard,"switchPageIndex(1)");
    QTest::qWait(90);
    const qreal target=eval(cities,"currentItem.y").toDouble();
    if(selection->property("slideDuration").toInt()>0)
        check(selection->y()>start && selection->y()<target,"location glass passes through an intermediate position");
    eval(dashboard,"switchPageIndex(0)");
    QTest::qWait(290);
    check(qAbs(selection->y()-eval(cities,"currentItem.y").toDouble())<.1,"rapid location reversal settles on the current row");
    eval(dashboard,"switchPageIndex(1)");QTest::qWait(290);
    check(find(dashboard,"weatherLocationSelection")==selection,"location changes reuse the same glass surface");
    check(qAbs(selection->y()-eval(cities,"currentItem.y").toDouble())<.1,"location glass settles on the newly selected row");
    eval(dashboard,"switchPageIndex(0)");QTest::qWait(290);
}
static void capture(QQuickWindow *w,const QString &name) {
    QTest::qWait(600);
    check(w->grabWindow().save(qEnvironmentVariable("WEATHER_CAPTURE")+"/"+name+".png"),"screenshot");
}
static void checkBackgroundGlass(QQuickWindow *window,QQuickItem *dashboard) {
    if(!eval(dashboard,"settingsModel.prismaticGlass").toBool())return;
    auto hero=find(dashboard,"weatherHero");check(hero,"adaptive glass card exists");
    auto backdrop=eval(dashboard,"Qt.createQmlObject('import QtQuick; Rectangle { anchors.fill: parent; z: 100; color: \"#32843f\" }',applicationWindow().background.scenery)").value<QObject*>();
    check(backdrop,"controlled background fixture exists");
    // Keep enough scenery visible for the color probes regardless of the
    // reading tint chosen for the default forecast layout.
    const int originalTransparency=eval(dashboard,"settingsModel.cardTransparency").toInt();
    eval(dashboard,"settingsModel.cardTransparency=50");
    QTest::qWait(250);
    for(const auto name:{"green","blue","neutral"}) {
        const QString kind=QString::fromLatin1(name);
        backdrop->setProperty("color",QColor(kind=="green"?"#32843f":kind=="blue"?"#254ac0":"#707070"));
        capture(window,"glass-background-"+kind);
        const auto frame=window->grabWindow();
        for(const QPointF local:{QPointF(hero->width()*.5,hero->height()*.5),QPointF(9,9)}) {
            const auto pos=hero->mapToScene(local)*frame.devicePixelRatio();
            const auto color=frame.pixelColor(pos.toPoint());
            if(kind=="green")check(color.green()>color.red()+15 && color.green()>color.blue()+15,"green backdrop colors both glass center and corner");
            else if(kind=="blue")check(color.blue()>color.red()+15 && color.blue()>color.green()+15,"blue backdrop colors both glass center and corner");
            else check(qAbs(color.red()-color.green())<6 && qAbs(color.red()-color.blue())<6,"neutral backdrop stays neutral without a purple or rainbow stain");
        }
    }
    eval(backdrop,"Qt.createQmlObject('import QtQuick; Item { anchors.fill: parent; Repeater { model: Math.ceil(parent.width / 12); Rectangle { required property int index; x: index * 12; width: 6; height: parent.height; color: \"#b0b0b0\" } } }',this)");
    const bool glass = qEnvironmentVariable("WEATHER_MATERIAL") == "glass";
    check(qAbs(hero->property("lensScale").toReal() - (glass ? .52 : 1.)) < .001,
          "only Liquid Glass uses the shallow menu lens");
    const auto strength=hero->property("refractionStrength"),bevel=hero->property("bevelWidth");
    hero->setProperty("refractionStrength",18);hero->setProperty("bevelWidth",16);
    capture(window,"glass-edge-before");const auto before=window->grabWindow();
    hero->setProperty("refractionStrength",strength);hero->setProperty("bevelWidth",bevel);
    capture(window,"glass-edge-after");const auto after=window->grabWindow();
    const qreal scale=after.devicePixelRatio();
    const auto origin=hero->mapToScene(QPointF());
    const QRect center(qRound((origin.x()+24)*scale),qRound((origin.y()+24)*scale),qRound((hero->width()-48)*scale),qRound((hero->height()-48)*scale));
    check(before.copy(center)==after.copy(center),"stronger refraction leaves the card center and its foreground pixels unchanged");
    int changed=0;
    for(int y=30;y<hero->height()-30;++y)for(int x=2;x<18;++x) {
        const QPoint point(qRound((origin.x()+x)*scale),qRound((origin.y()+y)*scale));
        if(before.pixelColor(point)!=after.pixelColor(point))++changed;
    }
    check(changed>100,"stronger edge lens visibly displaces the striped background");
    delete backdrop;
    eval(dashboard,QString("settingsModel.cardTransparency=%1").arg(originalTransparency));
    QTest::qWait(100);
    qInfo("PASS: glass center and rim follow green, blue and neutral backgrounds");
    qInfo("PASS: stronger edge refraction with an unchanged center");
}
static void checkForecastRows(QQuickItem *dashboard) {
    QTest::qWait(150);
    const int count=eval(dashboard,"days.length").toInt();
    for(int i=0;i<count;++i) {
        auto day=find(dashboard,"weatherDay"+QString::number(i));
        check(day,"daily row exists");
        auto glass=find(day,"weatherDayGlass"+QString::number(i));
        check(glass,"daily forecast row has its glass selection surface");
        check(eval(day,"mirrored ? contentItem.x+contentItem.width <= background.x+background.width-11 : contentItem.x >= background.x+11").toBool(),"daily selection label clears the accent marker");
        check(glass->isVisible()==(i==eval(dashboard,"location.selectedDay").toInt()),"only the selected forecast day shows glass");
        check(eval(day,"modelData.minTemp")==eval(dashboard,QString("location.dayForecasts[%1].minTemp").arg(i)),"daily low follows active forecast");
        check(eval(day,"modelData.maxTemp")==eval(dashboard,QString("location.dayForecasts[%1].maxTemp").arg(i)),"daily high follows active forecast");
        auto bar=find(dashboard,"weatherTemperatureBar"+QString::number(i));
        check(bar && bar->width()>0 && bar->x()>=0 && bar->x()+bar->width()<=bar->parentItem()->width()+0.01,"temperature bar stays inside its track");
    }
    auto hour=find(dashboard,"weatherHour0");
    check(hour && eval(hour,"modelData.temperature")==eval(dashboard,"location.hourForecasts[0].temperature"),"hourly row follows active day and location");
    check(eval(dashboard,"selected.maxTemp===location.dayForecasts[location.selectedDay].maxTemp && selected.weatherDescription===location.dayForecasts[location.selectedDay].weatherDescription").toBool(),"selected-day details follow active forecast");
}
static void runWelcome(QQuickWindow *window,QQuickItem *welcome) {
    QTest::qWait(600);
    checkActionResources();
    check(eval(welcome,"WeatherLocationListModel.count===0 && !settingsModel.firstStartup").toBool(),"first launch uses the welcome screen");
    window->resize(680,580);capture(window,"welcome-dynamic");
    click(find(welcome,"weatherWelcomeAddLocation"));
    check(eval(welcome,"applicationWindow().isDialogOpen").toBool(),"welcome action opens native location search");
    capture(window,"welcome-search");
    if(qEnvironmentVariable("WEATHER_RENDERED")=="1")
        check(eval(welcome,"applicationWindow().pageStack.layer.enabled").toBool(),"rendered search uses backdrop blur");
    // Inject only a test list so overflowing result styling is deterministic and
    // does not depend on an external geocoder or change the user's locations.
    auto search=findInWindows("weatherLocationSearch");check(search,"location search list");
    eval(search,"var fixture=Qt.createQmlObject('import QtQml.Models; ListModel { property bool loading: false; property bool networkError: false; function textChanged(text, delay) {} }',this); for(var i=0;i<20;++i) fixture.append({name: i===0 ? 'Wendover Airport, UT | United States' : 'Wendover test result '+i}); model=fixture");
    eval(findInWindows("weatherLocationSearchField"),"text='Wendover';forceActiveFocus()");
    QTest::mouseMove(window,QPoint(20,20));QTest::qWait(200);
    auto firstResult=findInWindows("weatherLocationResult0");check(firstResult,"search fixture result visible");
    capture(window,"search-results");
    check(eval(firstResult,"background.color.a===0 || hovered || mouseArea.pressed || activeFocus || (ListView.isCurrentItem && ListView.view.activeFocus)").toBool(),"search rows only highlight during interaction");
    auto card=findInWindows("weatherSearchResultsCard");
    auto field=findInWindows("weatherLocationSearchField");
    auto searchButton=findInWindows("weatherLocationSearchButton");
    check(card && field && searchButton,"search card and controls are visible");
    check(find(field,"weatherSearchFieldIcon")->property("source").toString()=="qrc:/sequoia-weather/actions/search.svg","search field uses the bundled rounded glyph");
    searchButton->forceActiveFocus();QTest::keyClick(window,Qt::Key_F,Qt::ControlModifier);QTest::qWait(100);
    check(field->hasActiveFocus(),"custom search field preserves Ctrl+F");
    check(qAbs(card->mapToScene(QPointF(card->width(),0)).x()-searchButton->mapToScene(QPointF(searchButton->width(),0)).x())<1,"shared results card extends to the search button's right edge");
    check(qAbs(card->mapToScene(QPointF()).x()-field->mapToScene(QPointF()).x())<1,"shared results card aligns with search field");
    check(card->property("radius")==eval(field,"background.radius"),"shared results card matches search field radius");
    auto scrollBar=findInWindows("weatherSearchResultsScrollBar");check(scrollBar,"overflowing search results have a scrollbar");
    check(firstResult->mapToScene(QPointF(firstResult->width(),0)).x()+5<=scrollBar->mapToScene(QPointF()).x(),"search result highlight leaves a gap before the scrollbar");
    QTest::mouseMove(window,firstResult->mapToScene(QPointF(firstResult->width()/2,firstResult->height()/2)).toPoint());
    capture(window,"search-result-hover");
    auto searchPosition=field->mapToScene(QPointF());
    eval(search,"positionViewAtEnd()");capture(window,"search-results-bottom");
    check(field->mapToScene(QPointF())==searchPosition,"search field stays fixed while results scroll");
    auto clearButton=findInWindows("weatherClearLocationSearch");
    check(clearButton,"clear search button is visible for entered text");
    auto clearPosition=clearButton->mapToItem(field,QPointF());
    check(clearPosition.x()>=8 && clearPosition.y()>=8 && clearPosition.x()+clearButton->width()<=field->width()-8 && clearPosition.y()+clearButton->height()<=field->height()-8,"clear highlight has space inside every search field edge");
    QTest::mouseMove(window,clearButton->mapToScene(QPointF(clearButton->width()/2,clearButton->height()/2)).toPoint());
    capture(window,"search-clear-hover");
    click(clearButton);
    check(field->property("text").toString().isEmpty() && field->hasActiveFocus() && !clearButton->isVisible(),"clear search empties text and restores input focus");
    click(findInWindows("weatherCloseLocationSearch"));QTest::qWait(600);
    check(!eval(welcome,"applicationWindow().isDialogOpen").toBool(),"circular search close button closes the dialog");
    check(!eval(welcome,"applicationWindow().pageStack.layer.enabled").toBool(),"closing search releases the blur layer");
    click(find(welcome,"weatherWelcomeSettings"));
    check(eval(welcome,"applicationWindow().isDialogOpen").toBool(),"welcome settings remain accessible");
    eval(window,"settingsDialogLoader.item.close()");QTest::qWait(600);
    eval(welcome,"settingsModel.forecastStyle='Flat';settingsModel.save()");
    capture(window,"welcome-flat");
    window->resize(390,480);capture(window,"welcome-narrow");
    auto button=find(welcome,"weatherWelcomeAddLocation");
    auto pos=button->mapToScene(QPointF(0,0));
    check(pos.x()>=0 && pos.y()>=0 && pos.x()+button->width()<=window->width() && pos.y()+button->height()<=window->height(),"welcome action fits the smallest window");
    click(button);
    check(eval(welcome,"applicationWindow().pageStack.depth>1").toBool(),"compact welcome opens location search page");
    qInfo("PASS: first-launch welcome, wide and compact location search, settings and both welcome styles");
    window->close();
}
static void runCompact(QQuickWindow *window,QQuickItem *dashboard) {
    const auto fits=[window](QQuickItem *item) {
        check(item,"compact control exists");
        const auto p=item->mapToScene(QPointF());
        check(p.x()>=0 && p.y()>=0 && p.x()+item->width()<=window->width()+1 && p.y()+item->height()<=window->height()+1,"compact control fits within the window");
    };
    window->resize(390,480);QTest::qWait(500);
    eval(dashboard,"applicationWindow().openSettings()");QTest::qWait(300);
    check(window->property("sequoiaModalAmount").toDouble()==0,"compact pages do not dim the decoration");
    fits(findInWindows("weatherCompactBack"));
    auto transparency=findInWindows("weatherCardTransparency");check(transparency,"compact transparency slider exists");
    transparency->forceActiveFocus();QTest::qWait(100);fits(transparency);
    findInWindows("weatherOpenAbout")->forceActiveFocus();QTest::qWait(100);
    fits(findInWindows("weatherOpenAbout"));
    if(qEnvironmentVariable("WEATHER_RENDERED")=="1")
        check(eval(window,"background.scenery.layer.enabled && !pageStack.layer.enabled").toBool()==(qEnvironmentVariableIntValue("WEATHER_ALPHA")<255),"compact transparent theme blurs scenery while page controls stay sharp");
    capture(window,"settings");
    click(findInWindows("weatherOpenAbout"));QTest::qWait(300);
    auto about=findInWindows("weatherAboutView");check(about,"compact About is reachable");
    capture(window,"about");
    eval(about,"contentItem.contentY=contentItem.contentHeight-contentItem.height");capture(window,"about-bottom");
    click(findInWindows("weatherCompactBack"));QTest::qWait(600);
    check(findInWindows("weatherAnimateScenery"),"compact About returns to Settings");
    eval(window,"pageStack.currentItem.flickable.contentY=pageStack.currentItem.flickable.contentHeight-pageStack.currentItem.flickable.height");
    capture(window,"settings-bottom");
    fits(findInWindows("weatherPrecipitationSetting"));
    click(findInWindows("weatherCompactBack"));QTest::qWait(600);
    eval(dashboard,"applicationWindow().openLocationsList()");QTest::qWait(300);
    capture(window,"locations");
    auto add=findInWindows("weatherManageAddLocation");check(add,"compact management has an Add Location button");
    fits(add);
    fits(findInWindows("weatherDeleteLocation1"));
    check(qAbs(add->mapToScene(QPointF(add->width()/2,0)).x()-window->width()/2)<1,"compact Add Location button is centered");
    const auto addPosition=add->mapToScene(QPointF());
    auto locations=findInWindows("weatherManagedLocations");
    eval(locations,"positionViewAtEnd()");capture(window,"locations-bottom");
    fits(findInWindows("weatherDeleteLocation7"));
    check(add->mapToScene(QPointF())==addPosition,"compact Add Location stays pinned while saved locations scroll");
    eval(locations,"positionViewAtBeginning()");QTest::qWait(200);
    click(add);QTest::qWait(300);
    capture(window,"search");
    auto search=findInWindows("weatherLocationSearch");check(search,"compact location search visible");
    eval(search,"var fixture=Qt.createQmlObject('import QtQml.Models; ListModel { property bool loading: false; property bool networkError: false; function textChanged(text, delay) {} }',this); for(var i=0;i<20;++i) fixture.append({name:'Wendover Airport, UT | United States — result '+i}); model=fixture");
    auto field=findInWindows("weatherLocationSearchField");check(field,"compact search field visible");
    fits(field);
    fits(findInWindows("weatherLocationSearchButton"));
    eval(field,"text='Wendover';forceActiveFocus()");
    capture(window,"search-results");
    auto position=field->mapToScene(QPointF());
    eval(search,"positionViewAtEnd()");capture(window,"search-bottom");
    check(field->mapToScene(QPointF())==position,"compact search stays pinned while results scroll");
    click(findInWindows("weatherClearLocationSearch"));
    check(field->property("text").toString().isEmpty(),"compact clear search works");
    window->resize(540,480);QTest::qWait(300);capture(window,"search-compact-wide");
    fits(field);
    window->resize(390,480);QTest::qWait(300);
    click(findInWindows("weatherCompactBack"));QTest::qWait(600);
    check(findInWindows("weatherManagedLocations"),"compact search returns to location management");
    click(findInWindows("weatherManagedLocation1"));QTest::qWait(300);
    check(eval(dashboard,"location.name==='Monterey'").toBool(),"compact management selects a saved location");
    check(!eval(window,"background.scenery.layer.enabled || pageStack.layer.enabled").toBool(),"returning to the forecast releases compact backdrop blur");
    qInfo("PASS: compact Settings, About, location management, search, scrolling and navigation");
    window->close();
}
static void runChoices(QQuickWindow *window,QQuickItem *dashboard) {
    const bool compact=qEnvironmentVariable("WEATHER_COMPACT")=="1";
    window->resize(compact?390:1180,compact?480:820);QTest::qWait(400);
    eval(dashboard,"applicationWindow().openSettings()");QTest::qWait(300);
    const auto geometry=compact?QVariant():eval(window,"[settingsDialogLoader.item.x,settingsDialogLoader.item.y,settingsDialogLoader.item.width,settingsDialogLoader.item.height].join(',')");
    const auto reveal=[](QQuickItem *item) {
        eval(item,"parent.ensureVisible()");
        QTest::qWait(300);
    };
    struct Choice { const char *name; const char *key; const char *value; int index; };
    const Choice cases[]={{"weatherForecastStyleSetting","forecastStyle","Flat",0},{"weatherTemperatureSetting","temperatureUnits","Fahrenheit",2},{"weatherSpeedSetting","speedUnits","mph",1},{"weatherPressureSetting","pressureUnits","mmHg",1},{"weatherPrecipitationSetting","precipitationUnits","in",1}};
    for(const auto &c:cases) {
        auto row=findInWindows(c.name);check(row,"inline settings row exists");
        auto toggle=findInWindows(QString(c.name)+"Toggle");check(toggle,"inline choice toggle exists");
        const double collapsed=row->height();reveal(toggle);
        QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,toggle->mapToScene(QPointF(toggle->width()/2,toggle->height()/2)).toPoint());
        for(int frame=0;frame<20;++frame) {
            QTest::qWait(20);
            if(!compact)check(eval(window,"[settingsDialogLoader.item.x,settingsDialogLoader.item.y,settingsDialogLoader.item.width,settingsDialogLoader.item.height].join(',')")==geometry,"popup stays steady throughout inline expansion");
        }
        check(row->property("expanded").toBool() && row->height()>collapsed+60,"settings choices expand their card inline");
        if(!compact)check(eval(window,"[settingsDialogLoader.item.x,settingsDialogLoader.item.y,settingsDialogLoader.item.width,settingsDialogLoader.item.height].join(',')")==geometry,"opening a choice keeps popup geometry stable");
        auto option=findInWindows(QString(c.name)+"Option"+QString::number(c.index));check(option,"requested choice is visible");
        auto point=option->mapToScene(QPointF());
        check(point.y()>=0 && point.y()+option->height()<=window->height(),"expanded choice is reachable in the window");
        capture(window,QString("choice-")+c.key);
        click(option);QTest::qWait(500);
        check(eval(dashboard,QString("settingsModel.")+c.key).toString()==c.value,"choice updates the real setting");
        check(!row->property("expanded").toBool() && row->property("currentIndex").toInt()==c.index,"selection collapses and shows the chosen value");
    }
    QFile config(qEnvironmentVariable("XDG_CONFIG_HOME")+"/kweather/kweatherrc");check(config.open(QIODevice::ReadOnly),"saved settings are readable");
    const auto saved=config.readAll();
    for(const auto &c:cases)check(saved.contains(QByteArray(c.key)+"="+c.value),"inline choice is persisted on disk");
    auto temperature=findInWindows("weatherTemperatureSetting");
    auto toggle=findInWindows("weatherTemperatureSettingToggle");reveal(toggle);toggle->forceActiveFocus();
    QTest::keyClick(window,Qt::Key_Down);QTest::qWait(400);
    QTest::keyClick(window,Qt::Key_Up);QTest::keyClick(window,Qt::Key_Return);QTest::qWait(300);
    check(eval(dashboard,"settingsModel.temperatureUnits==='Celsius'").toBool() && !temperature->property("expanded").toBool(),"keyboard arrows and Enter select a unit");
    QTest::keyClick(window,Qt::Key_Down);QTest::qWait(300);QTest::keyClick(window,Qt::Key_Escape);QTest::qWait(300);
    check(!temperature->property("expanded").toBool() && findInWindows("weatherOpenAbout"),"Escape collapses choices without leaving Settings");
    eval(temperature,"expanded=true");QTest::qWait(300);
    auto speed=findInWindows("weatherSpeedSetting");eval(speed,"expanded=true");QTest::qWait(300);
    check(!temperature->property("expanded").toBool() && speed->property("expanded").toBool(),"only one selector expands at a time");
    qInfo("PASS: inline Settings choices, stable popup, compact reachability, saved values and keyboard navigation");
    window->close();
}
static void runCompositing(QQuickWindow *window,QQuickItem *dashboard) {
    window->resize(1180,820);
    const int alpha=qEnvironmentVariableIntValue("WEATHER_ALPHA");
    eval(dashboard,"settingsModel.forecastStyle='Flat'");QTest::qWait(500);
    auto before=window->grabWindow();
    eval(dashboard,"applicationWindow().openSettings()");QTest::qWait(500);
    auto after=window->grabWindow();
    before.save(qEnvironmentVariable("WEATHER_CAPTURE")+"/flat-edge-before.png");
    after.save(qEnvironmentVariable("WEATHER_CAPTURE")+"/flat-edge-modal.png");
    for(int y:{0,1,2,4,8,12}) {
        const auto a=before.pixelColor(before.width()*2/3,y),b=after.pixelColor(after.width()*2/3,y);
        const qreal expectedAlpha=.3+.7*a.alphaF();
        qInfo()<<"edge"<<y<<a<<b<<"expected alpha"<<expectedAlpha;
        check(qAbs(b.alphaF()-expectedAlpha)<.012,"modal edge has exactly one 30-percent scrim, without losing background alpha");
        for(auto channel:{&QColor::redF,&QColor::greenF,&QColor::blueF})
            check(qAbs((b.*channel)()-(a.*channel)()*a.alphaF()*.7/expectedAlpha)<.02,"modal edge matches source-over dimming without extra darkening");
    }
    eval(window,"settingsDialogLoader.item.close()");QTest::qWait(400);
    for(int cycle=0;cycle<6;++cycle) {
        eval(dashboard,"settingsModel.forecastStyle='Dynamic'");QTest::qWait(40);
        check(window->color().alpha()==(alpha<255?0:255),"native window alpha is stable during style switching");
        eval(dashboard,"settingsModel.forecastStyle='Flat'");QTest::qWait(cycle%2?350:40);
        window->resize(1180+(cycle%2)*20,820);
    }
    QTest::qWait(500);auto flat=window->grabWindow();
    for(int y:{0,1,2,4,8,12}) {
        const auto pixel=flat.pixelColor(flat.width()*2/3,y),reference=before.pixelColor(before.width()*2/3,y);
        check(qAbs(pixel.alpha()-alpha)<=2,"flat top edge has no stale opacity after rapid style switches and resize");
        check(qAbs(pixel.red()-reference.red())<=2 && qAbs(pixel.green()-reference.green())<=2 && qAbs(pixel.blue()-reference.blue())<=2,"flat top edge has no stale scenery color after switching");
    }
    capture(window,"flat-after-switching");
    eval(dashboard,"settingsModel.forecastStyle='Dynamic';applicationWindow().openSettings()");QTest::qWait(350);
    eval(dashboard,"settingsModel.forecastStyle='Flat'");QTest::qWait(400);
    auto switchedModal=window->grabWindow();
    check(qAbs(switchedModal.pixelColor(switchedModal.width()*2/3,1).alphaF()-(.3+.7*alpha/255.))<.012,"switching to Flat with Settings open retains the correct edge alpha");
    capture(window,"flat-modal-after-switching");
    eval(window,"settingsDialogLoader.item.close()");QTest::qWait(350);
    eval(dashboard,"applicationWindow().openLocationsList()");QTest::qWait(350);
    eval(window,"locationsListDialogLoader.item.close();openAddLocation()");
    for(int i=0;i<8;++i) {
        QTest::qWait(25);
        const qreal amount=window->property("sequoiaModalAmount").toDouble();
        auto frame=window->grabWindow();auto pixel=frame.pixelColor(frame.width()*2/3,1);
        const qreal expectedAlpha=amount+(1-amount)*alpha/255.;
        check(qAbs(pixel.alphaF()-expectedAlpha)<.025,"dialog handoff uses the same single scrim reported to the decoration");
    }
    eval(window,"addLocationDialogLoader.item.close()");QTest::qWait(400);
    check(window->property("sequoiaModalAmount").toDouble()==0,"closing all dialogs clears dimming");
    qInfo("PASS: single modal scrim, edge alpha/color, stable native material, rapid switching, resize and dialog handoff");
    window->close();
}
static void run(QQuickWindow *window,QQuickItem *dashboard) {
    QTest::qWait(700);
    if(qEnvironmentVariable("WEATHER_COMPOSITING")=="1") {runCompositing(window,dashboard);return;}
    checkActionResources();checkStylePill(dashboard);checkLocationSelection(dashboard);
    auto pill=find(dashboard,"weatherStylePill");
    auto selection=find(dashboard,"weatherStyleSelection");
    const qreal startX=selection->x();
    eval(dashboard,"settingsModel.forecastStyle='Flat'");
    if(pill->property("slideDuration").toInt()>0) {
        check(qAbs(selection->x()-startX)<.1,"selection starts moving from its previous position");
        QTest::qWait(pill->property("slideDuration").toInt()/2);
        check(selection->x()<startX && selection->x()>4,"selection passes through an intermediate position");
    }
    // Reverse an unfinished slide, as with rapid user switching.
    eval(dashboard,"settingsModel.forecastStyle='Dynamic'");checkStylePill(dashboard);
    if(qEnvironmentVariable("WEATHER_CHOICES")=="1") {runChoices(window,dashboard);return;}
    if(qEnvironmentVariable("WEATHER_COMPACT")=="1") {runCompact(window,dashboard);return;}
    if(qEnvironmentVariable("WEATHER_EMPTY")=="1") {
        check(eval(dashboard,"!hasWeather && !location.loading && location.errorMessage.length>0").toBool(),"empty/offline forecast has an honest error state");
        capture(window,"unavailable");
        qInfo("PASS: empty and offline forecast remains usable without invented weather");window->close();return;
    }
    check(eval(dashboard,"hasWeather && days.length===7 && location.hourForecasts.length===24").toBool(),"real weather model loaded fixture cache");
    check(eval(dashboard,"location.currentDate").toString()==QLocale().toString(QDateTime::currentDateTimeUtc().date(),QLocale::LongFormat),"header date uses the forecast location timezone");
    window->resize(1180,820);QTest::qWait(200);
    checkForecastRows(dashboard);
    capture(window,"dynamic");
    // Exercise shader-backed dialogs directly on Wayland. The full forecast
    // interaction suite below uses the deterministic offscreen renderer.
    if(qEnvironmentVariable("WEATHER_RENDERED")=="1") {
        checkBackgroundGlass(window,dashboard);
        eval(dashboard,"settingsModel.forecastStyle='Flat'");checkStylePill(dashboard);capture(window,"flat-pill");
        eval(dashboard,"settingsModel.forecastStyle='Dynamic'");checkStylePill(dashboard);
        qInfo("Checking Settings and About navigation");
        eval(dashboard,"applicationWindow().openSettings()");
        check(QTest::qWaitFor([&] { return qAbs(window->property("sequoiaModalAmount").toDouble()-.3)<.001; }, 3000),
              "popup reports its decoration dim amount");
        const bool transparent=qEnvironmentVariableIntValue("WEATHER_ALPHA")<255;
        check(eval(window,"pageStack.layer.enabled && background.scenery.layer.enabled").toBool()==transparent,"settings backdrop blur follows theme transparency");
        check(qAbs(eval(window,"settingsDialogLoader.item.background.color.a").toDouble()*255-qEnvironmentVariableIntValue("WEATHER_ALPHA"))<=1,"settings surface uses the theme opacity");
        checkDesktopHeader("weatherCloseSettings","weatherSettingsDialogTitle");
        capture(window,"settings");
        checkCardTransparency(dashboard);
        const auto settingsGeometry=eval(window,"[settingsDialogLoader.item.x,settingsDialogLoader.item.y,settingsDialogLoader.item.width,settingsDialogLoader.item.height].join(',')");
        const auto desktopDepth=eval(window,"pageStack.depth");
        auto motion=findInWindows("weatherAnimateScenery");check(motion,"settings switch visible before About");
        const auto motionBefore=motion->property("checked");
        click(motion);
        qInfo("Opening About");
        click(findInWindows("weatherOpenAbout"));QTest::qWait(500);
        auto about=findInWindows("weatherAboutView");check(about,"custom About view opens inside settings");
        check(eval(window,"pageStack.depth")==desktopDepth,"About does not push a desktop page");
        check(eval(window,"[settingsDialogLoader.item.x,settingsDialogLoader.item.y,settingsDialogLoader.item.width,settingsDialogLoader.item.height].join(',')")==settingsGeometry,"About retains settings popup geometry");
        check(eval(about,"aboutData.version.length > 0 && aboutData.authors.length > 0 && aboutData.licenses.length > 0").toBool(),"About preserves real version, credits and license data");
        check(eval(window,"pageStack.layer.enabled").toBool()==transparent,"About retains theme-aware backdrop blur");
        check(!findInWindows("weatherCloseSettings"),"desktop About has no close control");
        capture(window,"about");
        auto license=findInWindows("weatherAboutLicense");check(license,"application license is available");
        eval(about,QString("contentItem.contentY += %1").arg(license->mapToItem(about,QPointF()).y()-80));QTest::qWait(200);
        click(license);
        check(license->property("checked").toBool(),"license text expands inside About");
        capture(window,"about-license");
        click(license);
        eval(about,"contentItem.contentY=contentItem.contentHeight-contentItem.height");capture(window,"about-details");
        qInfo("Returning from About");
        click(findInWindows("weatherAboutBack"));QTest::qWait(500);
        check(findInWindows("weatherOpenAbout") && motion->property("checked")!=motionBefore,"Back restores Settings and preserves edits");
        click(motion);
        click(findInWindows("weatherOpenAbout"));QTest::qWait(500);
        check(!findInWindows("weatherCloseSettings"),"About closes through the Settings traffic light after going back");
        click(findInWindows("weatherAboutBack"));QTest::qWait(400);
        click(findInWindows("weatherCloseSettings"));QTest::qWait(600);
        check(!eval(window,"settingsDialogLoader.isOpen").toBool(),"circular settings close button closes the dialog");
        check(window->property("sequoiaModalAmount").toDouble()==0,"closing popup releases decoration dimming");
        check(!eval(window,"pageStack.layer.enabled || background.scenery.layer.enabled").toBool(),"closing settings releases backdrop blur");
        eval(dashboard,"applicationWindow().openSettings()");QTest::qWait(300);
        check(findInWindows("weatherOpenAbout") && !findInWindows("weatherAboutBack"),"reopening settings starts at Settings");
        click(findInWindows("weatherCloseSettings"));QTest::qWait(600);
        qInfo("Checking location dialogs after About");
        eval(dashboard,"applicationWindow().openLocationsList()");QTest::qWait(300);
        check(eval(window,"locationsListDialogLoader.item.background.color.a < 0.9 && pageStack.layer.enabled && background.scenery.layer.enabled").toBool(),"rendered management dialog has translucency and backdrop blur");
        checkDesktopHeader("weatherCloseLocations","weatherLocationDialogTitle");
        capture(window,"locations");
        click(findInWindows("weatherManageAddLocation"));QTest::qWait(400);
        check(findInWindows("weatherLocationSearchField") && eval(window,"pageStack.layer.enabled").toBool(),"switching from management to search retains blur");
        checkDesktopHeader("weatherCloseLocationSearch","weatherLocationDialogTitle");
        capture(window,"location-search");
        click(findInWindows("weatherCloseLocationSearch"));QTest::qWait(600);
        check(!eval(window,"pageStack.layer.enabled || background.scenery.layer.enabled").toBool(),"closing location dialogs releases all blur layers");
        qInfo("PASS: rendered theme-aware settings, location management translucency, blur, search transition and close");
        window->close();return;
    }
    auto temperature=find(dashboard,"weatherTemperature");check(temperature,"temperature label");
    auto before=temperature->property("text").toString();
    eval(dashboard,"settingsModel.temperatureUnits='Fahrenheit'");QTest::qWait(100);
    check(temperature->property("text").toString()!=before,"temperature unit conversion");
    eval(dashboard,"settingsModel.temperatureUnits='Celsius'");
    // Select a day using its actual button, then check that hourly and detail models follow.
    auto day=find(dashboard,"weatherDay2");
    auto scroll=find(dashboard,"weatherScroll");
    eval(scroll,"contentItem.contentY=400");QTest::qWait(200);click(day);
    check(eval(dashboard,"location.selectedDay===2 && selected.date.getDate()===days[2].date.getDate()").toBool(),"daily selection updates details");
    checkForecastRows(dashboard);
    eval(scroll,"contentItem.contentY=0");QTest::qWait(200);
    click(find(dashboard,"weatherFlatStyle"));
    check(!dashboard->property("dynamic").toBool(),"flat style switch");
    checkStylePill(dashboard);
    click(find(dashboard,"weatherFlatStyle"));
    check(find(dashboard,"weatherFlatStyle")->property("checked").toBool(),"selected style stays selected when clicked again");
    auto dynamicButton=find(dashboard,"weatherDynamicStyle");dynamicButton->forceActiveFocus();
    QTest::keyClick(window,Qt::Key_Space);QTest::qWait(200);
    check(dashboard->property("dynamic").toBool(),"style selector supports keyboard activation");
    checkStylePill(dashboard);click(find(dashboard,"weatherFlatStyle"));
    capture(window,"flat");
    check(window->color().alpha()==(qEnvironmentVariableIntValue("WEATHER_ALPHA")<255?0:255),"flat window uses transparent clear color only for the transparent palette");
    check(qAbs(window->grabWindow().pixelColor(5,100).alpha()-qEnvironmentVariableIntValue("WEATHER_ALPHA"))<=1,"rendered flat margin preserves palette transparency");
    // Native settings and location management remain reachable.
    click(find(dashboard,"weatherSettings"));
    check(eval(dashboard,"applicationWindow().isDialogOpen").toBool(),"native settings dialog opens");
    check(qAbs(eval(window,"settingsDialogLoader.item.background.color.a").toDouble()*255-qEnvironmentVariableIntValue("WEATHER_ALPHA"))<=1,"settings surface matches theme opacity");
    auto motion=findInWindows("weatherAnimateScenery");
    check(motion,"settings motion switch visible");
    check(find(motion,"sequoiaSwitchTrack"),"settings uses the shared Sequoia switch indicator");
    capture(motion->window(),"settings");
    checkCardTransparency(dashboard);
    click(motion);
    check(!eval(dashboard,"settingsModel.animateWeather").toBool(),"settings switch saves mouse changes");
    motion->forceActiveFocus();QTest::keyClick(motion->window(),Qt::Key_Space);QTest::qWait(200);
    check(eval(dashboard,"settingsModel.animateWeather").toBool(),"settings switch saves keyboard changes");
    eval(window,"settingsDialogLoader.item.close()");QTest::qWait(600);
    eval(dashboard,"applicationWindow().openLocationsList()");QTest::qWait(200);
    check(eval(dashboard,"applicationWindow().isDialogOpen").toBool(),"native location dialog opens");
    check(eval(window,"locationsListDialogLoader.item.background.color.a < 0.9").toBool(),"management dialog uses a translucent surface");
    if(qEnvironmentVariable("WEATHER_RENDERED")=="1")
        check(eval(window,"pageStack.layer.enabled && background.scenery.layer.enabled").toBool(),"management dialog blurs the forecast and scenery");
    auto managed=findInWindows("weatherManagedLocations");check(managed,"location management list visible");
    auto addLocation=findInWindows("weatherManageAddLocation");check(addLocation,"management add location button visible");
    addLocation->forceActiveFocus();
    capture(managed->window(),"locations");
    click(addLocation);QTest::qWait(400);
    check(findInWindows("weatherLocationSearchField"),"management add button opens location search");
    click(findInWindows("weatherCloseLocationSearch"));QTest::qWait(600);
    eval(dashboard,"applicationWindow().openLocationsList()");QTest::qWait(200);
    click(findInWindows("weatherManagedLocation1"));QTest::qWait(600);
    check(!eval(dashboard,"applicationWindow().isDialogOpen").toBool(),"dialogs close");
    check(!eval(window,"pageStack.layer.enabled && background.scenery.layer.enabled").toBool(),"closing location management releases backdrop blur");
    check(eval(dashboard,"location.name==='Monterey'").toBool(),"management row selects its location");
    eval(dashboard,"switchPageIndex(1)");
    check(eval(dashboard,"location.name==='Monterey'").toBool(),"switch saved location");
    check(eval(find(dashboard,"weatherDay0"),"modelData.minTemp").toDouble()==29,"daily rows switch to the new location's temperatures");
    checkForecastRows(dashboard);
    click(find(dashboard,"weatherDynamicStyle"));capture(window,"night");
    eval(dashboard,"settingsModel.animateWeather=false;settingsModel.save()");
    check(!eval(dashboard,"settingsModel.animateWeather").toBool(),"motion can be disabled");
    eval(dashboard,"switchPageIndex(0)");
    checkForecastRows(dashboard);
    window->resize(760,760);capture(window,"compact");
    checkForecastRows(dashboard);
    window->resize(390,760);capture(window,"narrow");
    checkForecastRows(dashboard);
    check(!dashboard->property("sidebar").toBool(),"responsive sidebar");
    eval(dashboard,"applicationWindow().openSettings()");QTest::qWait(250);
    auto compactMotion=find(window->contentItem(),"weatherAnimateScenery");
    check(compactMotion,"compact settings page has the Sequoia switch");
    check(eval(compactMotion,"height >= contentItem.implicitHeight + topPadding + bottomPadding - 1").toBool(),"compact motion description fits without overlapping the next setting");
    capture(window,"settings-narrow");
    click(findInWindows("weatherOpenAbout"));QTest::qWait(300);
    check(findInWindows("weatherAboutView"),"compact settings opens the same custom About content");
    capture(window,"about-narrow");
    eval(dashboard,"applicationWindow().pageStack.pop()");QTest::qWait(250);
    eval(dashboard,"applicationWindow().pageStack.pop()");QTest::qWait(250);
    click(find(dashboard,"weatherRefresh"));
    QTest::qWait(300);
    check(eval(dashboard,"hasWeather && !location.loading && location.errorMessage.length===0").toBool(),"refresh completes without discarding forecast");
    check(qEnvironmentVariable("XDG_CACHE_HOME").startsWith("/tmp/sequoia-weather-test-"),"cache deletion restricted to test");
    QDir(qEnvironmentVariable("XDG_CACHE_HOME")+"/kweather/cache").removeRecursively();
    QNetworkProxy::setApplicationProxy(QNetworkProxy(QNetworkProxy::HttpProxy,"127.0.0.1",9));
    eval(dashboard,"location.update()");
    for(int i=0;i<50 && eval(dashboard,"location.loading").toBool();++i)QTest::qWait(100);
    check(eval(dashboard,"hasWeather && !location.loading && location.errorMessage.length>0").toBool(),"failed refresh preserves the last forecast");
    capture(window,"offline");
    window->resize(1180,820);QTest::qWait(200);
    eval(dashboard,"applicationWindow().openLocationsList()");QTest::qWait(250);
    click(findInWindows("weatherDeleteLocation0"));
    check(eval(dashboard,"WeatherLocationListModel.count===1").toBool(),"management delete removes one location");
    click(findInWindows("weatherDeleteLocation0"));
    QTest::qWait(200);
    auto welcome=find(window->contentItem(),"sequoiaWeatherWelcome");
    check(welcome && welcome->isVisible(),"removing the last location returns to welcome");
    qInfo("PASS: forecasts, units, day/location selection, temperature-bar bounds, styles, palette alpha, settings, location management, reduced motion, responsive layouts and refresh");
    window->close();
}
static void start() {
    qunsetenv("LD_PRELOAD");
    if(qEnvironmentVariable("WEATHER_EMPTY")=="1")QNetworkProxy::setApplicationProxy(QNetworkProxy(QNetworkProxy::HttpProxy,"127.0.0.1",9));
    auto timer=new QTimer(qApp);
    QObject::connect(timer,&QTimer::timeout,[timer]{
        for(auto w:QGuiApplication::allWindows())if(auto window=qobject_cast<QQuickWindow*>(w)) {
            if(qEnvironmentVariable("WEATHER_WELCOME")=="1") {
                if(auto welcome=find(window->contentItem(),"sequoiaWeatherWelcome")) {
                    timer->stop();runWelcome(window,welcome);return;
                }
                continue;
            }
            if(auto dashboard=find(window->contentItem(),"sequoiaWeatherDashboard")) {
                timer->stop();run(window,dashboard);return;
            }
        }
    });timer->start(100);
    QTimer::singleShot(24000,qApp,[]{check(false,"weather test timed out");});
}
Q_COREAPP_STARTUP_FUNCTION(start)
