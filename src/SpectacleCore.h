/* This file is part of Spectacle, the KDE screenshot utility
 * SPDX-FileCopyrightText: 2019 Boudhayan Gupta <bgupta@kde.org>
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

#pragma once

#include <QEventLoopLocker>
#include <QObject>
#include <QPointer>
#include <QQmlEngine>
#include <QQuickItem>
#include <QVariantAnimation>

#include "CaptureModeModel.h"
#include "CommandLineOptions.h"
#include "ExportManager.h"
#include "Gui/CaptureWindow.h"
#include "Gui/ViewerWindow.h"
#include "OcrManager.h"
#include "Platforms/PlatformLoader.h"
#include "RecordingModeModel.h"
#include "RecordingAutoStop.h"
#include "VideoFormatModel.h"
#include "settings.h"

#include <KQuickImageEditor/AnnotationDocument>

#include <array>
#include <memory>

class RecordingCountdownWindow;
class CaptureThumbnailWindow;
class QAction;
class QMediaPlayer;
namespace NkShot { class StatusNotifierAvailability; }
class SpectacleCore : public QObject
{
#ifdef NKSHOT_ENABLE_UI_CAPTURE
    friend class RecordingPreparationUiChecks;
    friend class RecordingControlsUiChecks;
    friend class RecordingAutoStopUiChecks;
    friend class LocalMediaOpenUiChecks;
#endif

    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(ImagePlatform *imagePlatform READ imagePlatform CONSTANT FINAL)
    Q_PROPERTY(VideoPlatform *videoPlatform READ videoPlatform CONSTANT FINAL)
    Q_PROPERTY(QUrl screenCaptureUrl READ screenCaptureUrl NOTIFY screenCaptureUrlChanged FINAL)
    Q_PROPERTY(int captureTimeRemaining READ captureTimeRemaining NOTIFY captureTimeRemainingChanged FINAL)
    Q_PROPERTY(qreal captureProgress READ captureProgress NOTIFY captureProgressChanged FINAL)
    Q_PROPERTY(QString recordedTime READ recordedTime NOTIFY recordedTimeChanged)
    Q_PROPERTY(bool recordingAutoStopEnabled READ recordingAutoStopEnabled NOTIFY recordingAutoStopChanged)
    Q_PROPERTY(bool recordingAutoStopActive READ recordingAutoStopActive NOTIFY recordingAutoStopChanged)
    Q_PROPERTY(qint64 recordingAutoStopRemaining READ recordingAutoStopRemaining NOTIFY recordingAutoStopChanged)
    Q_PROPERTY(bool videoMode READ videoMode WRITE setVideoMode NOTIFY videoModeChanged)
    Q_PROPERTY(QUrl currentVideo READ currentVideo NOTIFY currentVideoChanged)
    Q_PROPERTY(AnnotationDocument *annotationDocument READ annotationDocument CONSTANT FINAL)
    Q_PROPERTY(bool ocrAvailable READ ocrAvailable NOTIFY ocrAvailableChanged FINAL)
    Q_PROPERTY(OcrManager::OcrStatus ocrStatus READ ocrStatus NOTIFY ocrStatusChanged FINAL)

public:
    enum class StartMode {
        Gui = 0,
        DBus = 1,
        Background = 2,
    };

    ~SpectacleCore() noexcept override;

    static SpectacleCore *instance();

    ImagePlatform *imagePlatform() const;
    VideoPlatform *videoPlatform() const;

    AnnotationDocument *annotationDocument() const;

    QUrl screenCaptureUrl() const;
    void setScreenCaptureUrl(const QUrl &url);
    // Used when setting the URL from CLI
    void setScreenCaptureUrl(const QString &filePath);

    QUrl outputUrl() const;
    bool canOpenMedia() const;
    quint64 mediaOpenEpoch() const { return m_captureEpoch; }
    bool hasOpenedMedia() const { return !m_openedMediaSource.isEmpty(); }
    QUrl openedMediaCopyUrl() const;
    bool commitOpenedMedia(const QUrl &source, const QImage &image, bool video);
    ViewerWindow *openImageInViewer(const QImage &image, const QString &title = {});

    int captureTimeRemaining() const;
    qreal captureProgress() const;

    QString recordedTime() const;
    bool recordingAutoStopEnabled() const { return m_recordingAutoStop.enabled(); }
    bool recordingAutoStopActive() const { return m_recordingAutoStop.active(); }
    qint64 recordingAutoStopRemaining() const { return m_recordingAutoStop.remaining(); }

    bool videoMode() const;
    void setVideoMode(bool enabled);

    QUrl currentVideo() const;

    bool ocrAvailable() const;
    OcrManager::OcrStatus ocrStatus() const;
    Q_INVOKABLE QVariantMap ocrAvailableLanguages() const;
    Q_INVOKABLE bool startOcrExtraction(const QString &languageCode = QString());

    void initGuiNoScreenshot();

    void syncExportImage();

    Q_INVOKABLE void startRecording(VideoPlatform::RecordingMode mode, bool withPointer = Settings::videoIncludePointer(), int startDelaySeconds = 0, int autoStopSeconds = 0);
    Q_INVOKABLE void finishRecording();
    Q_INVOKABLE void toggleRecordingPause();
    Q_INVOKABLE void cancelPendingRecording();

    Q_INVOKABLE QString timeFromMilliseconds(qint64 milliseconds) const;

    ExportManager::Actions autoExportActions() const;

    void activateAction(const QString &actionName, const QVariant &parameter);

    static SpectacleCore *create(QQmlEngine *engine, QJSEngine *)
    {
        auto inst = instance();
        Q_ASSERT(inst);
        Q_ASSERT(inst->thread() == engine->thread());

        if (s_qmlEngine) {
            Q_ASSERT(engine == s_qmlEngine);
        } else {
            s_qmlEngine = engine;
        }

        QJSEngine::setObjectOwnership(inst, QJSEngine::CppOwnership);
        return inst;
    }

public Q_SLOTS:
    void activate(const QStringList &arguments, const QString &workingDirectory);
    void takeNewScreenshot(int captureMode = Settings::captureMode(),
                           int timeout = Settings::captureOnClick() ? -1 : Settings::captureDelay() * 1000,
                           bool includePointer = Settings::includePointer(),
                           bool includeDecorations = Settings::includeDecorations(),
                           bool includeShadow = Settings::includeShadow());
    void cancelScreenshot();
    void pinCaptureSelection(QScreen *preferredScreen = nullptr);
    Q_INVOKABLE QColor sampleCaptureColor(const QPointF &logicalPos) const;
    Q_INVOKABLE void pickColorAt(const QPointF &logicalPos);
    void showErrorMessage(const QString &message);
    QQmlEngine *getQmlEngine();

Q_SIGNALS:
    void screenCaptureUrlChanged();
    void captureTimeRemainingChanged();
    void captureProgressChanged();

    void allDone();
    void dbusScreenshotFailed(const QString &message);
    void dbusRecordingFailed(const QString &message);
    void videoModeChanged(bool videoMode);
    void currentVideoChanged(const QUrl &currentVideo);
    void recordedTimeChanged();
    void recordingAutoStopChanged();
    void ocrStatusChanged();
    void ocrAvailableChanged();

private:
    void updateRecordingAutoStop();
    explicit SpectacleCore(QObject *parent = nullptr);

    enum class ScreenCapture {
        Screenshot,
        Recording,
    };

    void takeNewScreenshot(ImagePlatform::GrabMode grabMode, int timeout, bool includePointer, bool includeDecorations, bool includeShadow);
    void setExportImage(const QImage &image);
    void showCaptureThumbnail(const QImage &image, const QString &statusText = {});
    void layoutCaptureThumbnails();
    void setCaptureThumbnailsVisible(bool visible);
    void prepareShutterSound();
    void playShutterSound();
    void showViewerIfGuiMode(bool minimized = false);
    void doNotify(ScreenCapture type, const ExportManager::Actions &actions, const QUrl &saveUrl);
    ImagePlatform::GrabMode toGrabMode(CaptureModeModel::CaptureMode captureMode, bool transientOnly) const;
    CaptureModeModel::CaptureMode toCaptureMode(ImagePlatform::GrabMode grabMode) const;
    bool isGuiNull() const;
    void snapshotRecordingPreparation();
    bool restoreRecordingPreparation();
    void updateRecordingPreparationUi();
    void ensureRecordingTray();
    void updateRecordingPreparationTray();
    void updateRecordingPauseTray();
    void updateRecordingStateUi(VideoPlatform::RecordingState state);
    void activateRecordingTray();
    void initCaptureWindows(CaptureWindow::Mode mode);
    void initViewerWindow(ViewerWindow::Mode mode);
    void applyViewerMedia(const QUrl &source, const QImage &image, bool video, const QString &title);
    void deleteWindows();
    void unityLauncherUpdate(const QVariantMap &properties) const;
    void setCurrentVideo(const QUrl &currentVideo);
    QUrl videoOutputUrl() const;
    bool performOcrExtraction(const QString &languageCode);

    static SpectacleCore *s_self;
    std::unique_ptr<AnnotationDocument> m_annotationDocument = nullptr;
    StartMode m_startMode = StartMode::Gui;
    bool m_returnToViewer = false;
    bool m_ocrExportInProgress = false;
    bool m_quitAfterOcr = false;
    QUrl m_screenCaptureUrl;
    std::unique_ptr<ImagePlatform> m_imagePlatform;
    std::unique_ptr<VideoPlatform> m_videoPlatform;
    std::unique_ptr<QQmlEngine> m_engine;
    std::unique_ptr<RecordingCountdownWindow> m_recordingCountdown;
    QList<CaptureThumbnailWindow *> m_captureThumbnails;
    std::unique_ptr<QMediaPlayer> m_shutterSound;
    std::unique_ptr<NkShot::StatusNotifierAvailability> m_statusNotifierAvailability;
    QPointer<QAction> m_recordingTrayAction;
    QPointer<QAction> m_recordingPauseAction;
    bool m_recordingControlRequired = false;
    QRect m_recordingRestoreGeometry;
    QWindow::Visibility m_recordingRestoreVisibility = QWindow::Windowed;
    bool m_recordingRestoreActive = false;
    bool m_recordingRestoreVideoMode = false;
    bool m_recordingRestoreGui = false;
    ViewerWindow::Mode m_recordingRestoreMode = ViewerWindow::Dialog;
    quint64 m_pendingRegionToken = 0;
    quint64 m_captureEpoch = 0;
    NkShot::RecordingAutoStop m_recordingAutoStop;
    quint64 m_recordingAutoStopEpoch = 0;
    std::unique_ptr<QTimer> m_annotationSyncTimer;
    std::unique_ptr<QVariantAnimation> m_delayAnimation;
    std::unique_ptr<QEventLoopLocker> m_eventLoopLocker;
    std::unique_ptr<QEventLoopLocker> m_recordingEventLoopLocker;

    // Use ViewerWindow::instance() to get the viewer window.
    ViewerWindow::UniquePointer m_viewerWindow = {nullptr, nullptr};

    // Use CaptureWindow::instances() to get the capture windows.
    // Don't assume that this will never have entries that are null.
    // For some reason, removeIf/erase_if/find_if then erase doesn't work with QList/QList,
    // so we have to use std::vector. Something about use of a deleted unique_ptr function.
    std::vector<CaptureWindow::UniquePointer> m_captureWindows;

    std::array<bool, CommandLineOptions::TotalOptions> m_cliOptions = {};

    QUrl m_editExistingUrl;
    QUrl m_openedMediaSource;
    int m_pendingImageGrabs = 0;
    quint64 m_imageGrabSerial = 0;
    QUrl m_outputUrl;

    ImagePlatform::GrabMode m_lastGrabMode = ImagePlatform::GrabMode::NoGrabModes;
    bool m_lastIncludePointer = false; // cli default value
    bool m_lastIncludeDecorations = true; // cli default value
    bool m_lastIncludeShadow = true; // cli default value
    VideoPlatform::RecordingMode m_lastRecordingMode = VideoPlatform::NoRecordingModes;
    bool m_videoMode = false;
    QUrl m_currentVideo;

    static inline QQmlEngine *s_qmlEngine = nullptr;
};
