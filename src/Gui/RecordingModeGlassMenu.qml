/* SPDX-FileCopyrightText: 2026 NextKde
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls
import org.kde.spectacle.private

GlassMenu {
    id: root
    width: 220
    Instantiator {
        id: instantiator
        model: RecordingModeModel
        delegate: Action {
            required property var model
            text: model.display
            onTriggered: SpectacleCore.startRecording(model.recordingMode, Settings.videoIncludePointer, Settings.recordingStartDelay)
        }

        onObjectAdded: (index, object) => root.insertAction(index, object)
        onObjectRemoved: (index, object) => root.removeAction(object)
    }
}
