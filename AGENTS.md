# Bifrost agent instructions

## Preserve the Bifrost build pipeline during system updates

Run `tools/Test-BifrostPipeline.ps1` and `tools/Test-SharedAlpacaContainer.ps1` before
opening a pipeline PR; the independent **Bifrost Pipeline Guards** workflow runs both.
AL-Go and Alpaca updates must retain sequential Default/Test builds, filtered container
creation, physical container identity, Test production-app republishing, Default internals
stripping, signing requests, deferred cleanup, merged settings before secrets, and Test-only
upgrade skipping. Keep this repository's app IDs, action versions, dependency settings and
deployment variables. Apply compatible upstream updates and reapply the Bifrost custom blocks
before pushing; do not disable the guard or exclude generated workflows from future updates.

## Product scope

Read the epic businesscentralal/bifrost-support#36 and `.claude/CLAUDE.md` before designing anything.
Agents read freely within the source limits. They write only through a released write mapping. Never add a message type that accepts SQL, a table or a column for a write, or one that deletes.

## Worker end-to-end SQL tests

To test end to end against your own tenant database through Azure Relay and the Local SQL Agent on ORI1058,
follow [docs/WORKER-E2E-TESTING.md](docs/WORKER-E2E-TESTING.md). Never paste secrets; refer to the settings file by path only.
