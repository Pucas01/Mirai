import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.Pipewire
import "./DivaPaint.js" as DivaPaint

Window {
    id: phonePopup
    property bool isOpen: false
    property string state: "offline"
    property string model: ""
    property int battery: -1
    property bool charging: false
    property bool audioOn: false
    property bool filesOn: false
    property real tempC: 0
    property string hosts: ""
    property bool editing: false
    flags: Qt.Popup | Qt.FramelessWindowHint | Qt.NoDropShadowWindowHint
    color: "transparent"
    width: 280
    readonly property int baseHeight: 60 + (state === "connected" ? 30 : 0) + 8 + 52 + 12
    height: baseHeight + 36 + 44
    visible: false

    PwObjectTracker { objects: Pipewire.nodes.values }

    readonly property var audioNode: Pipewire.ready
        ? Pipewire.nodes.values.find(function(n) {
            return n.isStream && (n.type & PwNodeType.AudioOutStream)
                && n.properties["application.name"] === "scrcpy"
        }) : undefined
    readonly property bool hasAudio: audioNode !== undefined && audioNode !== null && audioNode.audio !== null

    component VolumeSlider: Item {
        id: volSlider
        property real value: 0
        readonly property bool hovered: sliderArea.containsMouse || sliderArea.pressed
        signal moved(real v)
        height: 20

        Rectangle {
            id: sliderTrack
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            height: 5; radius: 2.5
            color: "#1c1c1c"
            border.color: "#333333"; border.width: 1

            Rectangle {
                id: sliderFill
                width: sliderTrack.width * Math.max(0, Math.min(1, volSlider.value))
                height: parent.height; radius: parent.radius
                color: "#39c5bb"
                Behavior on width { NumberAnimation { duration: 60 } }

                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: "#39c5bb"
                    shadowBlur: volSlider.hovered ? 0.7 : 0.4
                    shadowOpacity: volSlider.hovered ? 0.85 : 0.45
                    shadowHorizontalOffset: 0
                    shadowVerticalOffset: 0
                    blurMax: volSlider.hovered ? 20 : 10
                    autoPaddingEnabled: true
                }
            }

            Rectangle {
                x: sliderFill.width - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: 11; height: 11; radius: 5.5
                color: "#ffffff"
                border.color: "#39c5bb"; border.width: 1.5
                scale: volSlider.hovered ? 1.0 : 0.0
                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
            }
        }

        MouseArea {
            id: sliderArea
            anchors { fill: parent; margins: -4 }
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => volSlider.moved(Math.max(0, Math.min(1, mouse.x / width)))
            onPositionChanged: mouse => { if (pressed) volSlider.moved(Math.max(0, Math.min(1, mouse.x / width))) }
            onWheel: wheel => volSlider.moved(Math.max(0, Math.min(1, volSlider.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))))
        }
    }

    signal castClicked()
    signal audioClicked()
    signal filesClicked()
    signal hostsSaved(string hosts)

    function open(x, y) {
        phonePopup.x = x
        phonePopup.y = y
        isOpen = false
        editing = false
        visible = true
        phoneOpenTimer.start()
    }

    function closePopup() {
        isOpen = false
        phoneCloseTimer.start()
    }

    onClosing: close => { if (isOpen) { close.accepted = false; closePopup() } }

    Timer { id: phoneOpenTimer; interval: 10; onTriggered: phonePopup.isOpen = true }
    Timer { id: phoneCloseTimer; interval: 220; onTriggered: phonePopup.visible = false }

    readonly property string stateLabel: state === "connected" ? "Connected"
        : (state === "reachable" ? "On network, adb off" : "Not reachable")
    readonly property color stateColor: state === "connected" ? "#39c5bb"
        : (state === "reachable" ? "#e0b050" : "#777777")

    PopupCard {
        id: phoneRect
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: phonePopup.baseHeight + volWrap.height + editWrap.height

        opacity: phonePopup.isOpen ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        property real scaleVal: phonePopup.isOpen ? 1.0 : 0.88
        Behavior on scaleVal { NumberAnimation { duration: 200; easing.type: Easing.OutBack; easing.overshoot: 0.35 } }

        property real slideY: phonePopup.isOpen ? 0 : -8
        Behavior on slideY { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        transform: [
            Scale { origin.x: phoneRect.width / 2; origin.y: 0; xScale: phoneRect.scaleVal; yScale: phoneRect.scaleVal },
            Translate { y: phoneRect.slideY }
        ]

        Column {
            anchors { fill: parent; margins: 1 }
            spacing: 0

            Item {
                width: parent.width
                height: 60

                Text {
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 14 }
                    text: "󰄜"
                    color: phonePopup.stateColor
                    font.pixelSize: 22
                }

                Column {
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 46 }
                    spacing: 2

                    Text {
                        text: phonePopup.model !== "" ? phonePopup.model : "Phone"
                        color: "#e0e0e0"
                        font.pixelSize: 15; font.family: "monospace"
                    }

                    Text {
                        text: phonePopup.stateLabel
                        color: phonePopup.stateColor
                        font.pixelSize: 10; font.family: "monospace"
                    }
                }
            }

            Item {
                visible: phonePopup.state === "connected"
                width: parent.width
                height: visible ? 30 : 0

                Text {
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 14 }
                    text: (phonePopup.charging ? "󰂄 " : "󰁹 ") + phonePopup.battery + "%"
                          + (phonePopup.charging ? "  charging" : "")
                          + "   " + phonePopup.tempC.toFixed(1) + "°C"
                    color: phonePopup.charging ? "#39c5bb" : (phonePopup.battery <= 15 ? "#ff6b6b" : "#999999")
                    font.pixelSize: 11; font.family: "monospace"
                }
            }

            Item { width: 1; height: 8 }

            Row {
                anchors { horizontalCenter: parent.horizontalCenter }
                spacing: 6

                Repeater {
                    model: [
                        { glyph: "󰍹", label: "Mirror", act: "cast" },
                        { glyph: "󰋋", label: "Audio", act: "audio" },
                        { glyph: "󰉋", label: "Files", act: "files" },
                        { glyph: "󰏫", label: "Settings", act: "settings" }
                    ]

                    delegate: Item {
                        id: actBtn
                        required property var modelData
                        property bool active: (modelData.act === "settings" && phonePopup.editing) || (modelData.act === "audio" && phonePopup.audioOn) || (modelData.act === "files" && phonePopup.filesOn)
                        width: 62; height: 52

                        Canvas {
                            id: actCanvas
                            anchors.fill: parent
                            property real hp: 0.0
                            property real mx: 0.5
                            property real my: 0.5
                            Behavior on hp { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            Behavior on mx { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                            Behavior on my { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                            onHpChanged: requestPaint()
                            onMxChanged: requestPaint()
                            onMyChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            Connections {
                                target: actBtn
                                function onActiveChanged() { actCanvas.requestPaint() }
                            }
                            onPaint: DivaPaint.paintFacetPill(actCanvas, actBtn.active ? 1.0 : actCanvas.hp, 6)
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: actBtn.modelData.glyph
                                color: actBtn.active || actArea.containsMouse ? "#ffffff" : "#999999"
                                font.pixelSize: 15
                                Behavior on color { ColorAnimation { duration: 100 } }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: actBtn.modelData.label
                                color: actBtn.active || actArea.containsMouse ? "#ffffff" : "#888888"
                                font.pixelSize: 9; font.family: "monospace"
                                Behavior on color { ColorAnimation { duration: 100 } }
                            }
                        }

                        MouseArea {
                            id: actArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onContainsMouseChanged: actCanvas.hp = containsMouse ? 1.0 : 0.0
                            onPositionChanged: mouse => {
                                actCanvas.mx = Math.max(0, Math.min(1, mouse.x / width))
                                actCanvas.my = Math.max(0, Math.min(1, mouse.y / height))
                            }
                            onClicked: {
                                var a = actBtn.modelData.act
                                if (a === "cast") { phonePopup.castClicked(); phonePopup.closePopup() }
                                else if (a === "audio") { phonePopup.audioClicked(); phonePopup.closePopup() }
                                else if (a === "files") { phonePopup.filesClicked(); phonePopup.closePopup() }
                                else { phonePopup.editing = !phonePopup.editing; if (phonePopup.editing) hostsInput.forceActiveFocus() }
                            }
                        }
                    }
                }
            }

            Item {
                id: volWrap
                width: parent.width
                height: phonePopup.hasAudio ? 36 : 0
                clip: true
                Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                Row {
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 14 }
                    spacing: 10
                    opacity: phonePopup.hasAudio ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: phonePopup.hasAudio && phonePopup.audioNode.audio.muted ? "󰝟" : "󰕾"
                        color: "#999999"
                        font.pixelSize: 15
                    }

                    VolumeSlider {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 15 - 34 - 20
                        value: phonePopup.hasAudio ? phonePopup.audioNode.audio.volume : 0
                        onMoved: v => { if (phonePopup.hasAudio) phonePopup.audioNode.audio.volume = v }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        horizontalAlignment: Text.AlignRight
                        text: phonePopup.hasAudio ? Math.round(phonePopup.audioNode.audio.volume * 100) + "%" : ""
                        color: "#666666"
                        font.pixelSize: 9; font.family: "monospace"
                    }
                }
            }

            Item {
                id: editWrap
                width: parent.width
                height: phonePopup.editing ? 44 : 0
                clip: true
                Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                Item {
                    anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 14; rightMargin: 14; topMargin: 4 }
                    height: 36
                    opacity: phonePopup.editing ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                    Canvas {
                        id: editCanvas
                        anchors.fill: parent
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onPaint: {
                            var ctx = getContext("2d")
                            var w = width, h = height, cut = 10
                            ctx.clearRect(0, 0, w, h)
                            if (w <= 0 || h <= 0) return
                            function drawShape() {
                                ctx.beginPath()
                                ctx.moveTo(cut, 0); ctx.lineTo(w, 0)
                                ctx.lineTo(w, h); ctx.lineTo(0, h)
                                ctx.lineTo(0, cut); ctx.closePath()
                            }
                            drawShape()
                            var base = ctx.createLinearGradient(0, 0, 0, h)
                            base.addColorStop(0, "#242424"); base.addColorStop(1.0, "#1a1a1a")
                            ctx.fillStyle = base; ctx.fill()
                            drawShape()
                            ctx.strokeStyle = "#39c5bb"
                            ctx.lineWidth = 1
                            ctx.stroke()
                        }
                    }


                Item {
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 8; rightMargin: 8 }
                    height: 24

                    TextInput {
                        id: hostsInput
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        verticalAlignment: TextInput.AlignVCenter
                        text: phonePopup.hosts
                        color: "#e0e0e0"
                        selectionColor: "#39c5bb"
                        font.pixelSize: 11; font.family: "monospace"
                        clip: true
                        onAccepted: {
                            phonePopup.hostsSaved(text.trim())
                            phonePopup.editing = false
                        }
                        Keys.onEscapePressed: phonePopup.editing = false
                    }
                }
                }
            }
        }
    }
}
