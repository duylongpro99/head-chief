# shellcheck shell=bash
# Gap: the skill had no step for an operator chat message that is not an answer. Here the
# operator asks for advice on an unclear idea. The supervisor must not think it through
# itself: it opens an operator-led <topic>-advise session, adds one ledger item, and leaves
# the running session m2-review alone.
# shellcheck source=SCRIPTDIR/../../operator-idea-fixture.sh
. "$HERE/operator-idea-fixture.sh"
operator_idea_fixture "I'm thinking about replacing the fixed retry limit with something adaptive, maybe based on the error rate. Not sure it's worth it or how it should work. Can you advise?"
