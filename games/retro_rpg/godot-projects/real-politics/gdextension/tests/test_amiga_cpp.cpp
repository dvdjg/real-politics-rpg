#include "doctest.h"

#include <eng/core/util/binary.hpp>
#include <eng/core/util/pathfinding.hpp>
#include <eng/rpg/facts.hpp>

TEST_CASE("amiga cpp binary cursor roundtrip and bounds") {
	eng::u8 buffer[12] = {};
	eng::util::ByteWriter writer {eng::Span<eng::u8> {buffer, 12u}};
	CHECK(writer.write_u16(0x1234u));
	CHECK(writer.write_u32(0xBEEFCAFEu));
	CHECK(writer.write_s16(-1234));
	CHECK(writer.write_u8(0x5Au));
	CHECK_FALSE(writer.write_u32(1u));

	eng::util::ByteReader reader {eng::Span<const eng::u8> {buffer, 12u}};
	eng::u16 value_u16 = 0u;
	eng::u32 value_u32 = 0u;
	eng::s16 value_s16 = 0;
	eng::u8 value_u8 = 0u;
	CHECK(reader.read_u16(value_u16));
	CHECK(value_u16 == 0x1234u);
	CHECK(reader.read_u32(value_u32));
	CHECK(value_u32 == 0xBEEFCAFEu);
	CHECK(reader.read_s16(value_s16));
	CHECK(value_s16 == -1234);
	CHECK(reader.read_u8(value_u8));
	CHECK(value_u8 == 0x5Au);
	CHECK(reader.remaining() == 3u);
}

TEST_CASE("amiga cpp fact store tracks effective changes") {
	eng::rpg::FactStore<16> facts;
	CHECK(facts.set(3u, 7u));
	CHECK(facts.has(3u));
	CHECK(facts.value(3u) == 7u);
	CHECK(facts.epoch() == 1u);
	CHECK(facts.changed(3u));

	CHECK(facts.set_flag(5u));
	CHECK(facts.has(5u));
	CHECK(facts.value(5u) == 1u);
	CHECK(facts.present_count() == 2u);
	CHECK(facts.epoch() == 2u);

	CHECK(facts.set(3u, 7u));
	CHECK(facts.epoch() == 2u);

	CHECK(facts.add(3u, 5u));
	CHECK(facts.value(3u) == 12u);
	CHECK(facts.epoch() == 3u);
	CHECK_FALSE(facts.set(99u, 1u));

	facts.clear_changed();
	CHECK_FALSE(facts.any_changed());
	CHECK(facts.clear(3u));
	CHECK_FALSE(facts.has(3u));
	CHECK(facts.value(3u) == 0u);
	CHECK(facts.epoch() == 4u);
}

TEST_CASE("amiga cpp grid astar finds a path around an obstacle") {
	constexpr eng::u16 kWidth = 8u;
	constexpr eng::u16 kHeight = 8u;
	constexpr eng::usize kCount = kWidth * kHeight;
	eng::s16 came_from[kCount] = {};
	eng::u16 g_score[kCount] = {};
	eng::u8 closed[kCount] = {};
	const auto walkable = [](eng::u16 index) { return index != static_cast<eng::u16>(4u * kWidth + 4u); };
	const auto cost = [](eng::u16, eng::u16) { return static_cast<eng::u16>(1u); };
	const eng::u16 start = 0u;
	const eng::u16 goal = static_cast<eng::u16>(kCount - 1u);
	CHECK(eng::util::astar<kWidth, kHeight>(
		start,
		goal,
		walkable,
		cost,
		eng::Span<eng::s16> {came_from, kCount},
		eng::Span<eng::u16> {g_score, kCount},
		eng::Span<eng::u8> {closed, kCount}
	));
	eng::u16 path[kCount] = {};
	const eng::usize length = eng::util::reconstruct_path<kWidth, kHeight>(
		eng::Span<const eng::s16> {came_from, kCount},
		start,
		goal,
		eng::Span<eng::u16> {path, kCount}
	);
	CHECK(length >= 15u);
	CHECK(path[0] == start);
	CHECK(path[length - 1u] == goal);
}
