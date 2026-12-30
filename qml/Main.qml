import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: window
    width: 1120
    height: 740
    visible: true
    title: "FoundationDB Manager (Qt 6 / C++)"
    color: "#111318"

    property bool inputHex: false
    property bool snapshotRead: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // Top Connection Bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 56
            radius: 8
            color: "#1b1f27"
            border.color: "#2c3340"

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                Label {
                    text: "Cluster File:"
                    color: "#c8d0dc"
                    font.bold: true
                }

                TextField {
                    id: clusterField
                    Layout.fillWidth: true
                    text: defaultClusterFile
                    color: "#eef2f7"
                    background: Rectangle {
                        color: "#12151b"
                        radius: 6
                        border.color: "#363e4e"
                    }
                }

                Button {
                    text: fdbClient.connected ? "Reconnect" : "Connect"
                    enabled: !fdbClient.busy
                    onClicked: fdbClient.connectToCluster(clusterField.text)
                }

                Button {
                    text: "Status"
                    enabled: fdbClient.connected && !fdbClient.busy
                    onClicked: {
                        fdbClient.fetchClusterStatus()
                        statusDialog.open()
                    }
                }

                Button {
                    text: "Options"
                    onClicked: optionsDialog.open()
                }

                Button {
                    text: "Profiles"
                    onClicked: profilesDialog.open()
                }

                Button {
                    text: "Log"
                    onClicked: auditDialog.open()
                }

                Button {
                    text: "Batch (" + fdbClient.pendingBatchCount + ")"
                    onClicked: batchDialog.open()
                }

                Button {
                    text: "Export"
                    enabled: fdbClient.model.count > 0
                    onClicked: {
                        ioDialog.isImport = false
                        ioDialog.open()
                    }
                }

                Button {
                    text: "Import"
                    enabled: fdbClient.connected && !fdbClient.busy && !fdbClient.readOnly
                    onClicked: {
                        ioDialog.isImport = true
                        ioDialog.open()
                    }
                }

                CheckBox {
                    text: "Read-Only"
                    checked: fdbClient.readOnly
                    onToggled: fdbClient.readOnly = checked
                    palette.windowText: "#d8dee9"
                }

                CheckBox {
                    text: "System Keys"
                    checked: fdbClient.accessSystemKeys
                    onToggled: fdbClient.accessSystemKeys = checked
                    palette.windowText: "#d8dee9"
                }
            }
        }

        // Search / Range Bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            radius: 8
            color: "#1b1f27"
            border.color: "#2c3340"

            RowLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 8

                Label {
                    text: "Prefix:"
                    color: "#c8d0dc"
                }

                TextField {
                    id: prefixField
                    Layout.fillWidth: true
                    placeholderText: inputHex ? "e.g. 02 68 65 6c 6c 6f" : "UTF-8 or tuple e.g. (\"users\", 42)"
                    color: "#eef2f7"
                    background: Rectangle {
                        color: "#12151b"
                        radius: 6
                        border.color: "#363e4e"
                    }
                    onAccepted: if (fdbClient.connected) fdbClient.loadRange(prefixField.text, limitSpin.value, window.inputHex, window.snapshotRead)
                }

                Label {
                    text: "Limit:"
                    color: "#c8d0dc"
                }

                SpinBox {
                    id: limitSpin
                    from: 1
                    to: 5000
                    value: 100
                    editable: true
                }

                CheckBox {
                    text: "Hex"
                    checked: window.inputHex
                    onToggled: {
                        window.inputHex = checked
                        fdbClient.model.showHex = checked
                    }
                    palette.windowText: "#d8dee9"
                }

                CheckBox {
                    text: "Tuple"
                    checked: fdbClient.model.showTuple
                    onToggled: fdbClient.model.showTuple = checked
                    palette.windowText: "#d8dee9"
                }

                CheckBox {
                    text: "Snapshot"
                    checked: window.snapshotRead
                    onToggled: window.snapshotRead = checked
                    palette.windowText: "#d8dee9"
                }

                Button {
                    text: "Load Range"
                    enabled: fdbClient.connected && !fdbClient.busy
                    onClicked: fdbClient.loadRange(prefixField.text, limitSpin.value, window.inputHex, window.snapshotRead)
                }

                Button {
                    text: "Clear Range"
                    enabled: fdbClient.connected && !fdbClient.busy && !fdbClient.readOnly
                    onClicked: clearRangeDialog.open()
                }
            }
        }

        // Main Split Area: Key List + Editor
        SplitView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            orientation: Qt.Horizontal

            Rectangle {
                SplitView.preferredWidth: 680
                SplitView.minimumWidth: 320
                radius: 8
                color: "#1b1f27"
                border.color: "#2c3340"

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Label {
                            text: "Keys (" + fdbClient.model.count + (fdbClient.hasMore ? "+" : "") + ")"
                            color: "#9aa5b5"
                            font.bold: true
                        }

                        TextField {
                            Layout.fillWidth: true
                            placeholderText: "Filter loaded keys..."
                            color: "#eef2f7"
                            implicitHeight: 28
                            background: Rectangle {
                                color: "#12151b"
                                radius: 6
                                border.color: "#363e4e"
                            }
                            text: fdbClient.model.filterText
                            onTextEdited: fdbClient.model.filterText = text
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: 4
                        visible: fdbClient.model.detectedPrefixes.length > 0

                        Repeater {
                            model: fdbClient.model.detectedPrefixes
                            Button {
                                text: modelData
                                font.pixelSize: 11
                                implicitHeight: 24
                                onClicked: {
                                    prefixField.text = modelData
                                    fdbClient.loadRange(modelData, limitSpin.value, window.inputHex, window.snapshotRead)
                                }
                            }
                        }
                    }

                    ListView {
                        id: kvList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        model: fdbClient.model
                        spacing: 4

                        delegate: Rectangle {
                            width: kvList.width
                            height: 54
                            radius: 6
                            color: kvList.currentIndex === index ? "#2a3548" : "#141820"
                            border.color: kvList.currentIndex === index ? "#4d7cff" : "#252c38"

                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    kvList.currentIndex = index
                                    keyEditor.text = window.inputHex ? keyHex : keyText
                                    valueEditor.text = window.inputHex ? valueHex : valueText
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 2

                                Label {
                                    Layout.fillWidth: true
                                    text: keyText
                                    color: "#7cc4ff"
                                    font.family: "monospace"
                                    font.bold: true
                                    elide: Text.ElideRight
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: valueText + "  (" + valueSize + " B)"
                                    color: "#cbd3de"
                                    font.family: "monospace"
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        ScrollBar.vertical: ScrollBar {}
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Button {
                            text: "◀ Prev"
                            enabled: fdbClient.connected && !fdbClient.busy && fdbClient.canGoPrev
                            onClicked: fdbClient.loadPrevPage()
                        }

                        Label {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: "Page " + fdbClient.pageNumber
                            color: "#c8d0dc"
                        }

                        Button {
                            text: "Next ▶"
                            enabled: fdbClient.connected && !fdbClient.busy && fdbClient.hasMore
                            onClicked: fdbClient.loadNextPage()
                        }
                    }
                }
            }

            Rectangle {
                SplitView.fillWidth: true
                SplitView.minimumWidth: 280
                radius: 8
                color: "#1b1f27"
                border.color: "#2c3340"

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    Label {
                        text: "Key / Value Editor"
                        color: "#9aa5b5"
                        font.bold: true
                    }

                    Label { text: "Key:"; color: "#c8d0dc" }
                    TextField {
                        id: keyEditor
                        Layout.fillWidth: true
                        color: "#eef2f7"
                        font.family: "monospace"
                        background: Rectangle {
                            color: "#12151b"
                            radius: 6
                            border.color: "#363e4e"
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: "Value:"; color: "#c8d0dc" }
                        Item { Layout.fillWidth: true }
                        Button {
                            text: "Format JSON"
                            implicitHeight: 24
                            font.pixelSize: 11
                            enabled: valueEditor.text.trim().length > 0
                            onClicked: valueEditor.text = fdbClient.formatJson(valueEditor.text)
                        }
                    }
                    ScrollView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        TextArea {
                            id: valueEditor
                            color: "#eef2f7"
                            font.family: "monospace"
                            wrapMode: TextArea.WrapAnywhere
                            background: Rectangle {
                                color: "#12151b"
                                radius: 6
                                border.color: "#363e4e"
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Button {
                            text: "Save (Set)"
                            enabled: fdbClient.connected && !fdbClient.busy && !fdbClient.readOnly && keyEditor.text.length > 0
                            onClicked: fdbClient.setValue(keyEditor.text, valueEditor.text, window.inputHex)
                        }

                        Button {
                            text: "Delete"
                            enabled: fdbClient.connected && !fdbClient.busy && !fdbClient.readOnly && keyEditor.text.length > 0
                            onClicked: fdbClient.deleteKey(keyEditor.text, window.inputHex)
                        }

                        Button {
                            text: "Copy Key"
                            enabled: keyEditor.text.length > 0
                            onClicked: fdbClient.copyToClipboard(keyEditor.text)
                        }

                        Button {
                            text: "Copy Value"
                            enabled: valueEditor.text.length > 0
                            onClicked: fdbClient.copyToClipboard(valueEditor.text)
                        }

                        Item { Layout.fillWidth: true }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Label { text: "Atomic Op:"; color: "#c8d0dc" }

                        ComboBox {
                            id: atomicOpCombo
                            model: ["add", "bit_and", "bit_or", "bit_xor", "max", "min"]
                        }

                        Button {
                            text: "Apply Atomic"
                            enabled: fdbClient.connected && !fdbClient.busy && !fdbClient.readOnly && keyEditor.text.length > 0
                            onClicked: fdbClient.atomicOp(keyEditor.text, valueEditor.text, atomicOpCombo.currentText, window.inputHex)
                        }

                        Button {
                            text: "+ Queue Set"
                            enabled: keyEditor.text.length > 0
                            onClicked: fdbClient.queueSet(keyEditor.text, valueEditor.text, window.inputHex)
                        }

                        Button {
                            text: "+ Queue Del"
                            enabled: keyEditor.text.length > 0
                            onClicked: fdbClient.queueDelete(keyEditor.text, window.inputHex)
                        }

                        Item { Layout.fillWidth: true }
                    }
                }
            }
        }

        // Status Bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            radius: 6
            color: "#1b1f27"
            border.color: "#2c3340"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 10

                Rectangle {
                    width: 10
                    height: 10
                    radius: 5
                    color: fdbClient.connected ? "#38c172" : "#e3342f"
                }

                Label {
                    Layout.fillWidth: true
                    text: fdbClient.statusMessage
                    color: "#c8d0dc"
                    elide: Text.ElideRight
                }

                BusyIndicator {
                    running: fdbClient.busy
                    visible: fdbClient.busy
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                }
            }
        }
    }

    Dialog {
        id: batchDialog
        title: "Batch Transaction (" + fdbClient.pendingBatchCount + " ops)"
        width: 560
        height: 400
        modal: true
        anchors.centerIn: parent
        standardButtons: Dialog.Close

        contentItem: ColumnLayout {
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Button {
                    text: "Commit Batch"
                    enabled: fdbClient.connected && !fdbClient.busy && !fdbClient.readOnly && fdbClient.pendingBatchCount > 0
                    onClicked: {
                        fdbClient.commitBatch()
                        batchDialog.close()
                    }
                }

                Button {
                    text: "Clear Queue"
                    enabled: fdbClient.pendingBatchCount > 0
                    onClicked: fdbClient.clearBatch()
                }

                Item { Layout.fillWidth: true }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: fdbClient.pendingBatchPreview

                delegate: Rectangle {
                    width: ListView.view.width
                    height: 30
                    radius: 4
                    color: "#141820"
                    border.color: "#252c38"

                    Label {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        verticalAlignment: Text.AlignVCenter
                        text: modelData
                        color: "#c8d0dc"
                        font.family: "monospace"
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                }

                ScrollBar.vertical: ScrollBar {}
            }
        }
    }

    Dialog {
        id: auditDialog
        title: "Audit Log (" + fdbClient.auditLog.length + ")"
        width: 560
        height: 400
        modal: true
        anchors.centerIn: parent
        standardButtons: Dialog.Close

        contentItem: ColumnLayout {
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                Button {
                    text: "Clear Log"
                    enabled: fdbClient.auditLog.length > 0
                    onClicked: fdbClient.clearAuditLog()
                }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: fdbClient.auditLog

                delegate: Rectangle {
                    width: ListView.view.width
                    height: 30
                    radius: 4
                    color: "#141820"
                    border.color: "#252c38"

                    Label {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        verticalAlignment: Text.AlignVCenter
                        text: modelData
                        color: "#c8d0dc"
                        font.family: "monospace"
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                }

                ScrollBar.vertical: ScrollBar {}
            }
        }
    }

    Dialog {
        id: profilesDialog
        title: "Connection Profiles"
        width: 480
        height: 360
        modal: true
        anchors.centerIn: parent
        standardButtons: Dialog.Close

        contentItem: ColumnLayout {
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                TextField {
                    id: profileNameField
                    Layout.fillWidth: true
                    placeholderText: "Profile name (e.g. local, staging, prod)"
                    color: "#eef2f7"
                    background: Rectangle {
                        color: "#12151b"
                        radius: 6
                        border.color: "#363e4e"
                    }
                }

                Button {
                    text: "Save Current"
                    enabled: profileNameField.text.trim().length > 0
                    onClicked: {
                        fdbClient.saveProfile(profileNameField.text, clusterField.text)
                        profileNameField.text = ""
                    }
                }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: fdbClient.profileNames

                delegate: Rectangle {
                    width: ListView.view.width
                    height: 40
                    radius: 6
                    color: "#141820"
                    border.color: "#252c38"

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 6

                        Label {
                            Layout.fillWidth: true
                            text: modelData
                            color: "#eef2f7"
                            font.bold: true
                        }

                        Button {
                            text: "Load"
                            onClicked: {
                                var cf = fdbClient.loadProfile(modelData)
                                if (cf.length > 0) clusterField.text = cf
                                profilesDialog.close()
                            }
                        }

                        Button {
                            text: "Delete"
                            onClicked: fdbClient.deleteProfile(modelData)
                        }
                    }
                }

                ScrollBar.vertical: ScrollBar {}
            }
        }
    }

    Dialog {
        id: ioDialog
        property bool isImport: false
        title: isImport ? "Import JSON" : "Export Current Keys to JSON"
        width: 520
        modal: true
        anchors.centerIn: parent
        standardButtons: Dialog.Ok | Dialog.Cancel

        contentItem: ColumnLayout {
            spacing: 8
            Label {
                text: ioDialog.isImport ? "JSON file path to import:" : "Destination JSON file path:"
                color: "#c8d0dc"
            }
            TextField {
                id: ioPathField
                Layout.fillWidth: true
                text: "/home/user1/Downloads/Projects/fdbmanager/export.json"
                color: "#eef2f7"
                font.family: "monospace"
                background: Rectangle {
                    color: "#12151b"
                    radius: 6
                    border.color: "#363e4e"
                }
            }
        }

        onAccepted: {
            if (isImport) {
                fdbClient.importFromJson(ioPathField.text)
            } else {
                fdbClient.exportCurrentToJson(ioPathField.text)
            }
        }
    }

    Dialog {
        id: clearRangeDialog
        title: "Confirm Clear Range"
        width: 440
        modal: true
        anchors.centerIn: parent
        standardButtons: Dialog.Yes | Dialog.No

        contentItem: Label {
            text: prefixField.text.length > 0
                  ? ("Delete ALL keys starting with prefix:\n\"" + prefixField.text + "\" ?")
                  : "WARNING: Prefix is empty!\nDelete ALL keys in the selected keyspace?"
            color: "#eef2f7"
            wrapMode: Text.WordWrap
        }

        onAccepted: fdbClient.clearRange(prefixField.text, window.inputHex)
    }

    Dialog {
        id: optionsDialog
        title: "Transaction Options"
        width: 420
        modal: true
        anchors.centerIn: parent
        standardButtons: Dialog.Ok

        contentItem: GridLayout {
            columns: 2
            rowSpacing: 10
            columnSpacing: 12

            Label { text: "Timeout (ms):"; color: "#c8d0dc" }
            SpinBox {
                Layout.fillWidth: true
                from: 100
                to: 120000
                stepSize: 500
                editable: true
                value: fdbClient.timeoutMs
                onValueModified: fdbClient.timeoutMs = value
            }

            Label { text: "Retry Limit:"; color: "#c8d0dc" }
            SpinBox {
                Layout.fillWidth: true
                from: 0
                to: 100
                editable: true
                value: fdbClient.retryLimit
                onValueModified: fdbClient.retryLimit = value
            }

            Label { text: "Size Limit (bytes, 0=default):"; color: "#c8d0dc" }
            SpinBox {
                Layout.fillWidth: true
                from: 0
                to: 10000000
                stepSize: 1024
                editable: true
                value: fdbClient.sizeLimitBytes
                onValueModified: fdbClient.sizeLimitBytes = value
            }

            Label { text: "Location Cache Size:"; color: "#c8d0dc" }
            SpinBox {
                Layout.fillWidth: true
                from: 1000
                to: 10000000
                stepSize: 10000
                editable: true
                value: fdbClient.locationCacheSize
                onValueModified: fdbClient.locationCacheSize = value
            }

            Label { text: "Max Watches:"; color: "#c8d0dc" }
            SpinBox {
                Layout.fillWidth: true
                from: 1
                to: 1000000
                stepSize: 1000
                editable: true
                value: fdbClient.maxWatches
                onValueModified: fdbClient.maxWatches = value
            }
        }
    }

    Dialog {
        id: statusDialog
        title: "Cluster Status Dashboard"
        width: 820
        height: 580
        modal: true
        anchors.centerIn: parent
        standardButtons: Dialog.Close

        property bool showRawJson: false
        property bool autoRefresh: false

        Timer {
            interval: 5000
            repeat: true
            running: statusDialog.visible && statusDialog.autoRefresh && fdbClient.connected
            onTriggered: fdbClient.fetchClusterStatus()
        }

        contentItem: ColumnLayout {
            spacing: 10

            // Summary Cards Grid
            GridLayout {
                Layout.fillWidth: true
                columns: 4
                rowSpacing: 8
                columnSpacing: 8
                visible: !!fdbClient.clusterSummary.valid

                Repeater {
                    model: [
                        { label: "Health", value: (fdbClient.clusterSummary.healthy ? "Healthy" : (fdbClient.clusterSummary.available ? "Available (Issues)" : "Unavailable")) },
                        { label: "Processes / Machines", value: fdbClient.clusterSummary.processes + " / " + fdbClient.clusterSummary.machines },
                        { label: "Coordinators", value: String(fdbClient.clusterSummary.coordinators) },
                        { label: "Config", value: fdbClient.clusterSummary.redundancyMode + " / " + fdbClient.clusterSummary.storageEngine },
                        { label: "KV Size", value: Number(fdbClient.clusterSummary.kvMB || 0).toFixed(2) + " MB" },
                        { label: "Disk Used", value: Number(fdbClient.clusterSummary.diskMB || 0).toFixed(1) + " MB" },
                        { label: "Reads / Writes (Hz)", value: Number(fdbClient.clusterSummary.readHz || 0).toFixed(1) + " / " + Number(fdbClient.clusterSummary.writeHz || 0).toFixed(1) },
                        { label: "Tx Start / Commit (Hz)", value: Number(fdbClient.clusterSummary.txStartedHz || 0).toFixed(1) + " / " + Number(fdbClient.clusterSummary.txCommittedHz || 0).toFixed(1) }
                    ]

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 60
                        radius: 6
                        color: "#1b1f27"
                        border.color: "#2c3340"

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 2

                            Label {
                                text: modelData.label
                                color: "#9aa5b5"
                                font.pixelSize: 11
                            }
                            Label {
                                text: modelData.value
                                color: "#eef2f7"
                                font.bold: true
                                font.pixelSize: 13
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                CheckBox {
                    text: "Show Raw JSON"
                    checked: statusDialog.showRawJson
                    onToggled: statusDialog.showRawJson = checked
                    palette.windowText: "#d8dee9"
                }
                CheckBox {
                    text: "Auto-Refresh (5s)"
                    checked: statusDialog.autoRefresh
                    onToggled: statusDialog.autoRefresh = checked
                    palette.windowText: "#d8dee9"
                }
                Item { Layout.fillWidth: true }
                Button {
                    text: "Refresh"
                    onClicked: fdbClient.fetchClusterStatus()
                }
            }

            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                visible: statusDialog.showRawJson || !fdbClient.clusterSummary.valid

                TextArea {
                    readOnly: true
                    text: fdbClient.clusterStatusJson.length > 0
                          ? fdbClient.clusterStatusJson
                          : "Loading cluster status..."
                    font.family: "monospace"
                    color: "#eef2f7"
                    wrapMode: TextArea.WrapAnywhere
                    background: Rectangle {
                        color: "#12151b"
                    }
                }
            }
        }
    }
}
