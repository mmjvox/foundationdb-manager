import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: window
    width: 1280
    height: 800
    minimumWidth: 980
    minimumHeight: 640
    visible: true
    title: "FoundationDB Studio v" + appVersion
    color: "#0d1117"

    property int currentTab: 0 // 0: Explorer, 1: Cluster, 2: Batch, 3: Audit, 4: Settings
    property bool inputHex: false
    property bool snapshotRead: true
    property bool autoRefreshStatus: false
    property bool syncingSelection: false
    property string selectedKeyHex: ""
    property string selectedValueHex: ""
    property bool useRocksDb: false
    readonly property var activeClient: (useRocksDb && hasRocksDb) ? rocksDbClient : fdbClient

    Component.onCompleted: {
        if (fdbClient.autoConnect && clusterField.text.trim().length > 0) {
            fdbClient.connectToCluster(clusterField.text)
        }
    }

    function syncEditorFromRow(row) {
        if (row < 0 || row >= window.activeClient.model.count) return
        var item = window.activeClient.model.getRow(row)
        if (!item || item.keyText === undefined) return
        syncingSelection = true
        keyEditor.text = window.inputHex ? item.keyHex : item.keyText
        valueEditor.text = window.inputHex ? item.valueHex : item.valueText
        selectedKeyHex = item.keyHex || ""
        selectedValueHex = item.valueHex || ""
        syncingSelection = false
    }

    function triggerLoadRange() {
        if (window.activeClient.connected && !window.activeClient.busy) {
            window.activeClient.loadRange(prefixField.text, limitSpin.value, window.inputHex, window.snapshotRead)
        }
    }

    // Keyboard Shortcuts
    Shortcut {
        sequences: ["Ctrl+R", "F5"]
        onActivated: window.triggerLoadRange()
    }
    Shortcut {
        sequence: "Ctrl+F"
        onActivated: {
            window.currentTab = 0
            filterField.forceActiveFocus()
        }
    }
    Shortcut {
        sequence: "Ctrl+N"
        onActivated: {
            window.currentTab = 0
            kvList.currentIndex = -1
            keyEditor.text = ""
            valueEditor.text = ""
            keyEditor.forceActiveFocus()
        }
    }
    Shortcut {
        sequence: "Ctrl+S"
        onActivated: {
            if (window.currentTab === 0 && fdbClient.connected && !fdbClient.busy && !fdbClient.readOnly && keyEditor.text.length > 0) {
                fdbClient.setValue(keyEditor.text, valueEditor.text, window.inputHex)
            }
        }
    }

    // Live auto-refresh timer for Cluster Dashboard
    Timer {
        interval: 5000
        repeat: true
        running: window.currentTab === 1 && window.autoRefreshStatus && fdbClient.connected
        onTriggered: fdbClient.fetchClusterStatus()
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ==========================================
        // TOP HEADER BAR
        // ==========================================
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 54
            color: "#131822"

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: "#222b3a"
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 12

                // App Brand
                RowLayout {
                    spacing: 9

                    Rectangle {
                        width: 30
                        height: 30
                        radius: 7
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#3b82f6" }
                            GradientStop { position: 1.0; color: "#1d4ed8" }
                        }

                        Label {
                            anchors.centerIn: parent
                            text: "FDB"
                            color: "#ffffff"
                            font.pixelSize: 10
                            font.weight: Font.Black
                        }
                    }

                    ColumnLayout {
                        spacing: 0
                        Label {
                            text: "FoundationDB"
                            color: "#f1f5f9"
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }
                        Label {
                            text: "Manager Studio"
                            color: "#64748b"
                            font.pixelSize: 10
                        }
                    }
                }

                Rectangle { width: 1; height: 24; color: "#222b3a"; Layout.leftMargin: 4; Layout.rightMargin: 4 }

                // Backend Selector (compact badge without dropdown arrow)
                AppComboBox {
                    id: backendCombo
                    visible: hasRocksDb
                    implicitWidth: 82
                    indicator: Item { width: 0; height: 0 }
                    model: ["FDB", "RocksDB"]
                    onCurrentTextChanged: window.useRocksDb = (currentText === "RocksDB")

                    popup.width: 112

                    delegate: ItemDelegate {
                        width: ListView.view ? ListView.view.width : 104
                        height: 30
                        leftPadding: 8
                        rightPadding: 8
                        topPadding: 0
                        bottomPadding: 0
                        highlighted: backendCombo.highlightedIndex === index

                        contentItem: RowLayout {
                            spacing: 7
                            Rectangle {
                                Layout.alignment: Qt.AlignVCenter
                                width: 18
                                height: 18
                                radius: 4
                                color: modelData === "FDB" ? "#2563eb" : "#d97706"
                                Label {
                                    anchors.centerIn: parent
                                    text: modelData === "FDB" ? "F" : "R"
                                    color: "#ffffff"
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                            }
                            Label {
                                Layout.alignment: Qt.AlignVCenter
                                text: modelData
                                color: highlighted ? "#ffffff" : "#e2e8f0"
                                font.pixelSize: 11
                                font.bold: true
                                verticalAlignment: Text.AlignVCenter
                            }
                            Item { Layout.fillWidth: true }
                        }

                        background: Rectangle {
                            color: highlighted ? "#1e293b" : "transparent"
                            radius: 4
                        }
                    }

                    contentItem: RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 7
                        anchors.rightMargin: 7
                        spacing: 5
                        Rectangle {
                            Layout.alignment: Qt.AlignVCenter
                            width: 18
                            height: 18
                            radius: 4
                            color: backendCombo.currentText === "FDB" ? "#2563eb" : "#d97706"
                            Label {
                                anchors.centerIn: parent
                                text: backendCombo.currentText === "FDB" ? "F" : "R"
                                color: "#ffffff"
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            text: backendCombo.displayText
                            font.pixelSize: 11
                            font.bold: true
                            color: "#f1f5f9"
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }
                    }
                }

                // Connection Status Badge
                StatusBadge {
                    text: window.activeClient.connected ? "CONNECTED" : "DISCONNECTED"
                    tone: window.activeClient.connected ? "green" : "red"
                }

                // Cluster File Input
                AppTextField {
                    id: clusterField
                    Layout.fillWidth: true
                    Layout.maximumWidth: 460
                    text: fdbClient.lastClusterFile.length > 0 ? fdbClient.lastClusterFile : defaultClusterFile
                    monospace: true
                    clearable: true
                    placeholderText: window.useRocksDb ? "/path/to/rocksdb_dir" : "/path/to/fdb.cluster or desc:id@host:port"
                    onAccepted: if (!window.activeClient.busy) window.activeClient.connectToCluster(clusterField.text)
                }

                AppButton {
                    text: window.activeClient.connected ? "Reconnect" : "Connect"
                    variant: window.activeClient.connected ? "secondary" : "primary"
                    enabled: !window.activeClient.busy && clusterField.text.trim().length > 0
                    tooltipText: window.useRocksDb ? "Open RocksDB directory" : "Connect to FoundationDB cluster file or connection string"
                    onClicked: window.activeClient.connectToCluster(clusterField.text)
                }

                Item { Layout.fillWidth: true }

                // Safety & Data Toggles
                AppToggle {
                    text: "Read-Only"
                    checked: window.activeClient.readOnly
                    accentColor: "#f59e0b"
                    tooltipText: "Safety lock: prevents writes, deletes, atomic mutations, and range clears"
                    onToggled: window.activeClient.readOnly = checked
                }

                AppToggle {
                    text: "System Keys"
                    checked: fdbClient.accessSystemKeys
                    accentColor: "#8b5cf6"
                    tooltipText: "Allow access to \\xff system keyspace"
                    onToggled: fdbClient.accessSystemKeys = checked
                }

                Rectangle { width: 1; height: 24; color: "#222b3a" }

                AppButton {
                    text: "Export"
                    compact: true
                    enabled: fdbClient.model.totalCount > 0
                    tooltipText: "Export loaded keys to lossless hex JSON"
                    onClicked: {
                        ioDialog.isImport = false
                        ioDialog.open()
                    }
                }

                AppButton {
                    text: "Import"
                    compact: true
                    enabled: fdbClient.connected && !fdbClient.busy && !fdbClient.readOnly
                    tooltipText: fdbClient.readOnly ? "Disable Read-Only to import JSON" : "Import keys atomically from JSON"
                    onClicked: {
                        ioDialog.isImport = true
                        ioDialog.open()
                    }
                }
            }
        }

        // ==========================================
        // MAIN BODY: SIDEBAR + ACTIVE WORKSPACE
        // ==========================================
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Left Navigation Sidebar
            Rectangle {
                Layout.preferredWidth: 196
                Layout.fillHeight: true
                color: "#131822"

                Rectangle {
                    anchors.right: parent.right
                    width: 1
                    height: parent.height
                    color: "#222b3a"
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4

                    Label {
                        text: "WORKSPACE"
                        color: "#64748b"
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        Layout.leftMargin: 8
                        Layout.topMargin: 4
                        Layout.bottomMargin: 4
                    }

                    Repeater {
                        model: [
                            { idx: 0, icon: "⊞", title: "Data Explorer", badge: fdbClient.model.totalCount > 0 ? String(fdbClient.model.totalCount) : "" },
                            { idx: 1, icon: "◉", title: "Cluster Health", badge: fdbClient.connected ? (fdbClient.clusterSummary.healthy ? "OK" : "!") : "" },
                            { idx: 2, icon: " stack", glyph: "Layers", symbol: "≡", title: "Batch Queue", badge: fdbClient.pendingBatchCount > 0 ? String(fdbClient.pendingBatchCount) : "" },
                            { idx: 3, icon: "⏱", title: "Audit Log", badge: fdbClient.auditLog.length > 0 ? String(fdbClient.auditLog.length) : "" },
                            { idx: 4, icon: "⚙", title: "Profiles & Options", badge: fdbClient.profileNames.length > 0 ? String(fdbClient.profileNames.length) : "" }
                        ]

                        Rectangle {
                            id: navItem
                            Layout.fillWidth: true
                            Layout.preferredHeight: 38
                            radius: 7
                            readonly property bool active: window.currentTab === modelData.idx
                            color: active ? "#1e293b" : (navMouse.containsMouse ? "#182030" : "transparent")
                            border.width: active ? 1 : 0
                            border.color: "#2e3f5c"

                            Rectangle {
                                visible: navItem.active
                                width: 3
                                height: 18
                                radius: 2
                                anchors.left: parent.left
                                anchors.leftMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                color: "#3b82f6"
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 10
                                spacing: 9

                                Label {
                                    text: modelData.symbol ? modelData.symbol : modelData.icon
                                    color: navItem.active ? "#60a5fa" : "#94a3b8"
                                    font.pixelSize: 14
                                    Layout.preferredWidth: 16
                                    horizontalAlignment: Text.AlignHCenter
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: modelData.title
                                    color: navItem.active ? "#f1f5f9" : "#94a3b8"
                                    font.pixelSize: 12
                                    font.weight: navItem.active ? Font.DemiBold : Font.Medium
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    visible: modelData.badge.length > 0
                                    implicitHeight: 17
                                    implicitWidth: Math.max(18, navBadgeLbl.implicitWidth + 8)
                                    radius: 8
                                    color: (modelData.idx === 2 && fdbClient.pendingBatchCount > 0)
                                           ? "#2563eb"
                                           : (modelData.badge === "!" ? "#92400e" : (modelData.badge === "OK" ? "#065f46" : "#243044"))

                                    Label {
                                        id: navBadgeLbl
                                        anchors.centerIn: parent
                                        text: modelData.badge
                                        color: "#e2e8f0"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                }
                            }

                            MouseArea {
                                id: navMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    window.currentTab = modelData.idx
                                    if (modelData.idx === 1 && window.activeClient.connected) {
                                        if (window.useRocksDb && hasRocksDb) {
                                            rocksDbClient.fetchStats()
                                        } else {
                                            fdbClient.fetchClusterStatus()
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // Keyboard Shortcut Helper Card
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: shortcutCol.implicitHeight + 16
                        radius: 7
                        color: "#0f141d"
                        border.width: 1
                        border.color: "#1e2636"

                        ColumnLayout {
                            id: shortcutCol
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 4

                            Label {
                                text: "SHORTCUTS"
                                color: "#64748b"
                                font.pixelSize: 9
                                font.bold: true
                            }
                            Label { text: "Ctrl+R / F5   Reload Range"; color: "#94a3b8"; font.pixelSize: 10; font.family: "monospace" }
                            Label { text: "Ctrl+F        Filter Keys"; color: "#94a3b8"; font.pixelSize: 10; font.family: "monospace" }
                            Label { text: "Ctrl+N        New Key"; color: "#94a3b8"; font.pixelSize: 10; font.family: "monospace" }
                            Label { text: "Ctrl+S        Save Key"; color: "#94a3b8"; font.pixelSize: 10; font.family: "monospace" }
                        }
                    }
                }
            }

            // Active Content Stack
            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: window.currentTab

                // =========================================================
                // TAB 0: DATA EXPLORER (RANGE BAR + KEY LIST + INSPECTOR)
                // =========================================================
                ColumnLayout {
                    spacing: 10
                    anchors.margins: 12

                    // Query & Range Toolbar
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.topMargin: 12
                        Layout.leftMargin: 12
                        Layout.rightMargin: 12
                        implicitHeight: queryCol.implicitHeight + 18
                        radius: 8
                        color: "#171d29"
                        border.width: 1
                        border.color: "#252e3f"

                        ColumnLayout {
                            id: queryCol
                            anchors.fill: parent
                            anchors.margins: 9
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                Label {
                                    text: "Prefix"
                                    color: "#94a3b8"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }

                                AppTextField {
                                    id: prefixField
                                    Layout.fillWidth: true
                                    monospace: true
                                    clearable: true
                                    placeholderText: window.inputHex
                                                     ? "Hex bytes, e.g. 02 75 73 65 72 73 00"
                                                     : "UTF-8 prefix or Tuple, e.g. (\"users\", 42) — leave empty for all keys"
                                    onAccepted: window.triggerLoadRange()
                                }

                                Label {
                                    text: "Limit"
                                    color: "#94a3b8"
                                    font.pixelSize: 12
                                }

                                AppSpinBox {
                                    id: limitSpin
                                    from: 1
                                    to: 5000
                                    value: 100
                                    stepSize: 50
                                    implicitWidth: 108
                                }

                                Rectangle { width: 1; height: 22; color: "#252e3f" }

                                AppToggle {
                                    text: "Tuple"
                                    checked: fdbClient.model.showTuple
                                    tooltipText: "Automatically decode FDB Tuple keys and values"
                                    onToggled: fdbClient.model.showTuple = checked
                                }

                                AppToggle {
                                    text: "Hex"
                                    checked: window.inputHex
                                    tooltipText: "Display and edit keys/values as raw hexadecimal bytes"
                                    onToggled: {
                                        window.inputHex = checked
                                        fdbClient.model.showHex = checked
                                        if (kvList.currentIndex >= 0) {
                                            window.syncEditorFromRow(kvList.currentIndex)
                                        }
                                    }
                                }

                                AppToggle {
                                    text: "Snapshot"
                                    checked: window.snapshotRead
                                    tooltipText: "Perform snapshot reads to reduce transaction conflicts"
                                    onToggled: window.snapshotRead = checked
                                }

                                AppButton {
                                    text: "Load Range"
                                    variant: "primary"
                                    enabled: window.activeClient.connected && !window.activeClient.busy
                                    tooltipText: "Scan range from cluster (Ctrl+R)"
                                    onClicked: window.triggerLoadRange()
                                }

                                AppButton {
                                    text: "Clear Range"
                                    variant: "danger"
                                    enabled: window.activeClient.connected && !window.activeClient.busy && !window.activeClient.readOnly
                                    tooltipText: window.activeClient.readOnly ? "Disable Read-Only to clear range" : "Delete all keys matching current prefix"
                                    onClicked: clearRangeDialog.open()
                                }
                            }

                            // Detected Subspace / Prefix Quick Chips
                            Flow {
                                Layout.fillWidth: true
                                spacing: 6
                                visible: fdbClient.model.detectedPrefixes.length > 0 || prefixField.text.length > 0

                                Label {
                                    text: "Subspaces:"
                                    color: "#64748b"
                                    font.pixelSize: 11
                                    height: 24
                                    verticalAlignment: Text.AlignVCenter
                                }

                                AppButton {
                                    visible: prefixField.text.length > 0
                                    text: "✕ All Keys"
                                    compact: true
                                    variant: "warning"
                                    onClicked: {
                                        prefixField.text = ""
                                        window.triggerLoadRange()
                                    }
                                }

                                Repeater {
                                    model: fdbClient.model.detectedPrefixes
                                    AppButton {
                                        text: modelData
                                        compact: true
                                        variant: prefixField.text === modelData ? "primary" : "secondary"
                                        onClicked: {
                                            prefixField.text = modelData
                                            fdbClient.loadRange(modelData, limitSpin.value, window.inputHex, window.snapshotRead)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // SplitView: Left Key List | Right Key/Value Inspector
                    SplitView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.leftMargin: 12
                        Layout.rightMargin: 12
                        Layout.bottomMargin: 12
                        orientation: Qt.Horizontal

                        handle: Rectangle {
                            implicitWidth: 8
                            color: "transparent"

                            Rectangle {
                                width: 2
                                height: 36
                                radius: 1
                                anchors.centerIn: parent
                                color: SplitHandle.hovered || SplitHandle.pressed ? "#3b82f6" : "#252e3f"
                            }
                        }

                        // LEFT PANE: KEY BROWSER
                        Rectangle {
                            SplitView.preferredWidth: 560
                            SplitView.minimumWidth: 340
                            radius: 8
                            color: "#171d29"
                            border.width: 1
                            border.color: "#252e3f"

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 8

                                // Browser Header + Filter + New Key
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Label {
                                        text: window.activeClient.model.filterText.length > 0
                                              ? ("Keys (" + window.activeClient.model.count + " / " + window.activeClient.model.totalCount + ")")
                                              : ("Keys (" + window.activeClient.model.totalCount + (window.activeClient.hasMore ? "+" : "") + ")")
                                        color: "#f1f5f9"
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                    }

                                    AppTextField {
                                        id: filterField
                                        Layout.fillWidth: true
                                        implicitHeight: 28
                                        clearable: true
                                        placeholderText: "Filter loaded keys or values... (Ctrl+F)"
                                        text: window.activeClient.model.filterText
                                        onTextEdited: window.activeClient.model.filterText = text
                                    }

                                    AppButton {
                                        text: "+ New Key"
                                        compact: true
                                        variant: "primary"
                                        tooltipText: "Prepare editor for a new key (Ctrl+N)"
                                        onClicked: {
                                            kvList.currentIndex = -1
                                            keyEditor.text = ""
                                            valueEditor.text = ""
                                            keyEditor.forceActiveFocus()
                                        }
                                    }
                                }

                                // Key-Value ListView
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    ListView {
                                        id: kvList
                                        anchors.fill: parent
                                        clip: true
                                        focus: true
                                        keyNavigationEnabled: true
                                        currentIndex: -1
                                        model: window.activeClient.model
                                        spacing: 5

                                        onCurrentIndexChanged: {
                                            if (currentIndex >= 0) {
                                                window.syncEditorFromRow(currentIndex)
                                            }
                                        }

                                        delegate: Rectangle {
                                            id: rowCard
                                            width: kvList.width
                                            height: 60
                                            radius: 6
                                            readonly property bool selected: kvList.currentIndex === index
                                            color: selected ? "#1d2d4a" : (rowMouse.containsMouse ? "#1c2434" : "#111620")
                                            border.width: 1
                                            border.color: selected ? "#3b82f6" : (rowMouse.containsMouse ? "#2e3b52" : "#1e2636")

                                            Rectangle {
                                                visible: rowCard.selected
                                                width: 3
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                anchors.bottom: parent.bottom
                                                anchors.topMargin: 6
                                                anchors.bottomMargin: 6
                                                radius: 2
                                                color: "#3b82f6"
                                            }

                                            MouseArea {
                                                id: rowMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    kvList.forceActiveFocus()
                                                    kvList.currentIndex = index
                                                    window.syncEditorFromRow(index)
                                                }
                                            }

                                            ColumnLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 11
                                                anchors.rightMargin: 10
                                                anchors.topMargin: 7
                                                anchors.bottomMargin: 7
                                                spacing: 4

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 6

                                                    Label {
                                                        Layout.fillWidth: true
                                                        text: keyText.length > 0 ? keyText : "(empty key)"
                                                        color: rowCard.selected ? "#93c5fd" : "#60a5fa"
                                                        font.family: "monospace"
                                                        font.pixelSize: 12
                                                        font.bold: true
                                                        elide: Text.ElideRight
                                                    }

                                                    StatusBadge {
                                                        text: keyFormat
                                                        tone: keyFormat === "TUPLE" ? "blue" : (keyFormat === "BIN" ? "purple" : "neutral")
                                                    }

                                                    StatusBadge {
                                                        visible: valueIsJson
                                                        text: "JSON"
                                                        tone: "green"
                                                    }

                                                    Label {
                                                        text: keySize + "B · " + valueSize + "B"
                                                        color: "#64748b"
                                                        font.family: "monospace"
                                                        font.pixelSize: 10
                                                    }
                                                }

                                                Label {
                                                    Layout.fillWidth: true
                                                    text: valueText.length > 0 ? valueText.replace(/\n/g, " ") : "∅ (empty value)"
                                                    color: valueText.length > 0 ? "#cbd5e1" : "#64748b"
                                                    font.family: "monospace"
                                                    font.pixelSize: 11
                                                    elide: Text.ElideRight
                                                }
                                            }
                                        }

                                        ScrollBar.vertical: ScrollBar {
                                            policy: ScrollBar.AsNeeded
                                        }
                                    }

                                    // Empty State Overlay
                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        width: Math.min(parent.width - 40, 320)
                                        spacing: 10
                                        visible: window.activeClient.model.count === 0

                                        Label {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            text: !window.activeClient.connected
                                                  ? "Not Connected"
                                                  : (window.activeClient.model.filterText.length > 0
                                                     ? "No Matching Keys"
                                                     : "No Keys Loaded")
                                            color: "#e2e8f0"
                                            font.pixelSize: 15
                                            font.bold: true
                                        }

                                        Label {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            wrapMode: Text.WordWrap
                                            text: !window.activeClient.connected
                                                  ? "Click Connect in the top bar to open your database."
                                                  : (window.activeClient.model.filterText.length > 0
                                                     ? "No keys in the current page match \"" + window.activeClient.model.filterText + "\"."
                                                     : "Click Load Range to scan keys from the database, or press + New Key to insert data.")
                                            color: "#64748b"
                                            font.pixelSize: 12
                                        }

                                        RowLayout {
                                            Layout.alignment: Qt.AlignHCenter
                                            spacing: 8

                                            AppButton {
                                                visible: !fdbClient.connected
                                                text: "Connect Now"
                                                variant: "primary"
                                                enabled: !fdbClient.busy
                                                onClicked: fdbClient.connectToCluster(clusterField.text)
                                            }

                                            AppButton {
                                                visible: fdbClient.connected && fdbClient.model.filterText.length > 0
                                                text: "Clear Filter"
                                                variant: "secondary"
                                                onClicked: fdbClient.model.filterText = ""
                                            }

                                            AppButton {
                                                visible: fdbClient.connected && fdbClient.model.filterText.length === 0
                                                text: "Load Range"
                                                variant: "primary"
                                                enabled: !fdbClient.busy
                                                onClicked: window.triggerLoadRange()
                                            }
                                        }
                                    }
                                }

                                // Pagination Footer
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 36
                                    radius: 6
                                    color: "#111620"
                                    border.width: 1
                                    border.color: "#1e2636"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        AppButton {
                                            text: "◀ Prev"
                                            compact: true
                                            enabled: fdbClient.connected && !fdbClient.busy && fdbClient.canGoPrev
                                            onClicked: fdbClient.loadPrevPage()
                                        }

                                        Label {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            text: "Page " + fdbClient.pageNumber + (fdbClient.hasMore ? "  ·  More keys available" : "")
                                            color: "#94a3b8"
                                            font.pixelSize: 11
                                        }

                                        AppButton {
                                            text: "Next ▶"
                                            compact: true
                                            enabled: fdbClient.connected && !fdbClient.busy && fdbClient.hasMore
                                            onClicked: fdbClient.loadNextPage()
                                        }
                                    }
                                }
                            }
                        }

                        // RIGHT PANE: KEY / VALUE INSPECTOR & EDITOR
                        Rectangle {
                            SplitView.fillWidth: true
                            SplitView.minimumWidth: 360
                            radius: 8
                            color: "#171d29"
                            border.width: 1
                            border.color: "#252e3f"

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 10

                                // Inspector Header
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Label {
                                        text: kvList.currentIndex >= 0 ? "Key / Value Inspector" : "New Key / Value Editor"
                                        color: "#f1f5f9"
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                    }

                                    StatusBadge {
                                        text: window.inputHex ? "HEX MODE" : "UTF-8 / TUPLE"
                                        tone: window.inputHex ? "purple" : "blue"
                                    }

                                    Item { Layout.fillWidth: true }

                                    StatusBadge {
                                        visible: fdbClient.readOnly
                                        text: "READ-ONLY"
                                        tone: "amber"
                                    }
                                }

                                // Read-Only Inline Helper Banner (Solves write lock confusion!)
                                Rectangle {
                                    visible: fdbClient.readOnly
                                    Layout.fillWidth: true
                                    implicitHeight: 36
                                    radius: 6
                                    color: "#2a1f0d"
                                    border.width: 1
                                    border.color: "#5c4318"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        Label {
                                            Layout.fillWidth: true
                                            text: "Read-Only lock is active. Unlock to add, edit, or delete keys."
                                            color: "#fcd34d"
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }

                                        AppButton {
                                            text: "Unlock Editing"
                                            compact: true
                                            variant: "warning"
                                            onClicked: fdbClient.readOnly = false
                                        }
                                    }
                                }

                                // Key Input Header & Field
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Label {
                                        text: "Key"
                                        color: "#94a3b8"
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                    }

                                    Label {
                                        text: "(" + keyEditor.text.length + " chars)"
                                        color: "#64748b"
                                        font.pixelSize: 11
                                    }

                                    Item { Layout.fillWidth: true }

                                    AppButton {
                                        text: "Copy Key"
                                        compact: true
                                        variant: "ghost"
                                        enabled: keyEditor.text.length > 0
                                        onClicked: fdbClient.copyToClipboard(keyEditor.text)
                                    }
                                }

                                AppTextField {
                                    id: keyEditor
                                    Layout.fillWidth: true
                                    monospace: true
                                    clearable: true
                                    placeholderText: window.inputHex
                                                     ? "e.g. 02 75 73 65 72 00"
                                                     : "Enter key string or tuple e.g. (\"users\", 1001)"
                                }

                                // Value Input Header & Tools
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Label {
                                        text: "Value"
                                        color: "#94a3b8"
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                    }

                                    Label {
                                        text: "(" + valueEditor.text.length + " chars)"
                                        color: "#64748b"
                                        font.pixelSize: 11
                                    }

                                    StatusBadge {
                                        visible: !window.inputHex && fdbClient.isValidJson(valueEditor.text)
                                        text: "VALID JSON"
                                        tone: "green"
                                    }

                                    Item { Layout.fillWidth: true }

                                    AppButton {
                                        text: "Format JSON"
                                        compact: true
                                        variant: "ghost"
                                        enabled: valueEditor.text.trim().length > 0
                                        onClicked: valueEditor.text = fdbClient.formatJson(valueEditor.text)
                                    }

                                    AppButton {
                                        text: "Minify"
                                        compact: true
                                        variant: "ghost"
                                        enabled: valueEditor.text.trim().length > 0
                                        onClicked: valueEditor.text = fdbClient.minifyJson(valueEditor.text)
                                    }

                                    AppButton {
                                        text: "Copy Value"
                                        compact: true
                                        variant: "ghost"
                                        enabled: valueEditor.text.length > 0
                                        onClicked: fdbClient.copyToClipboard(valueEditor.text)
                                    }
                                }

                                // Value Multi-line Editor
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 6
                                    color: "#0f141d"
                                    border.width: 1
                                    border.color: valueEditor.activeFocus ? "#3b82f6" : "#252e3f"

                                    ScrollView {
                                        anchors.fill: parent
                                        anchors.margins: 2
                                        clip: true

                                        TextArea {
                                            id: valueEditor
                                            color: "#f1f5f9"
                                            placeholderText: window.inputHex
                                                             ? "Enter hex value bytes..."
                                                             : "Enter UTF-8 string, JSON object, or tuple e.g. (\"Alice\", true)..."
                                            placeholderTextColor: "#64748b"
                                            selectionColor: "#2563eb"
                                            selectedTextColor: "#ffffff"
                                            font.family: "monospace"
                                            font.pixelSize: 12
                                            wrapMode: TextArea.WrapAnywhere
                                            leftPadding: 8
                                            rightPadding: 8
                                            topPadding: 8
                                            bottomPadding: 8
                                            background: null
                                        }
                                    }
                                }

                                // Live Raw Hex Inspector (no need to toggle global Hex mode)
                                Rectangle {
                                    visible: kvList.currentIndex >= 0 && (window.selectedKeyHex.length > 0 || window.selectedValueHex.length > 0)
                                    Layout.fillWidth: true
                                    implicitHeight: hexCol.implicitHeight + 14
                                    radius: 6
                                    color: "#111620"
                                    border.width: 1
                                    border.color: "#1e2636"

                                    ColumnLayout {
                                        id: hexCol
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        spacing: 4

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            StatusBadge { text: "RAW HEX"; tone: "purple" }
                                            Label {
                                                Layout.fillWidth: true
                                                text: "Key: " + window.selectedKeyHex
                                                color: "#94a3b8"
                                                font.family: "monospace"
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                            }
                                            AppButton {
                                                text: "Copy"
                                                compact: true
                                                variant: "ghost"
                                                onClicked: fdbClient.copyToClipboard(window.selectedKeyHex)
                                            }
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            Label {
                                                Layout.fillWidth: true
                                                text: "Val: " + (window.selectedValueHex.length > 0 ? window.selectedValueHex : "∅")
                                                color: "#64748b"
                                                font.family: "monospace"
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                            }
                                            AppButton {
                                                text: "Copy"
                                                compact: true
                                                variant: "ghost"
                                                enabled: window.selectedValueHex.length > 0
                                                onClicked: fdbClient.copyToClipboard(window.selectedValueHex)
                                            }
                                        }
                                    }
                                }

                                // Primary Write & Queue Actions
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    AppButton {
                                        text: "Save Key (Set)"
                                        variant: "primary"
                                        enabled: window.activeClient.connected && !window.activeClient.busy && !window.activeClient.readOnly && keyEditor.text.length > 0
                                        tooltipText: "Write key/value immediately (Ctrl+S)"
                                        onClicked: window.activeClient.setValue(keyEditor.text, valueEditor.text, window.inputHex)
                                    }

                                    AppButton {
                                        text: "Delete Key"
                                        variant: "danger"
                                        enabled: window.activeClient.connected && !window.activeClient.busy && !window.activeClient.readOnly && keyEditor.text.length > 0
                                        tooltipText: "Delete this key from database"
                                        onClicked: deleteKeyDialog.open()
                                    }

                                    Item { Layout.fillWidth: true }

                                    AppButton {
                                        text: "+ Queue Set"
                                        compact: true
                                        enabled: keyEditor.text.length > 0
                                        tooltipText: "Add SET operation to atomic Batch Queue"
                                        onClicked: fdbClient.queueSet(keyEditor.text, valueEditor.text, window.inputHex)
                                    }

                                    AppButton {
                                        text: "+ Queue Del"
                                        compact: true
                                        enabled: keyEditor.text.length > 0
                                        tooltipText: "Add DELETE operation to atomic Batch Queue"
                                        onClicked: fdbClient.queueDelete(keyEditor.text, window.inputHex)
                                    }
                                }

                                // Atomic Mutation Bar
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 44
                                    radius: 6
                                    color: "#111620"
                                    border.width: 1
                                    border.color: "#1e2636"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 8

                                        Label {
                                            text: "Atomic Mutation:"
                                            color: "#94a3b8"
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                        }

                                        AppComboBox {
                                            id: atomicOpCombo
                                            implicitHeight: 28
                                            implicitWidth: 120
                                            model: ["add", "bit_and", "bit_or", "bit_xor", "max", "min"]
                                        }

                                        AppButton {
                                            text: "Apply Atomic"
                                            compact: true
                                            enabled: fdbClient.connected && !fdbClient.busy && !fdbClient.readOnly && keyEditor.text.length > 0
                                            tooltipText: "Execute server-side FDB atomic mutation using Value as parameter"
                                            onClicked: fdbClient.atomicOp(keyEditor.text, valueEditor.text, atomicOpCombo.currentText, window.inputHex)
                                        }

                                        Item { Layout.fillWidth: true }
                                    }
                                }
                            }
                        }
                    }
                }

                // =========================================================
                // TAB 1: CLUSTER HEALTH DASHBOARD (FULL PAGE)
                // =========================================================
                ColumnLayout {
                    spacing: 12

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.topMargin: 14
                        Layout.leftMargin: 14
                        Layout.rightMargin: 14
                        Layout.preferredHeight: 58
                        radius: 8
                        color: "#171d29"
                        border.width: 1
                        border.color: "#252e3f"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            spacing: 12

                            ColumnLayout {
                                spacing: 2
                                Label {
                                    text: window.useRocksDb ? "RocksDB Storage Telemetry" : "Cluster Telemetry & Status"
                                    color: "#f1f5f9"
                                    font.pixelSize: 15
                                    font.weight: Font.Bold
                                }
                                Label {
                                    text: window.useRocksDb
                                          ? "Embedded stats from rocksdb::DB::GetProperty()"
                                          : "Live diagnostics parsed from \\xff\\xff/status/json"
                                    color: "#64748b"
                                    font.pixelSize: 11
                                }
                            }

                            StatusBadge {
                                visible: !!fdbClient.clusterSummary.valid
                                text: fdbClient.clusterSummary.healthy
                                      ? "HEALTHY"
                                      : (fdbClient.clusterSummary.available ? "AVAILABLE (ISSUES)" : "UNAVAILABLE")
                                tone: fdbClient.clusterSummary.healthy
                                      ? "green"
                                      : (fdbClient.clusterSummary.available ? "amber" : "red")
                            }

                            Item { Layout.fillWidth: true }

                            AppToggle {
                                text: "Live Auto-Refresh (5s)"
                                checked: window.autoRefreshStatus
                                accentColor: "#10b981"
                                onToggled: window.autoRefreshStatus = checked
                            }

                            AppButton {
                                text: "Refresh Status"
                                variant: "primary"
                                enabled: window.activeClient.connected
                                onClicked: {
                                    if (window.useRocksDb && hasRocksDb) {
                                        rocksDbClient.fetchStats()
                                    } else {
                                        fdbClient.fetchClusterStatus()
                                    }
                                }
                            }
                        }
                    }

                    // 8 Telemetry Metric Cards
                    GridLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 14
                        Layout.rightMargin: 14
                        columns: 4
                        rowSpacing: 10
                        columnSpacing: 10

                        MetricCard {
                            Layout.fillWidth: true
                            title: "DATABASE HEALTH"
                            value: !fdbClient.clusterSummary.valid
                                   ? "No Data"
                                   : (fdbClient.clusterSummary.healthy ? "Healthy" : (fdbClient.clusterSummary.available ? "Degraded" : "Unavailable"))
                            subtitle: fdbClient.connected ? "Connected to coordinator" : "Connect to inspect"
                            accentColor: fdbClient.clusterSummary.healthy ? "#10b981" : "#f59e0b"
                        }

                        MetricCard {
                            Layout.fillWidth: true
                            title: "PROCESSES / MACHINES"
                            value: fdbClient.clusterSummary.valid
                                   ? (fdbClient.clusterSummary.processes + " / " + fdbClient.clusterSummary.machines)
                                   : "-"
                            subtitle: "Active FDB worker processes"
                            accentColor: "#3b82f6"
                        }

                        MetricCard {
                            Layout.fillWidth: true
                            title: "COORDINATORS"
                            value: fdbClient.clusterSummary.valid ? String(fdbClient.clusterSummary.coordinators) : "-"
                            subtitle: "Quorum coordination nodes"
                            accentColor: "#8b5cf6"
                        }

                        MetricCard {
                            Layout.fillWidth: true
                            title: "REDUNDANCY & ENGINE"
                            value: fdbClient.clusterSummary.valid
                                   ? (fdbClient.clusterSummary.redundancyMode + " · " + fdbClient.clusterSummary.storageEngine)
                                   : "-"
                            subtitle: "Replication & storage mode"
                            accentColor: "#06b6d4"
                        }

                        MetricCard {
                            Layout.fillWidth: true
                            title: "TOTAL KV DATA"
                            value: fdbClient.clusterSummary.valid
                                   ? (Number(fdbClient.clusterSummary.kvMB || 0).toFixed(2) + " MB")
                                   : "-"
                            subtitle: "Sum of key-value logical bytes"
                            accentColor: "#10b981"
                        }

                        MetricCard {
                            Layout.fillWidth: true
                            title: "DISK SPACE USED"
                            value: fdbClient.clusterSummary.valid
                                   ? (Number(fdbClient.clusterSummary.diskMB || 0).toFixed(1) + " MB")
                                   : "-"
                            subtitle: "Storage & log files on disk"
                            accentColor: "#f59e0b"
                        }

                        MetricCard {
                            Layout.fillWidth: true
                            title: "READ / WRITE RATE"
                            value: fdbClient.clusterSummary.valid
                                   ? (Number(fdbClient.clusterSummary.readHz || 0).toFixed(1) + " / " + Number(fdbClient.clusterSummary.writeHz || 0).toFixed(1) + " Hz")
                                   : "-"
                            subtitle: "Operations per second"
                            accentColor: "#3b82f6"
                        }

                        MetricCard {
                            Layout.fillWidth: true
                            title: "TRANSACTIONS (START / COMMIT)"
                            value: fdbClient.clusterSummary.valid
                                   ? (Number(fdbClient.clusterSummary.txStartedHz || 0).toFixed(1) + " / " + Number(fdbClient.clusterSummary.txCommittedHz || 0).toFixed(1) + " Hz")
                                   : "-"
                            subtitle: fdbClient.clusterSummary.valid
                                      ? ("Conflicts: " + Number(fdbClient.clusterSummary.conflictHz || 0).toFixed(1) + " Hz")
                                      : "Commit & conflict rate"
                            accentColor: "#ec4899"
                        }
                    }

                    // Cluster Messages / Warnings Banner
                    Rectangle {
                        visible: !!(fdbClient.clusterSummary.messages && fdbClient.clusterSummary.messages.length > 0)
                        Layout.fillWidth: true
                        Layout.leftMargin: 14
                        Layout.rightMargin: 14
                        implicitHeight: msgCol.implicitHeight + 18
                        radius: 8
                        color: "#2a1f0d"
                        border.width: 1
                        border.color: "#5c4318"

                        ColumnLayout {
                            id: msgCol
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 4

                            RowLayout {
                                spacing: 8
                                StatusBadge { text: "CLUSTER MESSAGES"; tone: "amber" }
                                Label {
                                    text: (fdbClient.clusterSummary.messages ? fdbClient.clusterSummary.messages.length : 0) + " notice(s)"
                                    color: "#fcd34d"
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                            }

                            Repeater {
                                model: fdbClient.clusterSummary.messages || []
                                Label {
                                    Layout.fillWidth: true
                                    text: "• " + modelData
                                    color: "#fde68a"
                                    font.pixelSize: 11
                                    wrapMode: Text.WordWrap
                                }
                            }
                        }
                    }

                    // Raw JSON Inspector Card
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.leftMargin: 14
                        Layout.rightMargin: 14
                        Layout.bottomMargin: 14
                        radius: 8
                        color: "#171d29"
                        border.width: 1
                        border.color: "#252e3f"

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                Label {
                                    text: "Raw Cluster Status JSON"
                                    color: "#f1f5f9"
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                }
                                Item { Layout.fillWidth: true }
                                AppButton {
                                    text: "Copy JSON"
                                    compact: true
                                    enabled: fdbClient.clusterStatusJson.length > 0
                                    onClicked: fdbClient.copyToClipboard(fdbClient.clusterStatusJson)
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 6
                                color: "#0f141d"
                                border.width: 1
                                border.color: "#1e2636"

                                ScrollView {
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    clip: true

                                    TextArea {
                                        readOnly: true
                                        text: (window.useRocksDb && hasRocksDb)
                                              ? (rocksDbClient.statsText.length > 0 ? rocksDbClient.statsText : "Click Refresh Status to inspect RocksDB stats...")
                                              : (fdbClient.clusterStatusJson.length > 0
                                                 ? fdbClient.clusterStatusJson
                                                 : (fdbClient.connected ? "Click Refresh Status to query \\xff\\xff/status/json..." : "Connect to a cluster to view status telemetry."))
                                        font.family: "monospace"
                                        font.pixelSize: 12
                                        color: "#cbd5e1"
                                        selectionColor: "#2563eb"
                                        wrapMode: TextArea.WrapAnywhere
                                        background: null
                                    }
                                }
                            }
                        }
                    }
                }

                // =========================================================
                // TAB 2: BATCH TRANSACTION QUEUE
                // =========================================================
                ColumnLayout {
                    spacing: 12

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.margins: 14
                        radius: 8
                        color: "#171d29"
                        border.width: 1
                        border.color: "#252e3f"

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                ColumnLayout {
                                    spacing: 2
                                    Label {
                                        text: "Atomic Batch Transaction Queue (" + fdbClient.pendingBatchCount + ")"
                                        color: "#f1f5f9"
                                        font.pixelSize: 15
                                        font.weight: Font.Bold
                                    }
                                    Label {
                                        text: "Queue multiple SET and DELETE mutations from the Data Explorer and commit them together in one ACID transaction."
                                        color: "#64748b"
                                        font.pixelSize: 11
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                AppButton {
                                    visible: fdbClient.readOnly && fdbClient.pendingBatchCount > 0
                                    text: "Unlock Read-Only"
                                    variant: "warning"
                                    onClicked: fdbClient.readOnly = false
                                }

                                AppButton {
                                    text: "Clear Queue"
                                    variant: "danger"
                                    enabled: fdbClient.pendingBatchCount > 0
                                    onClicked: fdbClient.clearBatch()
                                }

                                AppButton {
                                    text: "Commit Batch Atomically"
                                    variant: "primary"
                                    enabled: fdbClient.connected && !fdbClient.busy && !fdbClient.readOnly && fdbClient.pendingBatchCount > 0
                                    onClicked: fdbClient.commitBatch()
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: "#252e3f" }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                ListView {
                                    anchors.fill: parent
                                    clip: true
                                    spacing: 6
                                    model: fdbClient.pendingBatchPreview

                                    delegate: Rectangle {
                                        width: ListView.view.width
                                        height: 42
                                        radius: 6
                                        color: "#111620"
                                        border.width: 1
                                        border.color: "#1e2636"

                                        readonly property bool isDel: modelData.indexOf("DELETE ") === 0

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 10
                                            spacing: 10

                                            Label {
                                                text: "#" + (index + 1)
                                                color: "#64748b"
                                                font.family: "monospace"
                                                font.pixelSize: 11
                                            }

                                            StatusBadge {
                                                text: isDel ? "DELETE" : "SET"
                                                tone: isDel ? "red" : "green"
                                            }

                                            Label {
                                                Layout.fillWidth: true
                                                text: isDel ? modelData.substring(7) : modelData.substring(4)
                                                color: "#e2e8f0"
                                                font.family: "monospace"
                                                font.pixelSize: 12
                                                elide: Text.ElideRight
                                            }

                                            AppButton {
                                                text: "Remove"
                                                compact: true
                                                variant: "ghost"
                                                onClicked: fdbClient.removeBatchAt(index)
                                            }
                                        }
                                    }

                                    ScrollBar.vertical: ScrollBar {}
                                }

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 8
                                    visible: fdbClient.pendingBatchCount === 0

                                    Label {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "Batch Queue is Empty"
                                        color: "#e2e8f0"
                                        font.pixelSize: 15
                                        font.bold: true
                                    }
                                    Label {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "Use '+ Queue Set' or '+ Queue Del' in the Data Explorer to stage multiple operations."
                                        color: "#64748b"
                                        font.pixelSize: 12
                                    }
                                    AppButton {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "Go to Data Explorer"
                                        variant: "secondary"
                                        onClicked: window.currentTab = 0
                                    }
                                }
                            }
                        }
                    }
                }

                // =========================================================
                // TAB 3: AUDIT LOG
                // =========================================================
                ColumnLayout {
                    spacing: 12

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.margins: 14
                        radius: 8
                        color: "#171d29"
                        border.width: 1
                        border.color: "#252e3f"

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true

                                ColumnLayout {
                                    spacing: 2
                                    Label {
                                        text: "Session Audit Log (" + fdbClient.auditLog.length + ")"
                                        color: "#f1f5f9"
                                        font.pixelSize: 15
                                        font.weight: Font.Bold
                                    }
                                    Label {
                                        text: "Chronological record of all mutations executed during this session."
                                        color: "#64748b"
                                        font.pixelSize: 11
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                AppButton {
                                    text: "Clear Audit Log"
                                    variant: "danger"
                                    enabled: fdbClient.auditLog.length > 0
                                    onClicked: fdbClient.clearAuditLog()
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: "#252e3f" }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                ListView {
                                    anchors.fill: parent
                                    clip: true
                                    spacing: 6
                                    model: fdbClient.auditLog

                                    delegate: Rectangle {
                                        width: ListView.view.width
                                        height: 38
                                        radius: 6
                                        color: "#111620"
                                        border.width: 1
                                        border.color: "#1e2636"

                                        readonly property string badgeKind: {
                                            if (modelData.indexOf("DELETE") >= 0 || modelData.indexOf("CLEAR_RANGE") >= 0) return "red"
                                            if (modelData.indexOf("ATOMIC") >= 0) return "purple"
                                            if (modelData.indexOf("BATCH") >= 0) return "amber"
                                            if (modelData.indexOf("IMPORT") >= 0) return "blue"
                                            return "green"
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 10

                                            StatusBadge {
                                                text: modelData.indexOf("CLEAR_RANGE") >= 0 ? "CLEAR_RANGE"
                                                    : (modelData.indexOf("DELETE") >= 0 ? "DELETE"
                                                    : (modelData.indexOf("ATOMIC") >= 0 ? "ATOMIC"
                                                    : (modelData.indexOf("BATCH") >= 0 ? "BATCH"
                                                    : (modelData.indexOf("IMPORT") >= 0 ? "IMPORT" : "SET"))))
                                                tone: badgeKind
                                            }

                                            Label {
                                                Layout.fillWidth: true
                                                text: modelData
                                                color: "#cbd5e1"
                                                font.family: "monospace"
                                                font.pixelSize: 12
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    ScrollBar.vertical: ScrollBar {}
                                }

                                Label {
                                    anchors.centerIn: parent
                                    visible: fdbClient.auditLog.length === 0
                                    text: "No write operations recorded in this session yet."
                                    color: "#64748b"
                                    font.pixelSize: 13
                                }
                            }
                        }
                    }
                }

                // =========================================================
                // TAB 4: PROFILES & TRANSACTION / DATABASE OPTIONS
                // =========================================================
                RowLayout {
                    spacing: 14

                    // Left Column: Connection Profiles
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.topMargin: 14
                        Layout.bottomMargin: 14
                        Layout.leftMargin: 14
                        radius: 8
                        color: "#171d29"
                        border.width: 1
                        border.color: "#252e3f"

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 12

                            Label {
                                text: "Connection Profiles"
                                color: "#f1f5f9"
                                font.pixelSize: 15
                                font.weight: Font.Bold
                            }
                            Label {
                                text: "Save cluster file paths alongside Read-Only, System Keys, and timeout settings."
                                color: "#64748b"
                                font.pixelSize: 11
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                AppTextField {
                                    id: profileNameField
                                    Layout.fillWidth: true
                                    clearable: true
                                    placeholderText: "Profile name (e.g. local-podman, staging, prod)"
                                    onAccepted: {
                                        if (profileNameField.text.trim().length > 0) {
                                            fdbClient.saveProfile(profileNameField.text, clusterField.text)
                                            profileNameField.text = ""
                                        }
                                    }
                                }

                                AppButton {
                                    text: "Save Current"
                                    variant: "primary"
                                    enabled: profileNameField.text.trim().length > 0
                                    onClicked: {
                                        fdbClient.saveProfile(profileNameField.text, clusterField.text)
                                        profileNameField.text = ""
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: "#252e3f" }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                ListView {
                                    anchors.fill: parent
                                    clip: true
                                    spacing: 6
                                    model: fdbClient.profileNames

                                    delegate: Rectangle {
                                        width: ListView.view.width
                                        height: 46
                                        radius: 6
                                        color: "#111620"
                                        border.width: 1
                                        border.color: "#1e2636"

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 10
                                            spacing: 8

                                            Label {
                                                Layout.fillWidth: true
                                                text: modelData
                                                color: "#f1f5f9"
                                                font.pixelSize: 13
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideRight
                                            }

                                            AppButton {
                                                text: "Load & Connect"
                                                compact: true
                                                variant: "primary"
                                                enabled: !fdbClient.busy
                                                onClicked: {
                                                    var cf = fdbClient.loadProfile(modelData)
                                                    if (cf.length > 0) {
                                                        clusterField.text = cf
                                                        fdbClient.connectToCluster(cf)
                                                    }
                                                }
                                            }

                                            AppButton {
                                                text: "Load"
                                                compact: true
                                                onClicked: {
                                                    var cf = fdbClient.loadProfile(modelData)
                                                    if (cf.length > 0) clusterField.text = cf
                                                }
                                            }

                                            AppButton {
                                                text: "Delete"
                                                compact: true
                                                variant: "danger"
                                                onClicked: fdbClient.deleteProfile(modelData)
                                            }
                                        }
                                    }

                                    ScrollBar.vertical: ScrollBar {}
                                }

                                Label {
                                    anchors.centerIn: parent
                                    visible: fdbClient.profileNames.length === 0
                                    text: "No saved profiles yet."
                                    color: "#64748b"
                                    font.pixelSize: 13
                                }
                            }
                        }
                    }

                    // Right Column: Transaction & Database Engine Options
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.topMargin: 14
                        Layout.bottomMargin: 14
                        Layout.rightMargin: 14
                        radius: 8
                        color: "#171d29"
                        border.width: 1
                        border.color: "#252e3f"

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 14

                            Label {
                                text: "Transaction & Database Options"
                                color: "#f1f5f9"
                                font.pixelSize: 15
                                font.weight: Font.Bold
                            }
                            Label {
                                text: "Fine-tune FoundationDB C API runtime parameters applied to transactions and database handles."
                                color: "#64748b"
                                font.pixelSize: 11
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: "#252e3f" }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                rowSpacing: 14
                                columnSpacing: 16

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { text: "Transaction Timeout (ms)"; color: "#e2e8f0"; font.pixelSize: 12; font.weight: Font.Medium }
                                    Label { text: "FDB_TR_OPTION_TIMEOUT — aborts slow transactions"; color: "#64748b"; font.pixelSize: 10 }
                                }
                                AppSpinBox {
                                    implicitWidth: 160
                                    from: 100
                                    to: 120000
                                    stepSize: 1000
                                    value: fdbClient.timeoutMs
                                    onValueModified: fdbClient.timeoutMs = value
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { text: "Transaction Retry Limit"; color: "#e2e8f0"; font.pixelSize: 12; font.weight: Font.Medium }
                                    Label { text: "FDB_TR_OPTION_RETRY_LIMIT — max automatic retries"; color: "#64748b"; font.pixelSize: 10 }
                                }
                                AppSpinBox {
                                    implicitWidth: 160
                                    from: 0
                                    to: 100
                                    stepSize: 1
                                    value: fdbClient.retryLimit
                                    onValueModified: fdbClient.retryLimit = value
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { text: "Transaction Size Limit (bytes)"; color: "#e2e8f0"; font.pixelSize: 12; font.weight: Font.Medium }
                                    Label { text: "FDB_TR_OPTION_SIZE_LIMIT (0 = FDB 10MB default)"; color: "#64748b"; font.pixelSize: 10 }
                                }
                                AppSpinBox {
                                    implicitWidth: 160
                                    from: 0
                                    to: 10000000
                                    stepSize: 10240
                                    value: fdbClient.sizeLimitBytes
                                    onValueModified: fdbClient.sizeLimitBytes = value
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { text: "Location Cache Size"; color: "#e2e8f0"; font.pixelSize: 12; font.weight: Font.Medium }
                                    Label { text: "FDB_DB_OPTION_LOCATION_CACHE_SIZE"; color: "#64748b"; font.pixelSize: 10 }
                                }
                                AppSpinBox {
                                    implicitWidth: 160
                                    from: 1000
                                    to: 10000000
                                    stepSize: 10000
                                    value: fdbClient.locationCacheSize
                                    onValueModified: fdbClient.locationCacheSize = value
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { text: "Max Concurrent Watches"; color: "#e2e8f0"; font.pixelSize: 12; font.weight: Font.Medium }
                                    Label { text: "FDB_DB_OPTION_MAX_WATCHES"; color: "#64748b"; font.pixelSize: 10 }
                                }
                                AppSpinBox {
                                    implicitWidth: 160
                                    from: 1
                                    to: 1000000
                                    stepSize: 1000
                                    value: fdbClient.maxWatches
                                    onValueModified: fdbClient.maxWatches = value
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label { text: "Auto-Connect on Startup"; color: "#e2e8f0"; font.pixelSize: 12; font.weight: Font.Medium }
                                    Label { text: "Reconnect automatically using last cluster file"; color: "#64748b"; font.pixelSize: 10 }
                                }
                                AppToggle {
                                    text: fdbClient.autoConnect ? "Enabled" : "Disabled"
                                    checked: fdbClient.autoConnect
                                    accentColor: "#10b981"
                                    onToggled: fdbClient.autoConnect = checked
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }
                    }
                }
            }
        }

        // ==========================================
        // BOTTOM STATUS FOOTER
        // ==========================================
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            color: "#131822"

            Rectangle {
                anchors.top: parent.top
                width: parent.width
                height: 1
                color: "#222b3a"
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 10

                Rectangle {
                    width: 8
                    height: 8
                    radius: 4
                    color: {
                        if (fdbClient.statusKind === "error") return "#ef4444"
                        if (fdbClient.statusKind === "warning") return "#f59e0b"
                        if (fdbClient.statusKind === "success") return "#10b981"
                        return fdbClient.connected ? "#3b82f6" : "#64748b"
                    }
                }

                Label {
                    Layout.fillWidth: true
                    text: window.activeClient.statusMessage
                    font.pixelSize: 11
                    color: {
                        if (fdbClient.statusKind === "error") return "#fca5a5"
                        if (fdbClient.statusKind === "warning") return "#fcd34d"
                        if (fdbClient.statusKind === "success") return "#6ee7b7"
                        return "#94a3b8"
                    }
                    elide: Text.ElideRight
                }

                Label {
                    visible: fdbClient.busy
                    text: "Working..."
                    color: "#60a5fa"
                    font.pixelSize: 11
                    font.bold: true
                }

                Label {
                    text: "v" + appVersion + "  ·  Timeout: " + fdbClient.timeoutMs + "ms  ·  Retries: " + fdbClient.retryLimit + "  ·  FDB C API 740"
                    color: "#64748b"
                    font.pixelSize: 11
                    font.family: "monospace"
                }
            }
        }
    }

    // ==========================================
    // STYLED MODAL DIALOGS
    // ==========================================

    // Export / Import Modal
    Dialog {
        id: ioDialog
        property bool isImport: false
        width: 520
        modal: true
        anchors.centerIn: parent
        padding: 18

        Overlay.modal: Rectangle { color: "#99070a0f" }

        background: Rectangle {
            color: "#171d29"
            radius: 10
            border.width: 1
            border.color: "#2c364a"
        }

        header: Label {
            text: ioDialog.isImport ? "Import Keys from JSON" : "Export Current Page to JSON"
            color: "#f1f5f9"
            font.pixelSize: 15
            font.bold: true
            padding: 16
            bottomPadding: 4
        }

        contentItem: ColumnLayout {
            spacing: 10

            Label {
                text: ioDialog.isImport
                      ? "All key/value pairs in the JSON file will be written in a single atomic transaction:"
                      : "Lossless hexadecimal key/value JSON file destination:"
                color: "#94a3b8"
                font.pixelSize: 12
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            AppTextField {
                id: ioPathField
                Layout.fillWidth: true
                monospace: true
                clearable: true
                text: "export.json"
                placeholderText: "/path/to/export.json"
            }
        }

        footer: Item {
            implicitHeight: 54
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.topMargin: 6
                anchors.bottomMargin: 14
                spacing: 8
                Item { Layout.fillWidth: true }
                AppButton {
                    Layout.alignment: Qt.AlignVCenter
                    text: "Cancel"
                    onClicked: ioDialog.close()
                }
                AppButton {
                    Layout.alignment: Qt.AlignVCenter
                    text: ioDialog.isImport ? "Import Now" : "Export JSON"
                    variant: "primary"
                    onClicked: {
                        if (ioDialog.isImport) {
                            fdbClient.importFromJson(ioPathField.text)
                        } else {
                            fdbClient.exportCurrentToJson(ioPathField.text)
                        }
                        ioDialog.close()
                    }
                }
            }
        }
    }

    // Confirm Single Key Delete Modal
    Dialog {
        id: deleteKeyDialog
        width: 440
        modal: true
        anchors.centerIn: parent
        padding: 18

        Overlay.modal: Rectangle { color: "#99070a0f" }

        background: Rectangle {
            color: "#171d29"
            radius: 10
            border.width: 1
            border.color: "#5c242e"
        }

        header: Label {
            text: "Delete Key?"
            color: "#fca5a5"
            font.pixelSize: 15
            font.bold: true
            padding: 16
            bottomPadding: 4
        }

        contentItem: Label {
            text: "Are you sure you want to permanently delete key:\n" + keyEditor.text
            color: "#e2e8f0"
            font.pixelSize: 12
            font.family: "monospace"
            wrapMode: Text.WrapAnywhere
        }

        footer: Item {
            implicitHeight: 54
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.topMargin: 6
                anchors.bottomMargin: 14
                spacing: 8
                Item { Layout.fillWidth: true }
                AppButton {
                    Layout.alignment: Qt.AlignVCenter
                    text: "Cancel"
                    onClicked: deleteKeyDialog.close()
                }
                AppButton {
                    Layout.alignment: Qt.AlignVCenter
                    text: "Delete Key"
                    variant: "danger"
                    onClicked: {
                        fdbClient.deleteKey(keyEditor.text, window.inputHex)
                        deleteKeyDialog.close()
                    }
                }
            }
        }
    }

    // Confirm Clear Range Modal
    Dialog {
        id: clearRangeDialog
        width: 460
        modal: true
        anchors.centerIn: parent
        padding: 18

        Overlay.modal: Rectangle { color: "#99070a0f" }

        background: Rectangle {
            color: "#171d29"
            radius: 10
            border.width: 1
            border.color: "#5c242e"
        }

        header: Label {
            text: "Confirm Clear Range"
            color: "#fca5a5"
            font.pixelSize: 15
            font.bold: true
            padding: 16
            bottomPadding: 4
        }

        contentItem: Label {
            text: prefixField.text.length > 0
                  ? ("Permanently delete ALL keys starting with prefix:\n\"" + prefixField.text + "\" ?")
                  : "DANGER: Prefix is empty!\nThis will permanently delete ALL keys in the entire keyspace!"
            color: "#e2e8f0"
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }

        footer: Item {
            implicitHeight: 54
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.topMargin: 6
                anchors.bottomMargin: 14
                spacing: 8
                Item { Layout.fillWidth: true }
                AppButton {
                    Layout.alignment: Qt.AlignVCenter
                    text: "Cancel"
                    onClicked: clearRangeDialog.close()
                }
                AppButton {
                    Layout.alignment: Qt.AlignVCenter
                    text: "Yes, Clear Range"
                    variant: "danger"
                    onClicked: {
                        fdbClient.clearRange(prefixField.text, window.inputHex)
                        clearRangeDialog.close()
                    }
                }
            }
        }
    }
}
