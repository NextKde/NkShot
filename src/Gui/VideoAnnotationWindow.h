// SPDX-License-Identifier: GPL-3.0-only
#pragma once

#include <KQuickImageEditor/AnnotationDocument>
#include <QImage>
#include <QPointer>
#include <QQuickView>

class QWidget;

// Window-modal fixed-mark overlay editor for exported video frames.
class VideoAnnotationWindow : public QQuickView
{
    Q_OBJECT
    Q_PROPERTY(AnnotationDocument *document READ document CONSTANT)
public:
    VideoAnnotationWindow(const QImage &frameImage, QQmlEngine *engine);
    ~VideoAnnotationWindow() override;

    AnnotationDocument *document()
    {
        return m_document;
    }
    Q_INVOKABLE bool commitAnnotations();
    Q_INVOKABLE void showColorDialog(int option);
    Q_INVOKABLE void showFontDialog();
    Q_INVOKABLE qreal dprRound(qreal value) const
    {
        return qRound(value * devicePixelRatio()) / devicePixelRatio();
    }

Q_SIGNALS:
    void annotationsCommitted(const QImage &overlay);
    void statusMessage(const QString &message);

protected:
    bool event(QEvent *event) override;

private:
    void prepareDialog(QWidget *dialog);

    AnnotationDocument *m_document;
    QImage m_referenceImage;
    QImage m_referenceCanvas;
    QPointer<QWidget> m_optionsDialog;
};
