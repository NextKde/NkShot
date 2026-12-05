/*
 *  SPDX-FileCopyrightText: 2019 David Redondo <kde@david-redondo.de>
 *  SPDX-FileCopyrightText: 2015 Boudhayan Gupta <bgupta@kde.org>
 *
 *  SPDX-License-Identifier: LGPL-2.0-or-later
 */

#include "CommandLineOptions.h"
#include "Config.h"
#include "Gui/PinnedImageWindow.h"
#include "ScreenShotEffect.h"
#include "ShortcutActions.h"
#include "SpectacleCore.h"
#include "SpectacleDBusAdapter.h"
#include "settings.h"
#ifdef NKSHOT_ENABLE_UI_CAPTURE
#include "UiCapture.h"
#endif

#include <QApplication>
#include <QCommandLineParser>
#include <QDBusConnection>
#include <QDir>
#include <QIcon>
#include <QQuickStyle>
#include <QSessionManager>

#include <KAboutData>
#include <KConfigGroup>
#include <KCrash>
#include <KDBusService>
#include <KLocalizedString>
#include <KMessageBox>
#include <KSharedConfig>
#include <KWindowSystem>

using namespace Qt::StringLiterals;

int main(int argc, char **argv)
{
    // set up the application

    QCoreApplication::setAttribute(Qt::AA_DontCreateNativeWidgetSiblings);
    QIcon::setFallbackThemeName(u"breeze"_s);
    // Pin the Quick Controls style instead of inheriting whatever the session
    // provides. org.kde.desktop is a QStyle renderer: its Button.qml never
    // assigns contentItem, so Control.contentItem stays null and any view that
    // reads contentItem.implicitHeight (ours do, for the compact toolbars)
    // collapses to zero height. org.kde.breeze implements contentItem itself.
    QQuickStyle::setStyle(u"org.kde.breeze"_s);
    QApplication app(argc, argv);
#ifdef NKSHOT_ENABLE_UI_CAPTURE
    installUiCaptureHook(app);
#endif

    KLocalizedString::setApplicationDomain(QByteArrayLiteral("nkshot"));
    const QString uiLang = KSharedConfig::openConfig(u"nkshotrc"_s)->group(u"General"_s).readEntry(u"uiLanguage"_s, QString()).trimmed();
    if (!uiLang.isEmpty()) {
        KLocalizedString::setLanguages({uiLang});
    }
    QCoreApplication::setOrganizationDomain(u"nextkde.org"_s);

    KAboutData aboutData(u"nkshot"_s,
                         i18n("NkShot"),
                         QStringLiteral(SPECTACLE_VERSION),
                         i18n("KDE Screenshot Utility"),
                         KAboutLicense::GPL_V3,
                         i18n("© 2015 Boudhayan Gupta"));
    aboutData.addAuthor(u"Boudhayan Gupta"_s, {}, u"bgupta@kde.org"_s);
    aboutData.addAuthor(u"David Redondo"_s, {}, u"kde@david-redondo.de"_s);
    aboutData.addAuthor(u"Noah Davis"_s, {}, u"noahadvs@gmail.com"_s);
    aboutData.setTranslator(i18nc("NAME OF TRANSLATORS", "Your names"), i18nc("EMAIL OF TRANSLATORS", "Your emails"));
    aboutData.setOrganizationDomain(QByteArrayLiteral("nextkde.org"));
    aboutData.setDesktopFileName(u"org.nextkde.nkshot"_s);
    aboutData.setHomepage(u"https://github.com/NextKde/NkShot"_s);
    aboutData.setBugAddress(QByteArrayLiteral("https://github.com/NextKde/NkShot/issues"));
    KAboutData::setApplicationData(aboutData);
    app.setDesktopFileName(u"org.nextkde.nkshot"_s);
    app.setWindowIcon(QIcon::fromTheme(u"nkshot"_s));

    KCrash::initialize();

    QCommandLineParser commandLineParser;
    aboutData.setupCommandLine(&commandLineParser);
    commandLineParser.addOptions(CommandLineOptions::self()->allOptions);

    // first parsing for help-about
    commandLineParser.process(app.arguments());
    aboutData.processCommandLine(&commandLineParser);

    // BUG: https://bugs.kde.org/show_bug.cgi?id=451842
    // We currently don't support desktop environments besides KDE Plasma on Wayland
    // because we have to rely on KWin's DBus API.
    if (KWindowSystem::isPlatformWayland() && !ScreenShotEffect::isLoaded()) {
        auto message = i18n("On Wayland, NkShot requires KDE Plasma's KWin compositor, which does not seem to be available. Use NkShot on KDE Plasma, or use a different screenshot tool.");
        qWarning().noquote() << message;
        if (commandLineParser.isSet(CommandLineOptions::self()->background)
            || commandLineParser.isSet(CommandLineOptions::self()->dbus)) {
            // Return early if not in GUI mode.
            return 1;
        } else {
            KMessageBox::error(nullptr, message);
        }
    }

    // Prevent session manager from restoring the app on start up.
    // https://bugs.kde.org/show_bug.cgi?id=430411
    auto disableSessionManagement = [](QSessionManager &sm) {
        sm.setRestartHint(QSessionManager::RestartNever);
    };
    QObject::connect(&app, &QGuiApplication::commitDataRequest, disableSessionManagement);
    QObject::connect(&app, &QGuiApplication::saveStateRequest, disableSessionManagement);

    const auto quitWhenNoComparisonPins = [] {
        if (!PinnedImageWindow::hasVisibleComparisonPin()) {
            QCoreApplication::quit();
        }
    };

    // If the new instance command line option has been specified,
    // use this alternative path for executing Spectacle.
    if (commandLineParser.isSet(CommandLineOptions::self()->newInstance)) {
        auto spectacleCore = SpectacleCore::instance();

        QObject::connect(qApp, &QApplication::aboutToQuit, Settings::self(), &Settings::save);
        QObject::connect(spectacleCore, &SpectacleCore::allDone, &app, quitWhenNoComparisonPins, Qt::QueuedConnection);

        // fire it up
        spectacleCore->activate(app.arguments(), QDir::currentPath());

        const int result = app.exec();
        // Release QML views/engine while QApplication's GUI services still exist.
        delete spectacleCore;
        return result;
    }

    // With the StartupOption::Unique flag, this process will exit during the construction of
    // KDBusService if Spectacle has already been registered.
    // This object does not need a parent since it will be deleted when it falls out of scope.
    KDBusService service(KDBusService::Unique);

    auto spectacleCore = SpectacleCore::instance();

    QObject::connect(&service, &KDBusService::activateRequested, spectacleCore, &SpectacleCore::activate);
    QObject::connect(&service, &KDBusService::activateActionRequested, spectacleCore, &SpectacleCore::activateAction);

    QObject::connect(&app, &QCoreApplication::aboutToQuit, Settings::self(), &Settings::save);
    QObject::connect(spectacleCore, &SpectacleCore::allDone, &app, quitWhenNoComparisonPins, Qt::QueuedConnection);

    // create the dbus connections
    SpectacleDBusAdapter *dbusAdapter = new SpectacleDBusAdapter(spectacleCore);
    QObject::connect(spectacleCore, &SpectacleCore::dbusScreenshotFailed, dbusAdapter, &SpectacleDBusAdapter::ScreenshotFailed);
    QObject::connect(spectacleCore, &SpectacleCore::dbusRecordingFailed, dbusAdapter, &SpectacleDBusAdapter::RecordingFailed);
    QObject::connect(ExportManager::instance(),
                     &ExportManager::imageExported,
                     spectacleCore,
                     [dbusAdapter](const ExportManager::Actions &actions, const QUrl &url) {
                         Q_UNUSED(actions)
                         Q_EMIT dbusAdapter->ScreenshotTaken(url.toLocalFile());
                     });
    QObject::connect(ExportManager::instance(),
                     &ExportManager::videoExported,
                     spectacleCore,
                     [dbusAdapter](const ExportManager::Actions &actions, const QUrl &url) {
                         Q_UNUSED(actions)
                         Q_EMIT dbusAdapter->RecordingTaken(url.toLocalFile());
                     });
    QDBusConnection::sessionBus().registerObject(u"/"_s, spectacleCore);
    QDBusConnection::sessionBus().registerService(u"org.nextkde.nkshot"_s);

    // fire it up
    spectacleCore->activate(app.arguments(), QDir::currentPath());

    const int result = app.exec();
    // The unique-instance path has the same GUI teardown ordering.
    delete spectacleCore;
    return result;
}
