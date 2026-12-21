# Firefox light moonfly theme

## Intent

Firefox UI is always dark moonfly today. When macOS is in Light mode the
browser chrome should switch to a light theme in the same moonfly style,
and switch back to the current dark theme in Dark mode. No manual toggle.

## Goals

- Light palette applies automatically when macOS is in Light mode.
- Dark mode looks exactly as it does now.
- Light look matches option O1 from the mockups: neutral greys, moonfly
  accent hues darkened about a third so they read on white.

## Non-goals

- Web page content. Sites already follow the system scheme on their own.
- A manual switch or more than two themes.
- Renaming the `--moonfly-*` variables or restructuring the rules.

## Approaches

1. **Media block in `userChrome.css` (chosen).** A
   `@media (prefers-color-scheme: light)` block right after the palette
   redefines the same `--moonfly-*` variables. Smallest diff, dark theme
   untouched. Variable names like `--moonfly-black` then hold light values
   in Light mode, so the block carries a comment that the variables name
   roles, not colours.
2. Role-based variables (`--ui-bg`, `--ui-fg`, ...) mapped to two
   palettes. Cleaner, but rewrites all 137 colour uses and risks
   regressions in the daily dark theme.
3. Separate `chrome/moonfly-light.css` loaded via a conditional `@import`.
   Same effect as 1, one more file.

## Design

All changes in `config/firefox/chrome/userChrome.css`.

1. `color-scheme: dark !important` becomes conditional: `dark` by
   default, `light` inside the light media block, so native widgets
   (scrollbars, menus, form controls) match.
2. Light palette (dark value → light value):

| Variable | Role in the file | Light |
|---|---|---|
| black | window, sidebar, tab strip bg; text on accent bg | `#eeeeee` |
| grey7 | nav bar, sidebar header | `#f6f6f6` |
| grey11 | URL bar bg, tab hover | `#fafafa` |
| grey13 | panels, URL dropdown, focused URL bar | `#ffffff` |
| grey15 | borders, selected tab bg | `#d0d0d0` |
| grey18 | button hover | `#e4e4e4` |
| grey23 | borders, open button bg | `#c8c8c8` |
| grey0 | selected/hovered dropdown row | `#e6eaf7` |
| grey35 | scrollbar thumb | `#b2b2b2` |
| grey50 | placeholder, dim text | `#8a8a8a` |
| grey58 | secondary text | `#6c6c6c` |
| grey62 | muted text, idle tab labels | `#585858` |
| grey70 | toolbar icons | `#4e4e4e` |
| white | main text | `#262626` |
| white-bright | strong text | `#121212` |
| selection / selection-text | text selection | `#c9d5f7` / `#1c2f66` |
| blue / sky | accent, focus ring / search rows | `#3d63d6` / `#2a72c9` |
| turquoise / emerald | URLs / secure lock | `#1d8574` / `#138a60` |
| yellow / khaki / orange | star, warnings | `#9c7a22` / `#7d7d2e` / `#b0602a` |
| red / crimson | errors / close hover | `#cc3b3b` / `#d1356e` |
| violet / purple / lavender | groups, misc | `#9a4fbb` / `#7448d6` / `#5f5fc4` |

Unused greys (grey16, 27, 30, 39) get the nearest light value for
completeness.

3. `grey15` and `grey23` serve both as borders and as backgrounds. In
   light mode one value cannot do both, so the block adds a few rule
   overrides: the selected tab (horizontal and vertical) gets `#ffffff`
   background with the blue outline, matching the O1 mockup. Other
   double-duty cases are left on the border value unless they look wrong
   in testing. (My call.)

## Constraints

- Firefox default theme (`default-theme@mozilla.org`, "System — auto") must
  stay active, otherwise `prefers-color-scheme` in the chrome does not
  follow macOS. It is active on this machine today.
- `userChrome.css` loads only at startup: test by restarting Firefox, then
  flip macOS appearance and confirm the switch happens live.

## Left to the builder

- Exact placement of the override rules for the selected tab.
- Fine-tuning any light value that looks wrong in a real window, staying
  within the O1 look.
