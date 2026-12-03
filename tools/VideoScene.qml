import QtQuick
import "../overlay"

// Scene for bin/record-video. The native 125% physical size is 170x45;
// the renderer grabs only the indicator and ffmpeg enlarges it 4x.
// Deterministic and offline: no microphone, compositor, or live config.
Item {
    id: scene
    width: 320
    height: 120

    Rectangle { anchors.fill: parent; color: "#000000" }

    DotIndicator {
        objectName: "recordIndicator"
        anchors.centerIn: parent
        pixelScale: 1
        sizeMultiplier: 1.56
        borderThickness: 2
        devicePixelRatio: 1.25
        simulate: true
        animate: true
        accent: "#FFD60A"
        daemonState: "recording"
    }
}
