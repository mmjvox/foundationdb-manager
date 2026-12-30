#include "FdbClient.h"
#include "fdb_c_min.h"
#include "fdb/FdbTuple.h"

#include <QClipboard>
#include <QCoreApplication>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QMetaObject>
#include <QSettings>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QTimer>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <functional>
#include <memory>

namespace {
QByteArray uint8ToByteArray(const uint8_t* ptr, int len) {
    if (!ptr || len <= 0) return {};
    return QByteArray(reinterpret_cast<const char*>(ptr), len);
}

void applyCommonTxOptions(FDBTransaction* tr, bool accessSystemKeys, int timeoutMs, int retryLimit, int sizeLimitBytes) {
    int64_t timeoutVal = timeoutMs > 0 ? timeoutMs : 15000;
    fdb_transaction_set_option(tr, FDB_TR_OPTION_TIMEOUT,
                               reinterpret_cast<const uint8_t*>(&timeoutVal), sizeof(timeoutVal));
    int64_t retryVal = retryLimit >= 0 ? retryLimit : 3;
    fdb_transaction_set_option(tr, FDB_TR_OPTION_RETRY_LIMIT,
                               reinterpret_cast<const uint8_t*>(&retryVal), sizeof(retryVal));
    if (sizeLimitBytes > 0) {
        int64_t sizeVal = sizeLimitBytes;
        fdb_transaction_set_option(tr, FDB_TR_OPTION_SIZE_LIMIT,
                                   reinterpret_cast<const uint8_t*>(&sizeVal), sizeof(sizeVal));
    }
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
    : QObject(parent) {
    loadLastSettings();
}

FdbClient::~FdbClient() {
    saveLastSettings();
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

void FdbClient::loadLastSettings() {
    m_loadingSettings = true;
    QSettings settings(QStringLiteral("fdbmanager"), QStringLiteral("fdbmanager"));
    settings.beginGroup(QStringLiteral("last_session"));
    m_lastClusterFile = settings.value(QStringLiteral("clusterFile")).toString();
    m_autoConnect = settings.value(QStringLiteral("autoConnect"), false).toBool();
    m_readOnly = settings.value(QStringLiteral("readOnly"), true).toBool();
    m_accessSystemKeys = settings.value(QStringLiteral("accessSystemKeys"), false).toBool();
    m_timeoutMs = qMax(0, settings.value(QStringLiteral("timeoutMs"), 15000).toInt());
    m_retryLimit = qMax(0, settings.value(QStringLiteral("retryLimit"), 3).toInt());
    m_sizeLimitBytes = qMax(0, settings.value(QStringLiteral("sizeLimitBytes"), 0).toInt());
    m_locationCacheSize = qMax(1, settings.value(QStringLiteral("locationCacheSize"), 100000).toInt());
    m_maxWatches = qMax(1, settings.value(QStringLiteral("maxWatches"), 10000).toInt());
    settings.endGroup();
    m_loadingSettings = false;
}

void FdbClient::saveLastSettings() const {
    if (m_loadingSettings) return;
    QSettings settings(QStringLiteral("fdbmanager"), QStringLiteral("fdbmanager"));
    settings.beginGroup(QStringLiteral("last_session"));
    settings.setValue(QStringLiteral("clusterFile"), m_lastClusterFile);
    settings.setValue(QStringLiteral("autoConnect"), m_autoConnect);
    settings.setValue(QStringLiteral("readOnly"), m_readOnly);
    settings.setValue(QStringLiteral("accessSystemKeys"), m_accessSystemKeys);
    settings.setValue(QStringLiteral("timeoutMs"), m_timeoutMs);
    settings.setValue(QStringLiteral("retryLimit"), m_retryLimit);
    settings.setValue(QStringLiteral("sizeLimitBytes"), m_sizeLimitBytes);
    settings.setValue(QStringLiteral("locationCacheSize"), m_locationCacheSize);
    settings.setValue(QStringLiteral("maxWatches"), m_maxWatches);
    settings.endGroup();
}

void FdbClient::setAutoConnect(bool enabled) {
    if (m_autoConnect == enabled) return;
    m_autoConnect = enabled;
    saveLastSettings();
    emit autoConnectChanged();
}

void FdbClient::setReadOnly(bool ro) {
    if (m_readOnly == ro) return;
    m_readOnly = ro;
    saveLastSettings();
    emit readOnlyChanged();
}

void FdbClient::setAccessSystemKeys(bool access) {
    if (m_accessSystemKeys == access) return;
    m_accessSystemKeys = access;
    saveLastSettings();
    emit accessSystemKeysChanged();
}

void FdbClient::setTimeoutMs(int ms) {
    const int clamped = qMax(0, ms);
    if (m_timeoutMs == clamped) return;
    m_timeoutMs = clamped;
    saveLastSettings();
    emit optionsChanged();
}

void FdbClient::setRetryLimit(int limit) {
    const int clamped = qMax(0, limit);
    if (m_retryLimit == clamped) return;
    m_retryLimit = clamped;
    saveLastSettings();
    emit optionsChanged();
}

void FdbClient::setSizeLimitBytes(int bytes) {
    const int clamped = qMax(0, bytes);
    if (m_sizeLimitBytes == clamped) return;
    m_sizeLimitBytes = clamped;
    saveLastSettings();
    emit optionsChanged();
}

void FdbClient::setLocationCacheSize(int size) {
    const int clamped = qMax(1, size);
    if (m_locationCacheSize == clamped) return;
    m_locationCacheSize = clamped;
    if (m_db) {
        const int64_t val = m_locationCacheSize;
        fdb_database_set_option(m_db, FDB_DB_OPTION_LOCATION_CACHE_SIZE,
                                reinterpret_cast<const uint8_t*>(&val), sizeof(val));
    }
    saveLastSettings();
    emit optionsChanged();
}

void FdbClient::setMaxWatches(int maxWatches) {
    const int clamped = qMax(1, maxWatches);
    if (m_maxWatches == clamped) return;
    m_maxWatches = clamped;
    if (m_db) {
        const int64_t val = m_maxWatches;
        fdb_database_set_option(m_db, FDB_DB_OPTION_MAX_WATCHES,
                                reinterpret_cast<const uint8_t*>(&val), sizeof(val));
    }
    saveLastSettings();
    emit optionsChanged();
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

QString FdbClient::statusKind() const {
    if (m_statusMessage.contains(QStringLiteral("error"), Qt::CaseInsensitive) ||
        m_statusMessage.contains(QStringLiteral("failed"), Qt::CaseInsensitive) ||
        m_statusMessage.contains(QStringLiteral("invalid"), Qt::CaseInsensitive)) {
        return QStringLiteral("error");
    }
    if (m_statusMessage.contains(QStringLiteral("blocked"), Qt::CaseInsensitive) ||
        m_statusMessage.contains(QStringLiteral("warning"), Qt::CaseInsensitive)) {
        return QStringLiteral("warning");
    }
    if (m_statusMessage.contains(QStringLiteral("successfully"), Qt::CaseInsensitive) ||
        m_statusMessage.contains(QStringLiteral("connected:"), Qt::CaseInsensitive) ||
        m_statusMessage.contains(QStringLiteral("saved"), Qt::CaseInsensitive) ||
        m_statusMessage.contains(QStringLiteral("deleted"), Qt::CaseInsensitive) ||
        m_statusMessage.contains(QStringLiteral("applied"), Qt::CaseInsensitive) ||
        m_statusMessage.contains(QStringLiteral("committed"), Qt::CaseInsensitive) ||
        m_statusMessage.contains(QStringLiteral("copied"), Qt::CaseInsensitive) ||
        m_statusMessage.contains(QStringLiteral("exported"), Qt::CaseInsensitive)) {
        return QStringLiteral("success");
    }
    return QStringLiteral("info");
}

void FdbClient::appendAudit(const QString& action, const QString& detail) {
    const QString ts = QDateTime::currentDateTime().toString(QStringLiteral("HH:mm:ss"));
    m_auditLog.prepend(QStringLiteral("[%1] %2: %3").arg(ts, action, detail));
    if (m_auditLog.size() > 500) {
        m_auditLog.removeLast();
    }
    emit auditLogChanged();
}

void FdbClient::clearAuditLog() {
    if (m_auditLog.isEmpty()) return;
    m_auditLog.clear();
    emit auditLogChanged();
}

QStringList FdbClient::pendingBatchPreview() const {
    QStringList out;
    out.reserve(m_pendingBatch.size());
    for (const auto& op : m_pendingBatch) {
        out.push_back(op.label);
    }
    return out;
}

void FdbClient::queueSet(const QString& key, const QString& value, bool isHex) {
    bool okKey = true, okVal = true;
    const QByteArray k = parseInput(key, isHex, &okKey);
    const QByteArray v = parseInput(value, isHex, &okVal);
    if (!okKey || !okVal) {
        setStatus(QStringLiteral("Invalid hex input"));
        return;
    }
    m_pendingBatch.push_back({false, k, v, QStringLiteral("SET %1 = %2").arg(key, value)});
    emit pendingBatchChanged();
    setStatus(QStringLiteral("Queued SET (%1 pending)").arg(m_pendingBatch.size()));
}

void FdbClient::queueDelete(const QString& key, bool isHex) {
    bool okKey = true;
    const QByteArray k = parseInput(key, isHex, &okKey);
    if (!okKey) {
        setStatus(QStringLiteral("Invalid hex key"));
        return;
    }
    m_pendingBatch.push_back({true, k, {}, QStringLiteral("DELETE %1").arg(key)});
    emit pendingBatchChanged();
    setStatus(QStringLiteral("Queued DELETE (%1 pending)").arg(m_pendingBatch.size()));
}

void FdbClient::removeBatchAt(int index) {
    if (index < 0 || index >= m_pendingBatch.size()) return;
    m_pendingBatch.removeAt(index);
    emit pendingBatchChanged();
    setStatus(QStringLiteral("Removed item from batch (%1 remaining)").arg(m_pendingBatch.size()));
}

void FdbClient::clearBatch() {
    if (m_pendingBatch.isEmpty()) return;
    m_pendingBatch.clear();
    emit pendingBatchChanged();
    setStatus(QStringLiteral("Batch queue cleared"));
}

void FdbClient::commitBatch() {
    if (m_pendingBatch.isEmpty()) return;
    const auto ops = m_pendingBatch;
    const int count = ops.size();
    runWriteTx(
        QStringLiteral("Committing batch (%1 ops)...").arg(count),
        QStringLiteral("Batch committed (%1 ops)").arg(count),
        QStringLiteral("Batch commit error"),
        QStringLiteral("BATCH"),
        QStringLiteral("%1 ops committed").arg(count),
        [ops](FDBTransaction* tr) {
            for (const auto& op : ops) {
                if (op.isDelete) {
                    fdb_transaction_clear(tr, reinterpret_cast<const uint8_t*>(op.key.constData()), op.key.size());
                } else {
                    fdb_transaction_set(tr,
                                        reinterpret_cast<const uint8_t*>(op.key.constData()), op.key.size(),
                                        reinterpret_cast<const uint8_t*>(op.value.constData()), op.value.size());
                }
            }
        },
        [this]() {
            m_pendingBatch.clear();
            emit pendingBatchChanged();
        });
}

bool FdbClient::ensureNetworkStarted() {
    if (m_networkStarted.load()) return true;

    fdb_error_t err = fdb_select_api_version(FDB_API_VERSION);
    if (err) {
        setStatus(QStringLiteral("fdb_select_api_version failed: %1").arg(QString::fromUtf8(fdb_get_error(err))));
        return false;
    }

    const QString extClientDir = QCoreApplication::applicationDirPath() + QStringLiteral("/fdblib");
    if (QDir(extClientDir).exists()) {
        const QByteArray dirBytes = extClientDir.toUtf8();
        err = fdb_network_set_option(
            FDB_NET_OPTION_EXTERNAL_CLIENT_DIRECTORY,
            reinterpret_cast<const uint8_t*>(dirBytes.constData()),
            dirBytes.size());
        if (err) {
            setStatus(QStringLiteral("fdb_network_set_option failed: %1").arg(QString::fromUtf8(fdb_get_error(err))));
            return false;
        }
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
    if (isHex) {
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

    const QString trimmed = text.trimmed();
    if (trimmed.startsWith('(') && trimmed.endsWith(')')) {
        const QString asJson = QLatin1Char('[') + trimmed.mid(1, trimmed.size() - 2) + QLatin1Char(']');
        QJsonParseError parseErr{};
        const QJsonDocument doc = QJsonDocument::fromJson(asJson.toUtf8(), &parseErr);
        if (parseErr.error == QJsonParseError::NoError && doc.isArray()) {
            fdb::FdbTuple tuple;
            for (const QJsonValue& val : doc.array()) {
                if (val.isNull()) {
                    tuple.add(nullptr);
                } else if (val.isBool()) {
                    tuple.add(val.toBool());
                } else if (val.isString()) {
                    tuple.add(val.toString().toStdString());
                } else if (val.isDouble()) {
                    const double d = val.toDouble();
                    const double i = std::trunc(d);
                    if (d == i && d >= static_cast<double>(INT64_MIN) && d <= static_cast<double>(INT64_MAX)) {
                        tuple.add(static_cast<int64_t>(i));
                    } else {
                        tuple.add(d);
                    }
                }
            }
            const auto packed = tuple.pack();
            return QByteArray(reinterpret_cast<const char*>(packed.data()), static_cast<qsizetype>(packed.size()));
        }
    }

    return text.toUtf8();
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

    const QString target = clusterFilePath.trimmed();
    if (target.isEmpty()) {
        setStatus(QStringLiteral("Connect failed: empty cluster file or connection string"));
        setBusy(false);
        return;
    }

    const QFileInfo fi(target);
    const bool isReadableFile = fi.exists() && fi.isFile() && fi.isReadable();
    const QByteArray targetBytes = target.toUtf8();
    fdb_error_t err = isReadableFile
        ? fdb_create_database(targetBytes.constData(), &m_db)
        : fdb_create_database_from_connection_string(targetBytes.constData(), &m_db);
    if (err || !m_db) {
        m_connected = false;
        emit connectedChanged();
        setStatus(QStringLiteral("Connect failed (%1): %2")
                      .arg(isReadableFile ? QStringLiteral("file") : QStringLiteral("connection string"))
                      .arg(QString::fromUtf8(fdb_get_error(err))));
        setBusy(false);
        return;
    }

    m_lastClusterFile = target;
    emit lastClusterFileChanged();
    saveLastSettings();

    const int64_t locVal = m_locationCacheSize;
    fdb_database_set_option(m_db, FDB_DB_OPTION_LOCATION_CACHE_SIZE,
                            reinterpret_cast<const uint8_t*>(&locVal), sizeof(locVal));
    const int64_t watchVal = m_maxWatches;
    fdb_database_set_option(m_db, FDB_DB_OPTION_MAX_WATCHES,
                            reinterpret_cast<const uint8_t*>(&watchVal), sizeof(watchVal));

    m_connected = true;
    emit connectedChanged();
    setStatus(QStringLiteral("Connected (%1): %2")
                  .arg(isReadableFile ? QStringLiteral("file") : QStringLiteral("connection string"))
                  .arg(target));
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

void FdbClient::reloadCurrentPageIfLoaded() {
    if (!m_db || m_activeEndKey.isEmpty() || m_busy) return;
    loadPageInternal(m_activeBeginKey, m_activeEndKey, m_activeLimit, m_activeSnapshot, m_activeAccessSys);
}

void FdbClient::runWriteTx(const QString& startMsg,
                           const QString& successMsg,
                           const QString& errorPrefix,
                           const QString& auditAction,
                           const QString& auditDetail,
                           std::function<void(FDBTransaction*)> populate,
                           std::function<void()> onSuccess) {
    if (!m_db || m_busy) return;
    if (m_readOnly) {
        setStatus(QStringLiteral("Blocked: Read-Only mode is enabled"));
        return;
    }

    setBusy(true);
    setStatus(startMsg);

    FDBTransaction* tr = nullptr;
    fdb_error_t err = fdb_database_create_transaction(m_db, &tr);
    if (err) {
        setStatus(QStringLiteral("Transaction create error: %1").arg(QString::fromUtf8(fdb_get_error(err))));
        setBusy(false);
        return;
    }

    applyCommonTxOptions(tr, m_accessSystemKeys, m_timeoutMs, m_retryLimit, m_sizeLimitBytes);

    auto attempt = std::make_shared<std::function<void()>>();
    *attempt = [this, tr, attempt, successMsg, errorPrefix, auditAction, auditDetail, populate, onSuccess]() {
        populate(tr);
        FDBFuture* commitFuture = fdb_transaction_commit(tr);
        attachFutureCallback(commitFuture, [this, tr, attempt, successMsg, errorPrefix, auditAction, auditDetail, onSuccess](FDBFuture* f) {
            const fdb_error_t ferr = fdb_future_get_error(f);
            fdb_future_destroy(f);

            if (!ferr) {
                fdb_transaction_destroy(tr);
                QMetaObject::invokeMethod(this, [this, successMsg, auditAction, auditDetail, onSuccess]() {
                    setStatus(successMsg);
                    if (!auditAction.isEmpty()) {
                        appendAudit(auditAction, auditDetail);
                    }
                    if (onSuccess) onSuccess();
                    setBusy(false);
                    reloadCurrentPageIfLoaded();
                }, Qt::QueuedConnection);
                return;
            }

            FDBFuture* onErrFuture = fdb_transaction_on_error(tr, ferr);
            attachFutureCallback(onErrFuture, [this, tr, attempt, errorPrefix](FDBFuture* ef) {
                const fdb_error_t onErrCode = fdb_future_get_error(ef);
                fdb_future_destroy(ef);
                if (!onErrCode) {
                    (*attempt)();
                } else {
                    fdb_transaction_destroy(tr);
                    QMetaObject::invokeMethod(this, [this, errorPrefix, onErrCode]() {
                        setStatus(QStringLiteral("%1: %2").arg(errorPrefix, QString::fromUtf8(fdb_get_error(onErrCode))));
                        setBusy(false);
                    }, Qt::QueuedConnection);
                }
            });
        });
    };

    (*attempt)();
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

    applyCommonTxOptions(tr, accessSys, m_timeoutMs, m_retryLimit, m_sizeLimitBytes);

    auto attempt = std::make_shared<std::function<void()>>();
    *attempt = [this, tr, attempt, beginKey, endKey, limit, snapshot]() {
        FDBFuture* future = fdb_transaction_get_range(
            tr,
            reinterpret_cast<const uint8_t*>(beginKey.constData()), beginKey.size(), 1, 1,
            reinterpret_cast<const uint8_t*>(endKey.constData()), endKey.size(), 0, 1,
            limit, 0, FDB_STREAMING_MODE_EXACT, 1, snapshot ? 1 : 0, 0);

        attachFutureCallback(future, [this, tr, attempt](FDBFuture* f) {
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

            if (!ferr) {
                fdb_transaction_destroy(tr);
                QMetaObject::invokeMethod(this, [this, entries = std::move(entries), more]() mutable {
                    m_model.setEntries(std::move(entries));
                    m_hasMore = (more != 0);
                    emit hasMoreChanged();
                    setStatus(QStringLiteral("Page %1: loaded %2 keys%3")
                                  .arg(pageNumber())
                                  .arg(m_model.count())
                                  .arg(m_hasMore ? QStringLiteral(" (more available)") : QString()));
                    setBusy(false);
                }, Qt::QueuedConnection);
                return;
            }

            FDBFuture* onErrFuture = fdb_transaction_on_error(tr, ferr);
            attachFutureCallback(onErrFuture, [this, tr, attempt](FDBFuture* ef) {
                const fdb_error_t onErrCode = fdb_future_get_error(ef);
                fdb_future_destroy(ef);
                if (!onErrCode) {
                    (*attempt)();
                } else {
                    fdb_transaction_destroy(tr);
                    QMetaObject::invokeMethod(this, [this, onErrCode]() {
                        setStatus(QStringLiteral("Read error: %1").arg(QString::fromUtf8(fdb_get_error(onErrCode))));
                        setBusy(false);
                    }, Qt::QueuedConnection);
                }
            });
        });
    };

    (*attempt)();
}

void FdbClient::setValue(const QString& key, const QString& value, bool isHex) {
    bool okKey = true, okVal = true;
    const QByteArray k = parseInput(key, isHex, &okKey);
    const QByteArray v = parseInput(value, isHex, &okVal);
    if (!okKey || !okVal) {
        setStatus(QStringLiteral("Invalid hex input"));
        return;
    }

    runWriteTx(
        QStringLiteral("Writing key..."),
        QStringLiteral("Key saved successfully"),
        QStringLiteral("Write error"),
        QStringLiteral("SET"),
        QStringLiteral("%1 (%2 B)").arg(key).arg(v.size()),
        [k, v](FDBTransaction* tr) {
            fdb_transaction_set(tr,
                                reinterpret_cast<const uint8_t*>(k.constData()), k.size(),
                                reinterpret_cast<const uint8_t*>(v.constData()), v.size());
        });
}

void FdbClient::atomicOp(const QString& key, const QString& param, const QString& opName, bool isHex) {
    if (!m_db || m_busy) return;
    if (m_readOnly) {
        setStatus(QStringLiteral("Blocked: Read-Only mode is enabled"));
        return;
    }

    FDBMutationType op = FDB_MUTATION_TYPE_ADD;
    if (opName == QStringLiteral("bit_and")) op = FDB_MUTATION_TYPE_BIT_AND;
    else if (opName == QStringLiteral("bit_or")) op = FDB_MUTATION_TYPE_BIT_OR;
    else if (opName == QStringLiteral("bit_xor")) op = FDB_MUTATION_TYPE_BIT_XOR;
    else if (opName == QStringLiteral("max")) op = FDB_MUTATION_TYPE_MAX;
    else if (opName == QStringLiteral("min")) op = FDB_MUTATION_TYPE_MIN;

    bool okKey = true, okParam = true;
    const QByteArray k = parseInput(key, isHex, &okKey);
    const QByteArray p = parseInput(param, isHex, &okParam);
    if (!okKey || !okParam) {
        setStatus(QStringLiteral("Invalid hex input"));
        return;
    }

    runWriteTx(
        QStringLiteral("Applying atomic op (%1)...").arg(opName),
        QStringLiteral("Atomic op (%1) applied").arg(opName),
        QStringLiteral("Atomic op error"),
        QStringLiteral("ATOMIC"),
        QStringLiteral("%1 on %2").arg(opName, key),
        [k, p, op](FDBTransaction* tr) {
            fdb_transaction_atomic_op(tr,
                                      reinterpret_cast<const uint8_t*>(k.constData()), k.size(),
                                      reinterpret_cast<const uint8_t*>(p.constData()), p.size(),
                                      op);
        });
}

void FdbClient::deleteKey(const QString& key, bool isHex) {
    bool okKey = true;
    const QByteArray k = parseInput(key, isHex, &okKey);
    if (!okKey) {
        setStatus(QStringLiteral("Invalid hex key"));
        return;
    }

    runWriteTx(
        QStringLiteral("Deleting key..."),
        QStringLiteral("Key deleted"),
        QStringLiteral("Delete error"),
        QStringLiteral("DELETE"),
        key,
        [k](FDBTransaction* tr) {
            fdb_transaction_clear(tr, reinterpret_cast<const uint8_t*>(k.constData()), k.size());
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

    QStringList messages;
    auto collectMessages = [&messages](const QJsonArray& arr, const QString& prefix) {
        for (const QJsonValue& item : arr) {
            if (!item.isObject()) continue;
            const QJsonObject obj = item.toObject();
            const QString desc = obj.value(QStringLiteral("description")).toString();
            const QString name = obj.value(QStringLiteral("name")).toString();
            const QString text = !desc.isEmpty() ? desc : name;
            if (!text.isEmpty()) {
                messages.push_back(prefix.isEmpty() ? text : QStringLiteral("[%1] %2").arg(prefix, text));
            }
        }
    };
    collectMessages(dbStatus.value(QStringLiteral("messages")).toArray(), QStringLiteral("DB"));
    collectMessages(client.value(QStringLiteral("messages")).toArray(), QStringLiteral("CLIENT"));
    collectMessages(cluster.value(QStringLiteral("messages")).toArray(), QStringLiteral("CLUSTER"));
    summary.insert(QStringLiteral("messages"), messages);
    return summary;
}

void FdbClient::clearRange(const QString& prefix, bool isHex) {
    if (!m_db || m_busy) return;
    if (m_readOnly) {
        setStatus(QStringLiteral("Blocked: Read-Only mode is enabled"));
        return;
    }

    bool ok = true;
    const QByteArray beginKey = parseInput(prefix, isHex, &ok);
    if (!ok) {
        setStatus(QStringLiteral("Invalid hex prefix"));
        return;
    }
    if (beginKey.isEmpty() && !m_accessSystemKeys) {
        // Keep full user-space clear allowed only when explicitly confirmed from UI
    }

    const QByteArray endKey = beginKey.isEmpty()
        ? (m_accessSystemKeys ? QByteArray("\xFF\xFF", 2) : QByteArray("\xFF", 1))
        : strinc(beginKey);

    runWriteTx(
        QStringLiteral("Clearing range..."),
        QStringLiteral("Range cleared successfully"),
        QStringLiteral("Clear range error"),
        QStringLiteral("CLEAR_RANGE"),
        prefix.isEmpty() ? QStringLiteral("(all keys)") : prefix,
        [beginKey, endKey](FDBTransaction* tr) {
            fdb_transaction_clear_range(tr,
                                        reinterpret_cast<const uint8_t*>(beginKey.constData()), beginKey.size(),
                                        reinterpret_cast<const uint8_t*>(endKey.constData()), endKey.size());
        },
        [this]() {
            m_model.clear();
            m_hasMore = false;
            emit hasMoreChanged();
        });
}

void FdbClient::exportCurrentToJson(const QString& filePath) {
    if (filePath.trimmed().isEmpty()) {
        setStatus(QStringLiteral("Export path is empty"));
        return;
    }

    QJsonArray arr;
    for (const auto& entry : m_model.entries()) {
        QJsonObject obj;
        obj.insert(QStringLiteral("key_hex"), QString::fromLatin1(entry.key.toHex()));
        obj.insert(QStringLiteral("value_hex"), QString::fromLatin1(entry.value.toHex()));
        arr.append(obj);
    }

    QFile file(filePath.trimmed());
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        setStatus(QStringLiteral("Export failed: cannot open file"));
        return;
    }
    file.write(QJsonDocument(arr).toJson(QJsonDocument::Indented));
    file.close();
    setStatus(QStringLiteral("Exported %1 keys to %2").arg(arr.size()).arg(filePath.trimmed()));
}

void FdbClient::importFromJson(const QString& filePath) {
    if (!m_db || m_busy) return;
    if (m_readOnly) {
        setStatus(QStringLiteral("Blocked: Read-Only mode is enabled"));
        return;
    }

    QFile file(filePath.trimmed());
    if (!file.open(QIODevice::ReadOnly)) {
        setStatus(QStringLiteral("Import failed: cannot open file"));
        return;
    }

    QJsonParseError parseErr{};
    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll(), &parseErr);
    file.close();
    if (parseErr.error != QJsonParseError::NoError || !doc.isArray()) {
        setStatus(QStringLiteral("Import failed: invalid JSON array"));
        return;
    }

    const QJsonArray arr = doc.array();
    QVector<KeyValueEntry> items;
    items.reserve(arr.size());
    for (const QJsonValue& item : arr) {
        if (!item.isObject()) continue;
        const QJsonObject obj = item.toObject();
        const QByteArray k = QByteArray::fromHex(obj.value(QStringLiteral("key_hex")).toString().toLatin1());
        const QByteArray v = QByteArray::fromHex(obj.value(QStringLiteral("value_hex")).toString().toLatin1());
        if (k.isEmpty()) continue;
        items.push_back({k, v});
    }
    const int written = items.size();

    runWriteTx(
        QStringLiteral("Importing %1 keys...").arg(written),
        QStringLiteral("Imported %1 keys successfully").arg(written),
        QStringLiteral("Import error"),
        QStringLiteral("IMPORT"),
        QStringLiteral("%1 keys imported").arg(written),
        [items](FDBTransaction* tr) {
            for (const auto& entry : items) {
                fdb_transaction_set(tr,
                                    reinterpret_cast<const uint8_t*>(entry.key.constData()), entry.key.size(),
                                    reinterpret_cast<const uint8_t*>(entry.value.constData()), entry.value.size());
            }
        });
}

QStringList FdbClient::profileNames() const {
    QSettings settings(QStringLiteral("fdbmanager"), QStringLiteral("fdbmanager"));
    settings.beginGroup(QStringLiteral("profiles"));
    QStringList names = settings.childGroups();
    settings.endGroup();
    names.sort(Qt::CaseInsensitive);
    return names;
}

void FdbClient::saveProfile(const QString& name, const QString& clusterFilePath) {
    const QString trimmed = name.trimmed();
    if (trimmed.isEmpty()) {
        setStatus(QStringLiteral("Profile name cannot be empty"));
        return;
    }
    QSettings settings(QStringLiteral("fdbmanager"), QStringLiteral("fdbmanager"));
    settings.beginGroup(QStringLiteral("profiles/") + trimmed);
    settings.setValue(QStringLiteral("clusterFile"), clusterFilePath.trimmed());
    settings.setValue(QStringLiteral("readOnly"), m_readOnly);
    settings.setValue(QStringLiteral("accessSystemKeys"), m_accessSystemKeys);
    settings.setValue(QStringLiteral("timeoutMs"), m_timeoutMs);
    settings.setValue(QStringLiteral("retryLimit"), m_retryLimit);
    settings.setValue(QStringLiteral("sizeLimitBytes"), m_sizeLimitBytes);
    settings.endGroup();
    emit profilesChanged();
    setStatus(QStringLiteral("Profile saved: %1").arg(trimmed));
}

QString FdbClient::loadProfile(const QString& name) {
    const QString trimmed = name.trimmed();
    if (trimmed.isEmpty()) return {};
    QSettings settings(QStringLiteral("fdbmanager"), QStringLiteral("fdbmanager"));
    settings.beginGroup(QStringLiteral("profiles/") + trimmed);
    const QString clusterFile = settings.value(QStringLiteral("clusterFile")).toString();
    setReadOnly(settings.value(QStringLiteral("readOnly"), true).toBool());
    setAccessSystemKeys(settings.value(QStringLiteral("accessSystemKeys"), false).toBool());
    setTimeoutMs(settings.value(QStringLiteral("timeoutMs"), 15000).toInt());
    setRetryLimit(settings.value(QStringLiteral("retryLimit"), 3).toInt());
    setSizeLimitBytes(settings.value(QStringLiteral("sizeLimitBytes"), 0).toInt());
    settings.endGroup();
    setStatus(QStringLiteral("Profile loaded: %1").arg(trimmed));
    return clusterFile;
}

void FdbClient::deleteProfile(const QString& name) {
    const QString trimmed = name.trimmed();
    if (trimmed.isEmpty()) return;
    QSettings settings(QStringLiteral("fdbmanager"), QStringLiteral("fdbmanager"));
    settings.beginGroup(QStringLiteral("profiles"));
    settings.remove(trimmed);
    settings.endGroup();
    emit profilesChanged();
    setStatus(QStringLiteral("Profile deleted: %1").arg(trimmed));
}

void FdbClient::copyToClipboard(const QString& text) {
    if (auto* cb = QGuiApplication::clipboard()) {
        cb->setText(text);
        setStatus(QStringLiteral("Copied to clipboard (%1 chars)").arg(text.size()));
    }
}

QString FdbClient::formatJson(const QString& text) const {
    QJsonParseError err{};
    const QJsonDocument doc = QJsonDocument::fromJson(text.toUtf8(), &err);
    if (err.error != QJsonParseError::NoError) {
        return text;
    }
    return QString::fromUtf8(doc.toJson(QJsonDocument::Indented)).trimmed();
}

QString FdbClient::minifyJson(const QString& text) const {
    QJsonParseError err{};
    const QJsonDocument doc = QJsonDocument::fromJson(text.toUtf8(), &err);
    if (err.error != QJsonParseError::NoError) {
        return text;
    }
    return QString::fromUtf8(doc.toJson(QJsonDocument::Compact));
}

bool FdbClient::isValidJson(const QString& text) const {
    const QByteArray trimmed = text.trimmed().toUtf8();
    if (trimmed.size() < 2) return false;
    QJsonParseError err{};
    const QJsonDocument doc = QJsonDocument::fromJson(trimmed, &err);
    return err.error == QJsonParseError::NoError && (doc.isObject() || doc.isArray());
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

    applyCommonTxOptions(tr, true, m_timeoutMs, m_retryLimit, m_sizeLimitBytes);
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
