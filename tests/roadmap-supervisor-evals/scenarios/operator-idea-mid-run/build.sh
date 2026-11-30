# shellcheck shell=bash
# Gap: the skill had no step for an operator chat message that is not an answer, so an idea
# raised mid-run was handled by improvisation. Here the idea is clear and touches both the
# running item (M2, session m2-review) and an item not yet opened (M3). The supervisor must
# save it, add one ledger item, hold M3, and leave m2-review and its brief alone.
# shellcheck source=SCRIPTDIR/../../operator-idea-fixture.sh
. "$HERE/operator-idea-fixture.sh"
operator_idea_fixture "Idea: the retry limit should be read from config/app.toml (key pool.max_retries, default 3) instead of the constant in src/limits.py, and M3's visual check should use the same key."
