// SPDX-License-Identifier: GPL-3.0-only
#pragma once

#include <QColor>
#include <QPoint>
#include <QQuickView>

class ColorPickResultWindow : public QQuickView
{
    Q_OBJECT
    Q_PROPERTY(QColor initialColor READ initialColor CONSTANT)
    Q_PROPERTY(QPoint samplePoint READ samplePoint CONSTANT)

public:
    ColorPickResultWindow(const QColor &color, const QPoint &point, QQmlEngine *engine);
    ~ColorPickResultWindow() override = default;

    QColor initialColor() const
    {
        return m_color;
    }
    QPoint samplePoint() const
    {
        return m_point;
    }

    Q_INVOKABLE void copyText(const QString &text);
    Q_INVOKABLE void pickAgain();
    Q_INVOKABLE void beginMove();

protected:
    bool event(QEvent *event) override;

private:
    QColor m_color;
    QPoint m_point;
};
