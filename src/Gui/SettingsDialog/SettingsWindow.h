// SPDX-License-Identifier: GPL-3.0-only
#pragma once

#include <QPointer>
#include <QQuickView>
#include <QStringList>
#include <QUrl>
#include <QVariantList>

class QFileDialog;
class VideoFormatModel;

// macOS-style Preferences window backed by KConfigXT Settings.
class SettingsWindow : public QQuickView
{
    Q_OBJECT
    Q_PROPERTY(bool isWayland READ isWayland CONSTANT)
    Q_PROPERTY(QString startupUiLanguage READ startupUiLanguage CONSTANT)
    Q_PROPERTY(bool uiLanguageRestartNeeded READ uiLanguageRestartNeeded NOTIFY uiLanguageRestartNeededChanged)
    Q_PROPERTY(QStringList imageFormats READ imageFormats CONSTANT)
    Q_PROPERTY(QVariantList videoFormats READ videoFormats NOTIFY videoFormatsChanged)
    Q_PROPERTY(bool ocrAvailable READ ocrAvailable NOTIFY ocrStateChanged)
    Q_PROPERTY(bool ocrBusy READ ocrBusy NOTIFY ocrStateChanged)
    Q_PROPERTY(QVariantList ocrLanguageOptions READ ocrLanguageOptions NOTIFY ocrStateChanged)
    Q_PROPERTY(QVariantList shortcuts READ shortcuts NOTIFY shortcutsChanged)

public:
    static SettingsWindow *showSingleton(QQmlEngine *engine, QWindow *transientParent = nullptr);
    ~SettingsWindow() override;

    bool isWayland() const;
    QString startupUiLanguage() const;
    bool uiLanguageRestartNeeded() const;
    QStringList imageFormats() const;
    QVariantList videoFormats() const;
    bool ocrAvailable() const;
    bool ocrBusy() const;
    QVariantList ocrLanguageOptions() const;
    QVariantList shortcuts() const;

    Q_INVOKABLE bool imageFormatSupportsQuality(const QString &format) const;
    Q_INVOKABLE QString previewImageFilename(const QString &templateStr, const QString &format) const;
    Q_INVOKABLE QString previewVideoFilename(const QString &templateStr, int formatValue) const;
    Q_INVOKABLE QString urlToDisplayPath(const QUrl &url) const;

    Q_INVOKABLE void chooseImageSaveLocation();
    Q_INVOKABLE void chooseVideoSaveLocation();
    Q_INVOKABLE void setUiLanguage(const QString &code);
    Q_INVOKABLE void setOcrLanguageEnabled(const QString &code, bool enabled);
    Q_INVOKABLE void setGlobalShortcut(const QString &actionId, int key, int modifiers);
    Q_INVOKABLE void clearGlobalShortcut(const QString &actionId);
    Q_INVOKABLE void resetGlobalShortcuts();
    Q_INVOKABLE void saveSettings();

Q_SIGNALS:
    void uiLanguageRestartNeededChanged();
    void videoFormatsChanged();
    void ocrStateChanged();
    void shortcutsChanged();

protected:
    bool event(QEvent *event) override;
    void showEvent(QShowEvent *event) override;

private:
    explicit SettingsWindow(QQmlEngine *engine);
    void chooseDirectory(const QString &title, const QUrl &initialUrl, const std::function<void(const QUrl &)> &onChosen);

    VideoFormatModel *m_videoFormatModel = nullptr;
    QString m_startupUiLanguage;
    QPointer<QFileDialog> m_folderDialog;
    static QPointer<SettingsWindow> s_instance;
};
