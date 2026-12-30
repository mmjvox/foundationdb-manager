#pragma once

#include "KeyValueModel.h"

#include <QObject>
#include <QString>
#include <QVariantMap>
#include <atomic>
#include <thread>

struct FDB_database;

class FdbClient : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool connected READ connected NOTIFY connectedChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool readOnly READ readOnly WRITE setReadOnly NOTIFY readOnlyChanged)
    Q_PROPERTY(bool accessSystemKeys READ accessSystemKeys WRITE setAccessSystemKeys NOTIFY accessSystemKeysChanged)
    Q_PROPERTY(bool hasMore READ hasMore NOTIFY hasMoreChanged)
    Q_PROPERTY(int pageNumber READ pageNumber NOTIFY paginationChanged)
    Q_PROPERTY(bool canGoPrev READ canGoPrev NOTIFY paginationChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY statusMessageChanged)
    Q_PROPERTY(QString clusterStatusJson READ clusterStatusJson NOTIFY clusterStatusJsonChanged)
    Q_PROPERTY(QVariantMap clusterSummary READ clusterSummary NOTIFY clusterStatusJsonChanged)
    Q_PROPERTY(KeyValueModel* model READ model CONSTANT)

public:
    explicit FdbClient(QObject* parent = nullptr);
    ~FdbClient() override;

    bool connected() const { return m_connected; }
    bool busy() const { return m_busy; }
    bool readOnly() const { return m_readOnly; }
    bool accessSystemKeys() const { return m_accessSystemKeys; }
    bool hasMore() const { return m_hasMore; }
    int pageNumber() const { return m_pageStack.size() + 1; }
    bool canGoPrev() const { return !m_pageStack.isEmpty(); }
    QString statusMessage() const { return m_statusMessage; }
    QString clusterStatusJson() const { return m_clusterStatusJson; }
    QVariantMap clusterSummary() const { return m_clusterSummary; }
    KeyValueModel* model() { return &m_model; }

    void setReadOnly(bool ro);
    void setAccessSystemKeys(bool access);

    Q_INVOKABLE void connectToCluster(const QString& clusterFilePath);
    Q_INVOKABLE void loadRange(const QString& prefix, int limit = 100, bool isHex = false, bool snapshot = true);
    Q_INVOKABLE void loadNextPage();
    Q_INVOKABLE void loadPrevPage();
    Q_INVOKABLE void setValue(const QString& key, const QString& value, bool isHex = false);
    Q_INVOKABLE void deleteKey(const QString& key, bool isHex = false);
    Q_INVOKABLE void fetchClusterStatus();

signals:
    void connectedChanged();
    void busyChanged();
    void readOnlyChanged();
    void accessSystemKeysChanged();
    void hasMoreChanged();
    void paginationChanged();
    void statusMessageChanged();
    void clusterStatusJsonChanged();

private:
    void loadPageInternal(const QByteArray& beginKey, const QByteArray& endKey, int limit, bool snapshot, bool accessSys);
    void setBusy(bool b);
    void setStatus(const QString& msg);
    bool ensureNetworkStarted();
    QByteArray parseInput(const QString& text, bool isHex, bool* ok = nullptr) const;
    static QByteArray strinc(const QByteArray& prefix);
    static QVariantMap parseClusterSummary(const QString& jsonText);

    FDB_database* m_db = nullptr;
    KeyValueModel m_model;
    std::thread m_networkThread;
    std::atomic<bool> m_networkStarted{false};
    std::atomic<bool> m_statusBusy{false};

    bool m_connected = false;
    bool m_busy = false;
    bool m_readOnly = true;
    bool m_accessSystemKeys = false;
    bool m_hasMore = false;
    QByteArray m_activeBeginKey;
    QByteArray m_activeEndKey;
    int m_activeLimit = 100;
    bool m_activeSnapshot = true;
    bool m_activeAccessSys = false;
    QVector<QByteArray> m_pageStack;
    QString m_statusMessage = QStringLiteral("Disconnected");
    QString m_clusterStatusJson;
    QVariantMap m_clusterSummary;
};
