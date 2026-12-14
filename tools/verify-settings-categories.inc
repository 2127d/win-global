// Included in the isolated real-application verification hook.
if (qEnvironmentVariableIsSet("SEQUOIA_CATEGORIES_ONLY")) {
    auto find = [window](const QString &name) -> QQuickItem * {
        for (auto quick : window->findChildren<QQuickWidget *>()) if (quick->isVisible() && quick->rootObject())
            for (auto item : items(quick->rootObject())) if (item->isVisible() && item->objectName() == name) return item;
        return nullptr;
    };
    auto click = [](QQuickItem *item) {
        require(item, "Category control exists");
        QTest::mouseClick(item->window(), Qt::LeftButton, Qt::NoModifier,
                         item->mapToScene(QPointF(item->width()/2, item->height()/2)).toPoint());
        QTest::qWait(250);
    };
    for (const auto &group : nav->property("groups").toList()) {
        const auto id = group.toMap().value("id").toString();
        if (id == "appearance") continue;
        require(call(nav, "browse", id), "Category opens");
        auto page = find("categoryOverview");
        require(page && find("categoryBack"), "Category has a back button");
        QSet<QString> expected;
        for (const auto &entry : nav->property("entries").toList()) expected.insert(entry.toMap().value("id").toString());
        require(!expected.isEmpty(), "Category contains installed settings");
        for (const auto size : {QSize(1280, 900), QSize(880, 650)}) {
            window->setMinimumSize(0, 0); window->resize(size); QTest::qWait(250);
            auto viewport = find("categoryScroll")->property("contentItem").value<QQuickItem *>();
            require(viewport, "Category scroll viewport exists");
            viewport->setProperty("contentY", 0.);
            QTest::qWait(100);
            QSet<QString> actual;
            QList<QRectF> bounds;
            for (auto row : items(page)) if (row->objectName().startsWith("categoryEntry-")) {
                const auto moduleId = row->objectName().mid(14);
                require(!actual.contains(moduleId), "Category does not duplicate settings destinations");
                actual.insert(moduleId);
                const QRectF rect(row->mapToItem(page, QPointF()), row->size());
                require(rect.left() >= -1 && rect.right() <= page->width()+1 && rect.width() > 240,
                        "Setting rows fit the category width at wide and narrow sizes");
                for (const auto &other : bounds) require(!rect.intersects(other), "Category rows do not overlap");
                bounds.append(rect);
            }
            require(actual == expected, "Every installed category setting appears exactly once");
            QTest::mouseMove(page->window(), page->mapToScene(QPointF(page->width()-3, 2)).toPoint());
            QTest::qWait(100);
            capture("category-" + id + (size.width() < 1000 ? "-narrow" : "-wide"));
            const auto headerPosition = find("categoryBack")->mapToScene(QPointF());
            viewport->setProperty("contentY", qMax(0., viewport->property("contentHeight").toReal() - viewport->height()));
            QTest::qWait(100);
            require(find("categoryBack")->mapToScene(QPointF()) == headerPosition, "Back button remains visible while scrolling");
            viewport->setProperty("contentY", 0.);
        }
        QTest::qWait(100);
        QQuickItem *first = nullptr;
        for (auto row : items(page)) if (row->objectName().startsWith("categoryEntry-")) { first = row; break; }
        const auto moduleId = first->objectName().mid(14);
        click(first);
        require(nav->property("moduleOpen").toBool() && nav->property("currentModule").toString() == moduleId,
                "Category row opens its native settings page");
        QTimer::singleShot(100, qApp, [] {
            if (auto dialog = qobject_cast<QDialog *>(QApplication::activeModalWidget()))
                for (auto button : dialog->findChildren<QAbstractButton *>())
                    if (button->text().remove('&') == "Discard") { button->click(); return; }
        });
        require(back(nav), "Native settings return to the category");
        QTest::qWait(150);
        require(nav->property("selectedGroup").toString() == id, "Returning preserves the category");
        click(find("categoryBack"));
        require(nav->property("home").toBool(), "Category back button returns home");
    }
    fprintf(stderr, "PASS: category layouts, complete unique settings coverage, responsive rows, fixed back buttons and native page navigation\n");
    QCoreApplication::exit(0);
    return;
}
