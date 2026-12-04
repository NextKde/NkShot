// SPDX-FileCopyrightText: 2026 NkShot Contributors
// SPDX-License-Identifier: GPL-3.0-only

#include "WindowPickerController.h"

#include <LayerShellQt/Window>
#include <QCursor>
#include <QGuiApplication>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QScreen>

WindowPickerController::WindowPickerController(QList<WaylandWindowInfo> windows, QObject *parent)
    : QObject(parent)
    , m_windows(std::move(windows))
{
    QQmlEngine::setObjectOwnership(this, QQmlEngine::CppOwnership);
}

WindowPickerController::~WindowPickerController()
{
    closeOverlays();
}

void WindowPickerController::start(QQmlEngine *engine)
{
    if (!engine) {
        cancel();
        return;
    }

    const QPoint cursorPos = QCursor::pos();
    QScreen *activeScreen = QGuiApplication::screenAt(cursorPos);
    QQuickView *activeView = nullptr;

    const auto screens = QGuiApplication::screens();
    for (QScreen *screen : screens) {
        auto *view = new QQuickView(engine, nullptr);
        QQmlEngine::setObjectOwnership(view, QQmlEngine::CppOwnership);
        view->setObjectName(QStringLiteral("nkshotWindowPickerOverlay"));
        view->setColor(Qt::transparent);
        view->setFlags(Qt::FramelessWindowHint | Qt::WindowStaysOnTopHint);
        view->setResizeMode(QQuickView::SizeRootObjectToView);

        if (auto *layerWindow = LayerShellQt::Window::get(view)) {
            using namespace LayerShellQt;
            layerWindow->setLayer(Window::LayerOverlay);
            layerWindow->setAnchors(Window::Anchors::fromInt(Window::AnchorTop | Window::AnchorBottom | Window::AnchorLeft | Window::AnchorRight));
            layerWindow->setExclusiveZone(-1);
            layerWindow->setKeyboardInteractivity(Window::KeyboardInteractivityOnDemand);
            layerWindow->setScreen(screen);
        } else {
            view->setGeometry(screen->geometry());
        }

        auto *context = new QQmlContext(engine->rootContext(), view);
        context->setContextProperty(QStringLiteral("pickerController"), this);
        context->setContextProperty(QStringLiteral("screenGeometry"), screen->geometry());

        const QUrl source(QStringLiteral("qrc:/qt/qml/org/kde/spectacle/private/Gui/WindowPickerOverlay.qml"));
        auto *component = new QQmlComponent(engine, source, view);
        view->setContent(source, component, component->create(context));

        m_overlays.append(view);
        if (screen == activeScreen || !activeView) {
            activeView = view;
        }
    }

    for (const auto &overlay : std::as_const(m_overlays)) {
        if (overlay) {
            overlay->show();
        }
    }
    if (activeView) {
        activeView->requestActivate();
    }

    updatePointer(cursorPos.x(), cursorPos.y());
}

void WindowPickerController::updatePointer(int globalX, int globalY)
{
    if (m_finished) {
        return;
    }

    QString nextUuid;
    QString nextTitle;
    QRect nextRect;

    for (const auto &win : std::as_const(m_windows)) {
        if (win.geometry.contains(globalX, globalY)) {
            nextUuid = win.uuid;
            nextTitle = win.title.isEmpty() ? win.appId : win.title;
            nextRect = win.geometry;
            break;
        }
    }

    if (nextUuid != m_hoveredUuid || nextTitle != m_hoveredTitle || nextRect != m_hoveredRect) {
        m_hoveredUuid = nextUuid;
        m_hoveredTitle = nextTitle;
        m_hoveredRect = nextRect;
        Q_EMIT hoveredChanged();
    }
}

void WindowPickerController::confirmSelection()
{
    if (m_finished || m_hoveredUuid.isEmpty()) {
        return;
    }
    m_finished = true;
    const QString selectedUuid = m_hoveredUuid;
    closeOverlays();
    Q_EMIT windowSelected(selectedUuid);
    deleteLater();
}

void WindowPickerController::cancel()
{
    if (m_finished) {
        return;
    }
    m_finished = true;
    closeOverlays();
    Q_EMIT canceled();
    deleteLater();
}

void WindowPickerController::closeOverlays()
{
    for (const auto &overlay : std::as_const(m_overlays)) {
        if (overlay) {
            overlay->close();
            overlay->deleteLater();
        }
    }
    m_overlays.clear();
}
