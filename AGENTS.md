# Working in this repository

Read [CONTRIBUTING.md](CONTRIBUTING.md#change-workflow) before planning or editing. Apply the same workflow to
human and automated changes in every checkout. If the maintainer has provided `AGENTS.local.md` in this checkout,
read it for additional local constraints. Keep that file out of version control.

- Follow the steps for your role. A direct typo submission still needs all maintainer reviews.
  As a maintainer, wait for both proposal reviews and any design approval before implementation or adoption.
- Use the repository scripts. Preserve the five locales, architecture boundaries, offline behavior and test fakes.
  Never upload secrets, private inputs or an entire workspace to a reviewer.
- Work on a branch. Report evidence on the current revision, unverified items and blockers in the pull request.
  Do not merge with missing checks. Do not publish a release as a side effect of a change.
