#pragma once

#include "KvBackend.h"

#include <memory>

namespace rocksdb {
class DB;
}

class RocksDbBackend : public KvBackend {
    Q_OBJECT

public:
    explicit RocksDbBackend(QObject* parent = nullptr);
    ~RocksDbBackend() override;

    QString backendName() const override { return QStringLiteral("RocksDB"); }
    bool connected() const override { return m_connected; }
    bool busy() const override { return m_busy; }
    bool readOnly() const override { return m_readOnly; }
    void setReadOnly(bool ro) override;
    QString statusMessage() const override { return m_statusMessage; }
    KeyValueModel* model() override { return &m_model; }

    Q_INVOKABLE void connectToCluster(const QString& dbPath) override;
    Q_INVOKABLE void loadRange(const QString& prefix, int limit = 100, bool isHex = false, bool snapshot = true) override;
    Q_INVOKABLE void setValue(const QString& key, const QString& value, bool isHex = false) override;
    Q_INVOKABLE void deleteKey(const QString& key, bool isHex = false) override;
    Q_INVOKABLE void clearRange(const QString& prefix, bool isHex = false) override;

private:
    void setBusy(bool b);
    void setStatus(const QString& msg);
    static QByteArray parseInput(const QString& text, bool isHex, bool* ok = nullptr);

    std::unique_ptr<rocksdb::DB> m_db;
    KeyValueModel m_model;
    bool m_connected = false;
    bool m_busy = false;
    bool m_readOnly = true;
    bool m_hasLoadedOnce = false;
    QString m_lastPrefix;
    int m_lastLimit = 100;
    bool m_lastIsHex = false;
    QString m_statusMessage = QStringLiteral("Disconnected");
};
