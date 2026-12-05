/* This file is part of Spectacle, the KDE screenshot utility
 * SPDX-FileCopyrightText: 2015 Boudhayan Gupta <bgupta@kde.org>
 * SPDX-FileCopyrightText: 2019 David Redondo <kde@david-redondo.de>
 * SPDX-FileCopyrightText: 2022 Noah Davis <noahadvs@gmail.com>
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

#include "ViewerWindow.h"
#include "ColorPickerWindow.h"
#include "FrameInspectionWindow.h"
#include "ImageAdjustmentsPreview.h"
#include "ImageCombineWindow.h"
#include "Imaging/CodeScanner.h"
#include "Imaging/ImageAdjustments.h"
#include "Imaging/ImageExport.h"
#include "Imaging/ImageTransforms.h"
#include "Imaging/TextCover.h"
#include "LocalMediaLoader.h"
#include "Media/VideoClipJob.h"
#include "MediaDropPolicy.h"
#include "OcrManager.h"
#include "OcrTextWindow.h"
#include "PinnedImageWindow.h"
#include "PresentationPreview.h"
#include "QuickNoteWindow.h"
#include "RecentMediaModel.h"
#include "RecentThumbnails.h"
#include "RecordingPreparation.h"
#include "ScrollCaptureWindow.h"
#include "TextCoverSession.h"
#include "VideoAnnotationWindow.h"
#include "settings.h"
#include <KQuickImageEditor/AnnotationDocument>
#include <QFileDialog>
#include <QFutureWatcher>
#include <QMessageBox>
#include <QProgressDialog>
#include <QStandardPaths>
#include <QVideoFrame>
#include <QVideoSink>
#include <QtConcurrentRun>

#include "Config.h"
#include "Gui/ExportMenu.h"
#include "InlineMessageModel.h"
#include "SpectacleCore.h"

#include <KSharedConfig>
#include <KUrlMimeData>
#include <KWindowConfig>
#include <Kirigami/Platform/Units>

#include <QApplication>
#include <QClipboard>
#include <QDrag>
#include <QFile>
#include <QMimeData>
#include <QMutex>
#include <QMutexLocker>
#include <QQmlEngine>
#include <QQuickImageProvider>
#include <QScreen>
#include <QShortcut>
#include <algorithm>

class AmbientImageProvider : public QQuickImageProvider
{
public:
    AmbientImageProvider()
        : QQuickImageProvider(Image)
    {
    }

    void setImage(const QImage &image)
    {
        QMutexLocker lock(&m_mutex);
        m_image = image;
    }

    QImage requestImage(const QString &, QSize *size, const QSize &) override
    {
        QMutexLocker lock(&m_mutex);
        if (size) {
            *size = m_image.size();
        }
        return m_image;
    }

private:
    QMutex m_mutex;
    QImage m_image;
};

static quint64 s_ambientProviderId = 0;

using namespace Qt::StringLiterals;

ViewerWindow *ViewerWindow::s_viewerWindowInstance = nullptr;

ViewerWindow::ViewerWindow(Mode mode, QQmlEngine *engine, QWindow *parent)
    : SpectacleWindow(engine, parent)
    , m_mode(mode)
{
    s_viewerWindowInstance = this;
    s_isAnnotating = false;
    if (mode == Viewer) {
        // The QML header hosts the shared controls and cooperates with KOS decorations.
        setFlags(flags() | Qt::FramelessWindowHint);
    }
    m_presentationPreview = new PresentationPreview(engine, this);
    m_adjustmentPreview = new ImageAdjustmentsPreview(engine, this);
    m_textCoverSession = new TextCoverSession(engine, this);
    m_recentThumbnails = new RecentThumbnails(engine, this);
    connect(NkShot::RecentMediaModel::instance(), &NkShot::RecentMediaModel::changed, this, [this] {
        if (m_recentThumbnails->active()) beginRecentThumbnails();
    });
    connect(this, &QWindow::visibleChanged, this, [this](bool visible) {
        if (!visible) clearRecentThumbnails();
    });
    m_clipJob = new VideoClipJob(this);
    connect(m_clipJob, &VideoClipJob::exported, this, [](const QUrl &url) { NkShot::RecentMediaModel::instance()->remember(url); });
    m_mediaLoader = new NkShot::LocalMediaLoader(this);
    connect(m_mediaLoader, &NkShot::LocalMediaLoader::imageReady, this,
        [this](const QImage &image, const QUrl &source) { offerOpenedMedia(source, image, false); });
    connect(m_mediaLoader, &NkShot::LocalMediaLoader::videoReady, this,
        [this](const QUrl &source, qint64, QSize, bool) { offerOpenedMedia(source, {}, true); });
    connect(m_mediaLoader, &NkShot::LocalMediaLoader::changed, this, [this] {
        if (!m_mediaLoader->busy() && !m_mediaLoader->error().isEmpty()) {
            InlineMessageModel::instance()->push(InlineMessageModel::Error, m_mediaLoader->error());
            finishOpeningMedia();
        }
    });
    connect(SpectacleCore::instance()->videoPlatform(), &VideoPlatform::recordingStateChanged,
        this, &ViewerWindow::openingMediaChanged);
    connect(SpectacleCore::instance()->videoPlatform()->preparation(), &NkShot::RecordingPreparation::changed,
        this, &ViewerWindow::openingMediaChanged);
    connect(m_clipJob, &VideoClipJob::changed, this, &ViewerWindow::openingMediaChanged);
    connect(this, &ViewerWindow::choosingClipOutputChanged, this, &ViewerWindow::openingMediaChanged);
    connect(this, &QWindow::visibleChanged, this, &ViewerWindow::openingMediaChanged);
    connect(this, &ViewerWindow::resizingImageChanged, this, &ViewerWindow::openingMediaChanged);
    connect(this, &ViewerWindow::combiningImagesChanged, this, &ViewerWindow::openingMediaChanged);
    new QShortcut(QKeySequence::Open, this, this, &ViewerWindow::openMedia);
    new QShortcut(QKeySequence(Qt::CTRL | Qt::SHIFT | Qt::Key_V), this, this, [this] { editClipboardImage(); });
    connect(SpectacleCore::instance(), &SpectacleCore::currentVideoChanged, this, &ViewerWindow::cancelClipExport);
    connect(SpectacleCore::instance(), &SpectacleCore::videoModeChanged, this, &ViewerWindow::cancelClipExport);
    connect(SpectacleCore::instance()->videoPlatform(), &VideoPlatform::recordingStateChanged, this, [this] {
        if (SpectacleCore::instance()->videoPlatform()->isRecording()) cancelClipExport();
    });

    // Set up shortcuts. We won't need to access these again and the memory will be managed by Qt.
    new QShortcut(QKeySequence::Save, this, this, &ViewerWindow::save);
    new QShortcut(QKeySequence::SaveAs, this, this, &ViewerWindow::saveAs);
    new QShortcut(QKeySequence::Copy, this, this, &ViewerWindow::copyImage);
    new QShortcut(QKeySequence::Print, this, this, &ViewerWindow::showPrintDialog);

    m_context->setContextObject(this); // Must be before QML is initialized

    connect(ExportMenu::instance(), &ExportMenu::imageShared, this, [this](int error, const QString &message) {
        if (error == 1 || status() != QQuickView::Ready) {
            // error == 1 means the user cancelled the sharing
            return;
        }

        if (error) {
            auto text = i18nc("@info, %1 is the error message", "There was a problem sharing the image: %1", message);
            InlineMessageModel::instance()->push(InlineMessageModel::Error, text);
        }
    });

    if (mode == Viewer) {
        connect(OcrManager::instance(), &OcrManager::textRecognized, this,
            [this](const QString &text, const QStringList &, bool success) {
                if (!success || text.trimmed().isEmpty()) return;
                auto result = new OcrTextWindow(text, this->engine());
                if (result->status() != QQuickView::Ready) { delete result; return; }
                result->setScreen(screen());
                result->show();
            });
    }

    // set up QML
    m_ambientProvider = new AmbientImageProvider;
    m_ambientProviderId = QStringLiteral("nkshotambient%1").arg(++s_ambientProviderId);
    if (engine) {
        engine->addImageProvider(m_ambientProviderId, m_ambientProvider);
    }
    if (auto *document = SpectacleCore::instance()->annotationDocument()) {
        connect(document, &AnnotationDocument::repaintNeeded, this, [this](AnnotationDocument::RepaintTypes types) {
            if (types.testFlag(AnnotationDocument::RepaintType::BaseImage)) {
                updateAmbientColors();
            }
        });
    }
    connect(SpectacleCore::instance(), &SpectacleCore::videoModeChanged, this, &ViewerWindow::updateAmbientColors);
    updateAmbientColors();
    setResizeMode(QQuickView::SizeRootObjectToView);
    setMode(mode); // sets source and other stuff based on mode.
    // New images choose their own opening shape. Later resizing belongs to the
    // user; video and empty viewers keep the saved window size.
    if (mode == Viewer && !fitWindowToImage()) {
        KConfigGroup configGroup(KSharedConfig::openConfig(), u"ViewerWindow"_s);
        KWindowConfig::restoreWindowSize(this, configGroup);
    }
    m_oldWindowStates = windowStates();
}

QQuickWindow *ViewerWindow::openQuickNote()
{
    if (!m_quickNote) {
        for (auto window : QGuiApplication::allWindows()) {
            if (auto note = qobject_cast<QuickNoteWindow *>(window)) {
                m_quickNote = note;
                break;
            }
        }
    }
    if(!m_quickNote) {
        auto note=new QuickNoteWindow(engine());
        if(note->status()!=QQuickView::Ready) {delete note;return nullptr;}
        m_quickNote=note;
    }
    m_quickNote->setScreen(screen());
    m_quickNote->show();
    m_quickNote->setWindowStates(m_quickNote->windowStates().setFlag(Qt::WindowMinimized, false));
    m_quickNote->requestActivate();
    return m_quickNote;
}

QQuickWindow *ViewerWindow::pinImage()
{
    if (SpectacleCore::instance()->videoMode()) return nullptr;
    const auto image = SpectacleCore::instance()->annotationDocument()->renderToImage();
    if (image.isNull()) return nullptr;
    auto window = new PinnedImageWindow(image, engine());
    if (window->status() != QQuickView::Ready) { delete window; return nullptr; }
    window->prepareComparisonPin(screen());
    window->show();
    return window;
}

QQuickWindow *ViewerWindow::pinVideoFrame(QVideoSink *sink, const QUrl &source)
{
    const auto core = SpectacleCore::instance();
    if (!canOpenMedia() || !core->videoMode() || source.isEmpty()
        || source != core->currentVideo() || !sink) return nullptr;
    const auto frame = sink->videoFrame();
    if (!frame.isValid() || frame.width() <= 0 || frame.height() <= 0
        || qint64(frame.width()) * frame.height() > 40'000'000) return nullptr;
    // Convert on explicit request, including on GPU playback; never screenshot
    // the letterboxed player or reuse a frame from a previously opened source.
    const auto image = frame.toImage();
    if (image.isNull()) {
        InlineMessageModel::instance()->push(InlineMessageModel::Error,
            i18nc("@info", "This frame could not be extracted. Pause playback and try again."));
        return nullptr;
    }
    auto window = new PinnedImageWindow(image.copy(), engine());
    if (window->status() != QQuickView::Ready) { delete window; return nullptr; }
    window->setTitle(i18nc("@title:window", "Video frame — NkShot"));
    window->setObjectName(QStringLiteral("nkshotVideoFramePin"));
    window->setScreen(screen());
    window->setPosition(position() + QPoint(40, 40));
    window->show();
    return window;
}

QQuickWindow *ViewerWindow::inspectVideoFrames(const QUrl &source, qint64 positionMs)
{
    const auto core = SpectacleCore::instance();
    if (!core->videoMode() || source.isEmpty() || source != core->currentVideo()) return nullptr;
    if (m_frameInspector) { m_frameInspector->showNormal(); m_frameInspector->requestActivate(); return m_frameInspector; }
    if (!canOpenMedia() || m_videoAnnotationEditor || positionMs < 0) return nullptr;
    auto window = new FrameInspectionWindow(source, positionMs, engine());
    if (window->status() != QQuickView::Ready) { delete window; return nullptr; }
    m_frameInspector = window;
    window->setTransientParent(this);
    window->setModality(Qt::WindowModal);
    window->setScreen(screen());
    window->setPosition(position() + QPoint(30, 30));
    connect(window, &QObject::destroyed, this, &ViewerWindow::openingMediaChanged);
    connect(this, &QObject::destroyed, window, [window] { delete window; });
    connect(this, &QWindow::visibleChanged, window, [window](bool visible) { if (!visible) window->close(); });
    connect(core, &SpectacleCore::currentVideoChanged, window, [window] { window->close(); });
    connect(core, &SpectacleCore::videoModeChanged, window, [window] { window->close(); });
    connect(core->videoPlatform(), &VideoPlatform::recordingStateChanged, window, [window, core] {
        if (core->videoPlatform()->isRecording()) window->close();
    });
    window->show();
    window->requestActivate();
    Q_EMIT openingMediaChanged();
    return window;
}

QSize ViewerWindow::imageSnapshotSize() const
{
    return SpectacleCore::instance()->annotationDocument()->renderToImage().size();
}
void ViewerWindow::resizeImageCopy(int width, int quarterTurns, bool mirror)
{
    createImageCopy([width, quarterTurns, mirror](const QImage &snapshot) { return NkShot::Imaging::orientedCopy(snapshot, quarterTurns, mirror, width); },
        i18nc("@title:window", "Image Copy — NkShot"),
        i18nc("@info", "The resized copy could not be created. Choose a smaller valid width. Your original and edits are unchanged."));
}
void ViewerWindow::beautifyImageCopy(int padding, int style, const QString &watermark, bool rounded)
{
    const NkShot::Imaging::PresentationOptions options{padding, NkShot::Imaging::PresentationStyle(style), watermark, rounded};
    createImageCopy([options](const QImage &snapshot) { return NkShot::Imaging::composePresentation(snapshot, options); },
        i18nc("@title:window", "Styled Copy — NkShot"),
        i18nc("@info", "The styled copy could not be created. Use a smaller image or less padding. Your original and edits are unchanged."));
}
QObject *ViewerWindow::presentationPreviewObject() const { return m_presentationPreview; }
bool ViewerWindow::beginPresentationPreview()
{
    if (m_resizingImage || SpectacleCore::instance()->videoMode()) return false;
    if (m_presentationPreview->begin(SpectacleCore::instance()->annotationDocument()->renderToImage())) return true;
    InlineMessageModel::instance()->push(InlineMessageModel::Warning,
        i18nc("@info", "This image cannot be previewed. Use a smaller image. Your original is unchanged."));
    return false;
}
void ViewerWindow::cancelPresentationPreview() { m_presentationPreview->clear(); }
bool ViewerWindow::createPresentationCopy()
{
    if (m_resizingImage || SpectacleCore::instance()->videoMode() || !m_presentationPreview->ready()) return false;
    const auto source = m_presentationPreview->source();
    const auto options = m_presentationPreview->options();
    createImageCopy([options](const QImage &snapshot) { return NkShot::Imaging::composePresentation(snapshot, options); },
        i18nc("@title:window", "Styled Copy — NkShot"),
        i18nc("@info", "The styled copy could not be created. Your original and edits are unchanged."), source);
    return true;
}

QObject *ViewerWindow::adjustmentPreviewObject() const
{
    return m_adjustmentPreview;
}

bool ViewerWindow::beginAdjustments()
{
    if (m_resizingImage || SpectacleCore::instance()->videoMode())
        return false;
    auto doc = SpectacleCore::instance()->annotationDocument();
    doc->selectedItemWrapper()->commitChanges();
    if (!m_adjustmentPreview->begin(doc->renderToImage())) {
        InlineMessageModel::instance()->push(InlineMessageModel::Warning, i18nc("@info", "This image cannot be adjusted. Use a smaller image."));
        return false;
    }
    return true;
}

void ViewerWindow::cancelAdjustments()
{
    m_adjustmentPreview->clear();
}

bool ViewerWindow::createAdjustedCopy()
{
    if (m_resizingImage || SpectacleCore::instance()->videoMode() || !m_adjustmentPreview->ready())
        return false;
    const auto source = m_adjustmentPreview->source();
    const auto options = m_adjustmentPreview->options();
    createImageCopy(
        [options](const QImage &snapshot) {
            return NkShot::Imaging::adjustedCopy(snapshot, options);
        },
        i18nc("@title:window", "Adjusted copy — NkShot"),
        i18nc("@info", "The adjusted copy could not be created. Your edits are unchanged."),
        source);
    return true;
}

QObject *ViewerWindow::textCoverSessionObject() const
{
    return m_textCoverSession;
}

bool ViewerWindow::beginTextCover()
{
    if (m_resizingImage || SpectacleCore::instance()->videoMode())
        return false;
    auto doc = SpectacleCore::instance()->annotationDocument();
    doc->selectedItemWrapper()->commitChanges();
    auto languages = Settings::ocrLanguages();
    if (languages.isEmpty())
        languages = {QStringLiteral("eng")};
    if (!m_textCoverSession->begin(doc->renderToImage(), languages)) {
        InlineMessageModel::instance()->push(
            InlineMessageModel::Warning,
            i18nc("@info", "Text covering is unavailable for this image or the previous reading is still finishing. Try a smaller image or wait briefly."));
        return false;
    }
    return true;
}

void ViewerWindow::cancelTextCover()
{
    m_textCoverSession->clear();
}

bool ViewerWindow::createCoveredCopy()
{
    if (m_resizingImage || SpectacleCore::instance()->videoMode() || !m_textCoverSession->ready())
        return false;
    const auto source = m_textCoverSession->source();
    const auto regions = m_textCoverSession->selectedRegions();
    if (source.isNull() || regions.isEmpty())
        return false;
    createImageCopy(
        [regions](const QImage &snapshot) {
            return NkShot::Imaging::coveredTextCopy(snapshot, regions);
        },
        i18nc("@title:window", "Covered text copy — NkShot"),
        i18nc("@info", "The covered copy could not be created. Your original and edits are unchanged."),
        source);
    return true;
}

bool ViewerWindow::jpegAvailable() const
{
    return NkShot::Imaging::imageExportAvailable(NkShot::Imaging::ImageExportFormat::Jpeg);
}

bool ViewerWindow::webpAvailable() const
{
    return NkShot::Imaging::imageExportAvailable(NkShot::Imaging::ImageExportFormat::WebpLossless);
}

bool ViewerWindow::exportImageAs(int format, int quality)
{
    if (m_resizingImage || SpectacleCore::instance()->videoMode())
        return false;
    if (m_exportDialog) {
        m_exportDialog->raise();
        m_exportDialog->activateWindow();
        return false;
    }
    if ((format != 0 && format != 1) || (format == 0 && (quality < 1 || quality > 100))) {
        InlineMessageModel::instance()->push(InlineMessageModel::Warning, i18nc("@info", "Choose a supported export format and quality."));
        return false;
    }
    const auto selected = format == 0 ? NkShot::Imaging::ImageExportFormat::Jpeg : NkShot::Imaging::ImageExportFormat::WebpLossless;
    if (!NkShot::Imaging::imageExportAvailable(selected)) {
        InlineMessageModel::instance()->push(InlineMessageModel::Warning, i18nc("@info", "This image format is unavailable. Save a PNG instead."));
        return false;
    }
    auto doc = SpectacleCore::instance()->annotationDocument();
    doc->selectedItemWrapper()->commitChanges();
    const QImage snapshot = doc->renderToImage();
    if (snapshot.isNull())
        return false;

    auto dialog = new QFileDialog;
    m_exportDialog = dialog;
    dialog->setObjectName(QStringLiteral("nkshotImageExportDialog"));
    dialog->setAttribute(Qt::WA_DeleteOnClose);
    dialog->setWindowTitle(i18nc("@title:window", "Export Sharing Copy"));
    dialog->setAcceptMode(QFileDialog::AcceptSave);
    dialog->setFileMode(QFileDialog::AnyFile);
    dialog->setNameFilter(format == 0 ? i18nc("@item:inlistbox", "JPEG image (*.jpg *.jpeg)") : i18nc("@item:inlistbox", "WebP image (*.webp)"));
    const auto suffix = format == 0 ? QStringLiteral("jpg") : QStringLiteral("webp");
    dialog->setDefaultSuffix(suffix);
    dialog->setDirectory(QStandardPaths::writableLocation(QStandardPaths::PicturesLocation));
    dialog->selectFile(QStringLiteral("NkShot-edited.") + suffix);
    dialog->winId();
    dialog->windowHandle()->setTransientParent(this);
    dialog->setWindowModality(Qt::WindowModal);
    connect(dialog, &QObject::destroyed, this, &ViewerWindow::openingMediaChanged);
    connect(dialog, &QFileDialog::accepted, this, [dialog, snapshot, selected, quality] {
        const auto paths = dialog->selectedFiles();
        if (paths.isEmpty())
            return;
        QString error;
        if (!NkShot::Imaging::saveImageCopy(snapshot, paths.first(), selected, quality, &error)) {
            InlineMessageModel::instance()->push(InlineMessageModel::Error, i18nc("@info", "Could not export image: %1", error));
            return;
        }
        NkShot::RecentMediaModel::instance()->remember(QUrl::fromLocalFile(paths.first()));
        InlineMessageModel::instance()->push(InlineMessageModel::Saved,
                                             i18nc("@info", "Sharing copy exported. This editing session is unchanged; Save still creates a PNG."));
    });
    dialog->open();
    Q_EMIT openingMediaChanged();
    return true;
}
void ViewerWindow::createImageCopy(std::function<QImage(const QImage &)> transform, const QString &title, const QString &failure, const QImage &sourceSnapshot)
{
    if (m_resizingImage || SpectacleCore::instance()->videoMode()) return;
    const auto snapshot = sourceSnapshot.isNull() ? SpectacleCore::instance()->annotationDocument()->renderToImage() : sourceSnapshot;
    m_resizingImage = true;
    Q_EMIT resizingImageChanged();
    auto watcher = new QFutureWatcher<QImage>(this);
    connect(watcher, &QFutureWatcherBase::finished, this, [this, watcher, title, failure] {
        const auto image = watcher->result();
        watcher->deleteLater();
        m_resizingImage = false;
        Q_EMIT resizingImageChanged();
        if (image.isNull()) {
            InlineMessageModel::instance()->push(InlineMessageModel::Warning,
                failure);
            return;
        }
        auto preview = new PinnedImageWindow(image, engine());
        if (preview->status() != QQuickView::Ready) {
            delete preview;
            InlineMessageModel::instance()->push(InlineMessageModel::Error,
                i18nc("@info", "The image preview could not be opened. Your original and edits are unchanged."));
            return;
        }
        preview->setTitle(title);
        preview->setScreen(screen());
        preview->show();
    });
    watcher->setFuture(QtConcurrent::run([snapshot, transform] { return transform(snapshot); }));
}

void ViewerWindow::combineImages(bool stackWithoutOverlap, bool horizontal)
{
    if (m_combineReview) {
        m_combineReview->showNormal(); m_combineReview->requestActivate(); return;
    }
    if (m_combiningImages) return;
    if (auto existing = qobject_cast<QFileDialog *>(m_combineDialog.data())) {
        existing->raise(); existing->activateWindow(); return;
    }
    auto dialog = new QFileDialog;
    m_combineDialog = dialog;
    dialog->setObjectName(QStringLiteral("nkshotCombineDialog"));
    dialog->setAttribute(Qt::WA_DeleteOnClose);
    dialog->setWindowTitle(i18nc("@title:window", "Choose images to review and combine"));
    dialog->setFileMode(QFileDialog::ExistingFiles);
    dialog->setNameFilter(i18nc("@item:inlistbox", "Images (*.png *.jpg *.jpeg *.webp *.bmp)"));
    dialog->winId();
    dialog->windowHandle()->setTransientParent(this);
    connect(dialog, &QFileDialog::accepted, this, [this, dialog, stackWithoutOverlap, horizontal] {
        const auto paths = dialog->selectedFiles();
        if (paths.size() < 2 || paths.size() > 16) {
            InlineMessageModel::instance()->push(InlineMessageModel::Warning,
                i18nc("@info", "Choose 2–16 images. You can review and adjust their order before creating the copy."));
            return;
        }
        auto review = new ImageCombineWindow(paths, stackWithoutOverlap, horizontal, engine());
        if (review->status() != QQuickView::Ready) {
            delete review;
            InlineMessageModel::instance()->push(InlineMessageModel::Error,
                i18nc("@info", "The image review could not be opened. No source files or edits were changed."));
            return;
        }
        m_combineReview = review;
        const auto updateBusy = [this, review] {
            const bool busy = review->busy();
            if (m_combiningImages == busy) return;
            m_combiningImages = busy;
            Q_EMIT combiningImagesChanged();
        };
        connect(review, &ImageCombineWindow::busyChanged, this, updateBusy);
        connect(review, &QObject::destroyed, this, [this] {
            if (!m_combiningImages) return;
            m_combiningImages = false;
            Q_EMIT combiningImagesChanged();
        });
        const QPointer<ViewerWindow> owner(this);
        const QPointer<ImageCombineWindow> reviewGuard(review);
        updateBusy();
        if (!owner || !reviewGuard) { if (reviewGuard) delete review; return; }
        review->setScreen(screen());
        review->show();
        review->requestActivate();
    });
    dialog->open();
}

bool ViewerWindow::canOpenMedia() const
{
    return !m_openingMedia && SpectacleCore::instance()->canOpenMedia() && !m_clipJob->busy() && !choosingClipOutput() && !m_exportDialog && !m_combiningImages
        && !m_resizingImage && !m_frameInspector;
}

bool ViewerWindow::canDropMedia() const
{
    // Drag admission must not interrupt a native modal dialog or an active clip
    // editing session. Loading still uses the normal epoch and content checks.
    return isVisible() && canOpenMedia() && !m_clipJob->ready() && !QGuiApplication::modalWindow();
}
bool ViewerWindow::canAcceptMediaDrop(const QList<QUrl> &urls) const
{
    return canDropMedia() && NkShot::isSupportedMediaDrop(urls);
}
bool ViewerWindow::openDroppedMedia(const QList<QUrl> &urls)
{
    if (!canAcceptMediaDrop(urls)) return false;
    // Only the request is accepted here. Decode, source identity and replacement
    // confirmation are exactly the same as explicit Open / Recent files.
    openRecentMedia(urls.first());
    return true;
}

QQuickWindow *ViewerWindow::editClipboardImage()
{
    // Read only on this explicit action. Never monitor clipboard changes, follow
    // clipboard URLs, or replace the active screenshot/recording document.
    if(!canOpenMedia())return nullptr;
    const auto clipboard=QApplication::clipboard();
    const auto mime=clipboard->mimeData(QClipboard::Clipboard);
    if(!mime||!mime->hasImage()){
        InlineMessageModel::instance()->push(InlineMessageModel::InformationalType,
            i18nc("@info","Copy an image first, then choose Edit clipboard image. Text and file links are not imported."));
        return nullptr;
    }
    const auto image=clipboard->image(QClipboard::Clipboard);
    if(image.isNull()||image.width()>8192||image.height()>32000||qint64(image.width())*image.height()>40'000'000){
        InlineMessageModel::instance()->push(InlineMessageModel::Warning,
            i18nc("@info","The clipboard image could not be opened. Use an image up to 40 megapixels, 8192 pixels wide and 32000 pixels tall."));
        return nullptr;
    }
    return SpectacleCore::instance()->openImageInViewer(image, i18nc("@title:window", "Clipboard image"));
}

void ViewerWindow::finishOpeningMedia()
{
    m_openingMedia = false;
    if (auto widget = qobject_cast<QWidget *>(m_openDialog.data())) {
        widget->hide();
        widget->deleteLater();
    }
    m_openDialog = nullptr;
    Q_EMIT openingMediaChanged();
}

void ViewerWindow::openMedia()
{
    if (!canOpenMedia()) {
        InlineMessageModel::instance()->push(InlineMessageModel::InformationalType,
            i18nc("@info", "Finish the current task before opening another file."));
        return;
    }
    m_openingMedia = true;
    m_openEpoch = SpectacleCore::instance()->mediaOpenEpoch();
    auto dialog = new QFileDialog();
    m_openDialog = dialog;
    dialog->setObjectName(QStringLiteral("nkshotOpenMediaDialog"));
    dialog->winId();
    dialog->windowHandle()->setTransientParent(this);
    dialog->setWindowTitle(i18nc("@title:window", "Open image or recording"));
    dialog->setFileMode(QFileDialog::ExistingFile);
    dialog->setAcceptMode(QFileDialog::AcceptOpen);
    dialog->setSupportedSchemes({QStringLiteral("file")});
    dialog->setNameFilters({
        i18nc("@item:inlistbox", "Supported images and short recordings (*.png *.jpg *.jpeg *.webp *.mp4 *.webm)"),
        i18nc("@item:inlistbox", "Images up to 40 megapixels (*.png *.jpg *.jpeg *.webp)"),
        i18nc("@item:inlistbox", "H.264 MP4 / VP9 WebM up to 10 minutes / 256 MiB (*.mp4 *.webm)")});
    dialog->setWindowModality(Qt::ApplicationModal);
    connect(this, &QObject::destroyed, dialog, &QObject::deleteLater);
    connect(dialog, &QFileDialog::finished, this, [this, dialog](int result) {
        const auto url = dialog->selectedUrls().value(0);
        dialog->deleteLater();
        m_openDialog = nullptr;
        if (result != QDialog::Accepted) { finishOpeningMedia(); return; }
        if (!SpectacleCore::instance()->canOpenMedia()
            || m_openEpoch != SpectacleCore::instance()->mediaOpenEpoch()) { finishOpeningMedia(); return; }
        loadOpenedMedia(url);
    });
    Q_EMIT openingMediaChanged();
    dialog->open();
}

QObject *ViewerWindow::recentMediaObject() const { return NkShot::RecentMediaModel::instance(); }
void ViewerWindow::openRecentMedia(const QUrl &url)
{
    if(!canOpenMedia())return;
    m_openingMedia=true;
    m_openEpoch=SpectacleCore::instance()->mediaOpenEpoch();
    Q_EMIT openingMediaChanged();
    loadOpenedMedia(url);
}
void ViewerWindow::loadOpenedMedia(const QUrl &url)
{
    auto progress = new QProgressDialog(i18nc("@info", "Checking local file…"),
        i18nc("@action", "Cancel"), 0, 0);
    progress->setObjectName(QStringLiteral("nkshotOpenMediaProgress"));
    progress->winId();
    progress->windowHandle()->setTransientParent(this);
    progress->setWindowModality(Qt::ApplicationModal);
    progress->setMinimumDuration(0);
    m_openDialog = progress;
    connect(this, &QObject::destroyed, progress, &QObject::deleteLater);
    connect(progress, &QProgressDialog::canceled, this, [this] {
        m_mediaLoader->cancel();
        finishOpeningMedia();
    });
    progress->show();
    m_mediaLoader->load(url);
}

void ViewerWindow::offerOpenedMedia(const QUrl &source, const QImage &image, bool video)
{
    if (auto progress = qobject_cast<QProgressDialog *>(m_openDialog.data())) {
        progress->hide();
        progress->deleteLater();
        m_openDialog = nullptr;
    }
    auto core = SpectacleCore::instance();
    if (!m_openingMedia || !core->canOpenMedia() || m_openEpoch != core->mediaOpenEpoch()
        || m_clipJob->busy() || choosingClipOutput()) { finishOpeningMedia(); return; }
    auto commit = [this, source, image, video] {
        auto core = SpectacleCore::instance();
        if (!m_mediaLoader->validatedSourceUnchanged()) {
            InlineMessageModel::instance()->push(InlineMessageModel::Error,
                i18nc("@info", "The selected file changed. Choose it again; your current content is unchanged."));
            finishOpeningMedia();
            return;
        }
        if (core->canOpenMedia() && m_openEpoch == core->mediaOpenEpoch()
            && !m_clipJob->busy() && !choosingClipOutput()) {
            finishOpeningMedia();
            if(core->commitOpenedMedia(source, image, video)) {
                NkShot::RecentMediaModel::instance()->remember(source);
                fitWindowToImage();
            }
        } else finishOpeningMedia();
    };
    if (core->annotationDocument()->baseImage().isNull() && core->currentVideo().isEmpty()) {
        commit();
        return;
    }
    auto confirm = new QMessageBox(QMessageBox::Question,
        i18nc("@title:window", "Replace current content?"),
        core->videoMode()
            ? i18nc("@info", "Open a different file? The current recording remains on disk.")
            : i18nc("@info", "Opening this file replaces the current content and its edit history. Unsaved changes will be lost."),
        QMessageBox::Discard | QMessageBox::Cancel);
    confirm->setObjectName(QStringLiteral("nkshotReplaceMediaDialog"));
    confirm->winId();
    confirm->windowHandle()->setTransientParent(this);
    confirm->setDefaultButton(QMessageBox::Cancel);
    confirm->setWindowModality(Qt::ApplicationModal);
    m_openDialog = confirm;
    connect(this, &QObject::destroyed, confirm, &QObject::deleteLater);
    connect(confirm, &QMessageBox::finished, this, [this, confirm, commit](int result) {
        confirm->deleteLater();
        if (result == QMessageBox::Discard) commit();
        else finishOpeningMedia();
    });
    confirm->open();
}

ViewerWindow::~ViewerWindow()
{
    // QWindow can emit visibleChanged when destroying its native surface.
    disconnect(this, &QWindow::visibleChanged, this, &ViewerWindow::openingMediaChanged);
    cancelClipExport();
    delete m_combineDialog;
    delete m_exportDialog;
    delete m_videoAnnotationEditor;
    InlineMessageModel::instance()->clear();
    if (engine() && !m_ambientProviderId.isEmpty()) {
        engine()->removeImageProvider(m_ambientProviderId);
    }
    if (s_viewerWindowInstance == this) {
        s_viewerWindowInstance = nullptr;
    }
}

ViewerWindow::UniquePointer ViewerWindow::makeUnique(Mode mode, QQmlEngine *engine, QWindow *parent)
{
    return UniquePointer(new ViewerWindow(mode, engine, parent), [](ViewerWindow *window) {
        s_viewerWindowInstance = nullptr;
        deleter(window);
    });
}

ViewerWindow *ViewerWindow::instance()
{
    return s_viewerWindowInstance;
}

void ViewerWindow::setMode(ViewerWindow::Mode mode)
{
    if (mode == Dialog) {
        setBackgroundColorRole(QPalette::Window);
        QVariantMap initialProperties = {// Set the parent in initialProperties to avoid having
                                         // the parent and window be null in Component.onCompleted
                                         {u"parent"_s, QVariant::fromValue(contentItem())}};
        setSource(QUrl("%1/Gui/DialogPage.qml"_L1.arg(SPECTACLE_QML_PATH)), initialProperties);
        auto rootItem = rootObject();
        if (!rootItem) {
            return;
        }
        // The setup page scrolls its options instead of changing the window's
        // size whenever a group expands or platform capabilities change.
        setMaximumSize(QSize(16777215, 16777215));
        updateMinimumSize();
        connect(rootItem, SIGNAL(minimumWidthChanged()), this, SLOT(updateMinimumSize()));
        connect(rootItem, SIGNAL(minimumHeightChanged()), this, SLOT(updateMinimumSize()));
        resize(QSize(480, 440).expandedTo(minimumSize()).boundedTo(screen()->availableGeometry().size()));
    } else if (mode == Viewer) {
        setBackgroundColorRole(QPalette::Base);
        QVariantMap initialProperties = {// Set the parent in initialProperties to avoid having
                                         // the parent and window be null in Component.onCompleted
                                         {u"parent"_s, QVariant::fromValue(contentItem())}};
        setSource(QUrl("%1/Gui/ViewerPage.qml"_L1.arg(SPECTACLE_QML_PATH)), initialProperties);
        auto rootItem = rootObject();
        if (!rootItem) {
            return;
        }
        updateMinimumSize();
        connect(rootItem, SIGNAL(minimumWidthChanged()), this, SLOT(updateMinimumSize()));
        connect(rootItem, SIGNAL(minimumHeightChanged()), this, SLOT(updateMinimumSize()));
    }
}

void ViewerWindow::updateColor()
{
    setColor(qGuiApp->palette().color(m_backgroundColorRole));
}

void ViewerWindow::setBackgroundColorRole(QPalette::ColorRole role)
{
    m_backgroundColorRole = role;
    updateColor();
}

void ViewerWindow::updateMinimumSize()
{
    if (auto rootItem = rootObject()) {
        QSize size = {qRound(rootItem->property("minimumWidth").toReal()), qRound(rootItem->property("minimumHeight").toReal())};
        if (screen()) {
            size = size.boundedTo(screen()->availableGeometry().size());
        }
        // Resizing should be automatic, but sometimes a manual resizing is needed
        // to fix window sizing/graphical glitches after a minimum size change.
        if (size.width() > width()) {
            setWidth(size.width());
        }
        if (size.height() > height()) {
            setHeight(size.height());
        }
        setMinimumSize(size);
    }
}

bool ViewerWindow::fitWindowToImage()
{
    auto *core = SpectacleCore::instance();
    auto *rootItem = rootObject();
    if (m_mode != Viewer || !rootItem || !core || core->videoMode() || !core->annotationDocument()) {
        return false;
    }
    const auto *document = core->annotationDocument();
    const QSizeF canvas = document->canvasRect().size();
    QScreen *targetScreen = screen() ? screen() : QGuiApplication::primaryScreen();
    if (!targetScreen || document->baseImage().isNull() || canvas.isEmpty() || !qIsFinite(canvas.width()) || !qIsFinite(canvas.height())) {
        return false;
    }

    const QRect available = targetScreen->availableGeometry();
    const qreal horizontalInset = rootItem->property("imageHorizontalInset").toReal();
    const qreal verticalInset = rootItem->property("imageVerticalInset").toReal();
    // The floating toolbar overlays the image, so the canvas may reach the top
    // and bottom window edges. Clamp to the work area with a small margin.
    const qreal maxWindowWidth = qMax<qreal>(1, available.width() - 48);
    const qreal maxWindowHeight = qMax<qreal>(1, available.height() * 0.92);
    const qreal imageDpr = document->imageDpr();
    const qreal nativeScale = qIsFinite(imageDpr) ? qMax<qreal>(1, imageDpr) : 1;

    const qreal aspect = canvas.width() / canvas.height();
    const qreal scale = qMin(nativeScale,
        qMin((maxWindowWidth - horizontalInset) / canvas.width(), (maxWindowHeight - verticalInset) / canvas.height()));
    qreal wantedWidth = canvas.width() * scale + horizontalInset;
    qreal wantedHeight = canvas.height() * scale + verticalInset;

    // Extreme aspect ratios hit one limit and letterbox the other axis instead
    // of forcing the image to touch both edges. Keep the aspect while applying
    // the window minimum so the result is never a sliver.
    const QSize minimum = minimumSize().expandedTo(QSize(1, 1));
    if (scale >= nativeScale) {
        // The image is shown at native size or smaller; growing one axis to the
        // minimum must not stretch the window along the image aspect.
        wantedWidth = qMax(wantedWidth, qreal(minimum.width()));
        wantedHeight = qMax(wantedHeight, qreal(minimum.height()));
    } else {
        if (wantedWidth < minimum.width()) {
            wantedWidth = minimum.width();
            wantedHeight = (wantedWidth - horizontalInset) / aspect + verticalInset;
        }
        if (wantedHeight < minimum.height()) {
            wantedHeight = minimum.height();
            wantedWidth = (wantedHeight - verticalInset) * aspect + horizontalInset;
        }
    }
    if (wantedWidth > maxWindowWidth) {
        wantedWidth = maxWindowWidth;
        wantedHeight = (wantedWidth - horizontalInset) / aspect + verticalInset;
    }
    if (wantedHeight > maxWindowHeight) {
        wantedHeight = maxWindowHeight;
        wantedWidth = (wantedHeight - verticalInset) * aspect + horizontalInset;
    }

    QSize targetSize(qCeil(wantedWidth), qCeil(wantedHeight));
    targetSize = targetSize.expandedTo(minimum).boundedTo(available.size());

    // Opening another medium in the same window must not jump from a phone
    // screenshot to a full-screen window. Hold the size for near-identical
    // aspects and limit any change to about a third of the window.
    if (m_hasFitSize && width() > 0 && height() > 0) {
        const qreal widthDelta = qAbs(targetSize.width() - width()) / qreal(width());
        const qreal heightDelta = qAbs(targetSize.height() - height()) / qreal(height());
        if (widthDelta < 0.03 && heightDelta < 0.03) {
            return true;
        }
        targetSize.setWidth(qRound(qBound(qreal(width()) * 0.65, qreal(targetSize.width()), qreal(width()) * 1.35)));
        targetSize.setHeight(qRound(qBound(qreal(height()) * 0.65, qreal(targetSize.height()), qreal(height()) * 1.35)));
        targetSize = targetSize.expandedTo(minimum).boundedTo(available.size());
    }

    m_hasFitSize = true;
    resize(targetSize);
    setPosition(available.center() - QPoint(targetSize.width() / 2, targetSize.height() / 2));
    return true;
}

void ViewerWindow::startDrag()
{
    if (m_mode == Dialog) {
        return;
    }

    SpectacleCore::instance()->syncExportImage();
    auto exportManager = ExportManager::instance();
    const auto &image = exportManager->image();

    const QUrl tempFile = SpectacleCore::instance()->videoMode() ? SpectacleCore::instance()->currentVideo() : exportManager->tempSave();
    if (!tempFile.isValid()) {
        return;
    }

    auto mimeData = new QMimeData;
    mimeData->setUrls(QList<QUrl>{tempFile});
    // "application/x-kde-suggestedfilename" is handled by KIO/PasteJob.
    // It is only used when QMimeData::formats() is empty or when the user is
    // prompted to set a filename for the content after drag & drop or paste.
    // When QMimeData::formats() is empty, a dialog for picking the data format
    // is supposed to appear.
    // It's likely that users will never see the data format dialog with Spectacle.
    mimeData->setData(u"application/x-kde-suggestedfilename"_s, QFile::encodeName(tempFile.fileName()));
    KUrlMimeData::exportUrlsToPortal(mimeData);

    auto dragHandler = new QDrag(this);
    dragHandler->setMimeData(mimeData);

    if (SpectacleCore::instance()->videoMode()) {
        auto units = engine()->singletonInstance<Kirigami::Platform::Units *>("org.kde.kirigami.platform", "Units");
        auto iconSize = units->iconSizes()->large();
        dragHandler->setPixmap(QIcon::fromTheme(u"video-x-generic"_s).pixmap(iconSize, iconSize));
    } else {
        QSize size = image.size();
        QPixmap pixmap = QPixmap::fromImage(image);
        // TODO: use the composed pixmap with annotations instead
        if (size.width() > 256 || size.height() > 256) {
            dragHandler->setPixmap(pixmap.scaled(256, 256, Qt::KeepAspectRatio, Qt::SmoothTransformation));
        } else {
            dragHandler->setPixmap(pixmap);
        }
    }
    dragHandler->exec(Qt::CopyAction);
}

bool ViewerWindow::event(QEvent *event)
{
    if (event->type() == QEvent::Hide || event->type() == QEvent::Close
        || (event->type() == QEvent::WindowStateChange && windowStates().testFlag(Qt::WindowMinimized))) {
        ++m_codeScanEpoch;
        cancelClipExport();
    }
    if (event->type() == QEvent::ApplicationPaletteChange) {
        updateColor();
    }
    // Save window state when the window closes
    if (m_mode == Viewer && (event->type() == QEvent::Hide || event->type() == QEvent::Close)) {
        KConfigGroup configGroup(KSharedConfig::openConfig(), u"ViewerWindow"_s);
        KWindowConfig::saveWindowSize(this, configGroup);
    }
    return SpectacleWindow::event(event);
}

void ViewerWindow::resizeEvent(QResizeEvent *event)
{
    SpectacleWindow::resizeEvent(event);
    if (auto rootItem = rootObject()) {
        // sometimes rootObject size doesn't keep up with the window size
        rootItem->setSize(this->size());
    }
}

#include "moc_ViewerWindow.cpp"

QQuickWindow *ViewerWindow::openScrollPreview()
{
    if(SpectacleCore::instance()->videoMode()) return nullptr;
    if(m_scrollPreview) {
        auto existing=qobject_cast<ScrollCaptureWindow *>(m_scrollPreview.data());
        if(!existing || existing->phase()!=1) {m_scrollPreview->show();m_scrollPreview->requestActivate();}
        return m_scrollPreview;
    }
    auto view=new ScrollCaptureWindow(engine());
    if(view->status()!=QQuickView::Ready) {delete view;return nullptr;}
    m_scrollPreview=view;view->show();view->requestActivate();return view;
}

void ViewerWindow::scanImageCode()
{
    if (m_scanningCode || SpectacleCore::instance()->videoMode()) return;
    const auto snapshot = SpectacleCore::instance()->annotationDocument()->renderToImage();
    m_scanningCode = true;
    Q_EMIT scanningCodeChanged();
    const auto epoch = m_codeScanEpoch;
    auto watcher = new QFutureWatcher<NkShot::Imaging::CodeScanResult>(this);
    connect(watcher, &QFutureWatcherBase::finished, this, [this, watcher, snapshot, epoch] {
        const auto result = watcher->result();
        watcher->deleteLater();
        m_scanningCode = false;
        Q_EMIT scanningCodeChanged();
        // A capture or edit may have replaced the source while the worker decoded.
        // Never present a stale result over a selector or a different document.
        if (epoch != m_codeScanEpoch || !isVisible() || windowStates().testFlag(Qt::WindowMinimized)
            || SpectacleCore::instance()->captureTimeRemaining() > 0 || SpectacleCore::instance()->videoMode()
            || snapshot != SpectacleCore::instance()->annotationDocument()->renderToImage()) return;
        using Result = NkShot::Imaging::CodeScanResult;
        if (result.status != Result::Text) {
            const auto message = result.status == Result::Binary
                ? i18nc("@info", "A code contains binary data, not readable text. No content was copied or opened.")
                : result.status == Result::InvalidImage
                ? i18nc("@info", "Code reading requires a valid image of at most 20 megapixels. Crop or resize a copy and try again.")
                : i18nc("@info", "No readable code found. Try a clearer image with the complete code and its surrounding margin.");
            InlineMessageModel::instance()->push(InlineMessageModel::Warning, message);
            return;
        }
        auto preview = new OcrTextWindow(result.text, engine(), true);
        if (preview->status() != QQuickView::Ready) {
            delete preview;
            InlineMessageModel::instance()->push(InlineMessageModel::Error, i18nc("@info", "The code result could not be opened. Your image is unchanged."));
            return;
        }
        preview->setScreen(screen());
        preview->show();
        preview->requestActivate();
    });
    watcher->setFuture(QtConcurrent::run([snapshot] { return NkShot::Imaging::scanImageCode(snapshot); }));
}

QQuickWindow *ViewerWindow::openColorPicker()
{
    if (!isVisible()) return nullptr;
    if (m_colorPicker && !m_colorPicker->isVisible()) delete m_colorPicker;
    if (!m_colorPicker) {
        auto picker = new ColorPickerWindow(m_mode == Dialog || SpectacleCore::instance()->videoMode() ? QImage()
            : SpectacleCore::instance()->annotationDocument()->renderToImage(), engine());
        if (picker->status() != QQuickView::Ready) {
            delete picker;
            InlineMessageModel::instance()->push(InlineMessageModel::Warning,
                i18nc("@info", "The color picker could not be opened. Try again."));
            return nullptr;
        }
        m_colorPicker = picker;
        picker->setTransientParent(this);
        connect(this, &QObject::destroyed, picker, [picker] { delete picker; });
        connect(this, &QWindow::visibleChanged, picker, [picker](bool visible) { if (!visible) picker->close(); });
        picker->setScreen(screen());
    }
    m_colorPicker->show();
    m_colorPicker->setWindowStates(m_colorPicker->windowStates().setFlag(Qt::WindowMinimized, false));
    m_colorPicker->requestActivate();
    return m_colorPicker;
}

QObject *ViewerWindow::clipJobObject() const { return m_clipJob; }

QQuickWindow *ViewerWindow::editVideoAnnotations(QVideoSink *sink, const QUrl &source)
{
    const auto core=SpectacleCore::instance();
    if(m_frameInspector||!m_clipJob||!m_clipJob->ready()||m_clipJob->busy()||m_clipSaveDialog||!m_clipJob->annotationAvailable()
        ||!core->videoMode()||core->videoPlatform()->isRecording()||source.isEmpty()
        ||source!=core->currentVideo()||source!=m_clipJob->sourceUrl()||!sink)return nullptr;
    if(m_videoAnnotationEditor){m_videoAnnotationEditor->show();m_videoAnnotationEditor->requestActivate();return m_videoAnnotationEditor;}
    const auto frame=sink->videoFrame();
    if(!frame.isValid()||frame.size()!=m_clipJob->sourceSize())return nullptr;
    auto image=frame.toImage();
    if(image.isNull()||image.size()!=m_clipJob->sourceSize())return nullptr;
    image.setDevicePixelRatio(1);
    auto editor = new VideoAnnotationWindow(image, engine());
    if(editor->status()!=QQuickView::Ready){delete editor;return nullptr;}
    m_videoAnnotationEditor=editor;
    const auto session=m_annotationSession;
    connect(editor, &VideoAnnotationWindow::annotationsCommitted, this, [this, source, session](const QImage &overlay) {
        if (session != m_annotationSession || !m_clipJob || m_clipJob->sourceUrl() != source || SpectacleCore::instance()->currentVideo() != source
            || m_clipSaveDialog)
            return;
        m_clipJob->setAnnotationOverlay(overlay);
        requestActivate();
    });
    editor->setObjectName(QStringLiteral("nkshotVideoAnnotationEditor"));
    editor->setTransientParent(this);editor->setModality(Qt::WindowModal);
    editor->setScreen(screen());editor->setPosition(position()+QPoint(30,30));editor->show();
    return editor;
}
void ViewerWindow::clearVideoAnnotations()
{
    if(!m_clipJob||!m_clipJob->ready()||m_clipJob->busy()||m_clipSaveDialog)return;
    ++m_annotationSession;delete m_videoAnnotationEditor;m_videoAnnotationEditor=nullptr;
    m_clipJob->clearAnnotationOverlay();
}

void ViewerWindow::prepareClipExport(const QUrl &source)
{
    if (!m_clipJob || m_frameInspector || SpectacleCore::instance()->videoPlatform()->isRecording()) return;
    ++m_annotationSession;delete m_videoAnnotationEditor;m_videoAnnotationEditor=nullptr;
    m_clipJob->inspect(source);
}

void ViewerWindow::chooseClipOutput(qint64 startMs, qint64 endMs)
{
    if (m_frameInspector || !m_clipJob || m_clipJob->busy() || !m_clipJob->ready() || m_clipSaveDialog
        || SpectacleCore::instance()->videoPlatform()->isRecording()) return;
    const QUrl source = m_clipJob->sourceUrl();
    const QString format = m_clipJob->outputFormat();
    const QString resolution = m_clipJob->outputResolution();
    const double exportSpeed = m_clipJob->exportSpeed();
    const bool gif = format == QStringLiteral("gif");
    const bool includeAudio = m_clipJob->includeAudio();
    const QString cropAspect = m_clipJob->cropAspect();
    const QRect cropRect = m_clipJob->cropRect();
    const bool privacyEnabled = m_clipJob->privacyEnabled();
    const quint64 privacyRevision = m_clipJob->privacyRevision();
    const quint64 annotationRevision = m_clipJob->annotationRevision();
    const QFileInfo sourceFile(source.toLocalFile());
    auto dialog = new QFileDialog;
    m_clipSaveDialog = dialog;
    Q_EMIT choosingClipOutputChanged();
    dialog->setObjectName(QStringLiteral("nkshotClipSaveDialog"));
    dialog->setAttribute(Qt::WA_DeleteOnClose);
    dialog->setAcceptMode(QFileDialog::AcceptSave);
    dialog->setFileMode(QFileDialog::AnyFile);
    dialog->setDefaultSuffix(format);
    dialog->setOption(QFileDialog::DontConfirmOverwrite, true);
    dialog->setNameFilter(gif ? i18nc("@item:inlistbox", "Animated GIF (*.gif)") : i18nc("@item:inlistbox", "MP4 video (*.mp4)"));
    dialog->setWindowTitle(gif ? i18nc("@title:window", "Export clip as a new GIF") : i18nc("@title:window", "Export clip as a new MP4"));
    const QString stem = sourceFile.completeBaseName() + QStringLiteral("-clip");
    QString suggested = sourceFile.dir().filePath(stem + QLatin1Char('.') + format);
    for (int i = 2; QFileInfo::exists(suggested) && i < 1000; ++i)
        suggested = sourceFile.dir().filePath(stem + QStringLiteral("-%1.").arg(i) + format);
    dialog->selectFile(suggested);
    dialog->winId();
    dialog->windowHandle()->setTransientParent(this);
    connect(dialog, &QObject::destroyed, this, [this] {
        m_clipSaveDialog = nullptr;
        Q_EMIT choosingClipOutputChanged();
    });
    connect(dialog, &QFileDialog::accepted, this, [this, dialog, source, format, resolution, exportSpeed, includeAudio, cropAspect, cropRect, privacyEnabled, privacyRevision, annotationRevision, startMs, endMs] {
        if (!m_clipJob || m_clipJob->sourceUrl() != source || m_clipJob->outputFormat() != format || m_clipJob->outputResolution() != resolution || m_clipJob->exportSpeed() != exportSpeed || m_clipJob->includeAudio() != includeAudio || m_clipJob->cropAspect() != cropAspect || m_clipJob->cropRect() != cropRect || m_clipJob->privacyEnabled() != privacyEnabled || m_clipJob->privacyRevision() != privacyRevision || m_clipJob->annotationRevision() != annotationRevision || m_clipJob->busy()
            || SpectacleCore::instance()->videoPlatform()->isRecording()) return;
        const auto files = dialog->selectedFiles();
        if (files.size() != 1) return;
        // Clip export is new-file-only. Atomic no-clobber publication also rejects
        // destinations that appear after this dialog closes.
        m_clipJob->exportClip(QUrl::fromLocalFile(files.first()), startMs, endMs);
    });
    dialog->open();
}

void ViewerWindow::cancelClipExport()
{
    ++m_annotationSession;delete m_videoAnnotationEditor;m_videoAnnotationEditor=nullptr;
    if (m_clipSaveDialog) {
        auto dialog = qobject_cast<QFileDialog *>(m_clipSaveDialog.data());
        if (dialog) dialog->reject();
    }
    if (m_clipJob) m_clipJob->cancel();
    Q_EMIT clipUiCancelled();
}

QObject *ViewerWindow::recentThumbnailsObject() const { return m_recentThumbnails; }
void ViewerWindow::clearRecentThumbnails() { m_recentThumbnails->clear(); }
void ViewerWindow::beginRecentThumbnails()
{
    if (!isVisible()) return;
    QList<QUrl> urls;
    const auto model = NkShot::RecentMediaModel::instance();
    for (int row = 0; row < model->count(); ++row) {
        const auto index = model->index(row);
        if (model->data(index, NkShot::RecentMediaModel::AvailableRole).toBool())
            urls.append(model->data(index, NkShot::RecentMediaModel::UrlRole).toUrl());
    }
    m_recentThumbnails->begin(urls);
}

QUrl ViewerWindow::ambientImageSource() const
{
    if (!m_hasAmbientColors || m_ambientProviderId.isEmpty()) {
        return {};
    }
    return QUrl(QStringLiteral("image://%1/%2").arg(m_ambientProviderId).arg(m_ambientRevision));
}

void ViewerWindow::updateAmbientColors()
{
    const auto core = SpectacleCore::instance();
    const QImage img = core && core->annotationDocument() ? core->annotationDocument()->baseImage() : QImage();
    if (!core || core->videoMode() || img.isNull()) {
        if (m_hasAmbientColors) {
            if (m_ambientProvider) {
                m_ambientProvider->setImage({});
            }
            m_hasAmbientColors = false;
            m_ambientCacheKey = 0;
            ++m_ambientRevision;
            Q_EMIT ambientColorsChanged();
        }
        return;
    }
    if (m_hasAmbientColors && m_ambientCacheKey == img.cacheKey()) {
        return;
    }

    constexpr int kDim = 48;
    constexpr int kRadius = 6;
    QImage buf = img.scaled(QSize(kDim, kDim), Qt::IgnoreAspectRatio, Qt::SmoothTransformation).convertToFormat(QImage::Format_ARGB32);

    // Subtle vibrancy lift so desaturated screenshots still produce a rich gradient.
    for (int y = 0; y < kDim; ++y) {
        auto *row = reinterpret_cast<QRgb *>(buf.scanLine(y));
        for (int x = 0; x < kDim; ++x) {
            QColor c = QColor::fromRgba(row[x]).toHsv();
            const float hue = c.hsvHueF();
            const float sat = hue < 0.0f ? 0.0f : std::min(c.hsvSaturationF() * 1.22f, 0.85f);
            const float val = std::clamp(c.valueF(), 0.18f, 0.94f);
            row[x] = QColor::fromHsvF(hue < 0.0f ? 0.0f : hue, sat, val).rgba();
        }
    }

    // 3 separable box-blur passes yield a smooth Gaussian-like multi-color ambient field.
    QImage tmp(kDim, kDim, QImage::Format_ARGB32);
    constexpr int kWindow = kRadius * 2 + 1;
    for (int pass = 0; pass < 3; ++pass) {
        for (int y = 0; y < kDim; ++y) {
            const auto *src = reinterpret_cast<const QRgb *>(buf.constScanLine(y));
            auto *dst = reinterpret_cast<QRgb *>(tmp.scanLine(y));
            for (int x = 0; x < kDim; ++x) {
                int r = 0, g = 0, b = 0;
                for (int dx = -kRadius; dx <= kRadius; ++dx) {
                    const QRgb px = src[std::clamp(x + dx, 0, kDim - 1)];
                    r += qRed(px);
                    g += qGreen(px);
                    b += qBlue(px);
                }
                dst[x] = qRgb(r / kWindow, g / kWindow, b / kWindow);
            }
        }
        for (int x = 0; x < kDim; ++x) {
            for (int y = 0; y < kDim; ++y) {
                int r = 0, g = 0, b = 0;
                for (int dy = -kRadius; dy <= kRadius; ++dy) {
                    const QRgb px = reinterpret_cast<const QRgb *>(tmp.constScanLine(std::clamp(y + dy, 0, kDim - 1)))[x];
                    r += qRed(px);
                    g += qGreen(px);
                    b += qBlue(px);
                }
                reinterpret_cast<QRgb *>(buf.scanLine(y))[x] = qRgb(r / kWindow, g / kWindow, b / kWindow);
            }
        }
    }

    if (m_ambientProvider) {
        m_ambientProvider->setImage(buf);
    }
    m_hasAmbientColors = true;
    m_ambientCacheKey = img.cacheKey();
    ++m_ambientRevision;
    Q_EMIT ambientColorsChanged();
}
