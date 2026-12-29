# jplaywow-addons

Addons for World of Warcraft: Forever.

| Folder | What it does |
| --- | --- |
| `JPlayBags` | All bags in one window, with your own order for top and bottom. |
| `JPlayBags_Upgrades` | Upgrade arrows and percentages per spec. Needs JPlayBags. |
| `JPlayBars` | Flat action bars with your own spacing and border. |
| `JplayWowFStats` | Exports your character to [stats.jplay.cloud](https://stats.jplay.cloud). GPL-3.0. |

Each folder is exactly what goes into `World of Warcraft/_forever_/Interface/AddOns/`
(the client folder name may differ on your machine).

Also here: `tests/` (run the Lua code against a stubbed game API, `pip install lupa`),
`scripts/release.py` and `branding/`.

Logos come from `python3 branding/make_logos.py`. It writes each in-game `icon.tga` and a
400x400 `branding/<addon>.png`. The upload API does not set project logos, so upload
those PNGs on CurseForge by hand.

## Releasing an update

1. Raise `## Version:` in the addon's `.toc`.
2. Add a `## <version>` section to the addon's `CHANGELOG.md`.
3. Merge to `main`.

The `release` workflow runs the tests, uploads every addon whose version has no tag yet
and then tags it (`JPlayBags-v1.8.2`). Pushing such a tag by hand also works.

The upload needs the Actions secret `CF_API_TOKEN`
(Settings > Secrets and variables > Actions). Never commit the token.
Project IDs and the release type are in `curseforge.json`. An addon without a project ID
is not uploaded.
