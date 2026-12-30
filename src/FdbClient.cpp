#include "FdbClient.h"
#include "fdb_c_min.h"

#include <QMetaObject>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QTimer>
#include <cstdint>
#include <cstring>
#include <functional>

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

void attachFutureCallback(FDBFuture* future, std::function<void(FDBFuture*)> handler) {
    auto* fn = new std::function<void(FDBFuture*)>(std::move(handler));
    fdb_error_t err = fdb_future_set_callback(
        future,
        [](FDBFuture* f, void* param) {
            auto* cb = static_cast<std::function<void(FDBFuture*)>*>(param);
            (*cb)(f);
            delete cb;
        },
        fn);
    if (err) {
        (*fn)(future);
        delete fn;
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

    m_activeBeginKey = beginKey;
    m_activeEndKey = endKey;
    m_activeLimit = qBound(1, limit, 5000);
    m_activeSnapshot = snapshot;
    m_activeAccessSys = m_accessSystemKeys;
    m_pageStack.clear();
    emit paginationChanged();

    loadPageInternal(m_activeBeginKey, m_activeEndKey, m_activeLimit, m_activeSnapshot, m_activeAccessSys);
}

void FdbClient::loadNextPage() {
    if (!m_db || m_busy || !m_hasMore || m_model.count() == 0) return;

    m_pageStack.push_back(m_activeBeginKey);
    QByteArray nextBegin = m_model.lastKey();
    nextBegin.append('\0');
    m_activeBeginKey = nextBegin;
    emit paginationChanged();

    loadPageInternal(m_activeBeginKey, m_activeEndKey, m_activeLimit, m_activeSnapshot, m_activeAccessSys);
}

void FdbClient::loadPrevPage() {
    if (!m_db || m_busy || m_pageStack.isEmpty()) return;

    m_activeBeginKey = m_pageStack.takeLast();
    emit paginationChanged();

    loadPageInternal(m_activeBeginKey, m_activeEndKey, m_activeLimit, m_activeSnapshot, m_activeAccessSys);
}

void FdbClient::loadPageInternal(const QByteArray& beginKey, const QByteArray& endKey, int limit, bool snapshot, bool accessSys) {
    setBusy(true);
    setStatus(QStringLiteral("Loading page %1...").arg(pageNumber()));

    FDBTransaction* tr = nullptr;
    fdb_error_t err = fdb_database_create_transaction(m_db, &tr);
    if (err) {
        setStatus(QStringLiteral("Transaction create error: %1").arg(QString::fromUtf8(fdb_get_error(err))));
        setBusy(false);
        return;
    }

    applyCommonTxOptions(tr, accessSys);

    FDBFuture* future = fdb_transaction_get_range(
        tr,
        reinterpret_cast<const uint8_t*>(beginKey.constData()), beginKey.size(), 1, 1,
        reinterpret_cast<const uint8_t*>(endKey.constData()), endKey.size(), 0, 1,
        limit, 0, FDB_STREAMING_MODE_EXACT, 1, snapshot ? 1 : 0, 0);

    attachFutureCallback(future, [this, tr](FDBFuture* f) {
        fdb_error_t ferr = fdb_future_get_error(f);
        QVector<KeyValueEntry> entries;
        fdb_bool_t more = 0;
        if (!ferr) {
            const FDBKeyValue* kvs = nullptr;
            int count = 0;
            ferr = fdb_future_get_keyvalue_array(f, &kvs, &count, &more);
            if (!ferr && kvs) {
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

        QMetaObject::invokeMethod(this, [this, ferr, entries = std::move(entries), more]() mutable {
            if (ferr) {
                setStatus(QStringLiteral("Read error: %1").arg(QString::fromUtf8(fdb_get_error(ferr))));
            } else {
                m_model.setEntries(std::move(entries));
                m_hasMore = (more != 0);
                emit hasMoreChanged();
                setStatus(QStringLiteral("Page %1: loaded %2 keys%3")
                              .arg(pageNumber())
                              .arg(m_model.count())
                              .arg(m_hasMore ? QStringLiteral(" (more available)") : QString()));
            }
            setBusy(false);
        }, Qt::QueuedConnection);
    });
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

    setBusy(true);
    setStatus(QStringLiteral("Writing key..."));

    FDBTransaction* tr = nullptr;
    fdb_error_t err = fdb_database_create_transaction(m_db, &tr);
    if (err) {
        setStatus(QStringLiteral("Transaction create error: %1").arg(QString::fromUtf8(fdb_get_error(err))));
        setBusy(false);
        return;
    }

    applyCommonTxOptions(tr, m_accessSystemKeys);
    fdb_transaction_set(tr,
                        reinterpret_cast<const uint8_t*>(k.constData()), k.size(),
                        reinterpret_cast<const uint8_t*>(v.constData()), v.size());
    FDBFuture* future = fdb_transaction_commit(tr);

    attachFutureCallback(future, [this, tr](FDBFuture* f) {
        const fdb_error_t ferr = fdb_future_get_error(f);
        fdb_future_destroy(f);
        fdb_transaction_destroy(tr);

        QMetaObject::invokeMethod(this, [this, ferr]() {
            if (ferr) {
                setStatus(QStringLiteral("Write error: %1").arg(QString::fromUtf8(fdb_get_error(ferr))));
            } else {
                setStatus(QStringLiteral("Key saved successfully"));
            }
            setBusy(false);
        }, Qt::QueuedConnection);
    });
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

    setBusy(true);
    setStatus(QStringLiteral("Deleting key..."));

    FDBTransaction* tr = nullptr;
    fdb_error_t err = fdb_database_create_transaction(m_db, &tr);
    if (err) {
        setStatus(QStringLiteral("Transaction create error: %1").arg(QString::fromUtf8(fdb_get_error(err))));
        setBusy(false);
        return;
    }

    applyCommonTxOptions(tr, m_accessSystemKeys);
    fdb_transaction_clear(tr, reinterpret_cast<const uint8_t*>(k.constData()), k.size());
    FDBFuture* future = fdb_transaction_commit(tr);

    attachFutureCallback(future, [this, tr](FDBFuture* f) {
        const fdb_error_t ferr = fdb_future_get_error(f);
        fdb_future_destroy(f);
        fdb_transaction_destroy(tr);

        QMetaObject::invokeMethod(this, [this, ferr]() {
            if (ferr) {
                setStatus(QStringLiteral("Delete error: %1").arg(QString::fromUtf8(fdb_get_error(ferr))));
            } else {
                setStatus(QStringLiteral("Key deleted"));
            }
            setBusy(false);
        }, Qt::QueuedConnection);
    });
}

QVariantMap FdbClient::parseClusterSummary(const QString& jsonText) {
    QVariantMap summary;
    const QJsonDocument doc = QJsonDocument::fromJson(jsonText.toUtf8());
    if (!doc.isObject()) {
        summary.insert(QStringLiteral("valid"), false);
        return summary;
    }

    const QJsonObject root = doc.object();
    const QJsonObject client = root.value(QStringLiteral("client")).toObject();
    const QJsonObject dbStatus = client.value(QStringLiteral("database_status")).toObject();
    const QJsonObject cluster = root.value(QStringLiteral("cluster")).toObject();
    const QJsonObject config = cluster.value(QStringLiteral("configuration")).toObject();
    const QJsonObject data = cluster.value(QStringLiteral("data")).toObject();
    const QJsonObject workload = cluster.value(QStringLiteral("workload")).toObject();
    const QJsonObject ops = workload.value(QStringLiteral("operations")).toObject();
    const QJsonObject txs = workload.value(QStringLiteral("transactions")).toObject();

    summary.insert(QStringLiteral("valid"), true);
    summary.insert(QStringLiteral("available"), dbStatus.value(QStringLiteral("available")).toBool());
    summary.insert(QStringLiteral("healthy"), dbStatus.value(QStringLiteral("healthy")).toBool());
    summary.insert(QStringLiteral("redundancyMode"), config.value(QStringLiteral("redundancy_mode")).toString(QStringLiteral("-")));
    summary.insert(QStringLiteral("storageEngine"), config.value(QStringLiteral("storage_engine")).toString(QStringLiteral("-")));
    summary.insert(QStringLiteral("processes"), cluster.value(QStringLiteral("processes")).toObject().size());
    summary.insert(QStringLiteral("machines"), cluster.value(QStringLiteral("machines")).toObject().size());
    summary.insert(QStringLiteral("coordinators"), client.value(QStringLiteral("coordinators")).toObject().value(QStringLiteral("coordinators")).toArray().size());
    summary.insert(QStringLiteral("kvMB"), data.value(QStringLiteral("total_kv_size_bytes")).toDouble() / (1024.0 * 1024.0));
    summary.insert(QStringLiteral("diskMB"), data.value(QStringLiteral("total_disk_used_bytes")).toDouble() / (1024.0 * 1024.0));
    summary.insert(QStringLiteral("readHz"), ops.value(QStringLiteral("reads")).toObject().value(QStringLiteral("hz")).toDouble());
    summary.insert(QStringLiteral("writeHz"), ops.value(QStringLiteral("writes")).toObject().value(QStringLiteral("hz")).toDouble());
    summary.insert(QStringLiteral("txStartedHz"), txs.value(QStringLiteral("started")).toObject().value(QStringLiteral("hz")).toDouble());
    summary.insert(QStringLiteral("txCommittedHz"), txs.value(QStringLiteral("committed")).toObject().value(QStringLiteral("hz")).toDouble());
    summary.insert(QStringLiteral("conflictHz"), txs.value(QStringLiteral("conflicted")).toObject().value(QStringLiteral("hz")).toDouble());
    return summary;
}

void FdbClient::fetchClusterStatus() {
    if (!m_db) return;
    bool expected = false;
    if (!m_statusBusy.compare_exchange_strong(expected, true)) {
        return;
    }

    static const char kStatusKey[] = "\xff\xff/status/json";
    FDBTransaction* tr = nullptr;
    fdb_error_t err = fdb_database_create_transaction(m_db, &tr);
    if (err) {
        m_clusterStatusJson = QStringLiteral("Transaction create error: %1").arg(QString::fromUtf8(fdb_get_error(err)));
        m_clusterSummary = parseClusterSummary(m_clusterStatusJson);
        emit clusterStatusJsonChanged();
        m_statusBusy.store(false);
        return;
    }

    applyCommonTxOptions(tr, true);
    FDBFuture* future = fdb_transaction_get(tr, reinterpret_cast<const uint8_t*>(kStatusKey),
                                            static_cast<int>(sizeof(kStatusKey) - 1), 1);

    attachFutureCallback(future, [this, tr](FDBFuture* f) {
        fdb_error_t ferr = fdb_future_get_error(f);
        QString json;
        if (ferr) {
            json = QStringLiteral("Status read error (%1): %2").arg(ferr).arg(QString::fromUtf8(fdb_get_error(ferr)));
        } else {
            fdb_bool_t present = 0;
            const uint8_t* val = nullptr;
            int len = 0;
            ferr = fdb_future_get_value(f, &present, &val, &len);
            if (ferr) {
                json = QStringLiteral("Status value error (%1): %2").arg(ferr).arg(QString::fromUtf8(fdb_get_error(ferr)));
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
            m_clusterSummary = parseClusterSummary(json);
            emit clusterStatusJsonChanged();
            m_statusBusy.store(false);
        }, Qt::QueuedConnection);
    });
}
