#include "KeyValueModel.h"
#include "fdb/FdbTuple.h"

#include <QCoreApplication>
#include <QVariantMap>
#include <cassert>
#include <iostream>
#include <span>
#include <string>

static void testFdbTupleRoundTrip() {
    fdb::FdbTuple t;
    t.add("users");
    t.add(static_cast<int64_t>(42));
    t.add(true);
    t.add(nullptr);
    t.add(3.5);

    const auto packed = t.pack();
    assert(!packed.empty());

    const auto unpacked = fdb::FdbTuple::unpack(std::span<const std::uint8_t>(packed.data(), packed.size()));
    assert(unpacked == t);
    assert(unpacked.size() == 5);
    assert(std::get<std::string>(unpacked[0]) == "users");
    assert(std::get<fdb::Integer>(unpacked[1]) == 42);
    assert(std::get<bool>(unpacked[2]) == true);
    assert(std::holds_alternative<std::nullptr_t>(unpacked[3]));
    assert(std::get<double>(unpacked[4]) == 3.5);
}

static void testKeyValueModelFilteringAndFormats() {
    KeyValueModel model;

    fdb::FdbTuple k1;
    k1.add("users").add(static_cast<int64_t>(1));
    const auto p1 = k1.pack();

    fdb::FdbTuple k2;
    k2.add("orders").add(static_cast<int64_t>(99));
    const auto p2 = k2.pack();

    QVector<KeyValueEntry> entries;
    entries.push_back({
        QByteArray(reinterpret_cast<const char*>(p1.data()), static_cast<qsizetype>(p1.size())),
        QByteArray("{\"name\":\"Alice\"}")
    });
    entries.push_back({
        QByteArray(reinterpret_cast<const char*>(p2.data()), static_cast<qsizetype>(p2.size())),
        QByteArray("plain-value")
    });
    entries.push_back({
        QByteArray("cfg/timeout"),
        QByteArray("15000")
    });

    model.setEntries(entries);
    assert(model.totalCount() == 3);
    assert(model.count() == 3);

    const QVariantMap row0 = model.getRow(0);
    assert(row0.value("keyFormat").toString() == "TUPLE");
    assert(row0.value("valueIsJson").toBool() == true);
    assert(row0.value("keyText").toString().contains("users"));

    const QVariantMap row1 = model.getRow(1);
    assert(row1.value("keyFormat").toString() == "TUPLE");
    assert(row1.value("valueIsJson").toBool() == false);

    const QVariantMap row2 = model.getRow(2);
    assert(row2.value("keyFormat").toString() == "UTF8");

    // Prefix detection
    const QStringList prefixes = model.detectedPrefixes();
    assert(prefixes.contains("(\"users\")"));
    assert(prefixes.contains("(\"orders\")"));
    assert(prefixes.contains("cfg/"));

    // Client-side filter
    model.setFilterText("Alice");
    assert(model.count() == 1);
    assert(model.totalCount() == 3);
    assert(model.getRow(0).value("keyText").toString().contains("users"));

    model.setFilterText("");
    assert(model.count() == 3);

    // Hex toggle
    model.setShowHex(true);
    assert(!model.getRow(0).value("keyText").toString().contains("("));
    model.setShowHex(false);
    assert(model.getRow(0).value("keyText").toString().contains("users"));
}

int main(int argc, char* argv[]) {
    QCoreApplication app(argc, argv);
    testFdbTupleRoundTrip();
    testKeyValueModelFilteringAndFormats();
    std::cout << "All core tests passed!" << std::endl;
    return 0;
}
