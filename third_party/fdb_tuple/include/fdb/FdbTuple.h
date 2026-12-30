#pragma once

#include <boost/multiprecision/cpp_int.hpp>

#include <array>
#include <bit>
#include <concepts>
#include <cstddef>
#include <cstdint>
#include <initializer_list>
#include <span>
#include <string>
#include <utility>
#include <variant>
#include <vector>

namespace fdb {

using Bytes = std::vector<std::uint8_t>;
using Integer = boost::multiprecision::cpp_int;

class FdbTuple {
public:
    using Element = std::variant<std::nullptr_t, Bytes, std::string, Integer, double, bool>;
    using Elements = std::vector<Element>;

    FdbTuple() = default;
    FdbTuple(std::initializer_list<Element> elements);
    explicit FdbTuple(Elements elements);

    FdbTuple& add(Element element);
    FdbTuple& add(std::nullptr_t);
    FdbTuple& add(Bytes value);
    FdbTuple& addBytes(std::span<const std::uint8_t> value);
    FdbTuple& add(std::string value);
    FdbTuple& add(const char* value);
    FdbTuple& add(double value);
    FdbTuple& add(bool value);

    template <std::integral T>
        requires(!std::same_as<std::remove_cvref_t<T>, bool>)
    FdbTuple& add(T value) {
        return add(Element(Integer(value)));
    }

    [[nodiscard]] Bytes pack() const;
    [[nodiscard]] static FdbTuple unpack(std::span<const std::uint8_t> data);

    [[nodiscard]] const Elements& elements() const noexcept { return elements_; }
    [[nodiscard]] std::size_t size() const noexcept { return elements_.size(); }
    [[nodiscard]] bool empty() const noexcept { return elements_.empty(); }
    [[nodiscard]] const Element& operator[](std::size_t index) const { return elements_[index]; }

    [[nodiscard]] friend bool operator==(const FdbTuple&, const FdbTuple&) = default;

private:
    Elements elements_;
};

[[nodiscard]] std::pair<Bytes, Bytes> packPrefixRange(const FdbTuple& prefix);

[[nodiscard]] inline std::array<std::uint8_t, 8> packLittleEndian64(std::uint64_t value) noexcept {
    std::array<std::uint8_t, 8> packed{};
    for (std::size_t index = 0; index < packed.size(); ++index) {
        packed[index] = static_cast<std::uint8_t>(value >> (index * 8));
    }
    return packed;
}

[[nodiscard]] inline std::array<std::uint8_t, 8> packLittleEndian64(std::int64_t value) noexcept {
    return packLittleEndian64(std::bit_cast<std::uint64_t>(value));
}

}  // namespace fdb
