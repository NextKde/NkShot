// SPDX-FileCopyrightText: 2026 NkShot Contributors
// SPDX-License-Identifier: GPL-3.0-only

#include "CaptureThumbnailWindow.h"
#include "PinnedImageWindow.h"

#include <KUrlMimeData>
#include <LayerShellQt/Window>
#include <QApplication>
#include <QClipboard>
#include <QDateTime>
#include <QDir>
#include <QDrag>
#include <QFile>
#include <QFileInfo>
#include <QMimeData>
#include <QPixmap>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickImageProvider>
#include <QScreen>
#include <QSignalBlocker>
#include <QStandardPaths>

namespace
{
class ThumbnailProvider final : public QQuickImageProvider
{
public:
    explicit ThumbnailProvider(const QImage &image)
        : QQuickImageProvider(Image)
        , m_image(image)
    {
    }

    QImage requestImage(const QString &, QSize *size, const QSize &) override
    {
        if (size) {
            *size = m_image.size();
        }
        return m_image;
    }

private:
    const QImage m_image;
};

quint64 s_nextThumbId = 0;
}

CaptureThumbnailWindow::CaptureThumbnailWindow(const QImage &image, QQmlEngine *engine, QScreen *targetScreen, int timeoutMs, const QString &statusText)
    : QQuickView(engine, nullptr)
    , m_image(image)
    , m_statusText(statusText)
    , m_providerId(QStringLiteral("nkshotthumb%1").arg(++s_nextThumbId))
    , m_sharedEngine(engine)
    , m_remainingMs(timeoutMs)
{
    QQmlEngine::setObjectOwnership(this, QQmlEngine::CppOwnership);
    setObjectName(QStringLiteral("nkshotCaptureThumbnail"));
    setColor(Qt::transparent);
    setFlags(Qt::FramelessWindowHint | Qt::WindowStaysOnTopHint | Qt::Tool | Qt::WindowDoesNotAcceptFocus);
    setResizeMode(SizeRootObjectToView);

    constexpr int cardWidth = 240;
    const int screenHeight = targetScreen ? targetScreen->geometry().height() : 720;
    // Reserve room for three window frames and the bottom margin.
    const int maxCardHeight = qBound(56, (screenHeight - 20) / 3 - 23, 200);
    const int imageHeight = qRound(cardWidth * qreal(image.height()) / qMax(1, image.width()));
    resize(cardWidth + 20, qBound(56, imageHeight, maxCardHeight) + 20);
    if (targetScreen) {
        setScreen(targetScreen);
    }
    if (auto *layerWindow = LayerShellQt::Window::get(this)) {
        using namespace LayerShellQt;
        layerWindow->setLayer(Window::LayerOverlay);
        layerWindow->setAnchors(Window::Anchors::fromInt(Window::AnchorBottom | Window::AnchorRight));
        layerWindow->setExclusiveZone(-1);
        layerWindow->setKeyboardInteractivity(Window::KeyboardInteractivityNone);
        if (targetScreen) {
            layerWindow->setScreen(targetScreen);
        }
    }
    applyStackOffset(0);
    m_stackAnimation.setDuration(220);
    m_stackAnimation.setEasingCurve(QEasingCurve::OutCubic);
    connect(&m_stackAnimation, &QVariantAnimation::valueChanged, this, [this](const QVariant &value) {
        applyStackOffset(value.toInt());
    });

    if (engine) {
        engine->addImageProvider(m_providerId, new ThumbnailProvider(m_image));
        auto *context = new QQmlContext(engine->rootContext(), this);
        context->setContextProperty(QStringLiteral("thumbnailWindow"), this);
        const QUrl source(QStringLiteral("qrc:/qt/qml/org/kde/spectacle/private/Gui/CaptureThumbnail.qml"));
        auto *component = new QQmlComponent(engine, source, this);
        setContent(source, component, component->create(context));
    }

    m_dismissTimer.setSingleShot(true);
    m_dismissTimer.setTimerType(Qt::PreciseTimer);
    connect(&m_dismissTimer, &QTimer::timeout, this, &CaptureThumbnailWindow::dismiss);
    m_dismissTimer.start(timeoutMs);

    m_copyResetTimer.setSingleShot(true);
    m_copyResetTimer.setInterval(1500);
    connect(&m_copyResetTimer, &QTimer::timeout, this, [this] {
        if (m_copied) {
            m_copied = false;
            Q_EMIT copiedChanged();
        }
    });

    connect(QCoreApplication::instance(), &QCoreApplication::aboutToQuit, this, [this] {
        delete this;
    });
}

CaptureThumbnailWindow::~CaptureThumbnailWindow()
{
    m_dismissTimer.stop();
    m_copyResetTimer.stop();
    if (m_sharedEngine) {
        m_sharedEngine->removeImageProvider(m_providerId);
    }
}

QUrl CaptureThumbnailWindow::imageSource() const
{
    return QUrl(QStringLiteral("image://%1/thumb").arg(m_providerId));
}

void CaptureThumbnailWindow::applyStackOffset(int offset)
{
    m_stackOffset = offset;
    constexpr int margin = 20;
    if (auto *layer = LayerShellQt::Window::get(this)) {
        layer->setMargins(QMargins(0, 0, margin, margin + offset));
    } else if (const auto *target = screen()) {
        const auto area = target->availableGeometry();
        setPosition(area.x() + area.width() - width() - margin, area.y() + area.height() - height() - margin - offset);
    }
}

void CaptureThumbnailWindow::setStackOffset(int offset, bool animate)
{
    if (animate && m_stackAnimation.state() == QAbstractAnimation::Running && m_stackAnimation.endValue().toInt() == offset) {
        return;
    }
    m_stackAnimation.stop();
    if (!animate || m_stackOffset == offset) {
        applyStackOffset(offset);
        return;
    }
    {
        // Changing endpoints can emit valueChanged at the previous run's time.
        const QSignalBlocker blocker(&m_stackAnimation);
        m_stackAnimation.setStartValue(m_stackOffset);
        m_stackAnimation.setEndValue(offset);
    }
    m_stackAnimation.start();
}

void CaptureThumbnailWindow::openViewer()
{
    if (m_retired || m_dismissing || m_dragging) {
        return;
    }
    Q_EMIT openViewerRequested();
    retire();
}

void CaptureThumbnailWindow::pinImage()
{
    if (m_retired || m_dismissing || m_dragging || m_image.isNull() || !m_sharedEngine) {
        return;
    }
    auto *pin = new PinnedImageWindow(m_image, m_sharedEngine);
    if (!pin->rootObject()) {
        delete pin;
        return;
    }
    pin->prepareComparisonPin(screen());
    pin->show();
    retire();
}

void CaptureThumbnailWindow::copyImage()
{
    if (!m_image.isNull()) {
        QApplication::clipboard()->setImage(m_image);
    }
    if (!m_copied) {
        m_copied = true;
        Q_EMIT copiedChanged();
    }
    m_copyResetTimer.start();
}

void CaptureThumbnailWindow::startDrag()
{
    if (m_image.isNull() || m_retired || m_dismissing || m_dragging) {
        return;
    }
    m_dragging = true;
    if (m_dismissTimer.isActive()) {
        m_remainingMs = qMax(1, m_dismissTimer.remainingTime());
    }
    m_dismissTimer.stop();

    QString dragDir = QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
    if (dragDir.isEmpty()) {
        dragDir = QDir::tempPath() + QStringLiteral("/nkshot-drag");
    } else {
        dragDir += QStringLiteral("/drag");
    }
    QDir dir(dragDir);
    if (!dir.exists()) {
        dir.mkpath(QStringLiteral("."));
    }

    const QDateTime cutoff = QDateTime::currentDateTimeUtc().addSecs(-3600);
    for (const QFileInfo &info : dir.entryInfoList({QStringLiteral("*.png")}, QDir::Files)) {
        if (info.lastModified().toUTC() < cutoff) {
            QFile::remove(info.absoluteFilePath());
        }
    }

    const QString fileName = QStringLiteral("NkShot_%1.png").arg(QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd_HHmmss_zzz")));
    const QString filePath = dir.filePath(fileName);
    if (!m_image.save(filePath, "PNG")) {
        m_dragging = false;
        if (!m_hovered) {
            m_dismissTimer.start(m_remainingMs);
        }
        return;
    }
    QFile::setPermissions(filePath, QFile::ReadOwner | QFile::WriteOwner | QFile::ReadGroup | QFile::ReadOther);

    auto *mimeData = new QMimeData;
    const QUrl fileUrl = QUrl::fromLocalFile(filePath);
    mimeData->setUrls({fileUrl});
    mimeData->setData(QStringLiteral("application/x-kde-suggestedfilename"), QFile::encodeName(fileName));
    KUrlMimeData::exportUrlsToPortal(mimeData);

    auto *drag = new QDrag(this);
    drag->setMimeData(mimeData);
    const QPixmap pixmap = QPixmap::fromImage(m_image);
    drag->setPixmap(m_image.width() > 240 || m_image.height() > 160 ? pixmap.scaled(240, 160, Qt::KeepAspectRatio, Qt::SmoothTransformation) : pixmap);

    const QPointer<CaptureThumbnailWindow> self(this);
    const Qt::DropAction result = drag->exec(Qt::CopyAction);
    if (!self) {
        return;
    }
    m_dragging = false;
    if (m_retired) {
        deleteLater();
    } else if (result != Qt::IgnoreAction) {
        dismiss();
    } else if (!m_hovered) {
        m_dismissTimer.start(m_remainingMs);
    }
}

void CaptureThumbnailWindow::dismiss()
{
    if (m_dismissing || m_dragging) {
        return;
    }
    m_dismissTimer.stop();
    m_dismissing = true;
    Q_EMIT dismissingChanged();
}

void CaptureThumbnailWindow::finishDismiss()
{
    retire();
}

void CaptureThumbnailWindow::retire()
{
    if (m_retired) {
        return;
    }
    m_retired = true;
    m_dismissTimer.stop();
    m_stackAnimation.stop();
    close();
    Q_EMIT retired();
    if (!m_dragging) {
        deleteLater();
    }
}

void CaptureThumbnailWindow::setHovered(bool hovered)
{
    m_hovered = hovered;
    if (m_retired || m_dismissing || m_dragging) {
        return;
    }
    if (hovered && m_dismissTimer.isActive()) {
        m_remainingMs = qMax(1, m_dismissTimer.remainingTime());
        m_dismissTimer.stop();
    } else if (!hovered) {
        m_dismissTimer.start(m_remainingMs);
    }
}
