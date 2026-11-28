// SPDX-License-Identifier: GPL-2.0-or-later
#include <QApplication>
#include <QQmlContext>
#include "ColorSettings.h"
#include <QIcon>
#include <QFile>
#include <QDir>
#include <QTemporaryDir>
#include <QQmlApplicationEngine>
#include <QQmlError>
#include <QQuickWindow>
#include <QQuickItem>
#include <QQuickItemGrabResult>
#include <QQuickStyle>
#include <QTest>
#include <QSignalSpy>
#include <QJSValue>
#include <QQmlProperty>
#include <cstdio>
#include <memory>
static void require(bool value,const char *message){if(!value){fprintf(stderr,"FAIL: %s\n",message);std::exit(1);}}
static QList<QQuickItem*> items(QQuickItem *root){QList<QQuickItem*> result{root};for(int i=0;i<result.size();++i)result.append(result[i]->childItems());return result;}
int main(int argc,char **argv){
    bool check=false;QString capture,source;
    for(int i=1;i<argc;++i){const QString a=QString::fromLocal8Bit(argv[i]);if(a=="--check")check=true;else if(a=="--capture" && i+1<argc)capture=QString::fromLocal8Bit(argv[++i]);else if(a=="--catalog" && i+1<argc)source=QString::fromLocal8Bit(argv[++i]);else{fprintf(stderr,"Unknown argument: %s\n",argv[i]);return 1;}}
    std::unique_ptr<QTemporaryDir> sandbox;
    if(check){sandbox=std::make_unique<QTemporaryDir>(QDir::tempPath()+"/sequoia-components-check-XXXXXX");qputenv("XDG_CONFIG_HOME",sandbox->path().toUtf8());}
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    QApplication app(argc,argv);app.setApplicationName(QStringLiteral("Sequoia Component Library"));app.setOrganizationName(QStringLiteral("Sequoia"));app.setDesktopFileName(QStringLiteral("org.sequoia.ComponentCatalog"));
    QIcon::setThemeSearchPaths(QStringList{QDir::homePath()+"/.local/share/icons","/usr/share/icons"}+QIcon::themeSearchPaths());QIcon::setThemeName(QStringLiteral("SequoiaTahoe-dark"));
    app.setWindowIcon(QIcon(QCoreApplication::applicationDirPath()+"/assets/icon.svg"));
    QQmlApplicationEngine engine;engine.addImportPath(QCoreApplication::applicationDirPath()+"/qml");
    QStringList errors;
    QObject::connect(&engine,&QQmlEngine::warnings,&app,[&](const QList<QQmlError>& warnings){for(const auto &warning:warnings){errors.append(warning.toString());fprintf(stderr,"%s\n",qPrintable(warning.toString()));}});
    if(source.isEmpty())source=QCoreApplication::applicationDirPath()+"/catalog/Main.qml";
    engine.rootContext()->setContextProperty("kdeColorsSnapshot", colorSettingsSnapshot());
    engine.load(QUrl::fromLocalFile(source));require(!engine.rootObjects().isEmpty(),"Catalog could not load");
    auto window=qobject_cast<QQuickWindow*>(engine.rootObjects().first());require(window,"Catalog window missing");
    if(!check && capture.isEmpty())return app.exec();
    QTest::qWait(1200);
    auto find=[&](const QString &name){for(auto item:items(window->contentItem()))if(item->objectName()==name)return item;return static_cast<QQuickItem*>(nullptr);};
    auto save=[&](const QString &name){const auto frame=window->grabWindow();require(!frame.isNull(),"No rendered catalog image");require(frame.save(capture+"/"+name+".png"),"Could not save catalog image");};
    auto choose=[&](const QString &material,const QString &mode){
        window->setProperty("previewMaterial",material);window->setProperty("previewMode",mode);QTest::qWait(100);
    };
    auto reveal=[&](QQuickItem *item){
        QMetaObject::invokeMethod(window,"revealItem",Q_ARG(QVariant,QVariant::fromValue(item)));QTest::qWait(80);
    };
    if(!capture.isEmpty()){
        QDir().mkpath(capture);
        for(const QString &section:{"Pill","Circle","Rounded rectangle","Rounded square","Freeform"}){
            window->resize(1500,section=="Rounded rectangle" ? 1500 : 1080);
            window->setProperty("section",section);QTest::qWait(350);save(QString(section).toLower().replace(' ','-'));
        }
        window->resize(1500,1080);window->setProperty("section","Pill");
        for(const QString &material:{"solid","transparent","glass"})for(const QString &mode:{"light","dark"}){
            choose(material,mode);save("pill-"+material+"-"+mode);
        }
        choose("glass","dark");
        window->resize(1500,1080);window->setProperty("section","Pill");QTest::qWait(200);
    }
    if(check){
        for(const QString &material:{"solid","transparent","glass"})for(const QString &mode:{"light","dark"}){
            choose(material,mode);
            auto sample=find("sample-"+material+"-"+mode);
            int count=0;for(auto item:items(window->contentItem()))if(item->objectName().startsWith("sample-"))++count;
            require(count==1 && sample && sample->width()>200 && sample->height()>250,"Exactly one live preview required");
            require(sample->property("shaderAvailable").toBool(),"Catalog must exercise GPU blur shaders");
        }
        for(const QString &material:{"solid","transparent","glass"})for(const QString &mode:{"light","dark"}){
            choose(material,mode);window->setProperty("section","Circle");QTest::qWait(100);
            auto swatch=find("catalog-color-swatch-e93a9a");require(swatch,"Color swatch sample missing");reveal(swatch);
            swatch->forceActiveFocus();QTest::keyClick(window,Qt::Key_Space);require(swatch->property("checked").toBool(),"Color swatch keyboard selection failed");
            window->setProperty("section","Rounded rectangle");QTest::qWait(100);
            auto preview=find("catalog-color-scheme-preview");require(preview&&preview->width()>200,"Scheme preview sample missing");
            auto trigger=find("catalog-color-dialog-trigger");require(trigger,"Color dialog sample missing");reveal(trigger);
            QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,trigger->mapToScene(QPointF(trigger->width()/2,trigger->height()/2)).toPoint());QTest::qWait(150);
            auto sample=find("sample-"+material+"-"+mode);auto dialog=sample->findChild<QObject*>("catalog-color-dialog");require(dialog&&dialog->property("visible").toBool(),"Shared color chooser failed to open");
            auto hex=find("catalogColorHex");require(hex,"Color hex input missing");hex->setProperty("text","#12");QTest::qWait(50);require(!find("catalogColorApply")->isEnabled(),"Invalid hex accepted");
            QMetaObject::invokeMethod(dialog,"chooseColor",Q_ARG(QVariant,QVariant("#123456")));require(find("catalogColorApply")->isEnabled(),"Valid hex rejected");
            QSignalSpy accepted(dialog,SIGNAL(accepted()));auto apply=find("catalogColorApply");QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,apply->mapToScene(QPointF(apply->width()/2,apply->height()/2)).toPoint());QTest::qWait(100);require(accepted.count()==1&&!dialog->property("visible").toBool(),"Color chooser acceptance failed");
        }
        window->setProperty("section","Pill");QTest::qWait(250);
        for(const QString &material:{"solid","transparent","glass"})for(const QString &mode:{"light","dark"}){
            choose(material,mode);
            for(const QString &kind:{"standard","large","text","selected"}){
                auto button=find("catalog-pill-"+kind);require(button,"Pill sample missing");
                auto background=qobject_cast<QQuickItem*>(button->property("background").value<QObject*>());
                const qreal expectedHeight=kind=="large" ? 56 : 42;
                require(qAbs(button->height()-expectedHeight)<1 && background && qAbs(background->property("radius").toReal()-expectedHeight/2)<1,"Pill size or radius incorrect");
                require(QQmlProperty::read(button,"icon.name").toString().isEmpty()==(kind=="text"),"Pill icon variant incorrect");
                reveal(button);
                QSignalSpy clicked(button,SIGNAL(clicked()));
                const bool selectedExample=kind=="selected";
                if(selectedExample)require(button->property("checked").toBool(),"Selected pill must start checked");
                QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,button->mapToScene(QPointF(button->width()/2,button->height()/2)).toPoint());QTest::qWait(40);
                if(selectedExample)require(!button->property("checked").toBool(),"Selected pill did not toggle off");
                button->forceActiveFocus(Qt::TabFocusReason);QTest::keyClick(window,Qt::Key_Space);QTest::qWait(40);
                require(clicked.size()==2,"Pill pointer or keyboard activation failed");
                if(selectedExample)require(button->property("checked").toBool(),"Selected pill did not toggle on from keyboard");
            }
        }
        for(const QString &material:{"solid","transparent","glass"})for(const QString &mode:{"light","dark"}){
            choose(material,mode);
            for(const QString &key:{"back","forward","up","down","first","last","home","all","related"}){
                for(const QString &prefix:{"catalog-pill-nav-","catalog-pill-nav-icon-"}){
                    if(prefix.endsWith("icon-") && (key=="all" || key=="related"))continue;
                    auto button=find(prefix+key);require(button,"Navigation pill missing");
                    auto background=qobject_cast<QQuickItem*>(button->property("background").value<QObject*>());
                    require(button->width()>button->height() && qAbs(button->height()-42)<1 && background && qAbs(background->property("radius").toReal()-21)<1,"Navigation must be a pill, not a circle");
                    reveal(button);QSignalSpy clicked(button,SIGNAL(clicked()));
                    QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,button->mapToScene(QPointF(button->width()/2,button->height()/2)).toPoint());
                    require(clicked.size()==1,"Navigation pill did not activate");
                }
            }
            for(const QString &key:{"home","quick","appearance"}){
                auto button=find("catalog-pill-page-"+key);require(button,"Sidebar navigation pill missing");
                reveal(button);button->forceActiveFocus(Qt::TabFocusReason);QTest::keyClick(window,Qt::Key_Space);QTest::qWait(40);
                require(button->property("highlighted").toBool(),"Sidebar pill selection failed");
                for(const QString &other:{"home","quick","appearance"})if(other!=key)require(!find("catalog-pill-page-"+other)->property("highlighted").toBool(),"Multiple sidebar pages selected");
            }
        }
        for(const QString &material:{"solid","transparent","glass"})for(const QString &mode:{"light","dark"}){
            choose(material,mode);
            auto slider=find("catalog-audio-slider");require(slider,"Audio slider missing");
            reveal(slider);
            auto handle=qobject_cast<QQuickItem*>(slider->property("handle").value<QObject*>());
            require(handle && handle->width()>handle->height() && qAbs(handle->property("radius").toReal()-handle->height()/2)<1,"Audio handle must be a small pill");
            slider->setProperty("value",50);slider->forceActiveFocus(Qt::TabFocusReason);
            QTest::keyClick(window,Qt::Key_Right);require(slider->property("value").toDouble()==51,"Audio keyboard step failed");
            QTest::keyClick(window,Qt::Key_Home);require(slider->property("value").toDouble()==0,"Audio minimum failed");
            QTest::keyClick(window,Qt::Key_End);require(slider->property("value").toDouble()==100,"Audio maximum failed");
            slider->setProperty("value",25);QTest::qWait(40);
            const auto start=handle->mapToScene(QPointF(handle->width()/2,handle->height()/2)).toPoint();
            const qreal targetX=slider->property("leftPadding").toReal()+handle->width()/2+.75*(slider->property("availableWidth").toReal()-handle->width());
            const auto end=slider->mapToScene(QPointF(targetX,slider->height()/2)).toPoint();
            QTest::mousePress(window,Qt::LeftButton,Qt::NoModifier,start);QTest::mouseMove(window,end,30);QTest::mouseRelease(window,Qt::LeftButton,Qt::NoModifier,end);
            require(qAbs(slider->property("value").toDouble()-75)<=1,"Audio handle drag failed");
            const auto before=slider->property("value");slider->setEnabled(false);
            QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,start);QTest::keyClick(window,Qt::Key_Left);
            require(slider->property("value")==before,"Disabled audio slider changed");
            slider->setEnabled(true);slider->setProperty("value",65);
            if(!capture.isEmpty())save("audio-slider-"+material+"-"+mode);
        }
        window->setProperty("section","Rounded rectangle");QTest::qWait(250);
        for(const QString &material:{"solid","transparent","glass"})for(const QString &mode:{"light","dark"}){
            choose(material,mode);
            auto button=find("catalog-related-"+material+"-"+mode);require(button,"Menu trigger missing");
            reveal(button);
            auto popup=button->property("popup").value<QObject*>();require(popup,"Menu missing");
            QSignalSpy spy(popup,SIGNAL(opened()));
            for(int index=0;index<3;++index){
                const auto point=button->mapToScene(QPointF(button->width()/2,button->height()/2)).toPoint();
                QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,point);QTest::qWait(180);
                require(popup->property("visible").toBool(),"Menu did not open");
                require(popup->property("width").toReal()>120 && popup->property("height").toReal()>150,"Menu collapsed instead of fitting its labels");
                if(index==0 && !capture.isEmpty())save("menu-"+material+"-"+mode);
                QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,point);QTest::qWait(180);
                require(!popup->property("visible").toBool(),"Menu reopened after dismissal");
                require(spy.count()==index+1,"Menu flashed open");
            }
        }
        // New settings controls retain the Qt input and exclusivity contracts.
        for(const QString &material:{"solid","transparent","glass"})for(const QString &mode:{"light","dark"}){
            choose(material,mode);window->setProperty("section","Pill");QTest::qWait(100);
            auto slider=find("catalog-settings-slider");require(slider,"Settings slider missing");reveal(slider);
            slider->forceActiveFocus();QTest::keyClick(window,Qt::Key_Home);require(slider->property("value").toInt()==0,"Settings slider minimum failed");
            QTest::keyClick(window,Qt::Key_End);require(slider->property("value").toInt()==6,"Settings slider maximum failed");
            QTest::keyClick(window,Qt::Key_Left);require(slider->property("value").toInt()==5,"Settings slider discrete key step failed");
            auto handle=slider->property("handle").value<QQuickItem*>();require(handle,"Settings slider handle missing");
            auto start=handle->mapToScene(QPointF(handle->width()/2,handle->height()/2)).toPoint();
            const auto end=slider->mapToScene(QPointF(slider->property("leftPadding").toReal()+handle->width()/2+(slider->property("availableWidth").toReal()-handle->width())/2,slider->height()/2)).toPoint();
            QTest::mousePress(window,Qt::LeftButton,Qt::NoModifier,start);QTest::mouseMove(window,end,30);QTest::mouseRelease(window,Qt::LeftButton,Qt::NoModifier,end);
            require(slider->property("value").toInt()==3,"Settings slider drag did not snap to its step");
            window->setProperty("section","Rounded rectangle");QTest::qWait(100);
            for(const QString &kind:{"information","success","warning","error"}){
                auto message=find("catalog-message-"+kind);require(message,"Message sample missing");message->setProperty("sampleDismissed",false);reveal(message);
                require(message->height()>=58 && message->property("severity").toString()==kind,"Message content size or severity incorrect");
                auto dismiss=message->property("dismissButton").value<QQuickItem*>();require(dismiss,"Message dismissal control missing");
                QSignalSpy dismissed(message,SIGNAL(dismissed()));dismiss->forceActiveFocus();QTest::keyClick(window,Qt::Key_Space);require(dismissed.count()==1 && !message->isVisible(),"Message keyboard dismissal failed");
                message->setProperty("sampleDismissed",false);
            }
            if(!capture.isEmpty()){reveal(find("catalog-message-information"));save("messages-"+material+"-"+mode);}
            auto live=find("catalog-live-preview");require(live && live->property("previewItem").value<QQuickItem*>(),"Live preview failed to load content");reveal(live);
            QSignalSpy liveClicked(live,SIGNAL(clicked())), liveActions(live,SIGNAL(actionsRequested()));
            QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,live->mapToScene(QPointF(live->width()/2,80)).toPoint());require(liveClicked.count()==1,"Live preview content consumed selection");
            live->forceActiveFocus();QTest::keyClick(window,Qt::Key_Space);require(liveClicked.count()==2,"Live preview keyboard selection failed");
            auto liveTrigger=live->property("actionsButton").value<QQuickItem*>();require(liveTrigger,"Live preview actions missing");
            QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,liveTrigger->mapToScene(QPointF(liveTrigger->width()/2,liveTrigger->height()/2)).toPoint());require(liveActions.count()==1 && liveClicked.count()==2,"Live preview actions changed selection");
            live->setEnabled(false);QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,live->mapToScene(QPointF(live->width()/2,80)).toPoint());require(liveClicked.count()==2,"Disabled preview selected");live->setEnabled(true);
            if(!capture.isEmpty())save("live-preview-"+material+"-"+mode);
            auto preview=find("catalog-theme-preview"), automatic=find("catalog-theme-automatic");require(preview && automatic,"Theme preview samples missing");
            reveal(automatic);automatic->forceActiveFocus();QTest::keyClick(window,Qt::Key_Space);
            require(automatic->property("checked").toBool() && !preview->property("checked").toBool(),"Theme cards are not exclusive or keyboard selectable");
            auto change=preview->property("changeButton").value<QQuickItem*>();require(change,"Theme change button missing");QSignalSpy changed(preview,SIGNAL(changeRequested()));
            reveal(preview);QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,change->mapToScene(QPointF(change->width()/2,change->height()/2)).toPoint());
            require(changed.count()==1 && automatic->property("checked").toBool(),"Theme change button changed the active radio selection");
            if(!capture.isEmpty())save("theme-preview-"+material+"-"+mode);
            auto choice=find("catalog-choice-card"), alternative=find("catalog-choice-alternative");require(choice && alternative,"Choice cards missing");
            reveal(alternative);alternative->forceActiveFocus();QTest::keyClick(window,Qt::Key_Space);
            require(alternative->property("checked").toBool() && !choice->property("checked").toBool(),"Choice cards are not exclusive or keyboard selectable");
            reveal(choice);QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,choice->mapToScene(QPointF(choice->width()/2,choice->height()/2)).toPoint());
            require(choice->property("checked").toBool() && !alternative->property("checked").toBool(),"Choice card pointer activation failed");
            alternative->setEnabled(false);QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,alternative->mapToScene(QPointF(alternative->width()/2,alternative->height()/2)).toPoint());
            require(choice->property("checked").toBool(),"Disabled choice card changed selection");alternative->setEnabled(true);
            if(!capture.isEmpty())save("choice-cards-"+material+"-"+mode);
        }
        for(const QString &material:{"solid","transparent","glass"})for(const QString &mode:{"light","dark"}){
            choose(material,mode);window->setProperty("section","Pill");QTest::qWait(100);
            auto check=find("catalog-check-pill");require(check,"Check pill missing");reveal(check);check->forceActiveFocus();
            const bool wasChecked=check->property("checked").toBool();QTest::keyClick(window,Qt::Key_Space);require(check->property("checked").toBool()!=wasChecked,"Check pill keyboard toggle failed");
            QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,check->mapToScene(QPointF(check->width()/2,check->height()/2)).toPoint());require(check->property("checked").toBool()==wasChecked,"Check pill pointer toggle failed");
            check->setEnabled(false);QTest::keyClick(window,Qt::Key_Space);require(check->property("checked").toBool()==wasChecked,"Disabled check pill toggled");check->setEnabled(true);
            auto spin=find("catalog-spin-pill");require(spin,"Spin pill missing");reveal(spin);spin->setProperty("value",30);spin->forceActiveFocus();
            QTest::keyClick(window,Qt::Key_Up);require(spin->property("value").toInt()==31,"Spin pill keyboard increment failed");
            QTest::keyClick(window,Qt::Key_Down);require(spin->property("value").toInt()==30,"Spin pill keyboard decrement failed");
            spin->setProperty("value",99);QTest::keyClick(window,Qt::Key_Up);require(spin->property("value").toInt()==99,"Spin pill exceeded its upper bound");spin->setProperty("value",30);
            auto field=find("catalog-text-pill");require(field,"Text pill missing");reveal(field);field->forceActiveFocus();QTest::keyClick(window,Qt::Key_A,Qt::ControlModifier);for(const auto key:QByteArray("Sequoia"))QTest::keyClick(window,key);require(field->property("text").toString()=="Sequoia","Text pill editing failed");
            window->setProperty("section","Rounded rectangle");QTest::qWait(100);auto preview=find("catalog-rounded-preview");require(preview && preview->property("ready").toBool(),"Rounded preview artwork did not load");reveal(preview);
            auto grab=preview->grabToImage();require(bool(grab),"Cannot capture rounded image alpha");QSignalSpy ready(grab.data(),&QQuickItemGrabResult::ready);if(grab->image().isNull())require(ready.wait(1500),"Rounded image capture timed out");const auto pixels=grab->image();
            require(pixels.pixelColor(0,0).alpha()==0 && pixels.pixelColor(pixels.width()-1,0).alpha()==0 && pixels.pixelColor(0,pixels.height()-1).alpha()==0 && pixels.pixelColor(pixels.width()-1,pixels.height()-1).alpha()==0,"Preview corners are still square");
            require(pixels.pixelColor(pixels.width()/2,pixels.height()/2).alpha()>240,"Rounded split preview has a gap in its center");
            auto trigger=find("catalog-surface-dialog-trigger");reveal(trigger);QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,trigger->mapToScene(QPointF(trigger->width()/2,trigger->height()/2)).toPoint());QTest::qWait(150);
            auto dialog=window->findChild<QObject*>("catalog-surface-dialog");require(dialog && dialog->property("visible").toBool(),"Shared surface dialog did not open");
            if(!capture.isEmpty())save("surface-dialog-"+material+"-"+mode);
            QTest::keyClick(window,Qt::Key_Escape);QTest::qWait(150);require(!dialog->property("visible").toBool(),"Surface dialog Escape failed");
            auto accountTrigger=find("catalog-account-dialog-trigger");require(accountTrigger,"Account dialog example missing");reveal(accountTrigger);
            for(const auto &action:QStringList{"cancel","modify","delete","escape"}) {
                QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,accountTrigger->mapToScene(QPointF(accountTrigger->width()/2,accountTrigger->height()/2)).toPoint());QTest::qWait(150);
                auto account=window->findChild<QObject*>("catalog-account-dialog");require(account && account->property("visible").toBool(),"Account dialog did not reopen");
                auto cancel=find("catalog-account-cancel"),modify=find("catalog-account-modify"),remove=find("catalog-account-delete");
                require(cancel && modify && remove && qAbs(cancel->height()-modify->height())<1 && qAbs(cancel->height()-remove->height())<1,"Account buttons do not share a height");
                if(action=="cancel" && !capture.isEmpty())save("account-dialog-"+material+"-"+mode);
                if(action=="escape")QTest::keyClick(window,Qt::Key_Escape);
                else { auto button=find("catalog-account-"+action);button->forceActiveFocus();QTest::keyClick(window,Qt::Key_Space); }
                QTest::qWait(150);require(!account->property("visible").toBool(),"Account action or Escape failed to dismiss");
            }
        }
        // The toolbar selectors change the same preview through keyboard input.
        auto materialSelector=find("catalog-material-selector");auto modeSelector=find("catalog-mode-selector");
        require(materialSelector && modeSelector,"Preview selectors missing");
        materialSelector->forceActiveFocus();QTest::keyClick(window,Qt::Key_Home);QTest::qWait(80);
        require(window->property("previewMaterial")=="solid","Material selector did not change the preview");
        modeSelector->forceActiveFocus();QTest::keyClick(window,Qt::Key_Home);QTest::qWait(80);
        require(window->property("previewMode")=="light","Mode selector did not change the preview");
        window->resize(900,680);window->setProperty("section","Pill");QTest::qWait(200);
        auto narrow=find("sample-solid-light");require(narrow && narrow->width()<=638,"Preview overflowed at minimum width");
        if(!capture.isEmpty())save("pill-compact");
        window->resize(1500,1320);
        window->setProperty("section","Rounded rectangle");QTest::qWait(250);
        for(const QString &material:{"solid","transparent","glass"})for(const QString &mode:{"light","dark"}){
            choose(material,mode);
            auto resetSample=find("sample-"+material+"-"+mode);
            resetSample->setProperty("colorDraft",QVariant::fromValue(engine.toScriptValue(QVariantMap{{"scheme","BreezeLight"},{"source","scheme"},{"custom","#0055ff"}})));
            QTest::qWait(80);
            auto grid=find("settings-grid-"+material+"-"+mode);require(grid,"Settings grid missing");
            auto within=[&](const QString &key){for(auto item:items(grid))if(item->objectName()=="setting-"+key)return item;return static_cast<QQuickItem*>(nullptr);};
            auto sample=find("sample-"+material+"-"+mode);
            auto source=within("source");require(source,"Accent selector missing");
            auto custom=within("custom");require(custom && !custom->isEnabled(),"Custom accent must be disabled for scheme source");
            source->forceActiveFocus();QTest::keyClick(window,Qt::Key_End);QTest::qWait(80);
            require(sample->property("colorDraft").value<QJSValue>().toVariant().toMap().value("source")=="custom","Accent selection did not update draft");
            require(within("source")==source && source->hasActiveFocus(),"Editing rebuilt controls or lost keyboard focus");
            require(custom->isEnabled(),"Custom accent did not enable");
            custom->forceActiveFocus();QTest::keyClick(window,Qt::Key_A,Qt::ControlModifier);for(char c:QByteArray("#123456"))QTest::keyClick(window,c);QTest::keyClick(window,Qt::Key_Return);QTest::qWait(80);
            require(sample->property("colorDraft").value<QJSValue>().toVariant().toMap().value("custom")=="#123456","Color edit did not update draft");
            QTest::keyClick(window,Qt::Key_A,Qt::ControlModifier);for(char c:QByteArray("#12"))QTest::keyClick(window,c);QTest::keyClick(window,Qt::Key_Tab);QTest::qWait(40);
            require(custom->property("text")=="#123456","Incomplete color was not restored on blur");
            QSignalSpy edits(grid,SIGNAL(settingEdited(QString,QVariant)));
            require(edits.isValid(),"Setting edit signal missing");
            QVariantList fields{
                QVariantMap{{"key","switch"},{"label","Enabled"},{"type","toggle"},{"value",false}},
                QVariantMap{{"key","amount"},{"label","Amount"},{"type","range"},{"value",20},{"minimum",0},{"maximum",100},{"step",5}},
                QVariantMap{{"key","locked"},{"label","Read only"},{"type","color"},{"value","#abcdef"},{"readOnly",true}}
            };
            QQmlProperty::write(grid,"model",fields);QTest::qWait(100);
            require(edits.isEmpty(),"Model updates emitted user edits");
            auto toggle=within("switch");require(toggle,"Toggle editor missing");
            toggle->forceActiveFocus();QTest::keyClick(window,Qt::Key_Space);QTest::qWait(40);
            require(edits.size()==1 && edits.last()[0]=="switch" && edits.last()[1].toBool(),"Toggle keyboard edit failed");
            auto slider=within("amount");require(slider,"Range editor missing");
            slider->forceActiveFocus();QTest::keyClick(window,Qt::Key_Right);QTest::qWait(40);
            require(edits.size()==2 && edits.last()[0]=="amount" && edits.last()[1].toDouble()==25,"Range keyboard edit failed");
            auto locked=within("locked");require(locked,"Read-only editor missing");
            locked->forceActiveFocus();QTest::keyClick(window,Qt::Key_A,Qt::ControlModifier);for(char c:QByteArray("#112233"))QTest::keyClick(window,c);QTest::keyClick(window,Qt::Key_Return);QTest::qWait(40);
            require(locked->property("text")=="#abcdef" && edits.size()==2,"Read-only field accepted an edit");
            grid->setProperty("minimumCellWidth",1000);QTest::qWait(40);require(grid->property("columns").toInt()==1,"Narrow grid did not collapse");
            grid->setProperty("maximumColumns",3);grid->setProperty("minimumCellWidth",80);QTest::qWait(40);require(grid->property("columns").toInt()==3,"Wide grid did not honor column count");
            // Restore the catalog binding after the synthetic editor fixture.
            QMetaObject::invokeMethod(grid,"restoreCatalogModel");
            grid->setProperty("minimumCellWidth",160);grid->setProperty("maximumColumns",2);
        }
        // KDE serialization and source precedence, entirely in temporary config.
        {
            QFile fixture(sandbox->path()+"/kdeglobals");require(fixture.open(QIODevice::WriteOnly),"Cannot write Colors fixture");
            fixture.write("[General]\nColorScheme=FixtureScheme\nAccentColor=82,87,205\nLastUsedCustomAccentColor=0,85,255\naccentColorFromWallpaper=true\n");fixture.close();
            const auto snapshot=colorSettingsSnapshot();
            require(snapshot.value("scheme")=="FixtureScheme" && snapshot.value("source")=="wallpaper" && snapshot.value("custom")=="#0055ff","KDE Colors snapshot parsing failed");
            require(fixture.open(QIODevice::WriteOnly),"Cannot rewrite Colors fixture");fixture.write("[General]\nAccentColor=82,87,205\nLastUsedCustomAccentColor=0,85,255\n");fixture.close();
            require(colorSettingsSnapshot().value("source")=="custom" && colorSettingsSnapshot().value("custom")=="#5257cd","Active custom accent must take precedence over history");
            require(fixture.open(QIODevice::WriteOnly),"Cannot rewrite Colors fixture");fixture.write("[General]\nAccentColor=transparent\n");fixture.close();
            require(colorSettingsSnapshot().value("source")=="scheme","Transparent accent must use scheme source");
        }
        window->resize(1500,1080);
        for(const QString &material:{"solid","transparent","glass","solid"}){
            QFile colors(sandbox->path()+"/kdeglobals");require(colors.open(QIODevice::WriteOnly),"Cannot write test colors");colors.write("[Colors:Window]\nBackgroundNormal=37,38,41");if(material!="solid")colors.write(",168");colors.write("\n");colors.close();
            QFile kwin(sandbox->path()+"/kwinrc");require(kwin.open(QIODevice::WriteOnly),"Cannot write test material");kwin.write("[Plugins]\nsequoia_liquid_glass_v6Enabled=");kwin.write(material=="glass" ? "true\n":"false\n");kwin.close();QTest::qWait(350);
            require(window->property("detectedMaterial").toString()==material,"Default theme did not follow desktop material");
        }
        window->setProperty("section","Pill");QTest::qWait(200);
        require(errors.isEmpty(),"Unexpected QML warnings");
        fprintf(stderr,"PASS: single preview, six selectable variants, five shape pages, toolbar switching and compact layout, 18 real-pointer menu toggles, pill sizes, icons, pointer/keyboard activation, audio/settings sliders drag/keyboard/bounds/disabled, exclusive theme/choice cards, live preview selection/actions, status messages/dismissal, color swatches/chooser/validation, rounded split image alpha, check/text/spin pills, surface dialogs, settings edits/keyboard/read-only/reflow, live material following, GPU shaders, no QML errors\n");
    }
    window->close();return 0;
}
