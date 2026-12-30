#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QCoreApplication>
#include <QQuickStyle>

#include "FdbClient.h"

int main(int argc, char* argv[]) {
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QGuiApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("fdbmanager"));
    app.setApplicationName(QStringLiteral("FDB Manager"));

    FdbClient client;

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("fdbClient"), &client);
    engine.rootContext()->setContextProperty(
        QStringLiteral("defaultClusterFile"),
        QStringLiteral("/home/user1/Downloads/Projects/fdbmanager/fdb.cluster"));

    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreationFailed,
        &app,
        []() { QCoreApplication::exit(-1); },
        Qt::QueuedConnection);

    engine.loadFromModule(QStringLiteral("FdbManager"), QStringLiteral("Main"));

    return app.exec();
}
