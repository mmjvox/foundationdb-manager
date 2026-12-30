#include "KeyValueModel.h"
#include "fdb/FdbTuple.h"

#include <QJsonDocument>
#include <QSet>
#include <QString>
#include <QStringList>
#include <QVariantMap>
#include <span>
#include <sstream>
#include <variant>

KeyValueModel::KeyValueModel(QObject* parent)
    : QAbstractListModel(parent) {}

int KeyValueModel::rowCount(const QModelIndex& parent) const {
    if (parent.isValid()) return 0;
    return m_visibleIndices.size();
}

QVariant KeyValueModel::data(const QModelIndex& index, int role) const {
    if (!index.isValid() || index.row() < 0 || index.row() >= m_visibleIndices.size())
        return {};

    const auto& entry = m_entries.at(m_visibleIndices.at(index.row()));
    switch (role) {
    case KeyRole:
        return formatBytes(entry.key, m_showHex);
    case ValueRole:
        return formatBytes(entry.value, m_showHex);
    case KeyHexRole:
        return QString::fromLatin1(entry.key.toHex(' '));
    case ValueHexRole:
        return QString::fromLatin1(entry.value.toHex(' '));
    case KeySizeRole:
        return entry.key.size();
    case ValueSizeRole:
        return entry.value.size();
    case KeyFormatRole:
        return detectFormatTag(entry.key);
    case ValueIsJsonRole:
        return looksLikeJson(entry.value);
    default:
        return {};
    }
}

QHash<int, QByteArray> KeyValueModel::roleNames() const {
    return {
        {KeyRole, "keyText"},
        {ValueRole, "valueText"},
        {KeyHexRole, "keyHex"},
        {ValueHexRole, "valueHex"},
        {KeySizeRole, "keySize"},
        {ValueSizeRole, "valueSize"},
        {KeyFormatRole, "keyFormat"},
        {ValueIsJsonRole, "valueIsJson"}
    };
}

QVariantMap KeyValueModel::getRow(int row) const {
    QVariantMap map;
    if (row < 0 || row >= m_visibleIndices.size()) return map;
    const auto& entry = m_entries.at(m_visibleIndices.at(row));
    map.insert(QStringLiteral("keyText"), formatBytes(entry.key, m_showHex));
    map.insert(QStringLiteral("valueText"), formatBytes(entry.value, m_showHex));
    map.insert(QStringLiteral("keyHex"), QString::fromLatin1(entry.key.toHex(' ')));
    map.insert(QStringLiteral("valueHex"), QString::fromLatin1(entry.value.toHex(' ')));
    map.insert(QStringLiteral("keySize"), entry.key.size());
    map.insert(QStringLiteral("valueSize"), entry.value.size());
    map.insert(QStringLiteral("keyFormat"), detectFormatTag(entry.key));
    map.insert(QStringLiteral("valueIsJson"), looksLikeJson(entry.value));
    return map;
}

void KeyValueModel::setShowHex(bool showHex) {
    if (m_showHex == showHex) return;
    m_showHex = showHex;
    emit showHexChanged();
    if (!m_visibleIndices.isEmpty()) {
        emit dataChanged(index(0, 0), index(m_visibleIndices.size() - 1, 0), {KeyRole, ValueRole});
    }
}

void KeyValueModel::setShowTuple(bool showTuple) {
    if (m_showTuple == showTuple) return;
    m_showTuple = showTuple;
    emit showTupleChanged();
    if (!m_visibleIndices.isEmpty()) {
        emit dataChanged(index(0, 0), index(m_visibleIndices.size() - 1, 0), {KeyRole, ValueRole});
    }
}

void KeyValueModel::setFilterText(const QString& text) {
    if (m_filterText == text) return;
    m_filterText = text;
    emit filterTextChanged();
    beginResetModel();
    rebuildFilter();
    endResetModel();
    emit countChanged();
}

void KeyValueModel::rebuildFilter() {
    m_visibleIndices.clear();
    if (m_filterText.isEmpty()) {
        m_visibleIndices.reserve(m_entries.size());
        for (int i = 0; i < m_entries.size(); ++i) {
            m_visibleIndices.push_back(i);
        }
        return;
    }
    for (int i = 0; i < m_entries.size(); ++i) {
        const QString k = formatBytes(m_entries[i].key, m_showHex);
        const QString v = formatBytes(m_entries[i].value, m_showHex);
        if (k.contains(m_filterText, Qt::CaseInsensitive) || v.contains(m_filterText, Qt::CaseInsensitive)) {
            m_visibleIndices.push_back(i);
        }
    }
}

void KeyValueModel::setEntries(QVector<KeyValueEntry> entries) {
    beginResetModel();
    m_entries = std::move(entries);
    rebuildFilter();
    endResetModel();
    emit countChanged();
}

void KeyValueModel::clear() {
    if (m_entries.isEmpty()) return;
    beginResetModel();
    m_entries.clear();
    m_visibleIndices.clear();
    endResetModel();
    emit countChanged();
}

QStringList KeyValueModel::detectedPrefixes() const {
    QSet<QString> seen;
    for (const auto& entry : m_entries) {
        const QString formatted = formatBytes(entry.key, false);
        QString prefix;
        if (formatted.startsWith('(')) {
            const int comma = formatted.indexOf(',');
            const int close = formatted.indexOf(')');
            const int end = (comma > 1) ? comma : close;
            if (end > 1) {
                prefix = formatted.left(end) + QLatin1Char(')');
            }
        } else {
            const int slash = formatted.indexOf('/');
            const int colon = formatted.indexOf(':');
            int cut = -1;
            if (slash > 0 && colon > 0) cut = qMin(slash, colon);
            else cut = qMax(slash, colon);
            if (cut > 0) {
                prefix = formatted.left(cut + 1);
            }
        }
        if (!prefix.isEmpty() && prefix.size() <= 40) {
            seen.insert(prefix);
            if (seen.size() >= 12) break;
        }
    }
    QStringList out = seen.values();
    out.sort(Qt::CaseInsensitive);
    return out;
}

QString KeyValueModel::tryDecodeTuple(const QByteArray& bytes) const {
    if (bytes.isEmpty()) return {};
    try {
        std::span<const std::uint8_t> span(
            reinterpret_cast<const std::uint8_t*>(bytes.constData()),
            static_cast<std::size_t>(bytes.size()));
        const auto tuple = fdb::FdbTuple::unpack(span);
        if (tuple.empty()) return {};

        QStringList parts;
        parts.reserve(static_cast<qsizetype>(tuple.size()));
        for (const auto& elem : tuple.elements()) {
            std::visit([&parts](const auto& v) {
                using T = std::decay_t<decltype(v)>;
                if constexpr (std::is_same_v<T, std::nullptr_t>) {
                    parts.push_back(QStringLiteral("null"));
                } else if constexpr (std::is_same_v<T, bool>) {
                    parts.push_back(v ? QStringLiteral("true") : QStringLiteral("false"));
                } else if constexpr (std::is_same_v<T, double>) {
                    parts.push_back(QString::number(v));
                } else if constexpr (std::is_same_v<T, fdb::Integer>) {
                    std::ostringstream oss;
                    oss << v;
                    parts.push_back(QString::fromStdString(oss.str()));
                } else if constexpr (std::is_same_v<T, std::string>) {
                    parts.push_back(QStringLiteral("\"%1\"").arg(QString::fromStdString(v)));
                } else if constexpr (std::is_same_v<T, fdb::Bytes>) {
                    QByteArray ba(reinterpret_cast<const char*>(v.data()), static_cast<qsizetype>(v.size()));
                    parts.push_back(QStringLiteral("b'%1'").arg(QString::fromLatin1(ba.toHex())));
                }
            }, elem);
        }
        return QStringLiteral("(") + parts.join(QStringLiteral(", ")) + QStringLiteral(")");
    } catch (...) {
        return {};
    }
}

QString KeyValueModel::detectFormatTag(const QByteArray& bytes) const {
    if (bytes.isEmpty()) return QStringLiteral("EMPTY");
    if (!tryDecodeTuple(bytes).isEmpty()) return QStringLiteral("TUPLE");
    for (unsigned char c : bytes) {
        if (c < 0x20 && c != '\n' && c != '\r' && c != '\t') {
            return QStringLiteral("BIN");
        }
    }
    return QStringLiteral("UTF8");
}

bool KeyValueModel::looksLikeJson(const QByteArray& bytes) {
    const QByteArray trimmed = bytes.trimmed();
    if (trimmed.size() < 2) return false;
    if (!((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
          (trimmed.startsWith('[') && trimmed.endsWith(']')))) {
        return false;
    }
    QJsonParseError err{};
    QJsonDocument::fromJson(trimmed, &err);
    return err.error == QJsonParseError::NoError;
}

QString KeyValueModel::formatBytes(const QByteArray& bytes, bool forceHex) const {
    if (forceHex) {
        return QString::fromLatin1(bytes.toHex(' '));
    }
    if (m_showTuple) {
        const QString decoded = tryDecodeTuple(bytes);
        if (!decoded.isEmpty()) {
            return decoded;
        }
    }
    bool printable = true;
    for (unsigned char c : bytes) {
        if (c < 0x20 && c != '\n' && c != '\r' && c != '\t') {
            printable = false;
            break;
        }
    }
    if (printable) {
        return QString::fromUtf8(bytes);
    }
    return QStringLiteral("0x") + QString::fromLatin1(bytes.toHex(' '));
}
