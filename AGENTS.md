# DeleteCheapestItem Reloaded agent instructions

## WoW UI source reference (mandatory)

For every task that diagnoses, reviews, or changes WoW addon behavior, Lua, XML, or TOC compatibility, consult [Gethe/wow-ui-source](https://github.com/Gethe/wow-ui-source) before reaching a conclusion or editing code. Do not rely on memory when the reference can answer the question.

1. Determine the affected clients from the task and the supported interface versions in `DeleteCheapestItem.toc`. Treat changes to shared runtime files (`DeleteCheapestItem.lua` and `Localization.lua`) as cross-client unless the code path or task is explicitly client-specific. The supported branches are `classic_era`, `classic_anniversary`, `classic` (Mists), and `forever`. Available upstream branches can be listed with `git -C .cache/wow-ui-source branch -r`.
   Forever (`16001`) uses the upstream `forever` branch and its `camelot` game type; do not infer its UI from `classic_era`.
2. Inspect affected branches sequentially because the helper maintains one working checkout: run `scripts/sync-wow-ui-source.sh <branch>`, inspect that branch, and record its commit and relevant files before switching to the next branch.
3. Search `.cache/wow-ui-source/Interface/AddOns` for the Blizzard implementation and generated API documentation relevant to the task. Prefer `rg` for searches.
4. Treat the checkout as read-only. Never edit or commit files below `.cache/wow-ui-source`.
5. In the final response, name every branch and short commit inspected plus the main upstream file(s) or API definitions consulted. This evidence is required for code changes and behavior claims.

If the reference cannot be fetched or does not contain the relevant implementation, state that explicitly. Do not silently substitute recollection or unrelated third-party documentation.

The reference is not required for work that cannot affect addon behavior, such as repository-only documentation, release workflow, or metadata maintenance.

## Settings layout

Append new settings to a new row at the bottom of their section. Do not put new controls in the right column beside existing dropdown rows: those dropdowns and labels use the row width. Increase the section height and move subsequent sections and scroll content bounds down to make room.

## Changelog

For every change players can notice, add a bullet under `## Unreleased` in `CHANGELOG.md`. Write it
for players: say what they will see, not how the code changed. Release notes are published from
this file.
