// SPDX-License-Identifier: GPL-3.0-only
#include "VideoAnnotationWindow.h"
#include <KLocalizedString>
#include <KQuickImageEditor/AnnotationTool>
#include <QCloseEvent>
#include <QColorDialog>
#include <QCoreApplication>
#include <QFontDialog>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QScreen>
#include <QWidget>

VideoAnnotationWindow::VideoAnnotationWindow(const QImage &frameImage, QQmlEngine *engine)
    : QQuickView(engine, nullptr)
    , m_document(new AnnotationDocument(this))
{
    // C++ owns window lifetime; QML must never GC-collect a QQuickWindow returned from Q_INVOKABLE.
    QQmlEngine::setObjectOwnership(this, QQmlEngine::CppOwnership);
    setObjectName(QStringLiteral("nkshotVideoAnnotationWindow"));
    setTitle(i18nc("@title:window", "Video annotations — NkShot"));
    setMinimumSize({400, 400});
    setResizeMode(SizeRootObjectToView);

    auto reference = frameImage.copy();
    reference.setDevicePixelRatio(1);
    m_document->setBaseImage(reference);
    // The reference frame is never part of the committed overlay.
    m_referenceImage = m_document->baseImage();
    m_document->renderToImage();
    m_referenceCanvas = m_document->canvasBaseImage();

    connect(m_document->tool(), &AnnotationTool::typeChanged, this, [this] {
        switch (m_document->tool()->type()) {
        case AnnotationTool::NoTool:
        case AnnotationTool::SelectTool:
        case AnnotationTool::FreehandTool:
        case AnnotationTool::HighlighterTool:
        case AnnotationTool::LineTool:
        case AnnotationTool::ArrowTool:
        case AnnotationTool::RectangleTool:
        case AnnotationTool::EllipseTool:
        case AnnotationTool::TextTool:
        case AnnotationTool::NumberTool:
            break;
        default:
            m_document->tool()->setType(AnnotationTool::SelectTool);
        }
    });
    m_document->tool()->setType(AnnotationTool::SelectTool);

    auto context = new QQmlContext(engine->rootContext(), this);
    context->setContextProperty(QStringLiteral("annotationWindow"), this);
    context->setContextProperty(QStringLiteral("contextWindow"), this);
    const QUrl source(QStringLiteral("qrc:/qt/qml/org/kde/spectacle/private/Gui/VideoAnnotationWindow.qml"));
    auto component = new QQmlComponent(engine, source, this);
    setContent(source, component, component->create(context));

    const auto area = screen()->availableGeometry().size();
    resize(qMin(900, area.width()), qMin(640, area.height()));
    connect(QCoreApplication::instance(), &QCoreApplication::aboutToQuit, this, [this] {
        delete this;
    });
}

VideoAnnotationWindow::~VideoAnnotationWindow()
{
    delete m_optionsDialog;
}

void VideoAnnotationWindow::prepareDialog(QWidget *dialog)
{
    m_optionsDialog = dialog;
    dialog->setAttribute(Qt::WA_DeleteOnClose);
    dialog->winId();
    dialog->windowHandle()->setTransientParent(this);
    dialog->setWindowModality(Qt::WindowModal);
}

bool VideoAnnotationWindow::commitAnnotations()
{
    if (m_optionsDialog) {
        m_optionsDialog->raise();
        return false;
    }
    if (rootObject()) {
        QMetaObject::invokeMethod(rootObject(), "commitOptions");
    }
    m_document->selectedItemWrapper()->commitChanges();
    m_document->renderToImage(); // annotationsImage() alone returns the lazy cache.
    const QRectF expected(QPointF(0, 0), QSizeF(m_referenceImage.size()));
    if (m_referenceImage.isNull() || m_document->canvasRect() != expected || !m_document->transform().isIdentity() || m_document->imageDpr() != 1
        || m_document->baseImage() != m_referenceImage || m_document->canvasBaseImage() != m_referenceCanvas) {
        Q_EMIT statusMessage(i18nc("@info", "Video annotations must keep the original frame size and pixels. Undo image changes before returning."));
        return false;
    }
    auto overlay = m_document->annotationsImage().copy();
    if (!overlay.isNull() && (overlay.size() != m_referenceImage.size() || !overlay.hasAlphaChannel())) {
        Q_EMIT statusMessage(i18nc("@info", "The transparent annotation layer could not be prepared."));
        return false;
    }
    if (!overlay.isNull()) {
        overlay = overlay.convertToFormat(QImage::Format_ARGB32_Premultiplied);
        overlay.setDevicePixelRatio(1);
        bool visibleMark = false;
        for (int y = 0; y < overlay.height() && !visibleMark; ++y) {
            const auto row = reinterpret_cast<const QRgb *>(overlay.constScanLine(y));
            for (int x = 0; x < overlay.width(); ++x) {
                if (qAlpha(row[x])) {
                    visibleMark = true;
                    break;
                }
            }
        }
        if (!visibleMark) {
            overlay = QImage();
        }
    }
    // Hide instead of deleting so reopening keeps editable marks and undo history.
    hide();
    Q_EMIT annotationsCommitted(overlay);
    return true;
}

void VideoAnnotationWindow::showColorDialog(int option)
{
    if (m_optionsDialog) {
        m_optionsDialog->raise();
        return;
    }
    auto tool = m_document->tool();
    auto selected = m_document->selectedItemWrapper();
    const bool useSelected =
        tool->type() == AnnotationTool::SelectTool || (tool->type() == AnnotationTool::TextTool && selected->options().testFlag(AnnotationTool::TextOption));
    QColor initial;
    if (option == AnnotationTool::StrokeOption) {
        initial = useSelected ? selected->strokeColor() : tool->strokeColor();
    } else if (option == AnnotationTool::FillOption) {
        initial = useSelected ? selected->fillColor() : tool->fillColor();
    } else if (option == AnnotationTool::FontOption) {
        initial = useSelected ? selected->fontColor() : tool->fontColor();
    } else {
        return;
    }
    auto dialog = new QColorDialog(initial);
    dialog->setOption(QColorDialog::ShowAlphaChannel);
    prepareDialog(dialog);
    dialog->setObjectName(QStringLiteral("nkshotVideoAnnotationColorDialog"));
    connect(dialog, &QColorDialog::colorSelected, this, [this, option, useSelected](const QColor &color) {
        auto tool = m_document->tool();
        auto selected = m_document->selectedItemWrapper();
        const bool updateTool = !useSelected || tool->type() == AnnotationTool::TextTool;
        if (option == AnnotationTool::StrokeOption) {
            if (updateTool)
                tool->setStrokeColor(color);
            if (useSelected)
                selected->setStrokeColor(color);
        }
        if (option == AnnotationTool::FillOption) {
            if (updateTool)
                tool->setFillColor(color);
            if (useSelected)
                selected->setFillColor(color);
        }
        if (option == AnnotationTool::FontOption) {
            if (updateTool)
                tool->setFontColor(color);
            if (useSelected)
                selected->setFontColor(color);
        }
        if (useSelected)
            selected->commitChanges();
    });
    dialog->open();
}

void VideoAnnotationWindow::showFontDialog()
{
    if (m_optionsDialog) {
        m_optionsDialog->raise();
        return;
    }
    auto tool = m_document->tool();
    auto selected = m_document->selectedItemWrapper();
    const bool useSelected =
        tool->type() == AnnotationTool::SelectTool || (tool->type() == AnnotationTool::TextTool && selected->options().testFlag(AnnotationTool::TextOption));
    auto dialog = new QFontDialog(useSelected ? selected->font() : tool->font());
    prepareDialog(dialog);
    dialog->setObjectName(QStringLiteral("nkshotVideoAnnotationFontDialog"));
    connect(dialog, &QFontDialog::fontSelected, this, [this, useSelected](QFont font) {
        if (font.weight() == QFont::Normal
            && (font.styleName() == QStringLiteral("Regular") || font.styleName() == QStringLiteral("Normal") || font.styleName() == QStringLiteral("Book")
                || font.styleName() == QStringLiteral("Roman"))) {
            font.setStyleName({});
        }
        if (!useSelected || m_document->tool()->type() == AnnotationTool::TextTool) {
            m_document->tool()->setFont(font);
        }
        if (useSelected) {
            m_document->selectedItemWrapper()->setFont(font);
            m_document->selectedItemWrapper()->commitChanges();
        }
    });
    dialog->open();
}

bool VideoAnnotationWindow::event(QEvent *event)
{
    if (event->type() == QEvent::Close) {
        static_cast<QCloseEvent *>(event)->ignore();
        commitAnnotations();
        return true;
    }
    return QQuickView::event(event);
}
