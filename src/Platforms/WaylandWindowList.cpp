// SPDX-FileCopyrightText: 2026 NkShot Contributors
// SPDX-License-Identifier: GPL-3.0-only

#include "WaylandWindowList.h"

#include <QCoreApplication>
#include <QSet>

class WaylandWindowList::TrackedWindow final : public QtWayland::org_kde_plasma_window
{
public:
    TrackedWindow(struct ::org_kde_plasma_window *object, QString uuid, WaylandWindowList *owner)
        : QtWayland::org_kde_plasma_window(object)
        , m_owner(owner)
    {
        m_info.uuid = std::move(uuid);
    }

    ~TrackedWindow() override
    {
        if (isInitialized()) {
            destroy();
        }
    }

    const WaylandWindowInfo &info() const
    {
        return m_info;
    }

protected:
    void org_kde_plasma_window_title_changed(const QString &title) override
    {
        m_info.title = title;
    }

    void org_kde_plasma_window_app_id_changed(const QString &app_id) override
    {
        m_info.appId = app_id;
    }

    void org_kde_plasma_window_state_changed(uint32_t flags) override
    {
        m_info.state = flags;
    }

    void org_kde_plasma_window_geometry(int32_t x, int32_t y, uint32_t width, uint32_t height) override
    {
        m_info.geometry = QRect(x, y, static_cast<int>(width), static_cast<int>(height));
    }

    void org_kde_plasma_window_pid_changed(uint32_t pid) override
    {
        m_info.pid = pid;
    }

    void org_kde_plasma_window_unmapped() override
    {
        if (m_owner) {
            m_owner->scheduleRemoveWindow(m_info.uuid);
        }
    }

private:
    WaylandWindowInfo m_info;
    WaylandWindowList *m_owner = nullptr;
};

WaylandWindowList::WaylandWindowList(QObject *parent)
    : QWaylandClientExtensionTemplate<WaylandWindowList>(16)
{
    setParent(parent);
    connect(this, &QWaylandClientExtension::activeChanged, this, [this] {
        if (!isActive()) {
            m_windows.clear();
            m_stackingOrder.clear();
        }
    });
}

WaylandWindowList::~WaylandWindowList() = default;

void WaylandWindowList::org_kde_plasma_window_management_window_with_uuid(uint32_t, const QString &uuid)
{
    if (uuid.isEmpty() || m_windows.contains(uuid)) {
        return;
    }
    auto *obj = get_window_by_uuid(uuid);
    if (!obj) {
        return;
    }
    m_windows.emplace(uuid, std::make_unique<TrackedWindow>(obj, uuid, this));
}

void WaylandWindowList::org_kde_plasma_window_management_stacking_order_uuid_changed(const QString &uuids)
{
    m_stackingOrder = uuids.split(u';', Qt::SkipEmptyParts);
}

void WaylandWindowList::scheduleRemoveWindow(const QString &uuid)
{
    QMetaObject::invokeMethod(
        this,
        [this, uuid] {
            m_windows.erase(uuid);
            m_stackingOrder.removeAll(uuid);
        },
        Qt::QueuedConnection);
}

QList<WaylandWindowInfo> WaylandWindowList::visibleWindowsTopToBottom() const
{
    constexpr uint32_t stateMinimized = 0x2;
    constexpr uint32_t stateSkipTaskbar = 0x1000;
    constexpr uint32_t stateExcludeFromCapture = 0x200000;
    const uint32_t selfPid = static_cast<uint32_t>(QCoreApplication::applicationPid());

    auto accept = [selfPid](const WaylandWindowInfo &info) {
        if (info.uuid.isEmpty() || info.geometry.isEmpty()) {
            return false;
        }
        if ((info.state & (stateMinimized | stateSkipTaskbar | stateExcludeFromCapture)) != 0) {
            return false;
        }
        if (info.pid != 0 && info.pid == selfPid) {
            return false;
        }
        return true;
    };

    QList<WaylandWindowInfo> result;
    QSet<QString> seen;

    for (auto it = m_stackingOrder.crbegin(); it != m_stackingOrder.crend(); ++it) {
        const auto winIt = m_windows.find(*it);
        if (winIt == m_windows.end()) {
            continue;
        }
        const auto &info = winIt->second->info();
        if (accept(info) && !seen.contains(info.uuid)) {
            seen.insert(info.uuid);
            result.append(info);
        }
    }

    for (const auto &entry : m_windows) {
        const auto &info = entry.second->info();
        if (accept(info) && !seen.contains(info.uuid)) {
            seen.insert(info.uuid);
            result.append(info);
        }
    }

    return result;
}
