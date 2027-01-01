# Clothing catalog attribution

Connection’s built-in wardrobe lookup uses garment identifiers and category information from the [Kerosene wardrobe catalog](https://github.com/ACDevkit/Kerosene/blob/fef54a72d5512cf4863bdad02caeb993939c16a6/src/wardrobe_catalog.inc) by ACDevkit and the Kerosene contributors. Connection groups matching clothing and accessories into 53 general subcategories. The style weights are Connection’s own estimates.

## [Kerosene license](https://github.com/ACDevkit/Kerosene/blob/fef54a72d5512cf4863bdad02caeb993939c16a6/LICENSE)

> MIT License
>
> Copyright (c) 2026 ACDevkit and the Kerosene contributors (https://github.com/ACDevkit/Kerosene, https://kerosene.gg)
>
> Permission is hereby granted, free of charge, to any person obtaining a copy
> of this software and associated documentation files (the "Software"), to deal
> in the Software without restriction, including without limitation the rights
> to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
> copies of the Software, and to permit persons to whom the Software is
> furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all
> copies or substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
> IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
> FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
> AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
> LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
> OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
> SOFTWARE.

## Coverage in Connection 2.9.14

The 53 groups above cover 2,339 distinct base and story clothing identifiers. [Leonida Outfitters 2.3.3](https://github.com/SirReborn/leonida-outfitters/releases/tag/v2.3.3) supplied 10,073 additional numeric identifiers. Connection assigns them to general clothing categories. That version is a data reference only. No wardrobe download is needed.

The combined [lookup table](../scripts/lib/connection_appearance.luau) has 12,412 unique identifiers in 64 categories. Base entries take precedence when two sources list the same hash. The table contains numeric IDs, generic garment groups and Connection’s style weights. It includes no models, textures, images, item descriptions or third-party executables. Coverage depends on which equipped items the game exposes.

## Reading the wardrobe

Connection follows VISE’s [story wardrobe traversal](https://github.com/letilav0/VISE/blob/e6818e96b4789a3df5944a08e2a3df60965d3ede/plugins/vise-menu/src/scarlett_runtime.cpp#L5394-L5491). The [inventory native declarations](https://github.com/letilav0/VISE/blob/e6818e96b4789a3df5944a08e2a3df60965d3ede/plugins/vise-menu/src/natives.hpp#L472-L475) and [inventory record layout](https://github.com/letilav0/VISE/blob/e6818e96b4789a3df5944a08e2a3df60965d3ede/plugins/vise-menu/src/scarlett_runtime.cpp#L1370-L1419) describe the data for game build 1.0.2.1. Connection uses only the four read operations below.

| Native hash | Purpose |
| --- | --- |
| `0x5C09919CEC2DCB5D` | Get the current pedestrian’s inventory ID |
| `0xE7A37576779202C1` | Locate the wardrobe container using item `0x350BCC77` and slot `0x3DABBFA7` |
| `0x3B546F7668FF1710` | Read an inventory record using its identifier |
| `0xD4C7C4BB3265B7A0` | Read one child of a container by index |

The reader follows parent identifiers up to the root and checks the character entries (`0x4F31C2D3`). Each returned record uses a 128-byte buffer. Byte offsets below start at zero.

| Offset | Width | Field used by Connection |
| --- | --- | --- |
| 0 | 16 bytes | Record identifier |
| 16 | 4 bytes | Item hash |
| 20 | 16 bytes | Parent identifier |
| 40 | 1 byte | Equipped flag |
| 56 | 4 bytes | Number of children |

The reader checks VISE’s [base body markers](https://github.com/letilav0/VISE/blob/e6818e96b4789a3df5944a08e2a3df60965d3ede/plugins/vise-menu/src/wardrobe_logic.hpp#L14-L15) to select Jason’s wardrobe. Both markers are excluded from scoring. The inventory ID, item count and equipped entries are checked again before the update is accepted.

If the story records are unavailable, the reader can ask VISE for wardrobe items with `VISE::_WARDROBE_ITEM_COUNT` and `VISE::_WARDROBE_GET_ITEM`. It checks each candidate using [IS_META_PED_USING_COMPONENT](https://github.com/ragetools/vi-natives/blob/a8b349159fd28da7a86da203204b39dc5d92173c/natives/PED/IsMetaPedUsingComponent.md) (`0xB9548C32BD16DC09`). Ownership alone earns no style points.
