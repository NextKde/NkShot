// SPDX-License-Identifier: GPL-3.0-only
#include "SettingsWindow.h"

#include "ExportManager.h"
#include "ImageMetaData.h"
#include "OcrManager.h"
#include "Platforms/VideoPlatform.h"
#include "ShortcutActions.h"
#include "VideoFormatModel.h"
#include "settings.h"

#include <KGlobalAccel>
#include <KLocalizedString>
#include <KWindowSystem>

#include <QAction>
#include <QBuffer>
#include <QCoreApplication>
#include <QEvent>
#include <QFileDialog>
#include <QGuiApplication>
#include <QImageIOHandler>
#include <QImageWriter>
#include <QKeyCombination>
#include <QKeySequence>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QScreen>
#include <QVariantMap>

using namespace Qt::StringLiterals;

QPointer<SettingsWindow> SettingsWindow::s_instance;

namespace
{
QString startupUiLanguageValue()
{
    static const QString initial = Settings::uiLanguage().trimmed();
    return initial;
}
}

SettingsWindow *SettingsWindow::showSingleton(QQmlEngine *engine, QWindow *transientParent)
{
    if (s_instance) {
        if (transientParent) {
            s_instance->setTransientParent(transientParent);
        }
        s_instance->showNormal();
        s_instance->raise();
        s_instance->requestActivate();
        return s_instance;
    }
    if (!engine) {
        return nullptr;
    }
    auto *window = new SettingsWindow(engine);
    if (window->status() != QQuickView::Ready) {
        delete window;
        return nullptr;
    }
    s_instance = window;
    if (transientParent) {
        window->setTransientParent(transientParent);
        if (transientParent->screen()) {
            window->setScreen(transientParent->screen());
        }
    }
    window->show();
    window->requestActivate();
    return window;
}

SettingsWindow::SettingsWindow(QQmlEngine *engine)
    : QQuickView(engine, nullptr)
    , m_videoFormatModel(new VideoFormatModel(this))
    , m_startupUiLanguage(startupUiLanguageValue())
{
    QQmlEngine::setObjectOwnership(this, QQmlEngine::CppOwnership);
    setObjectName(QStringLiteral("nkshotSettingsWindow"));
    setTitle(i18nc("@title:window", "Settings — NkShot"));
    setFlags(flags() | Qt::FramelessWindowHint);
    setResizeMode(SizeRootObjectToView);
    setMinimumSize({500, 400});

    connect(m_videoFormatModel, &VideoFormatModel::countChanged, this, &SettingsWindow::videoFormatsChanged);
    if (auto *ocr = OcrManager::instance()) {
        connect(ocr, &OcrManager::statusChanged, this, &SettingsWindow::ocrStateChanged);
    }
    connect(KGlobalAccel::self(), &KGlobalAccel::globalShortcutChanged, this, &SettingsWindow::shortcutsChanged);
    connect(QCoreApplication::instance(), &QCoreApplication::aboutToQuit, this, [this] {
        delete this;
    });

    auto *context = new QQmlContext(engine->rootContext(), this);
    context->setContextProperty(QStringLiteral("settingsWindow"), this);
    const QUrl source(QStringLiteral("qrc:/qt/qml/org/kde/spectacle/private/Gui/SettingsWindow.qml"));
    auto *component = new QQmlComponent(engine, source, this);
    setContent(source, component, component->create(context));
    if (component->isError()) {
        qWarning() << "SettingsWindow QML errors:" << component->errors();
    }

    const auto area = screen() ? screen()->availableGeometry().size() : QSize(1280, 800);
    resize(qMin(540, area.width()), qMin(500, area.height()));
}

SettingsWindow::~SettingsWindow()
{
    delete m_folderDialog;
    if (s_instance == this) {
        s_instance = nullptr;
    }
}

bool SettingsWindow::isWayland() const
{
    return KWindowSystem::isPlatformWayland() || qstrcmp(qgetenv("XDG_SESSION_TYPE").constData(), "wayland") == 0;
}

QString SettingsWindow::startupUiLanguage() const
{
    return m_startupUiLanguage;
}

bool SettingsWindow::uiLanguageRestartNeeded() const
{
    return Settings::uiLanguage().trimmed() != m_startupUiLanguage;
}

QStringList SettingsWindow::imageFormats() const
{
    const auto raw = QImageWriter::supportedImageFormats();
    QStringList supported;
    supported.reserve(raw.count());
    for (const auto &fmt : raw) {
        supported.append(QString::fromLatin1(fmt).toUpper());
    }
    QStringList ordered;
    for (const auto &preferred : {u"PNG"_s, u"JPG"_s, u"WEBP"_s, u"AVIF"_s, u"BMP"_s}) {
        if (supported.contains(preferred) && !ordered.contains(preferred)) {
            ordered.append(preferred);
        }
    }
    const QString current = Settings::preferredImageFormat().trimmed().toUpper();
    if (!current.isEmpty() && supported.contains(current) && !ordered.contains(current)) {
        ordered.append(current);
    }
    return ordered;
}

QVariantList SettingsWindow::videoFormats() const
{
    QVariantList result;
    const int count = m_videoFormatModel->rowCount();
    result.reserve(count);
    for (int i = 0; i < count; ++i) {
        const QModelIndex idx = m_videoFormatModel->index(i);
        QVariantMap entry;
        entry.insert(u"label"_s, idx.data(Qt::DisplayRole).toString());
        entry.insert(u"format"_s, idx.data(VideoFormatModel::FormatRole).toInt());
        entry.insert(u"extension"_s, idx.data(VideoFormatModel::ExtensionRole).toString());
        result.append(entry);
    }
    return result;
}

bool SettingsWindow::ocrAvailable() const
{
    auto *ocr = OcrManager::instance();
    return ocr && ocr->isAvailable();
}

bool SettingsWindow::ocrBusy() const
{
    auto *ocr = OcrManager::instance();
    return ocr && ocr->status() == OcrManager::OcrStatus::Processing;
}

QVariantList SettingsWindow::ocrLanguageOptions() const
{
    QVariantList result;
    auto *ocr = OcrManager::instance();
    if (!ocr || !ocr->isAvailable()) {
        return result;
    }
    const QMap<QString, QString> available = ocr->availableLanguagesWithNames();
    const QStringList selected = Settings::ocrLanguages();
    struct LangEntry {
        QString code;
        QString name;
    };
    QList<LangEntry> entries;
    for (auto it = available.cbegin(); it != available.cend(); ++it) {
        if (it.key() == u"osd"_s) {
            continue;
        }
        entries.append({it.key(), it.value()});
    }
    std::sort(entries.begin(), entries.end(), [](const LangEntry &a, const LangEntry &b) {
        return QString::localeAwareCompare(a.name, b.name) < 0;
    });
    for (const auto &entry : entries) {
        QVariantMap item;
        item.insert(u"code"_s, entry.code);
        item.insert(u"name"_s, entry.name);
        item.insert(u"checked"_s, selected.contains(entry.code));
        result.append(item);
    }
    return result;
}

QVariantList SettingsWindow::shortcuts() const
{
    QVariantList result;
    auto *accel = KGlobalAccel::self();
    const auto actions = ShortcutActions::self()->shortcutActions()->actions();
    result.reserve(actions.count());
    for (QAction *action : actions) {
        const auto list = accel->shortcut(action);
        const QString text = list.isEmpty() ? QString() : list.first().toString(QKeySequence::NativeText);
        QVariantMap item;
        item.insert(u"id"_s, action->objectName());
        item.insert(u"name"_s, action->text());
        item.insert(u"shortcutText"_s, text);
        result.append(item);
    }
    return result;
}

bool SettingsWindow::imageFormatSupportsQuality(const QString &format) const
{
    const QString upper = format.trimmed().toUpper();
    if (upper == u"PNG"_s || upper == u"EXR"_s || upper.isEmpty()) {
        return false;
    }
    QBuffer buffer;
    buffer.open(QBuffer::ReadWrite);
    QImageWriter writer(&buffer, upper.toLatin1());
    return writer.supportsOption(QImageIOHandler::Quality);
}

QString SettingsWindow::previewImageFilename(const QString &templateStr, const QString &format) const
{
    auto *exportManager = ExportManager::instance();
    QDateTime ts = exportManager->timestamp();
    if (!ts.isValid()) {
        ts = QDateTime::currentDateTime();
    }
    QString title = ImageMetaData::windowTitle(exportManager->image());
    if (title.isEmpty()) {
        title = QGuiApplication::applicationDisplayName();
    }
    const QString ext = format.trimmed().isEmpty() ? u"png"_s : format.trimmed().toLower();
    return exportManager->formattedFilename(templateStr + u'.' + ext, ts, title, Settings::imageSaveLocation());
}

QString SettingsWindow::previewVideoFilename(const QString &templateStr, int formatValue) const
{
    auto *exportManager = ExportManager::instance();
    QDateTime ts = exportManager->timestamp();
    if (!ts.isValid()) {
        ts = QDateTime::currentDateTime();
    }
    QString title = ImageMetaData::windowTitle(exportManager->image());
    if (title.isEmpty()) {
        title = QGuiApplication::applicationDisplayName();
    }
    const QString ext = VideoPlatform::extensionForFormat(static_cast<VideoPlatform::Format>(formatValue));
    const QString suffix = ext.isEmpty() ? u"mp4"_s : ext;
    return exportManager->formattedFilename(templateStr + u'.' + suffix, ts, title, Settings::videoSaveLocation());
}

QString SettingsWindow::urlToDisplayPath(const QUrl &url) const
{
    if (url.isLocalFile()) {
        return url.toLocalFile();
    }
    return url.toDisplayString();
}

void SettingsWindow::chooseDirectory(const QString &title, const QUrl &initialUrl, const std::function<void(const QUrl &)> &onChosen)
{
    if (m_folderDialog) {
        m_folderDialog->raise();
        m_folderDialog->activateWindow();
        return;
    }
    auto *dialog = new QFileDialog;
    m_folderDialog = dialog;
    dialog->setObjectName(QStringLiteral("nkshotSettingsFolderDialog"));
    dialog->setAttribute(Qt::WA_DeleteOnClose);
    dialog->setWindowTitle(title);
    dialog->setFileMode(QFileDialog::Directory);
    dialog->setOption(QFileDialog::ShowDirsOnly, true);
    if (initialUrl.isValid()) {
        dialog->setDirectoryUrl(initialUrl);
    }
    dialog->winId();
    dialog->windowHandle()->setTransientParent(this);
    dialog->setWindowModality(Qt::WindowModal);
    connect(dialog, &QFileDialog::accepted, this, [dialog, onChosen] {
        const auto urls = dialog->selectedUrls();
        if (!urls.isEmpty()) {
            QUrl chosen = urls.first();
            if (chosen.isLocalFile() && !chosen.path().endsWith(u'/')) {
                chosen.setPath(chosen.path() + u'/');
            }
            onChosen(chosen);
            Settings::self()->save();
        }
    });
    dialog->open();
}

void SettingsWindow::chooseImageSaveLocation()
{
    chooseDirectory(i18nc("@title:window", "Choose Image Save Folder"), Settings::imageSaveLocation(), [](const QUrl &url) {
        Settings::setImageSaveLocation(url);
    });
}

void SettingsWindow::chooseVideoSaveLocation()
{
    chooseDirectory(i18nc("@title:window", "Choose Video Save Folder"), Settings::videoSaveLocation(), [](const QUrl &url) {
        Settings::setVideoSaveLocation(url);
    });
}

void SettingsWindow::setUiLanguage(const QString &code)
{
    Settings::setUiLanguage(code.trimmed());
    Settings::self()->save();
    Q_EMIT uiLanguageRestartNeededChanged();
}

void SettingsWindow::setOcrLanguageEnabled(const QString &code, bool enabled)
{
    auto *ocr = OcrManager::instance();
    if (!ocr || !ocr->isAvailable() || ocr->status() == OcrManager::OcrStatus::Processing) {
        return;
    }
    QStringList current = Settings::ocrLanguages();
    if (enabled) {
        if (!current.contains(code)) {
            if (current.size() >= OcrManager::MAX_OCR_LANGUAGES) {
                Q_EMIT ocrStateChanged();
                return;
            }
            current.append(code);
        }
    } else {
        if (current.contains(code) && current.size() <= OcrManager::MIN_OCR_LANGUAGES) {
            Q_EMIT ocrStateChanged();
            return;
        }
        current.removeAll(code);
    }
    Settings::setOcrLanguages(current);
    Settings::self()->save();
    ocr->setLanguagesByCode(current);
    Q_EMIT ocrStateChanged();
}

void SettingsWindow::setGlobalShortcut(const QString &actionId, int key, int modifiers)
{
    if (key == 0 || key == Qt::Key_unknown) {
        return;
    }
    const Qt::KeyboardModifiers mods = Qt::KeyboardModifiers(modifiers) & ~(Qt::KeypadModifier | Qt::GroupSwitchModifier);
    const QKeySequence seq(QKeyCombination(mods, Qt::Key(key)));
    if (seq.isEmpty()) {
        return;
    }
    if (QAction *action = ShortcutActions::self()->shortcutActions()->action(actionId)) {
        KGlobalAccel::self()->setShortcut(action, {seq}, KGlobalAccel::NoAutoloading);
        Q_EMIT shortcutsChanged();
    }
}

void SettingsWindow::clearGlobalShortcut(const QString &actionId)
{
    if (QAction *action = ShortcutActions::self()->shortcutActions()->action(actionId)) {
        KGlobalAccel::self()->setShortcut(action, {}, KGlobalAccel::NoAutoloading);
        Q_EMIT shortcutsChanged();
    }
}

void SettingsWindow::resetGlobalShortcuts()
{
    auto *accel = KGlobalAccel::self();
    for (QAction *action : ShortcutActions::self()->shortcutActions()->actions()) {
        accel->setShortcut(action, accel->defaultShortcut(action), KGlobalAccel::NoAutoloading);
    }
    Q_EMIT shortcutsChanged();
}

void SettingsWindow::saveSettings()
{
    Settings::self()->save();
}

bool SettingsWindow::event(QEvent *event)
{
    if (event->type() == QEvent::Close && m_folderDialog) {
        event->ignore();
        m_folderDialog->raise();
        m_folderDialog->activateWindow();
        return true;
    }
    const bool result = QQuickView::event(event);
    if (event->type() == QEvent::Close && event->isAccepted()) {
        Settings::self()->save();
        deleteLater();
    }
    return result;
}

void SettingsWindow::showEvent(QShowEvent *event)
{
    const bool onTop = transientParent() && transientParent()->flags().testFlag(Qt::WindowStaysOnTopHint);
    setFlag(Qt::WindowStaysOnTopHint, onTop);
    QQuickView::showEvent(event);
    Q_EMIT ocrStateChanged();
    Q_EMIT shortcutsChanged();
}

#include "moc_SettingsWindow.cpp"
