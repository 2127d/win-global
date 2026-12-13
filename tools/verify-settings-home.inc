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
    require(find("settingsHomePage") && find("homeAppearanceCard") && find("homeUpdatesCard"), "Home islands exist");
    require(!window->windowFlags().testFlag(Qt::FramelessWindowHint), "Home retains native title bar");
    require(!nav->property("userName").toString().isEmpty(), "Real account name loaded");
    require(find("settingsAccount")->property("text").toString() == nav->property("userName").toString(), "Account replaces sidebar All Settings");
    require(nav->property("pinnedEntries").toList().size() == 4, "Default Home pins");
    const QStringList expectedGroups{"Appearance", "Workspace", "Devices", "Internet & Network", "Power & Battery", "System", "Accessibility", "Privacy & Security"};
    QStringList actualGroups, groupIds;
    for (const auto &group : nav->property("groups").toList()) { actualGroups << group.toMap().value("name").toString(); groupIds << group.toMap().value("id").toString(); }
    require(actualGroups == expectedGroups, "Sidebar matches requested names and order");
    for (const auto &entry : nav->property("catalog").toList()) require(groupIds.contains(entry.toMap().value("group").toString()), "Every native module remains in a visible category");
    require(find("settingsHeaderIcon")->property("symbol").toString() == "settings", "Sidebar header is a symbolic glyph");
    require(find("homePinSymbol-kcm_screenlocker") && find("homePinSymbol-kcm_pulseaudio"), "Pinned settings use symbolic glyphs");
    require(call(nav, "browse", QStringLiteral("privacy")), "Privacy category opens");
    QStringList privacyIds; for (const auto &entry : nav->property("entries").toList()) privacyIds << entry.toMap().value("id").toString();
    require(privacyIds.contains("kcm_screenlocker") && privacyIds.contains("kcm_app-permissions"), "Privacy contains screen locking and permissions");
    require(call(nav, "browse", QStringLiteral("home")), "Home after privacy check");
    if (qEnvironmentVariableIsSet("SEQUOIA_VERIFY_DESKTOP")) {
        auto preview = find("homeDesktopPreview");
        require(preview, "Home desktop preview");
        for (int i=0; i<1000 && preview->property("renderedImage").toUrl().isEmpty()
             && preview->property("renderError").toString().isEmpty(); ++i) QTest::qWait(100);
        require(preview->property("renderError").toString().isEmpty()
            && !preview->property("renderedImage").toUrl().isEmpty(), "Home loads a real desktop preview");
    }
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
    nav->setProperty("rememberRecent", false);
    require(nav->property("recentEntries").toList().isEmpty(), "Disabling recents clears history");
    open(nav, "kcm_users"); require(call(nav, "browse", QStringLiteral("home")), "Return after account settings");
    require(nav->property("recentEntries").toList().isEmpty(), "Disabled history stays empty");
    nav->setProperty("rememberRecent", true);
    require(QMetaObject::invokeMethod(nav, "clearRecent"), "Clear history action");
    click("settingsAll"); require(nav->property("selectedGroup").toString() == "all", "All Settings remains accessible");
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
