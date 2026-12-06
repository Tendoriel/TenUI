# Changelog

## [0.7.5] - 2026-12-06

For WoW Retail Midnight 12.1.7 (Interface 120107).

- Quick Setup is reworked, and every step now shows a preview of what it changes.
- Step 1 adds your spec preset with one button. A small preview shows the icons for each row it fills, and icons already on your HUD are dimmed. The layout picker and the import box are gone.
- Adding the preset turns Blizzard's Cooldown Manager on and keeps its Essential, Utility, Tracked Buffs and Tracked Bars frames hidden, so you no longer have to set them to Hidden in Edit Mode. Edit Mode still shows them while you move frames. The Cooldowns pages have a "Hide Blizzard's Cooldown Manager frames" switch to turn this off.
- New steps: Class Reminders, Resource bar (cast prediction on the primary and secondary bars, threshold recolor, ability cost marks) and Skyriding. Each step shows a live preview and has a More settings button.
- Removed the Cooldown Manager, Modules and Tracking steps. Change those in /tenui.
- The Resources preview now shows cast prediction: red where a cast spends power, green where it generates power.
- Fixed tracked icon borders and glows covering the stack count. Stacks and timers now draw on top.
- Fixed resource bar textures changing on every character and specialization. The primary and secondary textures are now saved per specialization, like the bar colors. Use a character profile to keep everything else separate per character.

## [0.7.4] - 2026-12-05

For WoW Retail Midnight 12.1.7 (Interface 120107).

- Quick Setup has a starter preset for each of the 40 specializations. It fills Essential, Defensive and Utility cooldowns and Tracked Icons with the abilities and buffs that spec uses, and adds only spells you know.
- Personal and group defensives go to the Defensive row. Movement, crowd control, dispels and taunts go to Utility. Trinkets stay in their own row.
- Specs that never spend Mana (Balance, Devastation, Augmentation, Fire and Frost Mage, Protection and Retribution Paladin, Shadow Priest, Elemental and Enhancement Shaman, and all Warlocks) get a "Hide the Mana bar" option in step 1, on by default.
- Step 1 lists every row the preset fills, including Defensive and Tracked Bars.
- Fixed the settings window and Quick Setup switching to another addon's font when a font replacer such as NaowhUI is installed. TenUI windows restore their own fonts each time they open. The Default font setting still changes only HUD text.

## [0.7.3] - 2026-12-05

For WoW Retail Midnight 12.1.7 (Interface 120107).

- Quick Setup starts from a spec preset. Step 1 lists the Cooldown Manager layouts saved for your current specialization, including ones added by other installers, and switches to the one you pick. Paste a layout string to import it. TenUI builds the starter HUD from that layout.
- Layouts are named by class and specialization only, for example "Demon Hunter Devourer".
- The Cooldown Manager step now comes second, after the preset. It turns the Cooldown Manager on with one click and opens TenUI's Cooldowns, Tracked Icons and Tracked Bars lists for fine-tuning.
- The Quick Setup window is larger, with more room around the steps, lists and buttons.
- The settings artwork stays visible behind the controls. The backdrop is lighter, and section cards fade from dark behind the labels to clear behind the controls, so text stays readable.
- Switching or importing a layout is blocked in combat with a short message.

## [0.7.2] - 2026-12-05

For WoW Retail Midnight 12.1.7 (Interface 120107).

- Redrew all ten elemental status-bar textures with flowing color gradients, soft highlights, and fine embers or starlight on select styles. Existing texture selections and custom tints carry over.
- Quick Setup opens once per character and waits until combat ends when needed. Run it again with `/tenui setup`.
- The wizard opens TenUI's Cooldowns, Tracked Icons and Tracked Bars editors. Close settings to return to the same step.
- Preview a starter HUD for the active specialization and role, then add learned abilities and tracked auras. The preset preserves existing rows, custom aura assignments and hidden entries.
- Replaced the Look step with aura display switches and a profile shortcut. Corrected the wizard logo proportions.
- Settings use Source Sans 3 for labels and Inter for headings. Cooldown Manager fits inside the existing sidebar with room for the selection marker.
- Fixed the window scale readout truncating values such as 100% between the minus and plus buttons. The full percentage stays centered from 60% through 150%.
- The Cooldown Manager scan status no longer ends in an ellipsis. It shows the candidate count and the last scan on one line, and the full scanner log stays on the Information page.

## [0.7.1] - 2026-12-04

For WoW Retail Midnight 12.1.7 (Interface 120107).

- Added 12 animated glow textures for cooldowns and tracked auras. Blue Fire and Blue Plasma expand the elemental sets. New patterns include Arcane Script, Frost Crown, Tidal Weave, Astral Comets, Briar Thorns, Void Eclipse, Silver Echo, Amber Lanterns, Cinder Trail and Signal Dash.
- Reworked the Midnight settings artwork with a gold-and-violet solar orb, free of the runic band, between Xal’atath and Alleria. The window scales the illustration evenly and adds a dark overlay behind controls.
- Settings use Spectral Regular for controls and Spectral SemiBold for headings. HUD fonts still follow your profile.
- Removed explanatory text from settings pages. Instructions for actions such as right-clicking an aura to configure its glow remain available.
- Standardized preview panels and removed explanatory captions. Reminder names remain available on hover. Cooldown previews expand when extra rows are needed for drag and drop.
- The six Cooldowns category tabs now share the available width and align with the right edge of Group Layout.
- Fixed Tracked Icons artwork bleeding below the border at short icon heights. The icon image follows the rectangular bounds while stack counts and glow effects keep their own placement.

## [0.7.0] - 2026-12-03

For WoW Retail Midnight 12.1.7 (Interface 120107).

### Tracked Icons and cooldowns

- Added **Maximum Stacks** to each player buff in Tracked Icons, including trinket procs. Set the buff’s stack cap, choose a slow pulse, fast pulse or steady outline, pick a color and preview it. The effect is opt-in and follows the buff when you swap trinket slots. Blizzard’s native aura bar drives the outline in combat.
- Unequipping a trinket clears its tracked proc. Replacing an on-use item with a passive one clears the old icon while item data loads. Equipped on-use trinkets retain their cooldown shading when combat restricts timer values.
- Fixed duplicate cooldown entries across the first and second rows. Improved keybind lookup for stance and bonus action bars and for equipment macros.
- Tracked Icons and Bars reuse the pandemic pulse animation when switching styles. Cooldown and aura tracking avoid calling Blizzard viewer data methods during combat.
- Combat potion, health potion and healthstone rows in the Cooldown Manager catalog now show their name and icon instead of `aura:nil`.
- Cooldown Manager candidates are grouped by spellbook section: Specialization, Class, Racial, General and Other, each under a one-line caption with its count. A single group shows no caption.
- Show Known Spells Only and candidate grouping now use the active spellbook, including learned overrides, racial variants and hidden spell slots. Filtering by source keeps spells shared by the spellbook and Blizzard CDM.
- When a cooldown is replaced by an active player buff, the buff icon keeps the row’s size, crop and border, and the hotkey and stack text stay on top of it.

### Resources, reminders and profiles

- Fixed Ready Check weapon-enchant detection and updated the Midnight flask, augment rune and potion lists.
- Resource thresholds and stack labels handle restricted values. Changing native resource bar colors, textures or fonts reuses the existing bar.
- HUD visibility picks up the current combat state after a reload. Specialization changes on other players no longer trigger a HUD rebuild.
- Cast bar and resource options respect existing specialization overrides. Module reset commands use the profile backup path and are blocked in combat.
- The Primary Bar Color swatch shows the actual mana color for mana users instead of grey.
- Resource preview follows Primary and Secondary width and height changes. Primary text and secondary size controls have their own subheadings.
- Each secondary point (combo points, soul shards, holy power, chi, arcane charges, essence, Maelstrom Weapon stacks and other stack pips) can have its own color, per specialization, from one compact row of swatches. Right-click a swatch to restore the default. Death Knights get separate Ready and Recharging rune colors.
- Changing Resources options no longer paints recharging runes in the ready color until the next rune update.

### Edit Mode and options

- Corrected drag coordinates on a scaled HUD. Class, stealth, talent and combat reminders can be positioned in Edit Mode and included in Undo and Cancel.
- Added Skyriding HUD preview, a notice when Blizzard Cooldown Manager is disabled, and feedback when a profile action is unavailable in combat.
- Improved dropdown dismissal, long labels, glow previews and search popup handling. The debug window now has Pause/Resume, text selection and a platform-specific copy hint.
- Multi-line help text no longer cuts off its second line. Glow Max Stacks style and color now share one row like Proc and Ready, and the Glow help text names the right Cooldown Manager tabs. Hovering a dropdown whose value is cut off shows the full value.
- The Skyriding description now sits under its heading, and the Test on HUD button sits after the visibility checkboxes and explains why it can't run in combat or when the HUD is disabled. Group Layout buttons line up with the Cooldown Manager and Scanner tabs. The Information module list is no longer indented.
- An open dropdown no longer captures movement and keybinds in combat. It closes when combat starts or the options window hides.
- The Midnight illustration fills the settings window at one scale, no longer stretched. Each figure is drawn from its own window edge and the top ornament stays at the centre. The star field between them is joined by soft seams. The window scale control moved to the footer, which leaves the header centre clear. Tabs, previews and section headers share one left and right edge on every page.
- Text over the illustration is easier to read. The content area darkens behind labels and fades lighter toward the controls. The navigation and the debug log get a light shade, and all addon text has a soft shadow.
- The eclipse divider is back at the centre of the header line, its orb on the stem of the illustration's top ornament. The debug window title no longer sits under the corner ornament.
- Updated the header logo and minimap icon to match the Astral Crest concept. The footer controls sit inside the frame. A separate square icon is available for CurseForge.
- Help text has more line spacing, the second profile name field explains that it is for copying or renaming, and empty aura and candidate lists line up with their rows.
- Skyriding preview on the ground shows a sample speed on both sides of the Thrill threshold.
- The Dragon Riding page has a pinned live preview of the Skyriding HUD that follows every setting there. It shows speed crossing the Thrill marker, refilling charges and the Whirling Surge countdown.
- Cast Bar settings tabs are renamed to **Bar** and **Text & Colors**.
- Zone changes no longer re-apply anchors that are attached to another anchor or match the Essential Cooldowns width. Opening Layout no longer writes a spec copy of the anchor.
- `/tenui probe` reports a result in combat instead of failing on a restricted value.

## [0.6.6] - 2026-11-30

For WoW Retail Midnight 12.1.5 (Interface 120105).

### Trinkets and Mythic+

- Equipped on-use trinkets stay on the Trinkets bar when zoning into Mythic+ dungeons or reloading before item and tooltip data finish loading. Existing icons remain in place while data settles.
- Hybrid trinkets that pair a passive effect with an on-use ability are detected from their tooltip. Active trinkets desaturate while on cooldown and clear stale cooldown swipes when a Mythic+ key starts or an encounter resets.
- Trinket proc buffs and group buffs now appear in Tracked Icons and Tracked Bars, keeping their resolved spell name and icon during restricted combat encounters.
- Essential Cooldowns retains shared class abilities, racials and active equipment slots when seeding from Blizzard Cooldown Manager. Keybind labels also recognize trinket macros with combat or target conditions.

### Cooldown Manager and tracked auras

- **Show Known Spells Only** now persists across reloads and logins in both Cooldown Manager and Tracked Auras.
- **Open Blizzard Cooldown Manager** opens Blizzard’s panel in a single click, hiding TenUI while you edit your lists and reopening it automatically when you close Blizzard’s window.
- Tracked Icons and Tracked Bars show each aura’s source (`CDM: Bar`, `CDM: Icon`, `CDM: Off`, `TenUI: Bar`, `TenUI: Icon`) and let you move an aura between icons and bars in one click without leaving TenUI.

### Options, profiles and layout

- Cast Bar places **Bar Font** on **Typography & State Colors**, and resource text-anchor menus omit icon-only positions. Nine-point anchor pickers and header action buttons keep their alignment and hover styling.
- **Reset All Anchors** asks for confirmation, saves an **Undo** snapshot in Profiles, and refreshes the open Layout controls immediately. Search opens a compatible anchor when jumping to text style settings.
- Manually chosen profiles survive full game logins as well as UI reloads, and changing a **Content Auto-Switch** rule applies right away.

### HUD actions, resources and reminders

- Clickable consumable and reminder icons stay aligned and responsive after leaving Edit Mode or changing layout and visibility settings. Hidden anchors no longer intercept clicks.
- The Arcane Soul indicator guards font updates during restricted Mythic+ and raid windows. Stealth & Movement Reminders keep the Warlock **Burning Rush** indicator ready when dismounting into combat.

## [0.6.5] - 2026-11-28

For WoW Retail Midnight 12.1.5 (Interface 120105).

### Options

- Midnight is now the settings window’s single theme. Xal’atath and Alleria frame the controls. Silver-violet rails, mitred corners and a continuous opaque backing close the gap between the artwork and the frame at different window scales.
- Square checkboxes show a check when enabled. Section headings have dividers, the sidebar shows the active profile, and related tabs and buttons use equal dimensions. Profile specialization selectors align with the other dropdowns.
- Cast Bar has separate **Bar & Mechanics** and **Typography & State Colors** tabs below its preview. Texture selectors preview their fill. Layout provides a spatial text-anchor picker and direct links to the relevant module settings.

### Cooldowns and tracked auras

- TenUI reads the existing Blizzard cooldown layout and viewer slots without requesting a Blizzard layout rebuild. Restricted updates reuse the last readable layout for the current specialization. The Blizzard CDM shortcut prepares the native chat command. Press Enter to open it.
- Tracked Bars using **Shortest time first** or **Longest time first** update when a player or target aura changes outside combat. Each aura can use its own bar color or inherit the group color.

### HUD actions and reminders

- Consumable and reminder click targets follow their icons after movement, scaling and Edit Mode. Retired buttons are released after combat. Right-click passes through for camera movement, and hovering retains the item tooltip.
- Weapon oil reminders target the main-hand slot and refresh when its enchant changes. Food reminders also recognize the localized Well Fed name.

### Resources, profiles and layout

- Custom power formats preserve readable fractional Soul Shards. The resource preview follows the chosen numeric format. Bar-only options are hidden for segmented secondary resources.
- An explicitly chosen profile survives a UI reload within the same instance type and specialization. Automatic selection resumes when the context changes.
- **Copy visuals from** also copies zoom, swipe, growth, tints, keybind styling and Masque settings. Masque owns the icon border and crop while enabled. Disabling it restores TenUI styling.
- Layout shows relevant tabs for the selected anchor. Reset controls are on **Position & Size**, and alpha is on **Visibility & Snap**.

## [0.6.3] - 2026-11-27

For WoW Retail Midnight 12.1.5 (Interface 120105).

### Settings and Edit Mode

- Layout, Resources and Profiles now have pinned tabs. Related controls share a row when their labels fit. Search, toggles, tabs and actions use TenUI's dark panels, square edges, monospace type and violet selection markers.
- Search results identify the relevant tab or anchor. Picking an ability or aura setting before selecting a spell takes you to its picker. Clicking outside search or changing pages dismisses the results.
- Edit Mode labels identify attached parents. Hover over a child to highlight its parent. Dragging or nudging an attached anchor updates the offsets in Layout. Use **All** or **Clear** for batch selection in cooldown and aura previews.
- Open settings with `/tenui`, the minimap compartment or Blizzard Settings → AddOns → TenUI. Use `/tenui help` for commands. Supported settings sections can be reset individually and restored using Profiles → Undo.

### Profiles and appearance

- Global Appearance, snapping and tooltip preferences can travel with a selective export or copy. **Create as New** respects the sections checked in Import Preview, including when importing a full profile.
- Manually switching profiles inside an instance survives role and zone refreshes. **Outside instances** provides a separate fallback. Duplicate and Rename share a name field.
- Applying global appearance now reaches per-spell and per-aura overrides, icon text and reminder fonts. The default status-bar texture resolves correctly on the Skyriding bar.

### Cooldowns, auras and resources

- Cooldown rows support per-row growth, zoom, swipe opacity and direction, range and power colors, an optional assisted-rotation marker, and optional Masque skinning.
- Action-key labels support items, equipped trinkets, resolvable macros and spell overrides. Bindings refresh after equipment, talent and form changes. Layout includes size, corner and offsets.
- Tracked Bars can put the icon on either side or hide it, fill or drain over time, and show a spark. Active bars can sort by readable remaining time outside combat. Inactive and independently positioned bars keep their assigned lanes.
- Power bars can smooth value changes and show current, percentage, combined or abbreviated values. Combo points have separate last-point and charged-point colors.

### Reminders and minimap

- Class Reminders can cast supported missing buffs or summon a pet with an out-of-combat click. Optional ready-check reminders cover flasks, food, weapon enchant, augment runes and equipment below 20% durability. Available supported items can be used from their reminders. The Consumables row has its own out-of-combat click option.
- TenUI now respects a minimap-button collector hiding its icon across ordinary profile refreshes. Empty Consumables rows also release their previous layout size after combat.

## [0.6.2] - 2026-11-26

For WoW Retail 12.1.5 (Interface 120105).

### Settings and layout

- Search from the right-hand side of the settings header. Selecting a result opens its page or tab and highlights the matching control when available.
- Attach one HUD element to the edge of another and adjust the gap. Edit Mode now has controls for the grid, snapping, grid size, Undo, Cancel and Save & Lock. Right-click an unlocked element to open its Layout settings.
- General now includes shared font, outline and bar texture settings. Use Global Appearance to apply them across HUD modules. Settings with a resettable slider or color allow a right-click on the label to restore the default.
- Ctrl-click entries in the cooldown or aura preview to edit supported settings together. Layout can copy visuals between cooldown rows and display optional action-bar keybindings.
- Escape closes the settings window. Changing profiles refreshes open settings, and changing the global scale realigns HUD anchors.

### Profiles

- Export multiple sections in one compressed string. Import Preview lists the included sections and specialization data. Older TenUI profile strings remain readable.
- Apply selected sections to the active profile or create a new profile. A partial import can inherit omitted settings from the active profile.
- Copy sections between local profiles, duplicate the active profile, or undo the last reset or merge during the current session.
- Copy or reset specialization overrides and assign profiles by instance type. Use `/tenui profile list` and `/tenui profile NAME` to list or switch profiles.

### Combat HUD and reminders

- Fixed CDM stack counters that stopped updating if the buff first appeared after the icon was created. Added target-debuff handling for Flame Shock, Frost Fever, Blood Plague, Fire Breath and Unstable Affliction.
- The optional Cast Bar latency band filters queued casts out of its measurements. The spell queue and empower overlays respect hidden borders. Arcane Missiles tick markers also check for the tier bonus aura when readable.
- Entering combat dismisses resource preview samples. The Arcane Soul indicator uses the configured font, with separate size and color settings. Ebon Might prepares its live display while previewing.
- Class Reminders suspend aura subscriptions during combat. Between pulls in an active Mythic+ run, supported shields and poisons can show their last known state and its age. Raid buff and Tooltip ID options dim when their parent is disabled.

## [0.6.1] - 2026-11-26

For WoW Retail 12.1.5 (Interface 120105).

### Class Reminders

- Buff, form and pet reminders now hide as soon as you enter combat, including while testing or moving the HUD. After combat, the addon checks your current buffs and visibility settings again.
- Each of the six supported raid buffs has its own icon, localized spell name and switch. The settings also group self buffs and forms, targeted buffs and pet reminders separately. Existing profiles retain their group buff setting.

### Cooldown Manager and aura trackers

- Fixed a Lua error in the cooldown viewer's spellbook and spell override event handler, including on `SPELLS_CHANGED`.
- Cooldown rows check range and summon expiry between full icon updates. Action button flashes use an index that updates when the layout or spell overrides change.
- Tracked Icons and Tracked Bars stop their fallback timer when both use native aura tracking and no summon timer is active.

### Cast Bar, resources and layout

- Early recasts of Disintegrate, Arcane Missiles and Rapid Fire preserve the next channel tick marker when WoW provides the timing.
- An optional red band on the Cast Bar shows the measured delay between sending a cast and its start.
- Sunfury Arcane Mages can enable an Arcane Soul indicator in Resources. It counts down the final six global cooldowns of Arcane Surge and shows how many Barrages fit in Arcane Soul.
- HUD anchors realign after resolution or UI scale changes, including centered frames with odd pixel dimensions.

## [0.6.0] - 2026-11-25

For WoW Retail 12.1.5 (Interface 120105).

### Class reminders

- Buff, form and pet reminders disappear as soon as the player dies, including in raids. They stay hidden after releasing spirit and are evaluated again on resurrection.
- Holy Paladin Beacon reminders refresh when a party or raid member gains or loses an aura. Another group member changing specialization no longer clears the player's last known shield or poison state.
- The mounted visibility setting for Class Reminders and Stealth Tracking also recognizes skyriding.

### Cast Bar and cooldowns

- Fixed two Lua errors that could occur when WoW restricts channel and empower data.
- Empower stage colors preserve the border and stage dividers. The spell queue window stays inside the border, follows mid-cast resizing and uses readable cast timestamps when available.
- Interrupted and failed casts hold a full bar during their feedback animation.
- CDM press flashes appear above the cooldown swipe and support item actions and macros when WoW exposes the resolved spell or item.
- Player buff stack overlays, including Void Volley, let mouse input pass through to the underlying icon or game world.
- Tracked Icons and Tracked Bars group six additional target debuffs: Moonfire, Sunfire, Rake, Rip, Garrote and Rupture.

### Resources, skyriding and profiles

- Affliction and Demonology display whole Soul Shards when power values are restricted. Destruction retains partial shards.
- Disabling a resource bar or switching away from its resource detaches cast prediction. Native aura fills respect the resource border.
- Skyriding bars use the shared font rendering and pixel-scaled borders. Whirling Surge can use the native cooldown countdown when its remaining time is restricted.
- Profiles can export Resources or Cast Bar separately, including specialization overrides. Both import through the existing profile import screen.

## [0.5.9] - 2026-11-21

For WoW Retail 12.1.5 (Interface 120105).

### Resources

- Cast prediction now shows the expected change inside the resource bar. Green marks a gain and red marks a cost. On segmented bars, the highlight follows the affected portions of each segment and preserves the gaps between them.
- Primary and secondary bars have separate prediction toggles. A secondary Mana bar also honors the primary Mana prediction setting. TenUI reads cast costs for the displayed power type across classes. It also predicts base gains for selected casts in Balance, Elemental, Demonology, Destruction, Marksmanship, Devourer, Shadow and Arcane. Destruction predictions account for partial Soul Shards.
- Fixed initialization of the native resource display after a reload outside combat when aura data is restricted. This affects Augmentation’s Ebon Might and Devourer’s Soul Fragments.

### Cooldowns and auras

- Added an optional flash on a matching cooldown icon when its action button is pressed.
- Consecutive known target debuffs can share a native tracker group. This reduces the number of groups used by Tracked Icons and Tracked Bars while preserving the configured order of buffs and debuffs.

### Cast Bar and reminders

- Added an optional spell queue window to the Cast Bar for casts and channels. Its width follows the client’s spell queue setting and the cast duration.
- Empowered casts can display a different color for each stage. Select the Empower preview to adjust the display between casts.
- During temporary aura restrictions, personal shield and Rogue poison reminders can display their last known state for up to 30 seconds, labeled `(last seen)`. Group buff reminders continue to use current data.

## [0.5.8] - 2026-11-20

For WoW Retail 12.1.5 (Interface 120105).

### Resources

- Augmentation Evoker has a separate, movable Ebon Might countdown bar alongside Mana and Essence. It follows the player’s aura duration, including extensions, and can be disabled under Resources.
- Added optional cast prediction for secondary power bars and segmented resources. Amber shows the expected spend and green shows supported gains. The primary Mana bar keeps its separate prediction toggle.
- Added Whirlwind stacks for Fury, Sweeping Strikes stacks for Arms, and six Soul Fragment segments for Vengeance. Improved Devourer Soul Fragment tracking under aura restrictions and corrected Enhancement’s Maelstrom Weapon cap for builds with and without Raging Maelstrom.
- Druids can opt to show Mana on the secondary bar while in Cat or Bear Form.

### HUD and cooldowns

- Layout includes Consumables and Dragon Riding. The resource bars and Cast Bar can match the width of Essential Cooldowns.
- Resetting an anchor restores its live opacity. In Edit Mode, scroll over overlapping anchors to select the one you want to move.
- Centralized pixel snapping and HUD border thickness and enabled SLUG font rendering where supported.
- Kept the configured CDM icon geometry when switching to a target debuff timer and reduced swipe restarts during aura refreshes.
- Fixed the Expiring Aura Glow when a tracked slot becomes active after being empty. Added optional decimal seconds for Tracked Icons and Tracked Bars.
- Reduced the number of native aura groups used to measure tracker layout. Improved Cast Bar handling of restricted spell names and interrupt events.
- Group buff reminders skip NPC followers and guard against restricted aura data.

## [0.5.7] - 2026-11-19

For WoW Retail 12.1.5 (Interface 120105).

### Fixed

- **Tracked Bars.** With `Show Inactive` enabled, Call Dreadstalkers and Summon Demonic Tyrant keep their configured rows when either or both summons are active and after their timers expire.
- **Burning Rush.** The reminder appears while the buff is active, including in combat, and disappears when the buff is cancelled.

## [0.5.6] - 2026-11-17

For WoW Retail 12.1.5 (Interface 120105).

### Cooldown Manager

- Drag the larger icons in the pinned preview to reorder Cooldowns, Tracked Icons, and Tracked Bars. Right-click an icon to open its settings.
- `Enable 2nd Row` is at the top of Cooldown Display. Move cooldowns between rows directly in the preview. The duplicate list has been removed, and entries in either row stay out of Candidates.
- `Group Layout` opens the layout settings for the current group. Tracked Icons and Tracked Bars also have a shortcut to `Display Settings`.
- A cooldown can show the selected player buff's icon and remaining duration while the buff is active, then return to its usual display.

### Tracked Bars

- Set each bar's visibility, fill color and direction, icon, name, and timer. A bar can keep its group position or use its own X and Y offsets.
- Copy another tracked bar's appearance or reset to the group's appearance.

### Cast Bar and Resources

- The Cast Bar can show tick marks for supported channels and elapsed / total cast time. Both options are reflected in the settings preview.
- The Primary Resource Bar can fill the space of an unavailable Secondary Resource Bar when the two are aligned and close together.

### Reminders

- Class Reminders and Stealth have pinned icon previews. Click an icon to jump to its setting, or use `Test on HUD` to see the display in game.
- Class Reminders shows a preview for your class and spec. Class buffs and forms, pets, and group buffs have their own sections alongside appearance, visibility, and position.
- Stealth previews Stealth, Prowl, and Burning Rush. Class Reminder labels have space to stay readable at larger font sizes.

### Tracked Auras and Cast Bar

- Tracked Icons and active-only Tracked Bars follow the same order as the preview, including when player buffs and current-target debuffs are interleaved.
- In Aura Settings, `Expiring Aura Glow` lets you choose a threshold in seconds, a glow style and a color for each aura. It has its own preview and works independently of the Pandemic warning and timer color.
- Animated aura glows use the configured icon and bar dimensions, keeping them visible when Blizzard restricts access to live frame dimensions.
- Added channel tick marks for Arcane Missiles, Rapid Fire, Disintegrate, Fel Devastation, Eye Beam, Void Ray, Mind Sear and Void Torrent. Arcane Missiles, Rapid Fire, Disintegrate and Penance account for supported tick-count modifiers.
- Aura identity, native tracker configuration and diagnostics now live in separate modules.

## [0.5.5] - 2026-11-17

For WoW Retail 12.1.5 (Interface 120105).

### Fixed

- Choosing an Active Aura glow style enables it for that aura when the setting was inherited. Explicit Off remains available.
- Restored custom Active Aura styles that older profiles left inherited, including the Power Infusion selection saved at zero opacity.
- Color pickers now use Blizzard's opacity scale directly. Cancelling restores the original color and opacity.

### Added

- Auras has a tooltip setting for Tracked Icons and Tracked Bars with Always, Out of combat and Off modes.

## [0.5.4] - 2026-11-17

For WoW Retail 12.1.5 (Interface 120105).

### Added

- Aura Settings previews the selected custom Pandemic, Active and Proc glows in the chosen color.
- Profiles can export CDM, Auras or Layout separately, or export the full profile. Importing a partial export creates a new profile with defaults for the other sections.
- Cast Bar can hold a channel, interrupted cast or cancelled cast in its settings preview. The automatic preview cycle is still available.
- Class Reminders can warn Balance Druids when Moonkin Form is inactive.
- Skyriding adds separate horizontal and vertical offsets for the Whirling Surge cooldown text.

### Fixed

- Aura Settings applies the selected custom proc, active and Pandemic effects in Tracked Icons and Tracked Bars. Pandemic follows Blizzard's refresh window, and effects render above icon swipes and bar fills. Refreshing an aura keeps its timer without replaying the proc flash.
- Auras loads the configured CDM entries at startup without requiring the Blizzard Cooldown Manager settings to be opened first.
- With `Show Inactive` enabled, a Tracked Bars entry shared by a player buff and a current-target debuff shows one timer. The player buff takes priority while active.

### Improved

- Selecting a proc style enables the effect for auras that have no explicit proc setting.
- Tracked Icons and active-only Tracked Bars keep Blizzard's order within each unit. Tracked Icons stays centered when several spell IDs refer to the same tracked entry.
- CDM row updates reuse icons for existing entries, including moves between the two rows.
- Profiles shows why the current profile is active and indicates when a change is pending.

## [0.5.3] - 2026-11-16

### Fixed

- Tracked Bars keeps summons matched to the installed rows when combat delays a layout change. Unlearned auras stay out of the HUD by default.
- Tracked Icons and Tracked Bars can prepare fresh aura containers on reload while combat is active. Changes to existing containers retry when restrictions lift.
- Aura settings migrated from older profiles keep independent glow styles.
- Maelstrom Weapon uses Blizzard's aura stack bindings for its segments and count. If the native display is unavailable, the fallback clears unreadable counts.
- CDM updates target-debuff filters when spells change and waits for valid Blizzard layout data before applying layout changes or seeding a new specialization.
- Holy Paladin reminders distinguish your Beacon effects from another Paladin's. The General page's Enable TenUI switch now controls the HUD and keeps the minimap launcher available.

## [0.5.2] - 2026-11-16

### Added

- Aura Settings offers the CDM glow styles, including animated FX, for Pandemic warnings, active auras, and the moment an aura appears.
- Each tracked aura can use its own timer color and low-time threshold. Auras also has separate stack and active-highlight controls for Tracked Icons and Tracked Bars.

### Fixed

- Tracked Bars places player buffs and current-target debuffs in one column. Native aura filters are prepared during Edit Mode so the trackers are ready when combat starts.
- Void Volley shows the stack count from its buff on the CDM icon and updates after each cast.
- CDM debuff timers match linked spell IDs. Scanner keeps an equipment entry's item type and slot when adding it to a bar.
- Cast Bar ignores late stop events for a previous cast, clears ended channels, and preserves the interrupted state.
- Layout restores Global Scale and preserves saved anchor opacity and scale. Copy Positions and profile exports handle older specialization layouts.
- Stagger updates the bar with restricted values. Devourer can use the Collapsing Star aura to identify Void Metamorphosis. Skyriding detection uses the client's gliding state for Soar and flight forms.

## [0.5.1] - 2026-11-15

### Added

- CDM Settings can show the remaining time of your debuff on your current target directly on the ability icon.
- Class Reminders can show a check mark on active buffs and present pets.

### Fixed

- CDM icons and timers follow temporary spell replacements such as Voidform into Void Volley and switch back on expiry. Void Volley shows its remaining uses and updates after each cast.
- Tracked Icons centers player buffs and your current target's debuffs as one row, including in combat. Switching targets refreshes the tracked debuffs and CDM debuff timers.
- Timers on Tracked Icons and CDM debuff overlays show seconds without the `s` suffix.
- TenUI Edit Mode previews one bar per enabled Tracked Bars entry, including entries whose auras are currently inactive.
- Specialization changes refresh the HUD even when both specializations use the same profile. Entering a dungeon rechecks specialization after the loading screen.
- Per-ability cooldown text, range and resource tint, and combat-only settings now apply to CDM icons.

### Changed

- Simplified Aura Settings and Glow Effects to show options supported by the 12.1.5 renderer. The client provides the Pandemic warning.
- Grouped the most relevant controls in Resources and Cast Bar.

## [0.5.0] - 2026-11-15

### Changed

- Targeted WoW Retail 12.1.5 (Interface 120105).
- Tracked Icons and Tracked Bars use Blizzard's aura containers for player buffs and the player's debuffs on the current target. The client drives aura icons, stack counts, timers, and the Pandemic indicator. Target auras use a separate row or column.
- Removed automatic changes to Blizzard Cooldown Manager visibility and Edit Mode layouts.
- New specializations inherit the profile layout and initialize their ability rows from compatible entries or the current CDM configuration. New characters inherit the shared profile. Existing layouts and configured rows remain available in their original specialization.

### Fixed

- Tracked Icons and Tracked Bars render at their configured size in and out of combat. Inactive bars keep their native timers when the aura becomes active.
- The hidden cooldown filter follows the active Blizzard Cooldown Manager layout and refreshes when that layout changes.
- Elements with visibility set to Never stay hidden in TenUI Edit Mode.
- Mount visibility also accounts for skyriding forms, including Druid flight form.
- Profile changes reapply the layout, aura settings, cast bar, resources, consumables, trinkets, and reminder settings. Profile imports keep the legacy v1 format and carry a layout for characters without an existing specialization override.
- Essential and Utility timers use duration objects with the configured GCD behavior. The scanner includes specialization-independent cooldowns and eligible equipment slots.
- Class Reminders recognizes active Shadowform and Voidform through the shapeshift state, including when the aura lookup has restricted visibility.
- Cast Bar uses the player's cast bar ID when available and clears short casts after the grace period. Skyriding follows the selected Whirling Surge override and refreshes charges when the HUD appears.
- Warlock Soul Shard pips render partial shards from restricted power values. Aura-based resources retain the last readable value while the client restricts aura data.

## [0.3.1] - 2026-06-28

### Fixed

- Tracked auras (both tracked icons and tracked bars) now display correctly during combat instead of staying idle.
- Resolved Lua error spam and conflicts with the Blizzard Cooldown Manager that could occur in combat.
- Essential cooldown icons no longer flash as usable for a moment right after a cast when the resource requirement is not met; they now stay correctly dimmed and colored to match the Blizzard Cooldown Manager.
- Abilities enabled in the Blizzard Cooldown Manager are no longer mislabeled as "out of combat only".
- Some abilities could show an incorrect or placeholder icon; tracked displays now only use valid ability icons.

### Changed

- Tracked-aura display now follows the Blizzard Cooldown Manager more closely for both icons and bars.

## [0.3.0] - 2026-06-27

### Added

- Per-bar Visibility: every bar can be shown or hidden by state (always, never, in combat, out of combat, in raid, in party or solo), with independent options to show only inside instances, hide while in housing, and hide while mounted or skyriding.
- Max Stacks glow in the Cooldown Manager: charge abilities can now glow when they reach maximum charges, alongside the existing Proc and Ready glows.
- Active Aura Glow and Pandemic Glow: the glow texture and style are now selectable and play on live auras for both the icon and bar displays, including the animated glow textures.
- Consumables tracker in the Cooldown Manager (Healthstone, potions and more), with an icon grid to toggle which consumables are tracked and an option to add items by item ID; tracked consumables show their count, cooldown and combat lockout.
- Profiles: assign a profile to each specialization so it switches automatically when you change spec, rename a profile, copy a whole profile, and an ordered profile list.
- New Dragon Riding (Skyriding) HUD and settings tab: a skyriding speed bar with a Thrill threshold marker, Skyward Ascent and Second Wind charge pips, and the Whirling Surge cooldown.

### Changed

- Edit mode: smooth live snapping with no jitter or jump when you release an element, Shift to lock dragging to a single axis, and an adjustable snap distance; the element you are dragging now stays visible while it moves, and the pixel-nudge arrows appear only on the currently selected element.

### Fixed

- Demonology Soul Shard pip count no longer shows one shard too few.
- Guardian summons (Summon Demonic Tyrant and Call Dreadstalkers) now show both their remaining duration and the countdown digits on Tracked Bars.
- Tracked Bars and Tracked Icons now respect the "hide when mounted" option.
- Improved cast bar empower and secret-value handling, and various combat-display robustness fixes.

## [0.2.0] - 2026-06-20

### Added

- Demonology guardian summons (Summon Demonic Tyrant and Call Dreadstalkers) now show their remaining duration in Tracked Bars, using the live guardian duration when available and a cast-driven estimate otherwise, alongside the existing Essential icons.
- Implosion now shows the active Wild Imp count as a stack number, matching Blizzard's action bar.
- New read-only diagnostic: `/tenui auras rawset`.

### Fixed

- Updated for WoW patch 12.0.7 (Interface 120007).
- Primary Resource Bar: the "disable" toggle now reliably hides the bar instead of re-showing it on every power tick; the enable and alpha settings now persist correctly.
- Secondary Resource Bar: width and height are now restored after relog, and the anchor Alpha (Layout, Anchor Positioning) now persists and restores correctly.
- Diabolist "Demonic Art" (Diabolic Ritual): the tracked icon now shows the active variant's icon (Pit Lord, Mother of Chaos or Overlord) instead of a static base icon.

### Changed

- Debug logging is now silenced by default; per-module verbose channels can be enabled on demand with `/tenui debug verbose <module>`.

## 0.1.1 - 2026-06-14

- Tracked buff/debuff icons and bars now display correctly while in combat.
- Tracked bars now stay in sync with every configured Cooldown Manager bar group.
- Rune- and resource-spender abilities (such as proc-triggered spells) are no longer shown as unavailable.
- Tracked spells you have not learned for the current spec are hidden until they become available.
- Tracked icons and bars can now be reordered by dragging.
- Added a fill-color option for tracked bars.
- Cooldown swipe on tracked auras now winds down in the correct direction.
- The cast bar and resource bars can now be pinned in place while previewing them in the options.
- Anchor positioning gained nudge controls for precise placement.
- Fixed an in-combat error (ADDON_ACTION_BLOCKED) caused by the cooldown-viewer desaturation mirror.
- The cast bar now applies the font selected in its options.
- The bundled TenUI fonts are registered with SharedMedia, and the font dropdowns now list every SharedMedia font.
- Added a minimap button (via LibDBIcon, so it is detected by minimap-button collector addons) with a show/hide toggle in the options.
- Reworked the proc and ready glows so they no longer conflict with each other or animate incorrectly. Ready glow now animates smoothly and no longer conflicts with proc glow.
- Fixed anchor dragging so elements can be placed freely without jumping when snapping is off.
- Fixed the options window so it moves smoothly and no longer snaps to the screen edges.

## 0.1.0

Initial release.

- Cooldown bars built on the built-in Cooldown Manager, with Essential, Utility, Defensive, Trinkets and Custom groups and per-ability settings.
- Buff and debuff tracking as icon rows or timer bars, with stack counts, cooldown swipes and low-time coloring.
- Player cast bar supporting casts, channels and empowered spells.
- Primary and secondary resource bars for all classes and specs, including pip displays for discrete resources.
- Animated border glow effects with ten flipbook styles and a live preview.
- Quality-of-life extras: combat alerts, stealth indicator, class buff and talent reminders, optional spell/item IDs in tooltips.
- Anchor-based layout system: unlock, drag, snap, and fine-tune position, scale and alpha for every element.
- Profile management with copy, per-spec automatic swapping, and text-based export/import.
- Unified styled options window, SharedMedia support, and bundled bar fill textures.
- Slash command surface under `/tenui` (lock/unlock, resets, diagnostics).
