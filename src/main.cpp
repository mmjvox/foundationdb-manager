#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QCoreApplication>
#include <QQuickStyle>
#include <QIcon>

#include "FdbClient.h"
#ifdef FDB_MANAGER_HAS_ROCKSDB
#include "RocksDbBackend.h"
#endif

int main(int argc, char* argv[]) {
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QGuiApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("fdbmanager"));
    app.setApplicationName(QStringLiteral("FDB Manager"));
    app.setApplicationVersion(QStringLiteral(APP_VERSION));
    app.setWindowIcon(QIcon(QStringLiteral(":/qt/qml/FdbManager/qml/icons/foundationdb.svg")));

    FdbClient client;
#ifdef FDB_MANAGER_HAS_ROCKSDB
    RocksDbBackend rocksDbClient;
#endif

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("appVersion"), app.applicationVersion());
    engine.rootContext()->setContextProperty(QStringLiteral("fdbClient"), &client);
#ifdef FDB_MANAGER_HAS_ROCKSDB
    engine.rootContext()->setContextProperty(QStringLiteral("rocksDbClient"), &rocksDbClient);
    engine.rootContext()->setContextProperty(QStringLiteral("hasRocksDb"), true);
#else
    engine.rootContext()->setContextProperty(QStringLiteral("hasRocksDb"), false);
#endif
    engine.rootContext()->setContextProperty(QStringLiteral("defaultClusterFile"), QString());

    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreationFailed,
        &app,
        []() { QCoreApplication::exit(-1); },
        Qt::QueuedConnection);

    engine.loadFromModule(QStringLiteral("FdbManager"), QStringLiteral("Main"));

    return app.exec();
}
