import QtQuick

// launch splash: the stage lights up out of the black window and a spotlight finds thalia, the muse of
// comedy: her mask rises into it with her name (the lockup). then the mask glides to the middle while
// the name slides in behind it, it breaks into a laugh, leans in and shrinks away to the middle as the
// stage fades off the ui. everything runs on animators (render thread): the ui is busy building itself
// underneath meanwhile. a key, a button, a click or a tap takes the quick way out; settings › fast
// intro does that every time, from the lockup.
FocusScope {
    id: splash
    property Item ui: null              // eases into place as the stage goes
    property bool revealed: false       // the launch card is gone (or there was none)
    property bool ready: false          // what's underneath has its content
    property string phase: "waiting"    // waiting, playing, done
    property bool fast: false           // settings › fast intro
    readonly property bool intro: Desktop.splashFast !== true && !fast
    property bool introDone: !intro
    property bool skipped: fast         // asked before it played: the quick way out once it's ready
    signal starting()                   // put the right page under it now
    signal finished()

    // the card's lockup (the overlay tools/make_tiles.py): an 800x480 art box at 62.5 % of the
    // width, centred; mask box 240 at x 55, name 88 px bold at x 289 on a baseline of 270.8. everything
    // moves in the box's own units: a window that resizes mid-glide (full screen coming late, another
    // screen) only rescales the box, the icon still lands in the middle and the name all the way in
    readonly property real k: width * 0.625 / 800
    readonly property real bx: (width - 800 * k) / 2
    readonly property real by: (height - 480 * k) / 2
    readonly property real shift: 400 - 175        // the icon's centre to the box's middle
    readonly property real slow: Desktop.splashSlow   // dev: NOONIX_SPLASH_SLOW=4 for recordings
    readonly property real res: Math.max(0.25, 240 * k * 1.25 * Theme.dpr / 1024)   // svg px per icon unit

    function play() {
        if (phase !== "waiting" || !introDone) return
        phase = "playing"
        Desktop.mark("splash play")
        starting()
        if (skipped) { out.start(); return }
        show.start()
    }
    onRevealedChanged: {
        if (revealed && intro && !introDone && !introAnim.running) introAnim.start()
        if (revealed && ready) play()
    }
    onReadyChanged: if (revealed && ready) play()
    onIntroDoneChanged: if (revealed && ready) play()
    // any key or press: straight to the way out
    function skip() {
        if (phase === "waiting") skipped = true
        if (phase !== "playing" || out.running) return
        show.stop()
        out.start()
    }
    function finish() {
        if (phase === "done") return
        phase = "done"
        visible = false
        if (ui) ui.scale = 1
        finished()
    }
    Keys.onPressed: function (e) { e.accepted = true; skip() }

    component Part: Image {
        required property string file
        required property rect box      // icon units (the svg's viewBox)
        x: box.x; y: box.y; width: box.width; height: box.height
        source: "assets/thalia/" + file + ".svg"
        sourceSize: Qt.size(Math.ceil(box.width * splash.res), Math.ceil(box.height * splash.res))
        smooth: true
        mipmap: !Theme.android
    }
    readonly property var brand: ({ c1: "#23285c", c2: "#0b0c1f", glow: Qt.vector4d(1.0, 0.878, 0.541, 0.10) })

    // what the stage comes out of (and the ui shows through once it's gone)
    Shield { onPressed: splash.skip() }
    Rectangle {
        id: dark
        anchors.fill: parent
        color: "black"
        opacity: splash.intro ? 1 : 0
    }

    ShaderEffect {
        id: bg
        anchors.fill: parent
        opacity: splash.intro ? 0 : 1
        property color c1: splash.brand.c1
        property color c2: splash.brand.c2
        property vector4d glow: splash.brand.glow
        property real part: 0
        fragmentShader: "qrc:/shaders/splash.frag.qsb"
    }

    Item {
        id: art
        x: splash.bx; y: splash.by
        width: 800; height: 480
        scale: splash.k
        transformOrigin: Item.TopLeft
        // the name, clipped at the icon's centre: it slides in behind the icon, all of it, and
        // never comes out the other side
        Item {
            id: nameClip
            x: 175
            opacity: splash.intro ? 0 : 1
            width: 1000
            height: 480
            clip: true
            Text {
                id: name
                x: 114
                y: 270.8 - baselineOffset
                text: "Thalia"
                color: "white"
                renderType: Text.CurveRendering
                font { family: Theme.display; weight: Font.Bold; pixelSize: 88; letterSpacing: -2 }
            }
        }

        Item {
            id: logo
            x: 55
            y: 118
            width: 240; height: width
            // the spotlight: from the top of the screen, follows the mask but never leans in with it
            Image {
                id: beam
                x: (parent.width - width) / 2
                y: -splash.by / splash.k - logo.y - 10
                width: height
                height: splash.height / splash.k + 20
                source: "assets/thalia/beam.svg"
                sourceSize: Qt.size(Math.ceil(splash.height * Theme.dpr), Math.ceil(splash.height * Theme.dpr))
                opacity: splash.intro ? 0 : 1
            }
            // the rise is an offset: the window may still be growing to full screen as it starts (windows)
            Item {
                id: lift
                width: parent.width; height: parent.height
                opacity: splash.intro ? 0 : 1
                Item {
                    id: zoom
                    anchors.fill: parent
                    Item {
                        width: 1024; height: 1024
                        scale: logo.width / 1024
                        transformOrigin: Item.TopLeft
                        Part { file: "mask"; box: Qt.rect(160, 260, 704, 660) }
                        // each eye closes into itself, then opens again as a happy arc in the same spot
                        Part { id: eyeL; file: "eye-left"; box: Qt.rect(278, 390, 200, 160) }
                        Part { id: eyeR; file: "eye-right"; box: Qt.rect(546, 390, 200, 160) }
                        Part { id: happyL; file: "eye-happy-left"; box: Qt.rect(278, 390, 200, 160); opacity: 0 }
                        Part { id: happyR; file: "eye-happy-right"; box: Qt.rect(546, 390, 200, 160); opacity: 0 }
                        Part { id: mouth; file: "mouth"; box: Qt.rect(350, 620, 324, 120) }
                        Part { id: laugh; file: "laugh"; box: Qt.rect(320, 606, 384, 204); opacity: 0; transformOrigin: Item.Top }
                    }
                }
            }
        }
    }

    ShaderEffect {
        id: light
        anchors.fill: parent
        opacity: splash.intro ? 0 : 1
        property color c1: splash.brand.c1
        property color c2: splash.brand.c2
        property vector4d glow: splash.brand.glow
        property real part: 1
        fragmentShader: "qrc:/shaders/splash.frag.qsb"
    }

    readonly property var glide: [0.5, 0.0, 0.1, 1.0, 1, 1]
    readonly property var rise: [0.16, 1.0, 0.3, 1.0, 1, 1]
    readonly property real riseBy: 70

    // the intro: the stage fades in over the black, the light comes on and the lockup rises into it, a breath
    SequentialAnimation {
        id: introAnim
        ParallelAnimation {
            OpacityAnimator { target: bg; from: 0; to: 1; duration: 700 * splash.slow; easing.type: Easing.InOutSine }
            OpacityAnimator { target: light; from: 0; to: 1; duration: 700 * splash.slow; easing.type: Easing.InOutSine }
            YAnimator { target: lift; from: splash.riseBy; to: 0; duration: 900 * splash.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: splash.rise }
            YAnimator { target: nameClip; from: splash.riseBy; to: 0; duration: 900 * splash.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: splash.rise }
            OpacityAnimator { target: lift; from: 0; to: 1; duration: 550 * splash.slow; easing.type: Easing.OutSine }
            // switched on, not faded: a first flicker, then full
            SequentialAnimation {
                PauseAnimation { duration: 180 * splash.slow }
                OpacityAnimator { target: beam; from: 0; to: 0.6; duration: 70 * splash.slow }
                OpacityAnimator { target: beam; from: 0.6; to: 0.2; duration: 80 * splash.slow }
                OpacityAnimator { target: beam; from: 0.2; to: 1; duration: 260 * splash.slow; easing.type: Easing.OutSine }
            }
            OpacityAnimator { target: nameClip; from: 0; to: 1; duration: 550 * splash.slow; easing.type: Easing.OutSine }
        }
        PauseAnimation { duration: 200 * splash.slow }
        onFinished: splash.introDone = true
    }

    ParallelAnimation {
        id: show
        // the icon to the middle; the name goes the other way, all of it in behind the icon
        XAnimator { target: logo; from: 55; to: 55 + splash.shift; duration: 1000 * splash.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: splash.glide }
        XAnimator { target: nameClip; from: 175; to: 175 + splash.shift; duration: 1000 * splash.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: splash.glide }
        XAnimator { target: name; from: 114; to: -name.width - 4; duration: 1000 * splash.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: splash.glide }
        // the laugh: eyes close into themselves and open as happy arcs, the mouth grows open
        // as the small smile goes. staggered, never two faces at once
        SequentialAnimation {
            PauseAnimation { duration: 1160 * splash.slow }
            ParallelAnimation {
                ScaleAnimator { target: eyeL; from: 1; to: 0.25; duration: 150 * splash.slow; easing.type: Easing.InQuad }
                ScaleAnimator { target: eyeR; from: 1; to: 0.25; duration: 150 * splash.slow; easing.type: Easing.InQuad }
                OpacityAnimator { target: eyeL; from: 1; to: 0; duration: 150 * splash.slow; easing.type: Easing.InQuad }
                OpacityAnimator { target: eyeR; from: 1; to: 0; duration: 150 * splash.slow; easing.type: Easing.InQuad }
                OpacityAnimator { target: mouth; from: 1; to: 0; duration: 120 * splash.slow; easing.type: Easing.InQuad }
                SequentialAnimation {
                    PauseAnimation { duration: 70 * splash.slow }
                    ParallelAnimation {
                        OpacityAnimator { target: laugh; from: 0; to: 1; duration: 140 * splash.slow }
                        ScaleAnimator { target: laugh; from: 0.45; to: 1; duration: 420 * splash.slow; easing.type: Easing.OutCubic }
                    }
                }
                SequentialAnimation {
                    PauseAnimation { duration: 130 * splash.slow }
                    ParallelAnimation {
                        OpacityAnimator { target: happyL; from: 0; to: 1; duration: 120 * splash.slow }
                        OpacityAnimator { target: happyR; from: 0; to: 1; duration: 120 * splash.slow }
                        ScaleAnimator { target: happyL; from: 0.4; to: 1; duration: 360 * splash.slow; easing.type: Easing.OutCubic }
                        ScaleAnimator { target: happyR; from: 0.4; to: 1; duration: 360 * splash.slow; easing.type: Easing.OutCubic }
                    }
                }
            }
        }
        // lean in, then all the way out to the middle as the stage lifts off the ui
        SequentialAnimation {
            PauseAnimation { duration: 1920 * splash.slow }
            ScaleAnimator { target: zoom; from: 1; to: 1.08; duration: 380 * splash.slow; easing.type: Easing.InOutSine }
            ScaleAnimator { target: zoom; from: 1.08; to: 0; duration: 640 * splash.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.6, 0.0, 0.4, 1.0, 1, 1] }
        }
        SequentialAnimation {
            PauseAnimation { duration: 2440 * splash.slow }
            ParallelAnimation {
                OpacityAnimator { target: beam; from: 1; to: 0; duration: 420 * splash.slow; easing.type: Easing.InOutSine }
                OpacityAnimator { target: bg; from: 1; to: 0; duration: 520 * splash.slow; easing.type: Easing.InOutSine }
                OpacityAnimator { target: light; from: 1; to: 0; duration: 520 * splash.slow; easing.type: Easing.InOutSine }
                OpacityAnimator { target: dark; to: 0; duration: 520 * splash.slow; easing.type: Easing.InOutSine }
                ScaleAnimator { target: splash.ui; from: 1.05; to: 1; duration: 720 * splash.slow; easing.type: Easing.OutCubic }
            }
        }
        onFinished: splash.finish()
    }

    // skipped: the same way out, quick
    ParallelAnimation {
        id: out
        ScaleAnimator { target: zoom; to: 0; duration: 300; easing.type: Easing.InCubic }
        OpacityAnimator { target: name; to: 0; duration: 150 }
        OpacityAnimator { target: beam; to: 0; duration: 220 }
        OpacityAnimator { target: bg; to: 0; duration: 300; easing.type: Easing.InOutSine }
        OpacityAnimator { target: light; to: 0; duration: 300; easing.type: Easing.InOutSine }
        OpacityAnimator { target: dark; to: 0; duration: 300; easing.type: Easing.InOutSine }
        ScaleAnimator { target: splash.ui; to: 1; duration: 300; easing.type: Easing.OutCubic }
        onFinished: splash.finish()
    }
}
