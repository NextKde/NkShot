// SPDX-FileCopyrightText: 2026 NkShot Contributors
// SPDX-License-Identifier: GPL-3.0-only

#pragma once

#include "qwayland-plasma-window-management.h"

#include <QList>
#include <QRect>
#include <QString>
#include <QStringList>
#include <QtWaylandClient/QWaylandClientExtension>

#include <memory>
#include <unordered_map>

struct WaylandWindowInfo {
    QString uuid;
    QString title;
    QString appId;
    QRect geometry;
    uint32_t state = 0;
    uint32_t pid = 0;
};

class WaylandWindowList final : public QWaylandClientExtensionTemplate<WaylandWindowList>, public QtWayland::org_kde_plasma_window_management
{
    Q_OBJECT

public:
    explicit WaylandWindowList(QObject *parent = nullptr);
    ~WaylandWindowList() override;

    QList<WaylandWindowInfo> visibleWindowsTopToBottom() const;

protected:
    void org_kde_plasma_window_management_window_with_uuid(uint32_t id, const QString &uuid) override;
    void org_kde_plasma_window_management_stacking_order_uuid_changed(const QString &uuids) override;

private:
    class TrackedWindow;

    void scheduleRemoveWindow(const QString &uuid);

    std::unordered_map<QString, std::unique_ptr<TrackedWindow>> m_windows;
    QStringList m_stackingOrder;
};
