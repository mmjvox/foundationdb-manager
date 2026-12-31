#pragma once

#include "KeyValueModel.h"

#include <QObject>
#include <QString>

class KvBackend : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString backendName READ backendName CONSTANT)
    Q_PROPERTY(bool supportsClusterStatus READ supportsClusterStatus CONSTANT)
    Q_PROPERTY(bool supportsSystemKeys READ supportsSystemKeys CONSTANT)
    Q_PROPERTY(bool supportsAtomicOps READ supportsAtomicOps CONSTANT)
    Q_PROPERTY(bool connected READ connected NOTIFY connectedChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool readOnly READ readOnly WRITE setReadOnly NOTIFY readOnlyChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY statusMessageChanged)
    Q_PROPERTY(KeyValueModel* model READ model CONSTANT)

public:
    explicit KvBackend(QObject* parent = nullptr) : QObject(parent) {}
    ~KvBackend() override = default;

    virtual QString backendName() const = 0;
    virtual bool supportsClusterStatus() const { return false; }
    virtual bool supportsSystemKeys() const { return false; }
    virtual bool supportsAtomicOps() const { return false; }

    virtual bool connected() const = 0;
    virtual bool busy() const = 0;
    virtual bool readOnly() const = 0;
    virtual void setReadOnly(bool ro) = 0;
    virtual QString statusMessage() const = 0;
    virtual KeyValueModel* model() = 0;

    Q_INVOKABLE virtual void connectToCluster(const QString& target) = 0;
    Q_INVOKABLE virtual void loadRange(const QString& prefix, int limit = 100, bool isHex = false, bool snapshot = true) = 0;
    Q_INVOKABLE virtual void setValue(const QString& key, const QString& value, bool isHex = false) = 0;
    Q_INVOKABLE virtual void deleteKey(const QString& key, bool isHex = false) = 0;
    Q_INVOKABLE virtual void clearRange(const QString& prefix, bool isHex = false) = 0;

signals:
    void connectedChanged();
    void busyChanged();
    void readOnlyChanged();
    void statusMessageChanged();
};
