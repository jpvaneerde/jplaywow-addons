# jplaywow-addons

Addons for World of Warcraft: Forever.

| Folder | What it does |
| --- | --- |
| `JPlayBags` | All bags in one window, with your own order for top and bottom. |
| `JPlayBags_Upgrades` | Upgrade arrows and percentages per spec. Needs JPlayBags. |
| `JplayWowFStats` | Exports your character to [stats.jplay.cloud](https://stats.jplay.cloud). GPL-3.0. |

Each folder is exactly what goes into `World of Warcraft/_forever_/Interface/AddOns/`
(the client folder name may differ on your machine).

Also here: `tests/` (run the Lua code against a stubbed game API, `pip install lupa`),
`scripts/release.py` and `branding/`.

Logos come from `python3 branding/make_logos.py`. It writes each in-game `icon.tga` and a
400x400 `branding/<addon>.png`. The upload API does not set project logos, so upload
those PNGs on CurseForge by hand.

## One-time setup for automatic uploads

1. Create the three projects on CurseForge and wait until they are approved.
2. Put each project's ID (shown on its overview page) in `curseforge.json`, and check
   that `requires` holds the real slug of the JPlayBags project (the last part of its URL).
3. Create a token at <https://authors.curseforge.com/#/settings/api-tokens> and save it
   in this repository as the Actions secret `CF_API_TOKEN`
   (Settings > Secrets and variables > Actions). Never commit it.

## Releasing an update

1. Raise `## Version:` in the addon's `.toc`.
2. Add a `## <version>` section to the addon's `CHANGELOG.md`.
3. Commit, then tag and push:

       git tag JPlayBags-v1.8.2
       git push origin main JPlayBags-v1.8.2

The `release` workflow runs the tests, zips that one addon and uploads it.
Push release tags one at a time; GitHub starts nothing when more than three arrive at once.
