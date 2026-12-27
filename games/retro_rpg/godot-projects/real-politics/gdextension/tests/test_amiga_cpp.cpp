#include "doctest.h"

#include <eng/core/util/binary.hpp>
#include <eng/core/util/pathfinding.hpp>
#include <eng/ai/planning/goap.hpp>
#include <eng/rpg/facts.hpp>
#include <eng/rpg/quest.hpp>
#include <eng/rpg/save.hpp>
#include <eng/sim/domain.hpp>
#include <eng/sim/inventory.hpp>
#include <eng/sim/lifecycle.hpp>
#include <eng/sim/object.hpp>
#include <eng/sim/society.hpp>
#include <eng/sim/world.hpp>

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

TEST_CASE("amiga cpp rpg facts save roundtrip") {
	eng::u8 buffer[64] = {};
	eng::rpg::FactStore<16> facts;
	CHECK(facts.set(2u, 42u));
	CHECK(facts.set(7u, 1u));
	eng::util::ByteWriter writer {eng::Span<eng::u8> {buffer, 64u}};
	CHECK(eng::rpg::save_fact_store(facts, writer));
	eng::util::ByteReader reader {eng::Span<const eng::u8> {buffer, 64u}};
	eng::rpg::FactStore<16> loaded;
	CHECK(eng::rpg::load_fact_store(loaded, reader));
	CHECK(loaded.present_count() == 2u);
	CHECK(loaded.value(2u) == 42u);
	CHECK(loaded.value(7u) == 1u);
}

struct AmigaQuestItems {
	[[nodiscard]] eng::u16 count(eng::u16, eng::u16) const noexcept { return 0u; }
	bool consume(eng::u16, eng::u16, eng::u8) noexcept { return false; }
};

TEST_CASE("amiga cpp declarative quest advances on facts") {
	eng::util::Array<eng::rpg::QuestCond, 1> conds {};
	eng::util::Array<eng::rpg::QuestAct, 1> acts {};
	eng::util::Array<eng::rpg::QuestStage, 1> stages {};
	eng::util::Array<eng::rpg::QuestDef, 1> quests {};
	conds[0] = eng::rpg::QuestCond {static_cast<eng::u8>(eng::rpg::CondKind::FactGe), 1u, 3u, 0u};
	acts[0] = eng::rpg::QuestAct {static_cast<eng::u8>(eng::rpg::ActKind::SetFact), 2u, 1u, 0u};
	stages[0] = eng::rpg::QuestStage {0u, 1u, 0u, 1u, true};
	quests[0] = eng::rpg::QuestDef {0u, 1u};
	eng::rpg::QuestBook book {};
	book.quests = quests.span();
	book.stages = stages.span();
	book.conds = conds.span();
	book.acts = acts.span();
	eng::rpg::FactStore<8> facts;
	eng::rpg::QuestRuntime<2> runtime {};
	AmigaQuestItems items;
	eng::rpg::quest_open(book, runtime, 0u);
	CHECK(eng::rpg::quest_state(runtime, 0u) == eng::rpg::QuestState::Active);
	CHECK(eng::rpg::quest_tick(facts, book, runtime, items) == 0u);
	CHECK(facts.set(1u, 3u));
	CHECK(eng::rpg::quest_tick(facts, book, runtime, items) == 1u);
	CHECK(eng::rpg::quest_state(runtime, 0u) == eng::rpg::QuestState::Done);
	CHECK(facts.value(2u) == 1u);
}

TEST_CASE("amiga cpp goap plans a one-step action") {
	using Domain = eng::ai::Goap<>;
	eng::util::Array<Domain::Action, 1> actions {};
	actions[0] = Domain::Builder {}.named("eat").cost(1u).produce(1u).build();
	Domain::State start {};
	Domain::Goal goal {};
	goal.want_true.facts.set(1u);
	Domain::Planner<16> planner;
	eng::u16 plan[8] = {};
	const eng::usize count = planner.plan(start, goal, actions.span(), eng::Span<eng::u16> {plan, 8u});
	CHECK(planner.found());
	CHECK(count == 1u);
	CHECK(plan[0] == 0u);
}

TEST_CASE("amiga cpp sim world spawns and advances frame clock") {
	eng::sim::SimWorld<eng::sim::SimTraits, 2, 2, 2, 2> world;
	const eng::sim::EntityId entity = world.spawn(1u, 0u, 0u, 10, 20);
	CHECK(entity != eng::sim::no_entity);
	CHECK(world.creature_count() == 1u);
	world.begin_frame();
	CHECK(world.frame() == 1u);
}
