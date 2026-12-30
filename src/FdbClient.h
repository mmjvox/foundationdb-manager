#pragma once

#include "KeyValueModel.h"

#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantMap>
#include <atomic>
#include <functional>
#include <thread>

struct FDB_database;
struct FDB_transaction;

class FdbClient : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool connected READ connected NOTIFY connectedChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool readOnly READ readOnly WRITE setReadOnly NOTIFY readOnlyChanged)
    Q_PROPERTY(bool accessSystemKeys READ accessSystemKeys WRITE setAccessSystemKeys NOTIFY accessSystemKeysChanged)
    Q_PROPERTY(int timeoutMs READ timeoutMs WRITE setTimeoutMs NOTIFY optionsChanged)
    Q_PROPERTY(int retryLimit READ retryLimit WRITE setRetryLimit NOTIFY optionsChanged)
    Q_PROPERTY(int sizeLimitBytes READ sizeLimitBytes WRITE setSizeLimitBytes NOTIFY optionsChanged)
    Q_PROPERTY(int locationCacheSize READ locationCacheSize WRITE setLocationCacheSize NOTIFY optionsChanged)
    Q_PROPERTY(int maxWatches READ maxWatches WRITE setMaxWatches NOTIFY optionsChanged)
    Q_PROPERTY(QString lastClusterFile READ lastClusterFile NOTIFY lastClusterFileChanged)
    Q_PROPERTY(bool autoConnect READ autoConnect WRITE setAutoConnect NOTIFY autoConnectChanged)
    Q_PROPERTY(bool hasMore READ hasMore NOTIFY hasMoreChanged)
    Q_PROPERTY(int pageNumber READ pageNumber NOTIFY paginationChanged)
    Q_PROPERTY(bool canGoPrev READ canGoPrev NOTIFY paginationChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY statusMessageChanged)
    Q_PROPERTY(QString statusKind READ statusKind NOTIFY statusMessageChanged)
    Q_PROPERTY(QString clusterStatusJson READ clusterStatusJson NOTIFY clusterStatusJsonChanged)
    Q_PROPERTY(QVariantMap clusterSummary READ clusterSummary NOTIFY clusterStatusJsonChanged)
    Q_PROPERTY(QStringList profileNames READ profileNames NOTIFY profilesChanged)
    Q_PROPERTY(QStringList auditLog READ auditLog NOTIFY auditLogChanged)
    Q_PROPERTY(int pendingBatchCount READ pendingBatchCount NOTIFY pendingBatchChanged)
    Q_PROPERTY(QStringList pendingBatchPreview READ pendingBatchPreview NOTIFY pendingBatchChanged)
    Q_PROPERTY(KeyValueModel* model READ model CONSTANT)

public:
    explicit FdbClient(QObject* parent = nullptr);
    ~FdbClient() override;

    bool connected() const { return m_connected; }
    bool busy() const { return m_busy; }
    bool readOnly() const { return m_readOnly; }
    bool accessSystemKeys() const { return m_accessSystemKeys; }
    int timeoutMs() const { return m_timeoutMs; }
    int retryLimit() const { return m_retryLimit; }
    int sizeLimitBytes() const { return m_sizeLimitBytes; }
    int locationCacheSize() const { return m_locationCacheSize; }
    int maxWatches() const { return m_maxWatches; }
    QString lastClusterFile() const { return m_lastClusterFile; }
    bool autoConnect() const { return m_autoConnect; }
    bool hasMore() const { return m_hasMore; }
    int pageNumber() const { return m_pageStack.size() + 1; }
    bool canGoPrev() const { return !m_pageStack.isEmpty(); }
    QString statusMessage() const { return m_statusMessage; }
    QString statusKind() const;
    QString clusterStatusJson() const { return m_clusterStatusJson; }
    QVariantMap clusterSummary() const { return m_clusterSummary; }
    QStringList profileNames() const;
    QStringList auditLog() const { return m_auditLog; }
    int pendingBatchCount() const { return m_pendingBatch.size(); }
    QStringList pendingBatchPreview() const;
    KeyValueModel* model() { return &m_model; }

    void setReadOnly(bool ro);
    void setAccessSystemKeys(bool access);
    void setTimeoutMs(int ms);
    void setRetryLimit(int limit);
    void setSizeLimitBytes(int bytes);
    void setLocationCacheSize(int size);
    void setMaxWatches(int maxWatches);
    void setAutoConnect(bool enabled);

    Q_INVOKABLE void connectToCluster(const QString& clusterFilePath);
    Q_INVOKABLE void loadRange(const QString& prefix, int limit = 100, bool isHex = false, bool snapshot = true);
    Q_INVOKABLE void loadNextPage();
    Q_INVOKABLE void loadPrevPage();
    Q_INVOKABLE void setValue(const QString& key, const QString& value, bool isHex = false);
    Q_INVOKABLE void atomicOp(const QString& key, const QString& param, const QString& opName, bool isHex = false);
    Q_INVOKABLE void deleteKey(const QString& key, bool isHex = false);
    Q_INVOKABLE void clearRange(const QString& prefix, bool isHex = false);
    Q_INVOKABLE void exportCurrentToJson(const QString& filePath);
    Q_INVOKABLE void importFromJson(const QString& filePath);
    Q_INVOKABLE void fetchClusterStatus();
    Q_INVOKABLE void saveProfile(const QString& name, const QString& clusterFilePath);
    Q_INVOKABLE QString loadProfile(const QString& name);
    Q_INVOKABLE void deleteProfile(const QString& name);
    Q_INVOKABLE void copyToClipboard(const QString& text);
    Q_INVOKABLE QString formatJson(const QString& text) const;
    Q_INVOKABLE QString minifyJson(const QString& text) const;
    Q_INVOKABLE bool isValidJson(const QString& text) const;
    Q_INVOKABLE void clearAuditLog();
    Q_INVOKABLE void queueSet(const QString& key, const QString& value, bool isHex = false);
    Q_INVOKABLE void queueDelete(const QString& key, bool isHex = false);
    Q_INVOKABLE void removeBatchAt(int index);
    Q_INVOKABLE void clearBatch();
    Q_INVOKABLE void commitBatch();

signals:
    void connectedChanged();
    void busyChanged();
    void readOnlyChanged();
    void accessSystemKeysChanged();
    void optionsChanged();
    void lastClusterFileChanged();
    void autoConnectChanged();
    void hasMoreChanged();
    void paginationChanged();
    void statusMessageChanged();
    void clusterStatusJsonChanged();
    void profilesChanged();
    void auditLogChanged();
    void pendingBatchChanged();

private:
    void loadPageInternal(const QByteArray& beginKey, const QByteArray& endKey, int limit, bool snapshot, bool accessSys);
    void reloadCurrentPageIfLoaded();
    void loadLastSettings();
    void saveLastSettings() const;
    void runWriteTx(const QString& startMsg,
                    const QString& successMsg,
                    const QString& errorPrefix,
                    const QString& auditAction,
                    const QString& auditDetail,
                    std::function<void(FDB_transaction*)> populate,
                    std::function<void()> onSuccess = nullptr);
    void setBusy(bool b);
    void setStatus(const QString& msg);
    void appendAudit(const QString& action, const QString& detail);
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
    int m_timeoutMs = 15000;
    int m_retryLimit = 3;
    int m_sizeLimitBytes = 0;
    int m_locationCacheSize = 100000;
    int m_maxWatches = 10000;
    QString m_lastClusterFile;
    bool m_autoConnect = false;
    bool m_loadingSettings = false;
    bool m_hasMore = false;
    QByteArray m_activeBeginKey;
    QByteArray m_activeEndKey;
    int m_activeLimit = 100;
    bool m_activeSnapshot = true;
    bool m_activeAccessSys = false;
    QVector<QByteArray> m_pageStack;
    QString m_statusMessage = QStringLiteral("Disconnected");
    struct BatchOp {
        bool isDelete = false;
        QByteArray key;
        QByteArray value;
        QString label;
    };

    QString m_clusterStatusJson;
    QVariantMap m_clusterSummary;
    QStringList m_auditLog;
    QVector<BatchOp> m_pendingBatch;
};
