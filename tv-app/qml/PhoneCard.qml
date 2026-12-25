import QtQuick

// the phone app on the tv's side: its address (with a qr code) until a first phone is connected, and
// the code a new phone asks for
Item {
    id: card
    readonly property real u: Theme.u
    property bool room: true              // nothing plays
    property string url: ""
    property string svg: ""
    property int phones: -1               // -1: not known yet (or no phone app here)
    property string code: ""

    function ask() {
        Api.call("remote.info", {}, function (ok, d) {
            if (!ok || !d.on) { card.phones = -1; return }
            card.url = d.url || ""; card.svg = d.svg || ""; card.phones = d.phones || 0
        })
    }
    function show(c) { code = c; codeTimer.restart() }
    function paired() { code = ""; phones = Math.max(1, phones); ask() }
    Component.onCompleted: ask()
    Timer { interval: 8000; repeat: true; running: card.phones < 1 || !card.url; onTriggered: card.ask() }
    Timer { id: codeTimer; interval: 180000; onTriggered: card.code = "" }

    Rectangle {
        visible: card.phones === 0 && card.url !== "" && card.room && !card.code
        anchors { right: parent.right; bottom: parent.bottom; margins: 48 * card.u }
        width: 330 * card.u; height: col.height + 52 * card.u; radius: 34 * card.u
        color: "#1c1c22"; border { width: 1; color: Qt.rgba(1, 1, 1, 0.14) }
        Column {
            id: col
            anchors.centerIn: parent
            width: parent.width - 52 * card.u
            spacing: 14 * card.u
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 216 * card.u; height: width; radius: 20 * card.u; color: "white"
                Image {
                    anchors { fill: parent; margins: 8 * card.u }
                    source: card.svg ? "data:image/svg+xml;base64," + Qt.btoa(card.svg) : ""
                    sourceSize { width: width; height: height }
                }
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                text: qsTr("Use your phone as the remote"); color: Theme.fg
                font { family: Theme.display; pixelSize: 27 * card.u; weight: Font.DemiBold }
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                text: card.url; color: Theme.fg2
                font { family: Theme.text; pixelSize: 22 * card.u }
            }
        }
    }

    Rectangle {
        visible: card.code !== ""
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.8)
        Column {
            anchors.centerIn: parent
            spacing: 26 * card.u
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Type this on your phone"); color: Theme.fg
                font { family: Theme.display; pixelSize: 48 * card.u; weight: Font.DemiBold }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 22 * card.u
                Repeater {
                    model: card.code.split("")
                    Rectangle {
                        required property string modelData
                        width: 132 * card.u; height: 172 * card.u; radius: 30 * card.u; color: "#26262e"
                        Text { anchors.centerIn: parent; text: parent.modelData; color: "white"; font { family: Theme.display; pixelSize: 104 * card.u; weight: Font.Bold } }
                    }
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Not you? Ignore it, it goes away by itself."); color: Theme.fg2
                font { family: Theme.text; pixelSize: 26 * card.u }
            }
        }
    }
}
