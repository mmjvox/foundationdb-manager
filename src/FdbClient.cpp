#include "FdbClient.h"
#include "fdb_c_min.h"

#include <QMetaObject>
#include <QTimer>
#include <cstdint>
#include <cstring>

namespace {
QByteArray uint8ToByteArray(const uint8_t* ptr, int len) {
    if (!ptr || len <= 0) return {};
    return QByteArray(reinterpret_cast<const char*>(ptr), len);
}

void applyCommonTxOptions(FDBTransaction* tr, bool accessSystemKeys) {
    int64_t timeoutMs = 15000;
    fdb_transaction_set_option(tr, FDB_TR_OPTION_TIMEOUT,
                               reinterpret_cast<const uint8_t*>(&timeoutMs), sizeof(timeoutMs));
    int64_t retryLimit = 3;
    fdb_transaction_set_option(tr, FDB_TR_OPTION_RETRY_LIMIT,
                               reinterpret_cast<const uint8_t*>(&retryLimit), sizeof(retryLimit));
    if (accessSystemKeys) {
        fdb_transaction_set_option(tr, FDB_TR_OPTION_ACCESS_SYSTEM_KEYS, nullptr, 0);
    }
}
} // namespace

FdbClient::FdbClient(QObject* parent)
    : QObject(parent) {}

FdbClient::~FdbClient() {
    if (m_db) {
        fdb_database_destroy(m_db);
        m_db = nullptr;
    }
    if (m_networkStarted.load()) {
        fdb_stop_network();
        if (m_networkThread.joinable()) {
            m_networkThread.join();
        }
    }
}

void FdbClient::setReadOnly(bool ro) {
    if (m_readOnly == ro) return;
    m_readOnly = ro;
    emit readOnlyChanged();
}

void FdbClient::setAccessSystemKeys(bool access) {
    if (m_accessSystemKeys == access) return;
    m_accessSystemKeys = access;
    emit accessSystemKeysChanged();
}

void FdbClient::setBusy(bool b) {
    if (m_busy == b) return;
    m_busy = b;
    emit busyChanged();
}

void FdbClient::setStatus(const QString& msg) {
    if (m_statusMessage == msg) return;
    m_statusMessage = msg;
    emit statusMessageChanged();
}

bool FdbClient::ensureNetworkStarted() {
    if (m_networkStarted.load()) return true;

    fdb_error_t err = fdb_select_api_version(FDB_API_VERSION);
    if (err) {
        setStatus(QStringLiteral("fdb_select_api_version failed: %1").arg(QString::fromUtf8(fdb_get_error(err))));
        return false;
    }

    err = fdb_setup_network();
    if (err) {
        setStatus(QStringLiteral("fdb_setup_network failed: %1").arg(QString::fromUtf8(fdb_get_error(err))));
        return false;
    }

    m_networkStarted.store(true);
    m_networkThread = std::thread([]() {
        fdb_run_network();
    });
    return true;
}

QByteArray FdbClient::parseInput(const QString& text, bool isHex, bool* ok) const {
    if (ok) *ok = true;
    if (!isHex) {
        return text.toUtf8();
    }
    QString cleaned = text;
    cleaned.remove(' ');
    if (cleaned.startsWith(QStringLiteral("0x"), Qt::CaseInsensitive)) {
        cleaned = cleaned.mid(2);
    }
    if (cleaned.size() % 2 != 0) {
        if (ok) *ok = false;
        return {};
    }
    return QByteArray::fromHex(cleaned.toLatin1());
}

QByteArray FdbClient::strinc(const QByteArray& prefix) {
    QByteArray out = prefix;
    while (!out.isEmpty() && static_cast<unsigned char>(out.back()) == 0xFF) {
        out.chop(1);
    }
    if (out.isEmpty()) {
        return QByteArray("\xFF", 1);
    }
    out[out.size() - 1] = static_cast<char>(static_cast<unsigned char>(out.back()) + 1);
    return out;
}

void FdbClient::connectToCluster(const QString& clusterFilePath) {
    if (m_busy) return;
    setBusy(true);
    setStatus(QStringLiteral("Connecting..."));

    if (!ensureNetworkStarted()) {
        setBusy(false);
        return;
    }

    if (m_db) {
        fdb_database_destroy(m_db);
        m_db = nullptr;
    }

    const QByteArray pathBytes = clusterFilePath.toUtf8();
    fdb_error_t err = fdb_create_database(pathBytes.constData(), &m_db);
    if (err || !m_db) {
        m_connected = false;
        emit connectedChanged();
        setStatus(QStringLiteral("Connect failed: %1").arg(QString::fromUtf8(fdb_get_error(err))));
        setBusy(false);
        return;
    }

    m_connected = true;
    emit connectedChanged();
    setStatus(QStringLiteral("Connected: %1").arg(clusterFilePath));
    setBusy(false);
    fetchClusterStatus();
}

void FdbClient::loadRange(const QString& prefix, int limit, bool isHex, bool snapshot) {
    if (!m_db || m_busy) return;

    bool ok = true;
    const QByteArray beginKey = parseInput(prefix, isHex, &ok);
    if (!ok) {
        setStatus(QStringLiteral("Invalid hex prefix"));
        return;
    }

    QByteArray endKey;
    if (beginKey.isEmpty()) {
        endKey = m_accessSystemKeys ? QByteArray("\xFF\xFF", 2) : QByteArray("\xFF", 1);
    } else {
        endKey = strinc(beginKey);
    }

    const bool accessSys = m_accessSystemKeys;
    const int safeLimit = qBound(1, limit, 5000);
    setBusy(true);
    setStatus(QStringLiteral("Loading range..."));

    std::thread([this, beginKey, endKey, safeLimit, snapshot, accessSys]() {
        FDBTransaction* tr = nullptr;
        fdb_error_t err = fdb_database_create_transaction(m_db, &tr);
        if (err) {
            QMetaObject::invokeMethod(this, [this, err]() {
                setStatus(QStringLiteral("Transaction create error: %1").arg(QString::fromUtf8(fdb_get_error(err))));
                setBusy(false);
            }, Qt::QueuedConnection);
            return;
        }

        applyCommonTxOptions(tr, accessSys);

        FDBFuture* f = fdb_transaction_get_range(
            tr,
            reinterpret_cast<const uint8_t*>(beginKey.constData()), beginKey.size(), 1, 1,
            reinterpret_cast<const uint8_t*>(endKey.constData()), endKey.size(), 0, 1,
            safeLimit, 0, FDB_STREAMING_MODE_EXACT, 1, snapshot ? 1 : 0, 0);

        fdb_future_block_until_ready(f);
        err = fdb_future_get_error(f);

        QVector<KeyValueEntry> entries;
        fdb_bool_t more = 0;
        if (!err) {
            const FDBKeyValue* kvs = nullptr;
            int count = 0;
            err = fdb_future_get_keyvalue_array(f, &kvs, &count, &more);
            if (!err && kvs) {
                entries.reserve(count);
                for (int i = 0; i < count; ++i) {
                    entries.push_back({
                        uint8ToByteArray(kvs[i].key, kvs[i].key_length),
                        uint8ToByteArray(kvs[i].value, kvs[i].value_length)
                    });
                }
            }
        }

        fdb_future_destroy(f);
        fdb_transaction_destroy(tr);

        QMetaObject::invokeMethod(this, [this, err, entries = std::move(entries), more]() mutable {
            if (err) {
                setStatus(QStringLiteral("Read error: %1").arg(QString::fromUtf8(fdb_get_error(err))));
            } else {
                m_model.setEntries(std::move(entries));
                m_hasMore = (more != 0);
                emit hasMoreChanged();
                setStatus(QStringLiteral("Loaded %1 keys%2").arg(m_model.count()).arg(m_hasMore ? QStringLiteral(" (more available)") : QString()));
            }
            setBusy(false);
        }, Qt::QueuedConnection);
    }).detach();
}

void FdbClient::setValue(const QString& key, const QString& value, bool isHex) {
    if (!m_db || m_busy) return;
    if (m_readOnly) {
        setStatus(QStringLiteral("Blocked: Read-Only mode is enabled"));
        return;
    }

    bool okKey = true, okVal = true;
    const QByteArray k = parseInput(key, isHex, &okKey);
    const QByteArray v = parseInput(value, isHex, &okVal);
    if (!okKey || !okVal) {
        setStatus(QStringLiteral("Invalid hex input"));
        return;
    }

    const bool accessSys = m_accessSystemKeys;
    setBusy(true);
    setStatus(QStringLiteral("Writing key..."));

    std::thread([this, k, v, accessSys]() {
        FDBTransaction* tr = nullptr;
        fdb_error_t err = fdb_database_create_transaction(m_db, &tr);
        if (!err) {
            applyCommonTxOptions(tr, accessSys);
            fdb_transaction_set(tr,
                                reinterpret_cast<const uint8_t*>(k.constData()), k.size(),
                                reinterpret_cast<const uint8_t*>(v.constData()), v.size());
            FDBFuture* f = fdb_transaction_commit(tr);
            fdb_future_block_until_ready(f);
            err = fdb_future_get_error(f);
            fdb_future_destroy(f);
            fdb_transaction_destroy(tr);
        }

        QMetaObject::invokeMethod(this, [this, err]() {
            if (err) {
                setStatus(QStringLiteral("Write error: %1").arg(QString::fromUtf8(fdb_get_error(err))));
            } else {
                setStatus(QStringLiteral("Key saved successfully"));
            }
            setBusy(false);
        }, Qt::QueuedConnection);
    }).detach();
}

void FdbClient::deleteKey(const QString& key, bool isHex) {
    if (!m_db || m_busy) return;
    if (m_readOnly) {
        setStatus(QStringLiteral("Blocked: Read-Only mode is enabled"));
        return;
    }

    bool okKey = true;
    const QByteArray k = parseInput(key, isHex, &okKey);
    if (!okKey) {
        setStatus(QStringLiteral("Invalid hex key"));
        return;
    }

    const bool accessSys = m_accessSystemKeys;
    setBusy(true);
    setStatus(QStringLiteral("Deleting key..."));

    std::thread([this, k, accessSys]() {
        FDBTransaction* tr = nullptr;
        fdb_error_t err = fdb_database_create_transaction(m_db, &tr);
        if (!err) {
            applyCommonTxOptions(tr, accessSys);
            fdb_transaction_clear(tr, reinterpret_cast<const uint8_t*>(k.constData()), k.size());
            FDBFuture* f = fdb_transaction_commit(tr);
            fdb_future_block_until_ready(f);
            err = fdb_future_get_error(f);
            fdb_future_destroy(f);
            fdb_transaction_destroy(tr);
        }

        QMetaObject::invokeMethod(this, [this, err]() {
            if (err) {
                setStatus(QStringLiteral("Delete error: %1").arg(QString::fromUtf8(fdb_get_error(err))));
            } else {
                setStatus(QStringLiteral("Key deleted"));
            }
            setBusy(false);
        }, Qt::QueuedConnection);
    }).detach();
}

void FdbClient::fetchClusterStatus() {
    if (!m_db) return;
    bool expected = false;
    if (!m_statusBusy.compare_exchange_strong(expected, true)) {
        return;
    }

    std::thread([this]() {
        static const char kStatusKey[] = "\xff\xff/status/json";
        FDBTransaction* tr = nullptr;
        fdb_error_t err = fdb_database_create_transaction(m_db, &tr);
        if (err) {
            const QString msg = QStringLiteral("Transaction create error: %1").arg(QString::fromUtf8(fdb_get_error(err)));
            QMetaObject::invokeMethod(this, [this, msg]() {
                m_clusterStatusJson = msg;
                emit clusterStatusJsonChanged();
                m_statusBusy.store(false);
            }, Qt::QueuedConnection);
            return;
        }

        applyCommonTxOptions(tr, true);
        FDBFuture* f = fdb_transaction_get(tr, reinterpret_cast<const uint8_t*>(kStatusKey),
                                           static_cast<int>(sizeof(kStatusKey) - 1), 1);
        fdb_future_block_until_ready(f);
        err = fdb_future_get_error(f);

        QString json;
        if (err) {
            json = QStringLiteral("Status read error (%1): %2").arg(err).arg(QString::fromUtf8(fdb_get_error(err)));
        } else {
            fdb_bool_t present = 0;
            const uint8_t* val = nullptr;
            int len = 0;
            err = fdb_future_get_value(f, &present, &val, &len);
            if (err) {
                json = QStringLiteral("Status value error (%1): %2").arg(err).arg(QString::fromUtf8(fdb_get_error(err)));
            } else if (present) {
                json = QString::fromUtf8(reinterpret_cast<const char*>(val), len);
            } else {
                json = QStringLiteral("Status key not found.");
            }
        }
        fdb_future_destroy(f);
        fdb_transaction_destroy(tr);

        QMetaObject::invokeMethod(this, [this, json]() {
            m_clusterStatusJson = json;
            emit clusterStatusJsonChanged();
            m_statusBusy.store(false);
        }, Qt::QueuedConnection);
    }).detach();
}
