// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <QClipboard>
#include <QDir>
#include <QFileInfo>
#include <QTimer>
#include <QQuickItem>
#include <QSet>
#include <QtTest>
#include <stdexcept>

static void configureVerificationPalette()
{
    if (qEnvironmentVariableIsEmpty("SEQUOIA_QRCA_VERIFY_DIR")) return;
    const bool dark = qEnvironmentVariable("SEQUOIA_QRCA_MODE") != QStringLiteral("light");
    QPalette palette;
    for (auto role : {QPalette::WindowText, QPalette::Text, QPalette::ButtonText, QPalette::ToolTipText})
        palette.setColor(role, QColor(dark ? "#f2f3f5" : "#24262b"));
    palette.setColor(QPalette::Window, QColor(dark ? "#252629" : "#f2f3f5"));
    palette.setColor(QPalette::Base, QColor(dark ? "#303135" : "#ffffff"));
    palette.setColor(QPalette::Button, QColor(dark ? "#303135" : "#ffffff"));
    palette.setColor(QPalette::Highlight, QColor(dark ? "#8db3ff" : "#2463d4"));
    QApplication::setPalette(palette);
    QIcon::setThemeSearchPaths({qEnvironmentVariable("SEQUOIA_QRCA_ICONS"), QStringLiteral("/usr/share/icons")});
    QIcon::setThemeName(QStringLiteral("SequoiaTahoe-") + (dark ? QStringLiteral("dark") : QStringLiteral("light")));
}

static QObject *findQrcaObject(QObject *root, const QString &name, QSet<QObject *> &visited)
{
    if (!root || visited.contains(root)) return nullptr;
    visited.insert(root);
    if (root->objectName() == name) return root;
    for (auto *child : root->children())
        if (auto *found = findQrcaObject(child, name, visited)) return found;
    if (auto *item = qobject_cast<QQuickItem *>(root))
        for (auto *child : item->childItems())
            if (auto *found = findQrcaObject(child, name, visited)) return found;
    return nullptr;
}

static void verifyQrca(QQuickWindow *window, Qrca *backend)
{
    const auto output = qEnvironmentVariable("SEQUOIA_QRCA_VERIFY_DIR");
    if (output.isEmpty()) return;
    QTimer::singleShot(500, window, [window, backend, output] {
        try {
            const auto require = [](bool okay, const char *message) { if (!okay) throw std::runtime_error(message); };
            const auto waitFor = [](const std::function<bool()> &predicate) {
                for (int i = 0; i < 80; ++i) { if (predicate()) return true; QTest::qWait(50); }
                return false;
            };
            const auto find = [window](const char *name) -> QObject* {
                QSet<QObject *> visited;
                return findQrcaObject(window, QString::fromLatin1(name), visited);
            };
            const auto click = [&](const char *name) {
                auto *item = find(name);
                require(item != nullptr, name);
                require(QMetaObject::invokeMethod(item, "clicked"), "button click failed");
                QTest::qWait(300);
            };
            QDir().mkpath(output);
            auto *theme = window->property("theme").value<QObject *>();
            require(theme != nullptr, "missing shared theme");
            theme->setProperty("mode", qEnvironmentVariable("SEQUOIA_QRCA_MODE", QStringLiteral("dark")));
            theme->setProperty("material", qEnvironmentVariable("SEQUOIA_QRCA_MATERIAL", QStringLiteral("glass")));
            window->grabWindow().save(output + QStringLiteral("/startup.png"));
            require(waitFor([&] { return find("encodeInput") != nullptr; }), "create page failed to load");
            window->resize(980, 720); QTest::qWait(350);
            require(window->grabWindow().save(output + QStringLiteral("/create.png")), "capture create");
            const QImage surface = window->grabWindow();
            const QColor expected = window->property("canvasColor").value<QColor>();
            for (const QPoint point : {QPoint(4, 4), QPoint(4, window->height() - 4)}) {
                const QColor pixel = surface.pixelColor(point);
                require(qAbs(pixel.alpha() - expected.alpha()) <= 1, "header/canvas opacity differs from window surface");
                require(qAbs(pixel.red() - expected.red()) <= 2 && qAbs(pixel.green() - expected.green()) <= 2
                        && qAbs(pixel.blue() - expected.blue()) <= 2, "header/canvas tint differs from window surface");
            }

            auto *page = find("createPage");
            const auto codePath = output + QStringLiteral("/qr.png");
            require(QMetaObject::invokeMethod(page, "exportCode", Q_ARG(QVariant, QVariant::fromValue(QUrl::fromLocalFile(codePath)))), "export call failed");
            require(waitFor([&] { return QFileInfo::exists(codePath); }), "QR export not written");
            const auto result = backend->scanImage(QUrl::fromLocalFile(codePath));
            require(result.hasContent(), "exported QR cannot be decoded");
            require(backend->resultContent(result).text() == QStringLiteral("https://example.org/sequoia"), "QR content changed");
            click("copyQr");
            require(waitFor([] { return !QGuiApplication::clipboard()->image().isNull(); }), "image copy failed");
            window->resize(420, 720); QTest::qWait(350);
            require(window->grabWindow().save(output + QStringLiteral("/create-compact.png")), "capture compact create");
            auto *input = find("encodeInput");
            input->setProperty("text", QString()); QTest::qWait(50);
            require(!find("saveQr")->property("enabled").toBool(), "empty QR export must be disabled");
            input->setProperty("text", QStringLiteral("https://example.org/sequoia"));
            click("navScan");
            require(waitFor([&] { return find("scanPage") != nullptr; }), "scan page failed to load");
            auto *scanner = find("scanPage");
            require(!scanner->property("cameraRequested").toBool(), "test must not activate camera");
            require(window->grabWindow().save(output + QStringLiteral("/scan-compact.png")), "capture scan");
            window->resize(980, 720); QTest::qWait(200);
            require(window->grabWindow().save(output + QStringLiteral("/scan.png")), "capture wide scan");
            QVariant opened;
            require(QMetaObject::invokeMethod(scanner, "openImage", Q_RETURN_ARG(QVariant, opened),
                Q_ARG(QVariant, QVariant::fromValue(QUrl::fromLocalFile(codePath)))), "image scanner failed");
            require(opened.toBool(), "image QR not found");
            require(waitFor([&] { return find("scanResult") && find("scanResult")->property("opened").toBool(); }), "scan result did not open");
            QTest::qWait(200);
            require(window->grabWindow().save(output + QStringLiteral("/result.png")), "capture result");
            QMetaObject::invokeMethod(find("scanResult"), "close"); QTest::qWait(250);
            click("navAbout");
            require(window->grabWindow().save(output + QStringLiteral("/about.png")), "capture about");
            click("navCreate");
            require(find("encodeInput")->property("text").toString() == QStringLiteral("https://example.org/sequoia"), "page switch lost input");
            qInfo("PASS: QR export/decode, copy, empty state, image scan, results, page state and responsive captures");
            QCoreApplication::exit(0);
        } catch (const std::exception &error) {
            qCritical("FAIL: %s", error.what());
            QCoreApplication::exit(1);
        }
    });
}
