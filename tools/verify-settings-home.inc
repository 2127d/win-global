// Included in the isolated real-application verification hook.
if (qEnvironmentVariableIsSet("SEQUOIA_HOME_ONLY")) {
    require(call(nav, "browse", QStringLiteral("home")), "Home opens");
    auto find = [window](const QString &name) -> QQuickItem * {
        for (auto quick : window->findChildren<QQuickWidget *>()) if (quick->rootObject())
            for (auto item : items(quick->quickWindow()->contentItem())) if (item->objectName() == name) return item;
        return nullptr;
    };
    auto click = [&](const QString &name) {
        auto item = find(name); require(item, qPrintable("Missing Home control: " + name));
        if (auto scroll = find("homeScroll")) {
            auto viewport = scroll->property("contentItem").value<QQuickItem *>();
            auto content = viewport ? viewport->property("contentItem").value<QQuickItem *>() : nullptr;
            for (auto parent = item->parentItem(); parent; parent = parent->parentItem()) if (parent == content) {
                const auto pos = item->mapToItem(content, QPointF());
                viewport->setProperty("contentY", qBound(0., pos.y() - 60., qMax(0., viewport->property("contentHeight").toReal() - viewport->height())));
                break;
            }
        }
        QTest::qWait(100);
        QTest::mouseClick(item->window(), Qt::LeftButton, Qt::NoModifier, item->mapToScene(QPointF(item->width()/2, item->height()/2)).toPoint());
        QTest::qWait(200);
    };
    auto verifyFrost = [&](QObject *menu) {
        require(menu && menu->property("visible").toBool() && menu->property("frosted").toBool(), "Menu uses flat frost");
        if (qEnvironmentVariableIsSet("SEQUOIA_HUB_COMPOSITED")) {
            auto effect = find(menu->objectName() + "Glass");
            require(effect && effect->isVisible() && effect->property("refraction").toReal() == 0
                && effect->property("fragmentShader").toUrl().fileName() == "frosted.frag.qsb", "Menu renders the non-refractive blur shader");
            require(effect->property("source").value<QObject *>()->property("sourceItem").value<QObject *>(), "Menu captures a live backdrop");
        }
    };
    click("homeMore");
    auto homeMenu = find("homeMore")->findChild<QObject *>(QStringLiteral("homeOptionsMenu"));
    verifyFrost(homeMenu);
    auto historyLabel = find("homeRememberRecentLabel"), historyToggle = find("homeRememberRecentToggle");
    require(historyLabel && historyToggle, "History label and switch exist");
    require(historyToggle->mapToScene(QPointF()).x() >= historyLabel->mapToScene(QPointF(historyLabel->width(), 0)).x() + 10, "History switch has a separate trailing column");
    require(find("homeRememberRecent")->property("symbol").toString() == "settings-solid", "Menu uses smooth solid settings icon");
    capture(QStringLiteral("home-options-frosted"));
    click("homeRememberRecent"); require(!nav->property("rememberRecent").toBool(), "History switch toggles off");
    click("homeMore"); click("homeRememberRecent"); require(nav->property("rememberRecent").toBool(), "History switch toggles on");
    auto verifyRenderedBlur = [&](QObject *popup, QQuickItem *effect) {
        if (!qEnvironmentVariableIsSet("SEQUOIA_HUB_COMPOSITED")) return;
        require(effect && effect->isVisible(), "Popup blur is visible");
        auto home = find("settingsHomePage");
        QQmlComponent patternComponent(qmlEngine(home));
        patternComponent.setData(R"(import QtQuick
Item { width: parent ? parent.width : 0; height: parent ? parent.height : 0; z: 1000
    Repeater { model: Math.ceil(parent.width / 3)
        Rectangle { required property int index; x: index * 3; width: 3; height: parent.height; color: index % 2 ? "white" : "black" }
    }
})", QUrl());
        auto pattern = qobject_cast<QQuickItem *>(patternComponent.create(qmlContext(home)));
        require(pattern, "Blur pixel fixture created"); pattern->setParentItem(home);
        QQuickWidget *host = nullptr;
        for (auto quick : window->findChildren<QQuickWidget *>()) if (quick->quickWindow() == effect->window()) host = quick;
        require(host, "Menu render host exists");
        auto edgeEnergy = [&] {
            QTest::qWait(250);
            const auto image = host->grabFramebuffer(); const qreal scale = image.devicePixelRatio();
            const auto origin = effect->mapToScene(QPointF());
            const int y = qRound((origin.y() + 7) * scale);
            const int left = qRound((origin.x() + effect->width() * .25) * scale);
            const int right = qRound((origin.x() + effect->width() * .75) * scale);
            require(y >= 0 && y < image.height() && left >= 0 && right < image.width(), "Blur sample is inside the menu");
            double energy = 0;
            for (int x = left; x < right; ++x) energy += qAbs(qGray(image.pixel(x+1,y)) - qGray(image.pixel(x,y)));
            return energy / (right-left);
        };
        popup->setProperty("frostedBlurRadius", 0.); const double sharp = edgeEnergy();
        popup->setProperty("frostedBlurRadius", 10.); const double blurred = edgeEnergy();
        fprintf(stderr, "POPUP_BLUR %s sharp=%f frosted=%f\n", qPrintable(popup->objectName()), sharp, blurred);
        require(sharp > 4 && blurred < sharp * .65, "Rendered menu blur suppresses background detail");
        delete pattern;
        QTest::qWait(150); // Let the clean backdrop reach the framebuffer before screenshots.
    };
    if (qEnvironmentVariableIsSet("SEQUOIA_HUB_COMPOSITED")) {
        click("homeMore");
        verifyRenderedBlur(homeMenu, find("homeOptionsMenuGlass"));
        QTest::keyClick(find("homeMore")->window(), Qt::Key_Escape); QTest::qWait(100);
    }
    for (const auto &entry : QList<QPair<QString, QString>>{{"homeCustomize", "homeCustomizeMenu"}, {"homeUpdatesMore", "homeUpdatesMenu"}, {"settingsAccount", "settingsAccountMenu"}, {"settingsShowMenu", "settingsShowMenuPopup"}}) {
        click(entry.first);
        verifyFrost(find(entry.first)->findChild<QObject *>(entry.second));
        capture(QStringLiteral("frosted-") + entry.second);
        QTest::keyClick(find(entry.first)->window(), Qt::Key_Escape); QTest::qWait(100);
    }
    auto verifyDialogFrost = [&](const QString &name) {
        auto dialog = find("settingsHomePage")->findChild<QObject *>(name);
        require(dialog && dialog->property("frosted").toBool() && dialog->property("visible").toBool(), "Home dialog opts into frost");
        if (!qEnvironmentVariableIsSet("SEQUOIA_HUB_COMPOSITED")) return;
        auto effect = find(name + "SurfaceBlur");
        require(effect && effect->property("refraction").toReal() == 0
            && effect->property("fragmentShader").toUrl().fileName() == "frosted.frag.qsb", "Dialog matches menu blur without refraction");
        verifyRenderedBlur(dialog, effect);
    };
    require(find("settingsHomePage") && find("homeAppearanceCard") && find("homeUpdatesCard"), "Home islands exist");
    require(!window->windowFlags().testFlag(Qt::FramelessWindowHint), "Home retains native title bar");
    require(!nav->property("userName").toString().isEmpty(), "Real account name loaded");
    require(find("settingsAccount")->property("text").toString() == nav->property("userName").toString(), "Account replaces sidebar All Settings");
    require(nav->property("pinnedEntries").toList().size() == 4, "Default Home pins");
    const QStringList expectedGroups{"Appearance", "Workspace", "Devices", "Internet & Network", "Power & Battery", "System", "Accessibility", "Privacy & Security"};
    QStringList actualGroups, groupIds;
    for (const auto &group : nav->property("groups").toList()) { actualGroups << group.toMap().value("name").toString(); groupIds << group.toMap().value("id").toString(); }
    for (const auto &group : nav->property("groups").toList()) if (group.toMap().value("id").toString() == "system") require(group.toMap().value("glyph").toString() == "settings-solid", "System sidebar uses a smooth solid gear");
    require(actualGroups == expectedGroups, "Sidebar matches requested names and order");
    for (const auto &entry : nav->property("catalog").toList()) require(groupIds.contains(entry.toMap().value("group").toString()), "Every native module remains in a visible category");
    require(find("homePinSymbol-kcm_screenlocker") && find("homePinSymbol-kcm_pulseaudio"), "Pinned settings use symbolic glyphs");
    require(call(nav, "browse", QStringLiteral("privacy")), "Privacy category opens");
    QStringList privacyIds; for (const auto &entry : nav->property("entries").toList()) privacyIds << entry.toMap().value("id").toString();
    require(privacyIds.contains("kcm_screenlocker") && privacyIds.contains("kcm_app-permissions"), "Privacy contains screen locking and permissions");
    require(call(nav, "browse", QStringLiteral("home")), "Home after privacy check");
    if (qEnvironmentVariableIsSet("SEQUOIA_VERIFY_DESKTOP")) {
        click("homeCustomize"); click("homePreviewDesktop");
        auto preview = find("homeDesktopPreview");
        require(preview, "Home desktop preview");
        for (int i=0; i<1000 && preview->property("renderedImage").toUrl().isEmpty()
             && preview->property("renderError").toString().isEmpty(); ++i) QTest::qWait(100);
        require(preview->property("renderError").toString().isEmpty()
            && !preview->property("renderedImage").toUrl().isEmpty(), "Home loads a real desktop preview");
        click("homeDesktopDone");
    }
    require(!find("settingsQuick"), "Home replaces the duplicate Quick Settings sidebar entry");
    auto homeSettings = find("settingsHomePage")->property("settings").value<QObject *>();
    require(homeSettings, "Home uses the native landing-page skeleton");
    for (const QString &name : {"homeQuickLight", "homeQuickDark", "homeQuickAutomatic", "homeQuickAnimation", "homeQuickSingleClick", "homeQuickDoubleClick"})
        require(find(name), qPrintable("Merged Home control exists: " + name));
    const bool originalSingle = homeSettings->property("singleClick").toBool();
    click(originalSingle ? "homeQuickDoubleClick" : "homeQuickSingleClick");
    KConfig homeConfig(QStringLiteral("kdeglobals")); homeConfig.reparseConfiguration();
    require(homeConfig.group("KDE").readEntry("SingleClick", originalSingle) != originalSingle, "Home click choice persists through native save");
    click(originalSingle ? "homeQuickSingleClick" : "homeQuickDoubleClick");
    click("homeQuickAnimation");
    auto speed = find("homeQuickAnimation"); speed->forceActiveFocus();
    QTest::keyClick(speed->window(), Qt::Key_End); QTest::qWait(100);
    homeConfig.reparseConfiguration();
    require(homeConfig.group("KDE").readEntry("AnimationDurationFactor", -1.) == 0., "Home Instant animation persists");
    QTest::keyClick(speed->window(), Qt::Key_Home); QTest::qWait(100);
    homeConfig.reparseConfiguration();
    require(homeConfig.group("KDE").readEntry("AnimationDurationFactor", -1.) == 4., "Home Slow animation persists");
    QTest::keyClick(speed->window(), Qt::Key_Right); QTest::qWait(100);
    homeConfig.reparseConfiguration();
    require(homeConfig.group("KDE").readEntry("AnimationDurationFactor", -1.) == 2., "Home animation uses the KDE value mapping");
    capture(QStringLiteral("home-everyday-controls"));
    click("homeQuickAutomatic");
    require(homeSettings->property("automaticLookAndFeel").toBool(), "Home enables automatic switching");
    click("homeQuickDark");
    require(!homeSettings->property("automaticLookAndFeel").toBool()
        && homeSettings->property("lookAndFeelPackage") == homeSettings->property("defaultDarkLookAndFeel"), "Home selects assigned dark theme");
    QFile themeArguments(qEnvironmentVariable("SEQUOIA_HOME_THEME_LOG"));
    for (int i=0; i<100 && !themeArguments.exists(); ++i) QTest::qWait(20);
    require(themeArguments.open(QIODevice::ReadOnly), "Home native theme apply launched");
    require(QJsonDocument::fromJson(themeArguments.readAll()).array() == QJsonArray{QStringLiteral("-a"), homeSettings->property("defaultDarkLookAndFeel").toString()}, "Home applies the selected pack natively");
    click("homeQuickLight");
    require(!homeSettings->property("automaticLookAndFeel").toBool()
        && homeSettings->property("lookAndFeelPackage") == homeSettings->property("defaultLightLookAndFeel"), "Home selects assigned light theme");
    for (const QString &cardName : {"homeQuickLight", "homeQuickDark"}) {
        click(cardName);
        auto card = find(cardName);
        auto chooserButton = card->property("changeButton").value<QQuickItem *>();
        require(chooserButton, "Home theme picker button exists");
        QTest::mouseClick(chooserButton->window(), Qt::LeftButton, Qt::NoModifier, chooserButton->mapToScene(QPointF(chooserButton->width()/2, chooserButton->height()/2)).toPoint());
        QTest::qWait(200);
        auto themeMenu = card->findChild<QObject *>(cardName + "Menu");
        require(themeMenu && themeMenu->property("visible").toBool() && themeMenu->property("count").toInt() > 0, "Home theme picker lists installed packs");
        verifyFrost(themeMenu);
        capture(QStringLiteral("home-theme-picker-") + cardName);
        const bool light = cardName == "homeQuickLight";
        const QString pack = light ? "org.sequoia.eleven.light.transparent" : "org.sequoia.eleven.dark.transparent";
        QQuickItem *option = nullptr;
        for (int index=0; index<themeMenu->property("count").toInt(); ++index) {
            QQuickItem *candidate = nullptr;
            require(QMetaObject::invokeMethod(themeMenu, "itemAt", Q_RETURN_ARG(QQuickItem*, candidate), Q_ARG(int, index)), "Inspect Home theme choices");
            if (candidate && candidate->property("packageId").toString() == pack) option = candidate;
        }
        require(option, "Home variant picker contains the matching Sequoia theme");
        for (int index=0; index<themeMenu->property("count").toInt()+1; ++index) {
            QTest::keyClick(chooserButton->window(), Qt::Key_Down); QTest::qWait(30);
            if (option->property("highlighted").toBool()) break;
        }
        require(option->property("highlighted").toBool(), "Home theme picker keyboard navigation");
        QTest::keyClick(chooserButton->window(), Qt::Key_Return); QTest::qWait(100);
        require(homeSettings->property(light ? "defaultLightLookAndFeel" : "defaultDarkLookAndFeel").toString() == pack, "Home saves chosen day/night pack");
    }
    click("homeQuickLight");
    click("homeGeneralBehavior");
    require(nav->property("currentModule").toString() == "kcm_workspace", "Home General Behavior opens native module");
    require(call(nav, "browse", QStringLiteral("home")), "Home after behavior controls");
    require(homeSettings->property("singleClick").toBool() == originalSingle, "Native settings reload on returning Home");
    require(homeSettings->property("defaultLightLookAndFeel").toString() == "org.sequoia.eleven.light.transparent"
        && homeSettings->property("defaultDarkLookAndFeel").toString() == "org.sequoia.eleven.dark.transparent", "Home theme assignments persist after native reload");
    QTest::qWait(350);
    auto updatesBackend = window->findChild<QObject *>(QStringLiteral("homeUpdates"));
    require(updatesBackend, "Home update monitor exists");
    for (int i=0; i<100 && updatesBackend->property("refreshing").toBool(); ++i) QTest::qWait(50);
    require(updatesBackend->property("state").toString() == "unknown", "Missing notifier is not reported as up to date");
    HomeUpdateFixture updateFixture;
    qDBusRegisterMetaType<HomeTestPixmap>(); qDBusRegisterMetaType<QList<HomeTestPixmap>>(); qDBusRegisterMetaType<HomeTestTooltip>();
    auto homeBus = QDBusConnection::sessionBus();
    require(homeBus.registerService("org.kde.StatusNotifierWatcher"), "Private update watcher service");
    require(homeBus.registerVirtualObject("/StatusNotifierWatcher", &updateFixture), "Private watcher object");
    require(homeBus.registerVirtualObject("/HomeTestNotifier", &updateFixture), "Private notifier object");
    auto refreshUpdates = [&] {
        require(QMetaObject::invokeMethod(updatesBackend, "refresh"), "Refresh update status");
        for (int i=0; i<100 && updatesBackend->property("refreshing").toBool(); ++i) QTest::qWait(50);
        require(!updatesBackend->property("refreshing").toBool(), "Asynchronous update query finished");
    };
    refreshUpdates();
    require(updatesBackend->property("state").toString() == "available"
        && updatesBackend->property("detail").toString() == "Security updates available", "Real D-Bus status and structured tooltip decoded");
    capture(QStringLiteral("home-overview"));
    const QImage homeImage = window->grab().toImage(); QSet<QRgb> mainColors;
    for (int y=30; y<homeImage.height()-30; y+=9) for(int x=320; x<homeImage.width()-40; x+=9) mainColors.insert(homeImage.pixel(x,y));
    require(mainColors.size() > 40, "Home content actually renders rather than a blank scroll surface");
    click("homeEditPins");
    verifyDialogFrost("homePinsDialog");
    auto search = find("homePinSearch"); require(search, "Pin search exists");
    search->setProperty("text", QStringLiteral("sound")); QTest::qWait(150);
    click("homePinOption-kcm_pulseaudio");
    require(nav->property("pinnedEntries").toList().size() == 3, "Pin removal updates Home model");
    KConfig persisted(QStringLiteral("systemsettingsrc"), KConfig::SimpleConfig);
    require(!persisted.group("Home").readEntry("Pinned", QStringList{}).contains("kcm_pulseaudio"), "Pins persist to configuration");
    click("homePinOption-kcm_pulseaudio");
    require(nav->property("pinnedEntries").toList().size() == 4, "Pin can be added again");
    capture(QStringLiteral("home-pins-menu"));
    click("homePinsDone");
    click("homeCustomize"); capture(QStringLiteral("home-customize-menu"));
    QTest::keyClick(find("homeCustomize")->window(), Qt::Key_Escape); QTest::qWait(100);
    click("homeReviewUpdates");
    verifyDialogFrost("homeUpdatesDialog");
    require(find("homeOpenDiscover") && find("homeOpenDiscover")->isVisible(), "Update details offer actual updater");
    capture(QStringLiteral("home-update-details"));
    click("homeOpenDiscover");
    const QString updaterLog = qEnvironmentVariable("SEQUOIA_HOME_UPDATER_LOG");
    for (int i=0; i<100 && !QFileInfo::exists(updaterLog); ++i) QTest::qWait(20);
    QFile updaterArguments(updaterLog); require(updaterArguments.open(QIODevice::ReadOnly), "Updater action launched");
    require(QJsonDocument::fromJson(updaterArguments.readAll()).array() == QJsonArray{QStringLiteral("--mode"), QStringLiteral("Update")}, "Updater receives the real update-page arguments");
    click("homeUpdatesDone");
    updateFixture.icon = "update-none"; refreshUpdates();
    require(updatesBackend->property("state").toString() == "current", "Discover up-to-date state");
    updateFixture.icon = "system-reboot"; refreshUpdates();
    require(updatesBackend->property("state").toString() == "restart", "Discover restart-required state");
    updateFixture.present = false; refreshUpdates();
    require(updatesBackend->property("state").toString() == "unknown", "Notifier disappearance clears stale status");
    updateFixture.present = true; updateFixture.icon = "update-high"; refreshUpdates();
    click("settingsAccount"); capture(QStringLiteral("home-account-menu"));
    QTest::keyClick(find("settingsAccount")->window(), Qt::Key_Escape); QTest::qWait(100);
    click("homePin-kcm_pulseaudio");
    require(nav->property("currentModule").toString() == "kcm_pulseaudio", "Pinned setting opens real native module");
    require(call(nav, "browse", QStringLiteral("home")), "Return to Home");
    require(nav->property("recentEntries").toList().first().toMap().value("id").toString() == "kcm_pulseaudio", "Successful visit recorded");
    require(find("homeRecentPage-kcm_pulseaudio"), "Viewed native page appears in the Home history island");
    auto historyViewport = find("homeScroll")->property("contentItem").value<QQuickItem *>();
    historyViewport->setProperty("contentY", qMax(0., historyViewport->property("contentHeight").toReal() - historyViewport->height()));
    auto recentPage = find("homeRecentPage-kcm_pulseaudio");
    auto recentHighlight = find("homeRecentHighlight-kcm_pulseaudio");
    require(recentPage->width() < find("homeRecentPages")->width(), "Recent page button fits its content");
    QTest::mouseMove(recentPage->window(), recentPage->mapToScene(QPointF(recentPage->width()/2, recentPage->height()/2)).toPoint());
    QTest::qWait(150);
    require(recentHighlight && recentHighlight->width() == recentPage->width() && recentHighlight->height() == recentPage->height()
        && recentHighlight->property("radius").toReal() < recentPage->height()/2, "Recent highlight covers the entire rounded rectangle");
    require(recentHighlight->property("color").value<QColor>().alphaF() > 0 && recentHighlight->property("color").value<QColor>().alphaF() < .3, "Recent highlight uses a translucent accent");
    capture(QStringLiteral("home-recent-pages"));
    click("homeRecentPage-kcm_pulseaudio");
    require(nav->property("currentModule").toString() == "kcm_pulseaudio", "Recently viewed row reopens the native page");
    require(call(nav, "browse", QStringLiteral("home")), "Return after recent page");
    click("homeClearViewed");
    require(nav->property("recentEntries").toList().isEmpty() && find("homeRecentEmpty")->isVisible(), "History clears and shows an empty state");
    nav->setProperty("rememberRecent", false);
    require(nav->property("recentEntries").toList().isEmpty(), "Disabling recents clears history");
    open(nav, "kcm_users"); require(call(nav, "browse", QStringLiteral("home")), "Return after account settings");
    require(nav->property("recentEntries").toList().isEmpty(), "Disabled history stays empty");
    nav->setProperty("rememberRecent", true);
    click("settingsAccount"); click("settingsAccountAll"); require(nav->property("selectedGroup").toString() == "all", "All Settings remains accessible in the account menu");
    require(call(nav, "browse", QStringLiteral("home")), "Home after catalog");
    window->resize(880, 650); QTest::qWait(350);
    auto appearance = find("homeAppearanceCard"), updates = find("homeUpdatesCard");
    require(appearance && updates && updates->y() >= appearance->y() + appearance->height(), "Home cards stack at narrow widths");
    capture(QStringLiteral("home-narrow"));
    window->resize(1380, 980); QTest::qWait(350);
    find("homeScroll")->property("contentItem").value<QQuickItem *>()->setProperty("contentY", 0);
    QTest::qWait(100);
    capture(QStringLiteral("home-wide"));
    homeBus.unregisterObject("/StatusNotifierWatcher"); homeBus.unregisterObject("/HomeTestNotifier"); homeBus.unregisterService("org.kde.StatusNotifierWatcher");
    fprintf(stderr, "PASS: Home overview islands, account, pin persistence/search, custom menus, native navigation and optional history\n");
    QCoreApplication::exit(0); return;
}
