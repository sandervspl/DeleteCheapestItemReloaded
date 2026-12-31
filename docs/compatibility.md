# Client compatibility reference

Checked on 2026-09-24 using `scripts/sync-wow-ui-source.sh`, one branch at a time.
The source checkout is a read-only reference. Versions are taken from each branch's
`version.txt` and agree with the corresponding entries in BuffTimers' manifest.

| Client | Upstream branch | Commit | Build | Interface |
| --- | --- | --- | --- | --- |
| Classic Era | `classic_era` | [`33e177d9bf38`](https://github.com/Gethe/wow-ui-source/tree/33e177d9bf38) | 1.15.9.69722 | 11509 |
| Anniversary | `classic_anniversary` | [`1463c686270b`](https://github.com/Gethe/wow-ui-source/tree/1463c686270b) | 2.5.6.69795 | 20506 |
| Mists | `classic` | [`cde55d0033e8`](https://github.com/Gethe/wow-ui-source/tree/cde55d0033e8) | 5.5.4.69934 | 50504 |
| Forever | `forever` | [`c6e89983189e`](https://github.com/Gethe/wow-ui-source/tree/c6e89983189e) | 1.60.1.69977 | 16001 |

## Files consulted

All paths below are relative to upstream `Interface/AddOns/`.

On all four branches:

- `Blizzard_APIDocumentationGenerated/ItemDocumentation.lua`: `C_Item.GetItemInfo`,
  `GetItemIconByID`, `GetItemQualityColor`, and `GET_ITEM_INFO_RECEIVED`. Item data
  can be unavailable on the initial lookup.
- `Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua`: container item
  records, nullable quality, bound/locked flags, quest info, free slots and bag
  families, pickup, and use APIs.
- `Blizzard_Settings_Shared/Blizzard_Settings.lua`: registering a canvas category
  and opening it by ID without reaching into `SettingsPanel` internals.
- `Blizzard_SharedXML/SecureScrollTemplates.xml`: the existing scroll-frame
  template and its `ScrollBar` child remain available.

On Era, Anniversary, and Mists:

- `Blizzard_DeprecatedItemScript/Deprecated_ItemScript.lua`: the old item globals
  are conditional on `loadDeprecationFallbacks`; use the `C_Item` APIs directly.
- `Blizzard_UIPanels_Game/Classic/LootFrame.lua`: `LootButton_OnClick` uses
  `self.slot`, which can differ from the button number after paging.
- `Blizzard_UIPanels_Game/Vanilla/QuestInfo.lua` (Era), `TBC/QuestInfo.lua`
  (Anniversary), and `Wrath/QuestInfo.lua` (Mists): reward selection is stored in
  `QuestInfoFrame.itemChoice` by `QuestInfoItem_OnClick`.
- Era's `Blizzard_StaticPopup_Game/Classic/GameDialogDefs.lua`: cursor item
  deletion and confirmation behavior.

On Forever specifically:

- `Blizzard_UIPanels_Game/Blizzard_UIPanels_Game.toc`: `camelot` uses the Mainline
  UI family with Camelot overrides; it is not the Classic Era layout.
- `Blizzard_UIPanels_Game/Mainline/LootFrame.lua`: recycled ScrollBox rows expose
  the selected slot through `LootFrame.selectedSlot` and emit `LootFrame.ItemLooted`.
- `Blizzard_UIPanels_Game/Mainline/QuestInfo.lua`: the shared quest-selection hook
  and item-choice field still exist.
- `Blizzard_UIPanels_Game/Mainline/GroupLootFrame.xml`: the group loot container
  and first roll frame still exist.
- `Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua`,
  `Blizzard_UIPanels_Game/Camelot/ContainerFrame.lua`, and
  `Blizzard_FrameXMLBase/Constants.lua`: equipped bag enumeration includes
  `NUM_TOTAL_EQUIPPED_BAG_SLOTS`.
- `Blizzard_CatalogShop/Blizzard_CatalogShop.lua`: Blizzard counts space for
  arbitrary items only when `GetContainerNumFreeSlots` returns `bagFamily == 0`.
- `Blizzard_APIDocumentationGenerated/GameCursorDocumentation.lua`: cursor
  inspection, clearing, and restricted deletion (performed from user clicks).
- `Blizzard_APIDocumentationGenerated/AddOnsDocumentation.lua`: metadata lookup
  through `C_AddOns.GetAddOnMetadata`.

## Forever window styling

Checked against `forever` commit `c6e89983189e`. The addon uses
`DefaultPanelFlatTemplate` only for the `16xxx` client family, detected using the
interface return value documented in `Blizzard_APIDocumentationGenerated/BuildDocumentation.lua`.
Era, Anniversary, and Mists retain `BasicFrameTemplate`.

The native template chain is defined in
`Blizzard_UIPanels_Game/Mainline/LootFrame.xml`,
`Blizzard_UIPanels_Game/Mainline/ScrollingFlatPanel.xml`, and
`Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml`. The flat panel uses the
`ButtonFrameTemplateNoPortrait` layout from
`Blizzard_SharedXML/Mainline/NineSliceLayouts.lua`, with Forever's artwork offsets
from `Blizzard_SharedXML/Camelot/NineSliceLayoutOverrides.lua`.

The addon adds the same `UIPanelCloseButtonDefaultAnchors` used by the native loot
panel; `Blizzard_SharedXML/Camelot/SharedUIPanelTemplates.lua` supplies its Forever
position. Title controls are parented to the template's title container so they
remain above the native NineSlice border. No border textures or global Blizzard
layouts are modified.

The two status lines use a 12-pixel left inset on Forever to clear the thicker
border; the second line follows the first line's anchor. Loot item-name shortening
also reserves 12 pixels on each side. Other clients retain their existing spacing.

The client-matrix tests exercise the close button, Settings button, and title
layering. In-game verification should also check the bronze border, title dragging,
and scrolling with a full list of items.

## Loot window lifecycle and diagnostics

Rechecked `classic_era` (`33e177d9bf38`), `classic_anniversary` (`1463c686270b`),
`classic` (`cde55d0033e8`), and `forever` (`c6e89983189e`) for the visibility fixes.
The three Classic branches' `Blizzard_UIPanels_Game/Classic/LootFrame.lua` and
Forever's `Blizzard_UIPanels_Game/Mainline/LootFrame.lua` show the native loot frame
inside their own `LOOT_OPENED` handler. The addon must not assume that frame is
already shown when its handler runs. A pending inventory-error request is retried
after the event handlers finish and when `LootFrame` is shown.

Forever's `Blizzard_UIPanels_Game/Mainline/ScrollingFlatPanel.lua` closes the panel
with an animation before hiding it. Track `LOOT_CLOSED` independently from
`LootFrame:IsShown()` so the lingering frame does not restore a finished session.
Loot closure clears pending requests even when the addon is hidden by combat,
and only closes the addon when it is displaying loot. User dismissal cancels a
queued retry. Combat blocking preserves the first opening request even before
the addon has assigned its window context.

On all four branches, `Blizzard_APIDocumentationGenerated/LootDocumentation.lua`
defines the loot events, `SystemDocumentation.lua` defines the error type/message
payload, and `UITimerDocumentation.lua` defines `C_Timer.After`. Forever's
`SystemTimeDocumentation.lua` and `SimpleScriptRegionAPIDocumentation.lua` were
also checked for diagnostic timestamps and actual frame visibility.

`Tests/window_visibility_spec.lua` reproduces event-order and combat failures,
checks rapid close/reopen and the animated-close case, and verifies focused chat
diagnostics. The reported intermittent in-game disappearance still needs a trace
from the affected session to confirm its exact cause; the tests simulate these
events and do not run the client.

## Combat visibility default

On 2026-09-25, checked `UnitDocumentation.lua` under
`Blizzard_APIDocumentationGenerated` for `PLAYER_REGEN_DISABLED` and
`PLAYER_REGEN_ENABLED` on `classic_era` (`33e177d9bf38`), `classic_anniversary`
(`1463c686270b`), `classic` (`cde55d0033e8`), and `forever` (`bd2470aed543`).
New and reset settings now allow the window in combat. Saved choices, including
an explicit `false` and the original addon's legacy setting, remain intact.
The existing client-matrix scenarios cover repeated combat transitions, bag
updates, the saved opt-out, and resetting defaults.

## Forever controller support

Checked on 2026-11-24 against `forever` commit [`c01a87b549bb`](https://github.com/Gethe/wow-ui-source/tree/c01a87b549bb)
(1.60.1.71091). All paths are relative to upstream `Interface/AddOns/`.

- `Blizzard_GamepadSharedUtility/FrameControlsManager.lua`: frames outside
  `ShowUIPanel` join controller focus by calling `FrameShown` on show and
  `FrameHidden` on hide, as `Blizzard_ColorPickerFrame/Mainline/ColorPickerFrame.lua`
  does. Focusing a frame activates SmartNavigation for it; the triggers switch
  between shown frames.
- `Blizzard_GamepadSmartNavigation/SmartNavigation.lua` and `Utility.lua`: buttons,
  edit boxes, and frames with mouse-down/up scripts are navigable. The bottom face
  button calls `MouseDown`/`MouseUp` on the focused button (these simulate a click,
  per `SimpleScriptRegionAPIDocumentation.lua`), and the right face button clicks the
  active frame's `CloseButton`. Focus calls `FocusEnter`/`FocusExit`, which run
  `OnEnter`/`OnLeave`. `SmartNavigation_MarkFrameIgnored` removes a frame from
  navigation; `SetTargetButtonForFrame` is the wrapped way to move the cursor.
- `Blizzard_GamepadSmartNavigation/SecureHelper.lua`: those wrapped functions and
  secure keys refuse insecure callers while
  `C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType.Combat)`
  is true. `RestrictedActionsDocumentation.lua` and
  `RestrictedActionsConstantsDocumentation.lua` define
  `ADDON_RESTRICTION_STATE_CHANGED`; during its `Activating` dispatch the
  restriction is not yet enforced.
- `Blizzard_SharedXML/Mainline/InputUtil.lua` and `InputDocumentation.lua`:
  `InputUtil.IsGamepadUIEnabled()` and `INPUT_DEVICE_INTERFACE_TRANSITION`.
- `Blizzard_StaticPopup/StaticPopupGamepad.lua`: the deletion confirmation popup
  already receives native controller handling.

`Gamepad.lua` registers the main and ignored-items windows with the focus manager.
The windows release focus when the combat restriction is activating and register
again when it ends. A window hidden during combat therefore cannot keep the D-pad
and face buttons captured. Title drag handles and resize grips are excluded from
navigation, because pressing one would save a position or size without moving the
window. The ignore overlay depends on mouse hover, so in controller mode the item
icon handles the press itself. When a list refresh hides the focused row, the
cursor moves to the last visible Delete button.

Checked `classic_era` (`4192ac60067f`), `classic_anniversary` (`68e0a2ec559d`),
and `classic` (`b440d8091265`): none defines `GamepadMode.FrameControlsManager`,
`SmartNavigation_MarkFrameIgnored`, or `InputUtil.IsGamepadUIEnabled`. The module is
limited to the `16xxx` interface range, and `Tests/gamepad_spec.lua` verifies that
the Classic clients never call these APIs.

In-game, with the controller interface enabled, check that the window takes focus
from loot, merchant, quest, and bag contexts, and that ignore, delete, sell, and the
confirmation popup work. Also check scrolling past the visible rows, switching windows
with the triggers, closing with the right face button, and combat entry and exit
with the window open. The tests mock the focus manager; they do not prove that
deletion is accepted as a hardware-initiated action from a controller press.

## Packaging reference

The release workflow uses BigWigsMods/packager commit
[`e50a250f8705041e40f2fa1ddcb280a686d65aa0`](https://github.com/BigWigsMods/packager/tree/e50a250f8705041e40f2fa1ddcb280a686d65aa0).
Its `release.sh` maps `115xx` to Classic, `205xx` to BCC (Anniversary), `505xx` to
Mists, and `160xx` to Forever. A single comma-separated manifest supports all four
in one archive. This pin includes the Forever mapping, unlike older packager
revisions that may classify it as Retail.

## Mail, bag frames and item variants

Checked on 2026-12-31 against `classic_era` (`7ad9be457306`), `classic_anniversary`
(`2e34082919ba`), `classic` (`ed79d945e8ae`), and `forever` (`2b3f09328bec`).

- `Blizzard_UIPanels_Game/Classic/MailFrame.lua` and Forever's
  `Blizzard_MailFrame/MailFrame.lua`: Open All skips cash-on-delivery and GM mail, and
  single attachments ask through `COD_CONFIRMATION` before calling `TakeInboxItem`.
- `Blizzard_UIPanels_Game/Classic/ContainerFrame_Shared.lua`: `ToggleBag`, `OpenBag`,
  and `CloseBag` show and hide `ContainerFrameN` without `BAG_OPEN` or `BAG_CLOSED`, so
  the three Classic clients hook those frames. Forever hooks its frames too, and keeps its
  `ContainerFrame.OpenBag` and `ContainerFrame.CloseBag` callbacks.
- `ContainerDocumentation.lua` and the container frames' own `GameTooltip:SetBagItem`
  calls: stack hyperlinks and slot tooltips describe the exact copy; item-ID lookups
  only describe the base item.

## Window refresh cost

Checked on 2026-12-31 against the same four commits as the previous section.

- `ContainerDocumentation.lua`: `BAG_UPDATE_DELAYED` is a unique event on every branch, and
  Blizzard's own `MainMenuBarBagButtons.lua` uses it for bag totals. The window refreshes on it
  instead of on each bag's `BAG_UPDATE`, which only tracks Soul Shard deletions now.
- `ItemDocumentation.lua`: `GET_ITEM_INFO_RECEIVED` arrives once per item, so a burst is
  combined into one refresh on the next frame.
- Forever's `Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua` and `ContainerFrame.xml`:
  `ContainerFrameN` and `ContainerFrameCombinedBags` run `OnShow` and `OnHide` whenever they
  change visibility. Hooks on those scripts replace the former 0.2-second polling frame.
- Forever's `Blizzard_GamepadSmartNavigation/SmartNavigation.lua` and `Utility.lua`: a panel's
  buttons are collected when it takes focus. Item rows are created on demand, so the addon calls
  `RefreshButtonGroups` after adding rows to a visible window.

In-game, loot several items at once with the window open, open and close separate and combined
bags on Forever, and use a controller to reach a row that was added while the window was open.

## Settings menus and loot slot types

Checked on 2026-12-31 against the same four commits as the previous section.

- `Blizzard_Menu/MenuTemplates.lua` and `DropdownButton.lua`: `CreateRadio` marks the selected
  option and supplies the closed dropdown's text. `SetDefaultText` only applies when nothing is
  selected. Opening a menu regenerates it, and `GenerateMenu` refreshes the text after a setting
  changes elsewhere. The mouse wheel does not change dropdowns unless it is enabled explicitly.
- `Blizzard_APIDocumentationGenerated/LootConstantsDocumentation.lua`: `Enum.LootSlotType` has
  the same values on every branch.

## Verification limits and in-game checks

Automated tests use Lua 5.1 and explicit WoW API/frame mocks. They do not run the
game, simulate its security/taint system, or verify third-party auction addons.
Before publishing, perform these checks in each client:

1. Enable Lua errors with `/console scriptErrors 1`; load the addon and open `/dci`.
2. Check Settings, localized labels, saved options after `/reload`, and the ignore list.
3. Fill normal bags (including a specialty bag with spare slots); trigger the
   inventory-full window from loot, mail, trade, and a quest reward.
4. Test missing item-cache data and switching quest reward choices.
5. Delete disposable grey stacks and confirm a higher-quality disposable stack.
   Cancel confirmation, move a stack while confirmation is open, and try with an
   item on the cursor. Only the intended, unchanged stack should be deleted.
6. Sell a disposable stack at a merchant; verify a stale button cannot use an item
   after the merchant closes.
7. Select loot beyond the first page in Classic or a recycled row in Forever;
   verify the selected slot is retried after deletion is accepted.
8. Check combat visibility and auction comparisons with the auction addon you use.
9. On a warlock in Classic Era, Anniversary and Forever, enable the Soul Shard
   limit and automatic deletion. Confirm that extra shards are deleted after a bag
   change with no click (`DeleteCursorItem` is marked `HasRestrictions` and may
   require a hardware event), that shards in a soul bag are untouched, and that the
   confirmation appears when lowering the limit. Verify Soul Shard is item `6265`
   on each client; the UI source does not include item data.
10. Open All mail with full bags and a cash-on-delivery mail near the top; confirm
    that no gold is spent. Open and close bags with the default keys while
    "When inventory is open" is on, and compare two random-suffix copies of one item.
