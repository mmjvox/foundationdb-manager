#include "fdb/FdbTuple.h"

#include <boost/multiprecision/integer.hpp>

#include <limits>
#include <stdexcept>
#include <string>

namespace fdb {
namespace {

constexpr std::uint8_t nullCode = 0x00;
constexpr std::uint8_t bytesCode = 0x01;
constexpr std::uint8_t stringCode = 0x02;
constexpr std::uint8_t negativeArbitraryIntegerCode = 0x0b;
constexpr std::uint8_t zeroIntegerCode = 0x14;
constexpr std::uint8_t positiveArbitraryIntegerCode = 0x1d;
constexpr std::uint8_t doubleCode = 0x21;
constexpr std::uint8_t falseCode = 0x26;
constexpr std::uint8_t trueCode = 0x27;

static_assert(sizeof(double) == 8);
static_assert(std::numeric_limits<double>::is_iec559);

void requireAvailable(std::size_t offset,
                      std::size_t count,
                      std::size_t size) {
    if (offset > size || count > size - offset) {
        throw std::invalid_argument("truncated FoundationDB tuple element");
    }
}

template <typename T>
void appendEscaped(Bytes& output, const T& value) {
    for (const auto byte : value) {
        const auto encoded = static_cast<std::uint8_t>(byte);
        output.push_back(encoded);
        if (encoded == 0x00) {
            output.push_back(0xff);
        }
    }
    output.push_back(0x00);
}

void appendMagnitude(Bytes& output, const Integer& magnitude, std::size_t byte_count) {
    for (std::size_t index = 0; index < byte_count; ++index) {
        const auto shift = (byte_count - index - 1) * 8;
        output.push_back(static_cast<std::uint8_t>((magnitude >> shift) & 0xff));
    }
}

void appendInteger(Bytes& output, const Integer& value) {
    if (value == 0) {
        output.push_back(zeroIntegerCode);
        return;
    }

    const bool negative = value < 0;
    const Integer magnitude = negative ? -value : value;
    const auto byte_count = (boost::multiprecision::msb(magnitude) + 8) / 8;
    if (byte_count > 255) {
        throw std::length_error("FoundationDB integers cannot exceed 255 magnitude bytes");
    }

    if (byte_count <= 8) {
        output.push_back(static_cast<std::uint8_t>(
            zeroIntegerCode + (negative ? -static_cast<int>(byte_count)
                                        : static_cast<int>(byte_count))));
    } else {
        output.push_back(negative ? negativeArbitraryIntegerCode
                                  : positiveArbitraryIntegerCode);
        output.push_back(static_cast<std::uint8_t>(
            negative ? byte_count ^ 0xff : byte_count));
    }

    if (!negative) {
        appendMagnitude(output, magnitude, byte_count);
        return;
    }

    const Integer encoded = (Integer(1) << (byte_count * 8)) - 1 + value;
    appendMagnitude(output, encoded, byte_count);
}

void appendDouble(Bytes& output, double value) {
    auto bits = std::bit_cast<std::uint64_t>(value);
    if ((bits & 0x8000000000000000ULL) != 0) {
        bits = ~bits;
    } else {
        bits ^= 0x8000000000000000ULL;
    }
    output.push_back(doubleCode);
    for (std::size_t index = 0; index < 8; ++index) {
        output.push_back(static_cast<std::uint8_t>(bits >> ((7 - index) * 8)));
    }
}

std::pair<Bytes, std::size_t> unpackEscaped(std::span<const std::uint8_t> data,
                                            std::size_t offset) {
    Bytes value;
    std::size_t cursor = offset;
    while (cursor < data.size()) {
        const auto byte = data[cursor++];
        if (byte != 0x00) {
            value.push_back(byte);
            continue;
        }
        if (cursor < data.size() && data[cursor] == 0xff) {
            value.push_back(0x00);
            ++cursor;
            continue;
        }
        return {std::move(value), cursor};
    }
    throw std::invalid_argument("unterminated FoundationDB tuple byte string");
}

Integer unpackUnsigned(std::span<const std::uint8_t> data) {
    Integer value = 0;
    for (const auto byte : data) {
        value <<= 8;
        value += byte;
    }
    return value;
}

std::pair<Integer, std::size_t> unpackInteger(std::span<const std::uint8_t> data,
                                              std::size_t offset) {
    const auto code = data[offset];
    if (code == zeroIntegerCode) {
        return {Integer(0), offset + 1};
    }

    std::size_t byte_count = 0;
    std::size_t payload_offset = offset + 1;
    bool negative = false;
    if (code == positiveArbitraryIntegerCode || code == negativeArbitraryIntegerCode) {
        requireAvailable(payload_offset, 1, data.size());
        negative = code == negativeArbitraryIntegerCode;
        const auto encoded_length = data[payload_offset++];
        byte_count = negative ? encoded_length ^ 0xff : encoded_length;
    } else if (code > negativeArbitraryIntegerCode && code < zeroIntegerCode) {
        negative = true;
        byte_count = zeroIntegerCode - code;
    } else if (code > zeroIntegerCode && code < positiveArbitraryIntegerCode) {
        byte_count = code - zeroIntegerCode;
    } else {
        throw std::invalid_argument("invalid FoundationDB tuple integer type code");
    }

    requireAvailable(payload_offset, byte_count, data.size());
    const Integer encoded = unpackUnsigned(data.subspan(payload_offset, byte_count));
    if (!negative) {
        return {encoded, payload_offset + byte_count};
    }
    const Integer offset_value = (Integer(1) << (byte_count * 8)) - 1;
    return {encoded - offset_value, payload_offset + byte_count};
}

std::pair<double, std::size_t> unpackDouble(std::span<const std::uint8_t> data,
                                            std::size_t offset) {
    requireAvailable(offset, 9, data.size());
    std::uint64_t bits = 0;
    for (std::size_t index = 0; index < 8; ++index) {
        bits = (bits << 8) | data[offset + 1 + index];
    }
    if ((bits & 0x8000000000000000ULL) != 0) {
        bits ^= 0x8000000000000000ULL;
    } else {
        bits = ~bits;
    }
    return {std::bit_cast<double>(bits), offset + 9};
}

}  // namespace

FdbTuple::FdbTuple(std::initializer_list<Element> elements) : elements_(elements) {}

FdbTuple::FdbTuple(Elements elements) : elements_(std::move(elements)) {}

FdbTuple& FdbTuple::add(Element element) {
    elements_.push_back(std::move(element));
    return *this;
}

FdbTuple& FdbTuple::add(std::nullptr_t) {
    return add(Element(nullptr));
}

FdbTuple& FdbTuple::add(Bytes value) {
    return add(Element(std::move(value)));
}

FdbTuple& FdbTuple::addBytes(std::span<const std::uint8_t> value) {
    return add(Bytes(value.begin(), value.end()));
}

FdbTuple& FdbTuple::add(std::string value) {
    return add(Element(std::move(value)));
}

FdbTuple& FdbTuple::add(const char* value) {
    if (value == nullptr) {
        throw std::invalid_argument("a null string pointer is not a FoundationDB tuple string");
    }
    return add(std::string(value));
}

FdbTuple& FdbTuple::add(double value) {
    return add(Element(value));
}

FdbTuple& FdbTuple::add(bool value) {
    return add(Element(value));
}

Bytes FdbTuple::pack() const {
    Bytes output;
    for (const auto& element : elements_) {
        std::visit(
            [&output](const auto& value) {
                using T = std::decay_t<decltype(value)>;
                if constexpr (std::is_same_v<T, std::nullptr_t>) {
                    output.push_back(nullCode);
                } else if constexpr (std::is_same_v<T, Bytes>) {
                    output.push_back(bytesCode);
                    appendEscaped(output, value);
                } else if constexpr (std::is_same_v<T, std::string>) {
                    output.push_back(stringCode);
                    appendEscaped(output, value);
                } else if constexpr (std::is_same_v<T, Integer>) {
                    appendInteger(output, value);
                } else if constexpr (std::is_same_v<T, double>) {
                    appendDouble(output, value);
                } else if constexpr (std::is_same_v<T, bool>) {
                    output.push_back(value ? trueCode : falseCode);
                }
            },
            element);
    }
    return output;
}

FdbTuple FdbTuple::unpack(std::span<const std::uint8_t> data) {
    Elements elements;
    std::size_t cursor = 0;
    while (cursor < data.size()) {
        const auto code = data[cursor];
        if (code == nullCode) {
            elements.emplace_back(nullptr);
            ++cursor;
        } else if (code == bytesCode || code == stringCode) {
            auto [value, next] = unpackEscaped(data, cursor + 1);
            if (code == bytesCode) {
                elements.emplace_back(std::move(value));
            } else {
                elements.emplace_back(std::string(value.begin(), value.end()));
            }
            cursor = next;
        } else if ((code >= negativeArbitraryIntegerCode &&
                    code <= positiveArbitraryIntegerCode)) {
            auto [value, next] = unpackInteger(data, cursor);
            elements.emplace_back(std::move(value));
            cursor = next;
        } else if (code == doubleCode) {
            auto [value, next] = unpackDouble(data, cursor);
            elements.emplace_back(value);
            cursor = next;
        } else if (code == falseCode || code == trueCode) {
            elements.emplace_back(code == trueCode);
            ++cursor;
        } else {
            throw std::invalid_argument(
                "unsupported FoundationDB tuple type code " + std::to_string(code));
        }
    }
    return FdbTuple(std::move(elements));
}

std::pair<Bytes, Bytes> packPrefixRange(const FdbTuple& prefix) {
    auto packed = prefix.pack();
    auto begin = packed;
    begin.push_back(0x00);
    packed.push_back(0xff);
    return {std::move(begin), std::move(packed)};
}

}  // namespace fdb
