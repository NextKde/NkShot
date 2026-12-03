# common - configure file and version definitions

set(SPECTACLE_QML_URI "org.kde.spectacle.private")
set(SPECTACLE_QML_PATH "qrc:/qt/qml/org/kde/spectacle/private")
configure_file(Config.h.in ${CMAKE_CURRENT_BINARY_DIR}/Config.h)

# target

kconfig_add_kcfg_files(SPECTACLE_SRCS GENERATE_MOC Gui/SettingsDialog/settings.kcfgc)

ecm_qt_declare_logging_category(SPECTACLE_SRCS
    HEADER spectacle_debug.h
    IDENTIFIER SPECTACLE_LOG
    CATEGORY_NAME spectacle
    DESCRIPTION "spectacle (general)"
    EXPORT SPECTACLE
)

add_executable(spectacle)
if(NKSHOT_ENABLE_UI_CAPTURE)
    find_package(Qt6 REQUIRED COMPONENTS Test)
    target_link_libraries(spectacle PRIVATE Qt::Test)
    target_sources(spectacle PRIVATE ../tests/ui/UiCapture.cpp ../tests/ui/RecordingAdapterChecks.cpp ../tests/ui/RecordingPreparationUiChecks.cpp ../tests/ui/RecordingControlsUiChecks.cpp ../tests/ui/TranslationUiChecks.cpp ../tests/ui/ScrollSessionUiChecks.cpp ../tests/ui/LocalMediaOpenUiChecks.cpp ../tests/ui/WindowOwnershipUiChecks.cpp ../tests/ui/TextCoverUiChecks.cpp ../tests/ui/FreeCropUiChecks.cpp ../tests/ui/ImageCombineUiChecks.cpp ../tests/ui/FrameInspectionUiChecks.cpp ../tests/ui/RecordingAutoStopUiChecks.cpp ../tests/ui/ImageAdjustmentsUiChecks.cpp ../tests/ui/ImageExportUiChecks.cpp ../tests/ui/RecentThumbnailsUiChecks.cpp ../tests/ui/MediaDropUiChecks.cpp ../tests/ui/VideoAnnotationsUiChecks.cpp)
    target_include_directories(spectacle PRIVATE ${PROJECT_SOURCE_DIR}/tests/ui)
    target_compile_definitions(spectacle PRIVATE NKSHOT_ENABLE_UI_CAPTURE=1)

if(NKSHOT_HAS_RECORDING_PAUSE)
    target_compile_definitions(spectacle PRIVATE NKSHOT_HAS_RECORDING_PAUSE=1)
endif()

if(NKSHOT_HAS_AUDIO_CAPTURE)
    target_compile_definitions(spectacle PRIVATE NKSHOT_HAS_AUDIO_CAPTURE=1)
endif()
endif()
# Preserve upstream internal target/module names; isolate the installed binary.
set_target_properties(spectacle PROPERTIES OUTPUT_NAME nkshot)
option(NKSHOT_QML_CACHEGEN "Compile NkShot QML files to C++ via qmlcachegen" OFF)
set(_nkshot_qml_cachegen_arg)
if(NOT NKSHOT_QML_CACHEGEN)
    set(_nkshot_qml_cachegen_arg NO_CACHEGEN)
endif()
qt_add_qml_module(spectacle URI ${SPECTACLE_QML_URI} DEPENDENCIES QtCore QtQuick ${_nkshot_qml_cachegen_arg})

target_sources(spectacle PRIVATE
    ${SPECTACLE_SRCS}
    CaptureModeModel.cpp
    CommandLineOptions.cpp
    ExportManager.cpp
    Geometry.cpp
    RecentMediaModel.cpp
    RecentMediaModel.h
    MediaDropPolicy.cpp
    LocalMediaLoader.cpp
    LocalMediaLoader.h
    OcrManager.cpp
    Imaging/ScrollCaptureController.cpp
    Imaging/ScrollFrameCrop.cpp
    Imaging/ScrollFrameAligner.cpp
    Imaging/ScrollFrameAligner.h
    Imaging/ScrollCaptureSession.cpp
    Platforms/ScrollFrameKWin.cpp
    Platforms/ScrollFrameKWin.h
    Imaging/LocalTextExtraction.cpp
    Imaging/MediaThumbnail.cpp
    Imaging/TextCover.cpp
    Imaging/ImageAdjustments.cpp
    Imaging/ImageExport.cpp
    Imaging/ImageTransforms.cpp
    Imaging/DeviceFrame.cpp
    Imaging/VerticalStitcher.cpp
    Gui/ImageOverlayPreview.cpp
    Gui/ImageOverlayPreview.h
    Gui/SoftwareVideoPreview.cpp
    Gui/SoftwareVideoPreview.h
    Media/VideoClipJob.cpp
    Media/VideoClipJob.h
    Gui/QuickNoteWindow.cpp
    Gui/QuickNoteWindow.h
    Platforms/ScreenColorPicker.cpp
    Platforms/ScreenColorPicker.h
    Gui/RecordingCountdownWindow.cpp
    Gui/RecordingCountdownWindow.h
    Gui/ColorPickerWindow.cpp
    Gui/ColorPickerWindow.h
    Gui/ColorPickResultWindow.cpp
    Gui/ColorPickResultWindow.h
    Imaging/ColorSample.cpp
    Imaging/CodeScanner.cpp
    Imaging/NoteCard.cpp
    Translation/TranslationManager.cpp
    Translation/TranslationManager.h
    Gui/OcrTextWindow.cpp
    Gui/OcrTextWindow.h
    Gui/ScrollCaptureWindow.cpp
    Gui/ScrollCaptureWindow.h
    Gui/ImageCopyEditor.cpp
    Gui/PinnedImageWindow.cpp
    Gui/PinnedImageWindow.h
    Gui/CaptureThumbnailWindow.cpp
    Gui/CaptureThumbnailWindow.h
    Gui/PortableAnnotationViewport.cpp
    Gui/PortableAnnotationViewport.h
    Gui/CaptureWindow.cpp
    Gui/ExportMenu.cpp
    Gui/HelpMenu.cpp
    Gui/InlineMessageModel.cpp
    Gui/OptionsMenu.cpp
    Gui/RecordingModeMenu.cpp
    Gui/ScreenshotModeMenu.cpp
    Gui/Selection.cpp
    Gui/SelectionEditor.cpp
    Gui/SettingsDialog/GeneralOptionsPage.cpp
    Gui/SettingsDialog/ImageSaveOptionsPage.cpp
    Gui/SettingsDialog/OcrLanguageSelector.cpp
    Gui/SettingsDialog/SettingsDialog.cpp
    Gui/SettingsDialog/ShortcutsOptionsPage.cpp
    Gui/SettingsDialog/VideoFormatComboBox.cpp
    Gui/SettingsDialog/VideoSaveOptionsPage.cpp
    Gui/SmartSpinBox.cpp
    Gui/SpectacleMenu.cpp
    Gui/SpectacleWindow.cpp
    Gui/TextContextMenu.cpp
    Gui/ImageCombineSession.cpp
    Gui/FrameInspectionWindow.cpp
    Media/FrameInspectionSession.cpp
    Gui/ImageCombineWindow.cpp
    Gui/TextCoverSession.cpp
    Gui/ImageAdjustmentsPreview.cpp
    Gui/RecentThumbnails.cpp
    Gui/PresentationPreview.cpp
    Gui/ViewerWindow.cpp
    Main.cpp
    PlasmaVersion.cpp
    Platforms/ImagePlatform.cpp
    Platforms/ImagePlatformKWin.cpp
    Platforms/PlatformLoader.cpp
    Platforms/PlatformNull.cpp
    Platforms/screencasting.cpp
    RecordingAutoStop.cpp
    RecordingAutoStop.h
    RecordingPreparation.cpp
    RecordingPreparation.h
    Platforms/StatusNotifierAvailability.cpp
    Platforms/StatusNotifierAvailability.h
    Platforms/OwnedRecordingOutput.cpp
    Platforms/OwnedRecordingOutput.h
    Platforms/RecordingBackend.cpp
    Platforms/RecordingBackend.h
    Platforms/RecordingStartGuard.h
    Platforms/VideoPlatform.cpp
    Platforms/VideoPlatformWayland.cpp
    RecordingModeModel.cpp
    ScreenShotEffect.cpp
    ShortcutActions.cpp
    SpectacleCore.cpp
    SpectacleDBusAdapter.cpp
    VideoFormatModel.cpp
)

if(WITH_X11)
    target_sources(spectacle PRIVATE Platforms/ImagePlatformXcb.cpp Platforms/ImagePlatformXcb.h)

    target_link_libraries(spectacle PRIVATE
        XCB::XFIXES
        XCB::IMAGE
        XCB::CURSOR
        XCB::UTIL
        XCB::RANDR
    )
    target_link_libraries(spectacle PRIVATE Qt6::GuiPrivate) # Gui/private/qtx11extras_p.h
endif()

qt6_generate_wayland_protocol_client_sources(spectacle
    PRIVATE_CODE
    FILES
        ${PLASMA_WAYLAND_PROTOCOLS_DIR}/zkde-screencast-unstable-v1.xml
)

if(PURPOSE_FOUND)
    target_link_libraries(spectacle PRIVATE KF6::PurposeWidgets)
endif()

ki18n_wrap_ui(spectacle
    Gui/SettingsDialog/GeneralOptions.ui
    Gui/SettingsDialog/ImageSaveOptions.ui
    Gui/SettingsDialog/VideoSaveOptions.ui
)

# Needed to compile with Tesseract
target_compile_options (spectacle PRIVATE -fexceptions)

target_link_libraries(spectacle PRIVATE
    Kos::Ui
    Kos::UiPlugin
    Kos::Icons
    Kos::IconsPlugin
    Qt6::QuickDialogs2
    Qt::Concurrent
    Qt::DBus
    Qt::Multimedia
    Qt::PrintSupport
    Qt::Qml
    Qt::Quick
    Qt::QuickControls2
    Qt::QuickTemplates2
    Qt::WaylandClient
    KF6::CoreAddons
    KF6::DBusAddons
    KF6::WidgetsAddons
    KF6::Notifications
    KF6::ConfigCore
    KF6::I18n
    KF6::KIOWidgets
    KF6::WindowSystem
    KF6::GlobalAccel
    KF6::XmlGui
    KF6::GuiAddons
    KF6::KirigamiPlatform
    KF6::StatusNotifierItem
    KF6::PrisonScanner
    KF6::Crash
    KF6::I18nQml
    K::KPipeWireRecord
    Wayland::Client
    LayerShellQt::Interface
    KQuickImageEditor
    PkgConfig::TESSERACT
)

# qt_add_qml_module doesn't know how to deal with headers in subdirectories so
# make sure to add those so the headers can be found.
target_include_directories(spectacle PRIVATE
    "$<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/Gui>"
    "$<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/Platforms>"
)

set_source_files_properties(Gui/QmlUtils.qml PROPERTIES
  QT_QML_SINGLETON_TYPE TRUE
)

qt_target_qml_sources(spectacle
    QML_FILES
    Gui/AcceptAction.qml
    Gui/AnimatedLoader.qml
    Gui/AnnotationEditor.qml
    Gui/AnnotationOptionsToolBarContents.qml
    Gui/AnnotationsToolBarContents.qml
    Gui/ButtonGrid.qml
    Gui/CancelAction.qml
    Gui/CaptureModeButtonsColumn.qml
    Gui/CaptureOptions.qml
    Gui/CaptureOverlay.qml
    Gui/CaptureSettingsColumn.qml
    Gui/CopyImageAction.qml
    Gui/CopyLocationAction.qml
    Gui/DashedOutline.qml
    Gui/DelaySpinBox.qml
    Gui/RecordingCountdown.qml
    Gui/CaptureSetupPane.qml
    Gui/DialogPage.qml
    Gui/EditAction.qml
    Gui/EmptyPage.qml
    Gui/ExportMenuButton.qml
    Gui/FloatingBackground.qml
    Gui/FloatingToolBar.qml
    Gui/GlassMenu.qml
    Gui/GlassMenuItem.qml
    Gui/ModeButton.qml
    Gui/SceenshotModeMenu.qml
    Gui/Handle.qml
    Gui/HelpMenuButton.qml
    Gui/InlineMessageList.qml
    Gui/Magnifier.qml
    Gui/SymbolLabel.qml
    Gui/SymbolMap.js
    Gui/SymbolMenuItem.qml
    Gui/NewScreenshotToolButton.qml
    Gui/OcrAction.qml
    Gui/OptionsGlassMenu.qml
    Gui/OptionsMenuButton.qml
    Gui/Outline.qml
    Gui/QmlUtils.qml
    Gui/RecordAction.qml
    Gui/RecordingModeButtonsColumn.qml
    Gui/RecordingModeGlassMenu.qml
    Gui/RecordingModeMenuButton.qml
    Gui/RecordingSettingsColumn.qml
    Gui/BeautifyImagePopup.qml
    Gui/FrameInspectionWindow.qml
    Gui/ImageCombineWindow.qml
    Gui/ImageCombinePopup.qml
    Gui/ResizeImagePopup.qml
    Gui/RecordingView.qml
    Gui/PrivacyRegionOverlay.qml
    Gui/CropPreviewOverlay.qml
    Gui/RecentMediaPopup.qml
    Gui/VideoClipPopup.qml
    Gui/RecordOptions.qml
    Gui/SaveAction.qml
    Gui/SaveAsAction.qml
    Gui/ScreenshotModeMenuButton.qml
    Gui/ScreenshotView.qml
    Gui/ShortcutsTextBox.qml
    Gui/SizeLabel.qml
    Gui/TextContextMenuConnection.qml
    Gui/TtToolButton.qml
    Gui/UndoRedoGroup.qml
    Gui/ColorPicker.qml
    Gui/ColorPickResult.qml
    Gui/QuickNote.qml
    Gui/OcrText.qml
    Gui/ScrollCapture.qml
    Gui/ImageViewportNavigation.qml
    Gui/PopupCheckBox.qml
    Gui/PopupSlider.qml
    Gui/TextCoverPopup.qml
    Gui/ImageAdjustmentsPopup.qml
    Gui/ImageExportPopup.qml
    Gui/ImageCopyEditor.qml
    Gui/PinnedImage.qml
    Gui/ComparisonPin.qml
    Gui/CaptureThumbnail.qml
    Gui/ContinuousCornerSurface.qml
    Gui/MediaDropTarget.qml
    Gui/ViewerPage.qml
    Gui/ViewerWindowControls.qml
)

# The optional host module must not become a required QML import.
qt_add_resources(spectacle window-controls
    PREFIX /nkshot/platform
    BASE Gui
    FILES Gui/NativeWindowControls.qml
)

qt_add_resources(spectacle capture-sounds
    PREFIX /nkshot/sounds
    BASE sounds
    FILES sounds/camera-shutter.wav
)

qt_import_qml_plugins(spectacle)

install(TARGETS spectacle ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})
install(FILES Gui/SettingsDialog/nkshot.kcfg DESTINATION ${KDE_INSTALL_KCFGDIR})
