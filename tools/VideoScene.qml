import QtQuick
import "../overlay"

// Full-HD 1920x1080 scene for bin/record-video.
// Deterministic and offline: no microphone, compositor, or live config.
Item {
    id: scene
    width: 1920
    height: 1080

    Rectangle {
        anchors.fill: parent
        color: "#080A0E"
    }

    WindowIndicator {
        id: stage
        objectName: "recordStage"
        x: 0
        y: 0
        width: 1920
        // At pixelScale 5 and sizeMultiplier 1.56, DotIndicator is 676x172
        // and bottomInset is 60. Setting height to 686 places the resting
        // indicator dead-center vertically ((1080 - 172) / 2 = 454 = 686 - 172 - 60).
        height: 686
        pixelScale: 5
        sizeMultiplier: 1.56
        borderThickness: 2
        devicePixelRatio: 1
        simulate: true
        animate: true
        shown: false
        accent: "#FFD60A"
        daemonState: "recording"
    }
}
