// SPDX-License-Identifier: GPL-3.0-only
#include "ColorPickResultWindow.h"
#include "SpectacleCore.h"

#include <KLocalizedString>

#include <QApplication>
#include <QClipboard>
#include <QCoreApplication>
#include <QEvent>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QShortcut>

ColorPickResultWindow::ColorPickResultWindow(const QColor &color, const QPoint &point, QQmlEngine *engine)
    : QQuickView(engine, nullptr)
    , m_color(color)
    , m_point(point)
{
    QQmlEngine::setObjectOwnership(this, QQmlEngine::CppOwnership);
    setObjectName(QStringLiteral("nkshotColorPickResult"));
    setTitle(i18nc("@title:window", "Picked Color — NkShot"));
    setFlags(Qt::Window | Qt::WindowStaysOnTopHint | Qt::FramelessWindowHint);
    setResizeMode(SizeRootObjectToView);

    auto *context = new QQmlContext(engine->rootContext(), this);
    context->setContextProperty(QStringLiteral("colorResultWindow"), this);
    const QUrl source(QStringLiteral("qrc:/qt/qml/org/kde/spectacle/private/Gui/ColorPickResult.qml"));
    auto *component = new QQmlComponent(engine, source, this);
    setContent(source, component, component->create(context));
    resize(336, 444);

    new QShortcut(QKeySequence::Close, this, this, &ColorPickResultWindow::close);
    new QShortcut(QKeySequence(Qt::Key_Escape), this, this, &ColorPickResultWindow::close);
    connect(QCoreApplication::instance(), &QCoreApplication::aboutToQuit, this, [this] {
        delete this;
    });
}

void ColorPickResultWindow::copyText(const QString &text)
{
    if (!text.isEmpty()) {
        QApplication::clipboard()->setText(text);
    }
}

void ColorPickResultWindow::pickAgain()
{
    close();
    QMetaObject::invokeMethod(
        SpectacleCore::instance(),
        [] {
            SpectacleCore::instance()->takeNewScreenshot();
        },
        Qt::QueuedConnection);
}

void ColorPickResultWindow::beginMove()
{
    startSystemMove();
}

bool ColorPickResultWindow::event(QEvent *event)
{
    const bool handled = QQuickView::event(event);
    if (event->type() == QEvent::Close && event->isAccepted()) {
        deleteLater();
    }
    return handled;
}
