#include "doctest.h"

#include "social_rule.h"

TEST_CASE("social rule starts locked and asks favor unlock data and door") {
	SocialRule rule;
	CHECK(rule.favor() == 0);
	CHECK(rule.interactions() == 0);
	CHECK_FALSE(rule.data_unlocked());
	CHECK_FALSE(rule.door_unlocked());

	const SocialRuleOutcome first = rule.apply_action("pedir_favor");
	CHECK(first.accepted);
	CHECK(first.favor == 1);
	CHECK(first.interactions == 1);
	CHECK(first.data_unlocked);
	CHECK(first.door_unlocked);
	CHECK(first.message == "dato_y_puerta_desbloqueados");
	CHECK(rule.favor() == 1);
	CHECK(rule.door_unlocked());

	const SocialRuleOutcome second = rule.apply_action("pedir_favor");
	CHECK(second.accepted);
	CHECK(second.favor == 2);
	CHECK(second.interactions == 2);
}

TEST_CASE("social rule rejects unknown actions without mutating state") {
	SocialRule rule;
	const SocialRuleOutcome outcome = rule.apply_action("accion_invalida");
	CHECK_FALSE(outcome.accepted);
	CHECK(outcome.favor == 0);
	CHECK(outcome.interactions == 0);
	CHECK_FALSE(outcome.data_unlocked);
	CHECK_FALSE(outcome.door_unlocked);
	CHECK(outcome.message == "accion_desconocida");
	CHECK(rule.favor() == 0);
}

TEST_CASE("social rule clamps favor and restores persisted state") {
	SocialRule rule;
	for (int index = 0; index < 20; ++index) {
		rule.apply_action("pedir_favor");
	}
	CHECK(rule.favor() == SocialRule::kMaxFavor);
	CHECK(rule.interactions() == 20);

	rule.restore(-5, -2, true);
	CHECK(rule.favor() == 0);
	CHECK(rule.interactions() == 0);
	CHECK_FALSE(rule.door_unlocked());

	rule.restore(42, 7, true);
	CHECK(rule.favor() == SocialRule::kMaxFavor);
	CHECK(rule.interactions() == 7);
	CHECK(rule.data_unlocked());
	CHECK(rule.door_unlocked());

	rule.reset();
	CHECK(rule.favor() == 0);
	CHECK(rule.interactions() == 0);
	CHECK_FALSE(rule.data_unlocked());
	CHECK_FALSE(rule.door_unlocked());
}
