#pragma once

#include <QAbstractListModel>
#include <QByteArray>
#include <QVector>

struct KeyValueEntry {
    QByteArray key;
    QByteArray value;
};

class KeyValueModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(int totalCount READ totalCount NOTIFY countChanged)
    Q_PROPERTY(bool showHex READ showHex WRITE setShowHex NOTIFY showHexChanged)
    Q_PROPERTY(bool showTuple READ showTuple WRITE setShowTuple NOTIFY showTupleChanged)
    Q_PROPERTY(QStringList detectedPrefixes READ detectedPrefixes NOTIFY countChanged)
    Q_PROPERTY(QString filterText READ filterText WRITE setFilterText NOTIFY filterTextChanged)

public:
    enum Roles {
        KeyRole = Qt::UserRole + 1,
        ValueRole,
        KeyHexRole,
        ValueHexRole,
        KeySizeRole,
        ValueSizeRole,
        KeyFormatRole,
        ValueIsJsonRole
    };

    explicit KeyValueModel(QObject* parent = nullptr);

    int rowCount(const QModelIndex& parent = QModelIndex()) const override;
    QVariant data(const QModelIndex& index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    int count() const { return m_visibleIndices.size(); }
    int totalCount() const { return m_entries.size(); }
    Q_INVOKABLE QVariantMap getRow(int row) const;
    bool showHex() const { return m_showHex; }
    void setShowHex(bool showHex);
    bool showTuple() const { return m_showTuple; }
    void setShowTuple(bool showTuple);
    QString filterText() const { return m_filterText; }
    void setFilterText(const QString& text);

    void setEntries(QVector<KeyValueEntry> entries);
    void clear();

    QByteArray firstKey() const { return m_entries.isEmpty() ? QByteArray{} : m_entries.first().key; }
    QByteArray lastKey() const { return m_entries.isEmpty() ? QByteArray{} : m_entries.last().key; }
    const QVector<KeyValueEntry>& entries() const { return m_entries; }
    QStringList detectedPrefixes() const;

signals:
    void countChanged();
    void showHexChanged();
    void showTupleChanged();
    void filterTextChanged();

private:
    void rebuildFilter();
    QString formatBytes(const QByteArray& bytes, bool forceHex) const;
    QString tryDecodeTuple(const QByteArray& bytes) const;
    QString detectFormatTag(const QByteArray& bytes) const;
    static bool looksLikeJson(const QByteArray& bytes);

    QVector<KeyValueEntry> m_entries;
    QVector<int> m_visibleIndices;
    QString m_filterText;
    bool m_showHex = false;
    bool m_showTuple = true;
};
