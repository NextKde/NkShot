// SPDX-FileCopyrightText: 2026 NkShot Contributors
// SPDX-License-Identifier: GPL-3.0-only

#pragma once

#include "Platforms/WaylandWindowList.h"

#include <QList>
#include <QObject>
#include <QPointer>
#include <QQuickView>
#include <QRect>
#include <QString>

class QQmlEngine;

class WindowPickerController : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString hoveredUuid READ hoveredUuid NOTIFY hoveredChanged)
    Q_PROPERTY(QString hoveredTitle READ hoveredTitle NOTIFY hoveredChanged)
    Q_PROPERTY(QRect hoveredRect READ hoveredRect NOTIFY hoveredChanged)

public:
    explicit WindowPickerController(QList<WaylandWindowInfo> windows, QObject *parent = nullptr);
    ~WindowPickerController() override;

    QString hoveredUuid() const
    {
        return m_hoveredUuid;
    }
    QString hoveredTitle() const
    {
        return m_hoveredTitle;
    }
    QRect hoveredRect() const
    {
        return m_hoveredRect;
    }

    void start(QQmlEngine *engine);

    Q_INVOKABLE void updatePointer(int globalX, int globalY);
    Q_INVOKABLE void confirmSelection();
    Q_INVOKABLE void cancel();

Q_SIGNALS:
    void hoveredChanged();
    void windowSelected(const QString &uuid);
    void canceled();

private:
    void closeOverlays();

    QList<WaylandWindowInfo> m_windows;
    QList<QPointer<QQuickView>> m_overlays;
    QString m_hoveredUuid;
    QString m_hoveredTitle;
    QRect m_hoveredRect;
    bool m_finished = false;
};
