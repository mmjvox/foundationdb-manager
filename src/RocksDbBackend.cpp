#include "RocksDbBackend.h"

#include <QMetaObject>
#include <QVariantMap>
#include <rocksdb/db.h>
#include <rocksdb/iterator.h>
#include <rocksdb/options.h>
#include <rocksdb/write_batch.h>
#include <thread>

RocksDbBackend::RocksDbBackend(QObject* parent)
    : KvBackend(parent) {}

RocksDbBackend::~RocksDbBackend() = default;

void RocksDbBackend::setReadOnly(bool ro) {
    if (m_readOnly == ro) return;
    m_readOnly = ro;
    emit readOnlyChanged();
}

void RocksDbBackend::setBusy(bool b) {
    if (m_busy == b) return;
    m_busy = b;
    emit busyChanged();
}

void RocksDbBackend::setStatus(const QString& msg) {
    if (m_statusMessage == msg) return;
    m_statusMessage = msg;
    emit statusMessageChanged();
}

QByteArray RocksDbBackend::parseInput(const QString& text, bool isHex, bool* ok) {
    if (ok) *ok = true;
    if (!isHex) return text.toUtf8();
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

void RocksDbBackend::connectToCluster(const QString& dbPath) {
    if (m_busy) return;
    const QString trimmed = dbPath.trimmed();
    if (trimmed.isEmpty()) {
        setStatus(QStringLiteral("RocksDB path is empty"));
        return;
    }

    setBusy(true);
    setStatus(QStringLiteral("Opening RocksDB..."));

    rocksdb::Options opts;
    opts.create_if_missing = !m_readOnly;

    rocksdb::DB* rawDb = nullptr;
    rocksdb::Status st = m_readOnly
        ? rocksdb::DB::OpenForReadOnly(opts, trimmed.toStdString(), &rawDb)
        : rocksdb::DB::Open(opts, trimmed.toStdString(), &rawDb);
    std::unique_ptr<rocksdb::DB> openedDb(rawDb);

    if (!st.ok() || !openedDb) {
        m_db.reset();
        m_connected = false;
        emit connectedChanged();
        setStatus(QStringLiteral("RocksDB open failed: %1").arg(QString::fromStdString(st.ToString())));
        setBusy(false);
        return;
    }

    m_db = std::move(openedDb);
    m_connected = true;
    emit connectedChanged();
    setStatus(QStringLiteral("Connected (RocksDB): %1").arg(trimmed));
    setBusy(false);
    fetchStats();
}

void RocksDbBackend::fetchStats() {
    if (!m_db) return;

    auto getProp = [this](const char* name) -> QString {
        std::string val;
        if (m_db->GetProperty(name, &val)) {
            return QString::fromStdString(val);
        }
        return QStringLiteral("-");
    };

    QVariantMap summary;
    summary.insert(QStringLiteral("valid"), true);
    summary.insert(QStringLiteral("estKeys"), getProp("rocksdb.estimate-num-keys"));
    summary.insert(QStringLiteral("liveDataBytes"), getProp("rocksdb.estimate-live-data-size"));
    summary.insert(QStringLiteral("totalSstBytes"), getProp("rocksdb.total-sst-files-size"));
    summary.insert(QStringLiteral("liveSstBytes"), getProp("rocksdb.live-sst-files-size"));
    summary.insert(QStringLiteral("memTableBytes"), getProp("rocksdb.cur-size-all-mem-tables"));
    summary.insert(QStringLiteral("immMemTables"), getProp("rocksdb.num-immutable-mem-table"));
    summary.insert(QStringLiteral("compactions"), getProp("rocksdb.num-running-compactions"));
    summary.insert(QStringLiteral("flushes"), getProp("rocksdb.num-running-flushes"));

    m_statsSummary = summary;
    m_statsText = getProp("rocksdb.stats");
    emit statsChanged();
}

void RocksDbBackend::loadRange(const QString& prefix, int limit, bool isHex, bool snapshot) {
    Q_UNUSED(snapshot);
    if (!m_db || m_busy) return;

    bool ok = true;
    const QByteArray p = parseInput(prefix, isHex, &ok);
    if (!ok) {
        setStatus(QStringLiteral("Invalid hex prefix"));
        return;
    }

    const int safeLimit = qBound(1, limit, 5000);
    m_hasLoadedOnce = true;
    m_lastPrefix = prefix;
    m_lastLimit = safeLimit;
    m_lastIsHex = isHex;
    setBusy(true);
    setStatus(QStringLiteral("Scanning RocksDB..."));

    auto* db = m_db.get();
    std::thread([this, db, p, safeLimit]() {
        QVector<KeyValueEntry> entries;
        std::unique_ptr<rocksdb::Iterator> it(db->NewIterator(rocksdb::ReadOptions()));
        rocksdb::Slice prefixSlice(p.constData(), static_cast<size_t>(p.size()));

        if (p.isEmpty()) it->SeekToFirst();
        else it->Seek(prefixSlice);

        for (; it->Valid() && entries.size() < safeLimit; it->Next()) {
            const auto k = it->key();
            if (!p.isEmpty() && !k.starts_with(prefixSlice)) break;
            const auto v = it->value();
            entries.push_back({
                QByteArray(k.data(), static_cast<qsizetype>(k.size())),
                QByteArray(v.data(), static_cast<qsizetype>(v.size()))
            });
        }

        const bool okStatus = it->status().ok();
        const QString errText = okStatus ? QString() : QString::fromStdString(it->status().ToString());

        QMetaObject::invokeMethod(this, [this, okStatus, errText, entries = std::move(entries)]() mutable {
            if (!okStatus) {
                setStatus(QStringLiteral("RocksDB read error: %1").arg(errText));
            } else {
                m_model.setEntries(std::move(entries));
                setStatus(QStringLiteral("Loaded %1 keys from RocksDB").arg(m_model.count()));
            }
            setBusy(false);
        }, Qt::QueuedConnection);
    }).detach();
}

void RocksDbBackend::setValue(const QString& key, const QString& value, bool isHex) {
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

    rocksdb::Status st = m_db->Put(
        rocksdb::WriteOptions(),
        rocksdb::Slice(k.constData(), static_cast<size_t>(k.size())),
        rocksdb::Slice(v.constData(), static_cast<size_t>(v.size())));
    if (!st.ok()) {
        setStatus(QStringLiteral("RocksDB write error: %1").arg(QString::fromStdString(st.ToString())));
    } else {
        setStatus(QStringLiteral("Key saved to RocksDB"));
        if (m_hasLoadedOnce) {
            loadRange(m_lastPrefix, m_lastLimit, m_lastIsHex, true);
        }
    }
}

void RocksDbBackend::deleteKey(const QString& key, bool isHex) {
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

    rocksdb::Status st = m_db->Delete(
        rocksdb::WriteOptions(),
        rocksdb::Slice(k.constData(), static_cast<size_t>(k.size())));
    if (!st.ok()) {
        setStatus(QStringLiteral("RocksDB delete error: %1").arg(QString::fromStdString(st.ToString())));
    } else {
        setStatus(QStringLiteral("Key deleted from RocksDB"));
        if (m_hasLoadedOnce) {
            loadRange(m_lastPrefix, m_lastLimit, m_lastIsHex, true);
        }
    }
}

void RocksDbBackend::clearRange(const QString& prefix, bool isHex) {
    if (!m_db || m_busy) return;
    if (m_readOnly) {
        setStatus(QStringLiteral("Blocked: Read-Only mode is enabled"));
        return;
    }

    bool ok = true;
    const QByteArray p = parseInput(prefix, isHex, &ok);
    if (!ok) {
        setStatus(QStringLiteral("Invalid hex prefix"));
        return;
    }

    rocksdb::WriteBatch batch;
    std::unique_ptr<rocksdb::Iterator> it(m_db->NewIterator(rocksdb::ReadOptions()));
    rocksdb::Slice prefixSlice(p.constData(), static_cast<size_t>(p.size()));
    if (p.isEmpty()) it->SeekToFirst();
    else it->Seek(prefixSlice);
    for (; it->Valid(); it->Next()) {
        const auto k = it->key();
        if (!p.isEmpty() && !k.starts_with(prefixSlice)) break;
        batch.Delete(k);
    }

    rocksdb::Status st = m_db->Write(rocksdb::WriteOptions(), &batch);
    if (!st.ok()) {
        setStatus(QStringLiteral("RocksDB clear error: %1").arg(QString::fromStdString(st.ToString())));
    } else {
        m_model.clear();
        setStatus(QStringLiteral("RocksDB range cleared"));
    }
}
