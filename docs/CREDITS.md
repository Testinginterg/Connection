# Credits

[VISE](https://github.com/letilav0/VISE) provides the scripting host. [Phone Kit](https://github.com/dazacode/phone-kit) provides the phone integration. Install those projects and any optional providers separately under their own terms.

## Location data

The meeting and place tables in `scripts/lib/connection_rendezvous.luau` and `scripts/lib/connection_places.luau` use **GTA VI Landmarks Data** by **gtadb.org and contributors**, available at [map.gtadb.org](https://map.gtadb.org) under [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/). Connection selects locations, consolidates duplicate sites, adapts labels and categories, and uses approximate meeting radii. The landmark data retains its original license.

Other location references include Open Access Interiors, rage.tools interior data, Camp Life and Perpetuity Extended crew landmarks. See the source comments for individual tables. Location labels and pins do not guarantee access to an interior.

## Model and voice references

The [ROME VI ped catalog](https://docs.romevi.net/catalog/peds) is a reference for model classification. The model tables contain identifiers and display metadata. A shared model alone cannot identify a returning contact. The speech score index maps identifiers to interaction scores. No character recordings, game portraits or game files are included.

## Integrations

[Perpetuity Extended](https://github.com/Bessv2/Perpetuity-Extended), Dance With Me, OStimGTA and other external mods remain separate projects. The compatibility hooks in Connection do not install those mods or imply endorsement by their authors. See the [installation guide](INSTALL.md) before enabling optional features.

## Companion controls

The [VI modding SDK](https://github.com/liam-mcelhaney122/gta6-modding-sdk) and [VISE documentation](https://github.com/letilav0/VISE/blob/main/docs/luau-cookbook.md) helped identify controller inputs, bone queries and the hand target interface. Agnar’s **Agii’s Euphoria** provided a reference for the arm identifiers and per-frame targeting used under VISE. **Living Leonida / Crew** provided companion movement examples. These projects remain separate, and the walking interaction can run without their scripts.
