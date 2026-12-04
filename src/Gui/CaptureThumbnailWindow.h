// SPDX-FileCopyrightText: 2026 NkShot Contributors
// SPDX-License-Identifier: GPL-3.0-only

#pragma once

#include <QEventLoopLocker>
#include <QImage>
#include <QPointer>
#include <QQuickView>
#include <QTimer>
#include <QUrl>
#include <QVariantAnimation>

class QScreen;

class QQmlEngine;

class CaptureThumbnailWindow : public QQuickView
{
    Q_OBJECT
    Q_PROPERTY(QUrl imageSource READ imageSource CONSTANT)
    Q_PROPERTY(QSize imageSize READ imageSize CONSTANT)
    Q_PROPERTY(QString statusText READ statusText CONSTANT)
    Q_PROPERTY(bool copied READ copied NOTIFY copiedChanged)
    Q_PROPERTY(bool dismissing READ dismissing NOTIFY dismissingChanged)

public:
    CaptureThumbnailWindow(const QImage &image, QQmlEngine *engine, QScreen *screen, int timeoutMs, const QString &statusText = {});
    ~CaptureThumbnailWindow() override;

    const QImage &image() const
    {
        return m_image;
    }
    void setStackOffset(int offset, bool animate);
    void retire();
    QUrl imageSource() const;
    QSize imageSize() const
    {
        return m_image.size();
    }
    QString statusText() const
    {
        return m_statusText;
    }
    bool copied() const
    {
        return m_copied;
    }
    bool dismissing() const
    {
        return m_dismissing;
    }

    Q_INVOKABLE void openViewer();
    Q_INVOKABLE void pinImage();
    Q_INVOKABLE void copyImage();
    Q_INVOKABLE void startDrag();
    Q_INVOKABLE void dismiss();
    Q_INVOKABLE void finishDismiss();
    Q_INVOKABLE void setHovered(bool hovered);

Q_SIGNALS:
    void openViewerRequested();
    void retired();
    void copiedChanged();
    void dismissingChanged();

private:
    void applyStackOffset(int offset);

    QImage m_image;
    QString m_statusText;
    QString m_providerId;
    QPointer<QQmlEngine> m_sharedEngine;
    QEventLoopLocker m_locker;
    QVariantAnimation m_stackAnimation;
    QTimer m_dismissTimer;
    QTimer m_copyResetTimer;
    int m_stackOffset = 0;
    int m_remainingMs = 0;
    bool m_copied = false;
    bool m_dismissing = false;
    bool m_dragging = false;
    bool m_hovered = false;
    bool m_retired = false;
};
