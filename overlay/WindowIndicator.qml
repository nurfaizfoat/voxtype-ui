import QtQuick
import "DotMatrix.js" as Matrix

Item {
    id: root

    property string daemonState: "recording"
    property real level: 0
    property bool simulate: false
    property bool animate: true
    property bool shown: true
    property color accent: "#FFD60A"
    property int borderThickness: 2
    property int pixelScale: 1
    property real sizeMultiplier: 1.56
    property real devicePixelRatio: 1
    readonly property int integerScale: Math.max(1, pixelScale)
    readonly property int bottomInset: Math.round(8 * sizeMultiplier) * integerScale
    property real genieProgress: shown && !animate ? 1 : 0
    property bool isExiting: false
    property real statePulse: 0
    readonly property real pulseWave: Math.sin(statePulse * Math.PI)
    readonly property bool genieAnimating: enterAnim.running || exitAnim.running

    clip: true

    onShownChanged: updateGenie()
    onDaemonStateChanged: {
        if (daemonState === "transcribing" && animate && shown && genieProgress > 0.9) {
            pulseAnim.restart();
        }
    }
    onAnimateChanged: {
        if (!animate) {
            enterAnim.stop();
            exitAnim.stop();
            pulseAnim.stop();
            statePulse = 0;
            isExiting = false;
            genieProgress = shown ? 1 : 0;
        }
    }

    function updateGenie() {
        if (!animate) {
            enterAnim.stop();
            exitAnim.stop();
            pulseAnim.stop();
            statePulse = 0;
            isExiting = false;
            genieProgress = shown ? 1 : 0;
            return;
        }
        if (shown) {
            exitAnim.stop();
            isExiting = false;
            enterAnim.from = genieProgress;
            enterAnim.to = 1;
            enterAnim.start();
        } else {
            enterAnim.stop();
            isExiting = true;
            exitAnim.from = genieProgress;
            exitAnim.to = 0;
            exitAnim.start();
        }
    }

    function smoothstep(edge0, edge1, x) {
        var u = Math.min(1, Math.max(0, (x - edge0) / (edge1 - edge0)));
        return u * u * (3 - 2 * u);
    }

    function genieStretch(p) {
        return Math.sin(smoothstep(0.14, 0.60, p) * Math.PI) * 0.16;
    }

    function genieSquash(p) {
        return Math.sin(smoothstep(0.56, 0.84, p) * Math.PI) * 0.065;
    }

    function genieRebound(p) {
        return Math.sin(smoothstep(0.80, 1.0, p) * Math.PI) * 0.018;
    }

    function genieXScale(p) {
        if (isExiting) {
            var e = 1 - p;
            var anticWiden = Math.sin(smoothstep(0.0, 0.22, e) * Math.PI) * 0.03;
            return 0.14 + 0.86 * (1 - Math.pow(smoothstep(0.06, 0.92, e), 1.15)) + anticWiden;
        }
        return 0.14 + 0.86 * smoothstep(0.05, 0.68, p)
            - genieStretch(p) * 0.5 + genieSquash(p) * 0.8 - genieRebound(p) * 0.75;
    }

    function genieYScale(p) {
        if (isExiting) {
            var e = 1 - p;
            var dropStretch = Math.sin(smoothstep(0.12, 0.68, e) * Math.PI) * 0.10;
            return 0.14 + 0.86 * (1 - smoothstep(0.25, 1.0, e)) + dropStretch;
        }
        return 0.14 + 0.86 * smoothstep(0.0, 0.52, p)
            + genieStretch(p) - genieSquash(p) + genieRebound(p);
    }

    function genieYOffset(p, height) {
        if (isExiting) {
            var e = 1 - p;
            var anticipation = Math.sin(smoothstep(0.0, 0.24, e) * Math.PI) * -1.6 * root.integerScale;
            var drop = Math.pow(smoothstep(0.10, 1.0, e), 1.65) * (root.bottomInset + height * 0.25);
            return anticipation + drop;
        }
        var emerge = 1 - smoothstep(0.0, 0.16, p);
        var detach = smoothstep(0.38, 0.74, p);
        var inertia = Math.sin(smoothstep(0.52, 0.96, p) * Math.PI)
            * -2.8 * root.integerScale * (1 - smoothstep(0.80, 1.0, p));
        return root.bottomInset * (1 - detach) + (height * 0.25) * emerge + inertia;
    }

    function meniscusStrength(p) {
        var upper = isExiting ? 0.56 : 0.62;
        if (p <= 0.02 || p >= upper) return 0;
        return Math.sin(smoothstep(0.02, upper, p) * Math.PI);
    }

    NumberAnimation {
        id: enterAnim
        target: root
        property: "genieProgress"
        duration: 245
        easing.type: Easing.Linear
    }

    NumberAnimation {
        id: exitAnim
        target: root
        property: "genieProgress"
        duration: 190
        easing.type: Easing.Linear
    }

    NumberAnimation {
        id: pulseAnim
        target: root
        property: "statePulse"
        from: 0
        to: 1
        duration: 130
        easing.type: Easing.OutQuad
        onStopped: root.statePulse = 0
    }

    DotIndicator {
        id: indicator
        objectName: "dictationIndicator"
        // This wrapper sits directly in the full-monitor scene. Snap the whole
        // scene-space origin, including the focused window's x/y offset.
        x: Matrix.snap(root.x + (root.width - width) / 2, devicePixelRatio) - root.x
        y: Matrix.snap(root.y + root.height - height - root.bottomInset, devicePixelRatio) - root.y
        // Do not shrink, distort, or spill out of tiny focused windows.
        visible: root.width >= width && root.height >= height + 2 * root.bottomInset && root.genieProgress > 0
        opacity: Math.min(1, Math.max(0, root.genieProgress * 4))
        transform: [
            Scale {
                origin.x: indicator.width / 2
                origin.y: indicator.height
                xScale: root.genieXScale(root.genieProgress) * (1 + 0.025 * root.pulseWave)
                yScale: root.genieYScale(root.genieProgress) * (1 - 0.05 * root.pulseWave)
            },
            Translate {
                y: root.genieYOffset(root.genieProgress, indicator.height)
            }
        ]
        accent: root.accent
        borderThickness: root.borderThickness
        pixelScale: root.pixelScale
        sizeMultiplier: root.sizeMultiplier
        devicePixelRatio: root.devicePixelRatio
        daemonState: root.daemonState
        level: root.level
        simulate: root.simulate
        animate: root.animate
    }

    Rectangle {
        id: meniscus
        readonly property real strength: root.meniscusStrength(root.genieProgress)
        width: Math.round(indicator.width * (0.22 + 0.72 * strength))
        height: Math.max(2, root.borderThickness) * root.integerScale
        x: indicator.x + Math.round((indicator.width - width) / 2)
        y: root.height - height
        color: root.accent
        opacity: 0.75 * strength
        visible: root.animate && strength > 0.005
            && root.width >= indicator.width && root.height >= indicator.height + 2 * root.bottomInset
        antialiasing: false
    }
}
