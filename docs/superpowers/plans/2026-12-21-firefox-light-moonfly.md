# Firefox Light Moonfly Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Firefox chrome switches to a light moonfly palette when macOS is in Light mode and stays on the current dark moonfly in Dark mode.

**Architecture:** One `@media (prefers-color-scheme: light)` block in `userChrome.css` redefines the existing `--moonfly-*` variables and `color-scheme`. A second light-only block at the end of the file overrides the selected-tab background, the one place where a single dark variable cannot serve both its roles in light mode.

**Tech Stack:** Firefox `userChrome.css` (profile `~/Documents/ff-profiles/sdzt`, `chrome/` symlinked to the dotfiles), macOS appearance.

**Spec:** `docs/superpowers/specs/2026-12-21-firefox-light-moonfly-design.md`

## Global Constraints

- Only file changed: `config/firefox/chrome/userChrome.css` (751 lines at start).
- Dark mode must render exactly as before: changes are additions only, no existing line is edited.
- Variable names stay `--moonfly-*`. No renames, no role-based variables.
- Light values come from the spec table. `--moonfly-green` is missing there: use `#4f8a1f` (same hue darkened, my call).
- Firefox theme must stay `default-theme@mozilla.org`.
- `userChrome.css` loads only at Firefox startup. Quit Firefox with `osascript -e 'tell application "Firefox Developer Edition" to quit'` and relaunch with `open -a "Firefox Developer Edition"`.
- Commits: summary ≤72 chars, imperative, a body with the why, no AI attribution lines (the commit-msg hook rejects them).

## Review Focus

1. Variable left out of the light block: one element stays dark in light mode. Task 1 Step 1 check catches any palette variable not redefined.
2. Light block placed before the `color-scheme: dark` rule: the later dark rule wins and native scrollbars/menus stay dark. Task 1 places it after line 72 and Task 2 Step 4 checks scrollbars visually.
3. Selected-tab override placed before the original selected-tab rules (lines 270, 386): same specificity, earlier rule loses. Task 2 puts it at the end of the file.
4. Text on accent backgrounds (`color: var(--moonfly-black)`, line 729) becomes `#eeeeee` on a darkened accent: must stay readable. Task 2 Step 4 checks the group label pill.
5. Live switch: flipping macOS appearance while Firefox runs must switch the theme without a restart. Task 2 Step 4 checks it.

---

### Task 1: Light palette media block

**Files:**
- Modify: `config/firefox/chrome/userChrome.css` (insert after the `color-scheme: dark` rule that ends at line 72)

**Interfaces:**
- Produces: in Light mode every `--moonfly-*` colour variable has a light value, and `:root` has `color-scheme: light`.

- [ ] **Step 1: Write the completeness check and run it to see it fail**

Run from `~/.dotfiles`:

```bash
f=config/firefox/chrome/userChrome.css
dark=$(sed -n '11,64p' $f | grep -oE '^\s*--moonfly-[a-z0-9-]+:' | grep -v -e accent -e success -e warning -e error -e font | tr -d ' :' | sort)
light=$(awk '/@media \(prefers-color-scheme: light\)/{on=1} on' $f | sed '/^}/q' | grep -oE '^\s*--moonfly-[a-z0-9-]+:' | tr -d ' :' | sort)
comm -23 <(echo "$dark") <(echo "$light")
```

Expected now: all 34 colour variable names printed (no light block yet).

- [ ] **Step 2: Add the block**

After the `:root { color-scheme: dark !important; }` rule, add a comment saying the variables name roles, not colours, in light mode, then:

```css
@media (prefers-color-scheme: light) {
  :root {
    color-scheme: light !important;
    /* every colour variable from the palette, light value from the spec table */
  }
}
```

Values: the spec table, plus `--moonfly-green: #4f8a1f`, and for the unused greys `grey16 #dcdcdc`, `grey27 #bcbcbc`, `grey30 #a8a8a8`, `grey39 #9a9a9a`. Semantic and font variables are not redefined: they follow through `var()`.

- [ ] **Step 3: Run the check again**

Same command as Step 1. Expected: no output.

- [ ] **Step 4: Check the dark theme is untouched**

Run: `git diff --numstat config/firefox/chrome/userChrome.css`
Expected: `<N>	0	config/firefox/chrome/userChrome.css` (only additions).

- [ ] **Step 5: Commit**

```bash
git add config/firefox/chrome/userChrome.css
git commit -m "Add light moonfly palette for macOS Light mode" \
  -m "Firefox chrome stayed dark in Light mode. The palette variables now
take light values when the system prefers a light scheme."
```

### Task 2: Selected tab override and visual check

**Files:**
- Modify: `config/firefox/chrome/userChrome.css` (append at end of file)

**Interfaces:**
- Consumes: light `--moonfly-*` values from Task 1.

- [ ] **Step 1: Append the light-only override**

At the end of the file, inside `@media (prefers-color-scheme: light)`, set `background-color: #ffffff !important` for `.tabbrowser-tab[selected] .tab-background`, `.vertical-tab[selected]` and `.vertical-tab[visuallyselected]`. Keep the blue outline/border from the original rules. Comment: grey15 is a border colour in light mode, so the selected tab needs its own background.

- [ ] **Step 2: Re-run the Task 1 checks**

Expected: completeness check prints nothing, `git diff --numstat` deletions column is still 0.

- [ ] **Step 3: Restart Firefox in Light mode**

Make sure macOS is in Light mode (`defaults read -g AppleInterfaceStyle` errors with "does not exist"). Quit and relaunch Firefox as in Global Constraints.

- [ ] **Step 4: Visual check in both modes**

Take `screencapture -x <scratchpad>/light.png`. Expected: light window matching the O1 mockup: `#eeeeee` sidebar, white selected tab with blue outline, dark text, light scrollbars, readable group label pill.

Switch to Dark mode live: `osascript -e 'tell application "System Events" to tell appearance preferences to set dark mode to true'`, wait 2 s, `screencapture -x <scratchpad>/dark.png`. Expected: the theme switches without a restart and looks as before this change.

Switch back: same command with `false`. Show both screenshots to the user.

- [ ] **Step 5: Commit**

```bash
git add config/firefox/chrome/userChrome.css
git commit -m "Give the selected tab a white background in Light mode" \
  -m "grey15 doubles as a border colour, which made the selected tab grey
in the light palette. Pin it to white, as in the approved mockup."
```
