# Omarchy Overriders

A standalone Omarchy shell plugin with a floating panel based on QNote's card
layout. It has no note list, note editing, or note storage. It controls OSD and
notification card background opacity through local clones of those Omarchy
plugins. Each opacity card has its own ON/OFF control: ON activates the clone;
OFF restores Omarchy's built-in OSD or notification plugin. The gap card also
has an independent switch; turning it OFF removes the generated gap override so
Hyprland returns to the configured base gaps.

## Install

Copy the main plugin and both Omarchy plugin overrides into their plugin
directories, then ask the shell to discover them:

```sh
mkdir -p ~/.config/omarchy/plugins/omarchy-overriders
cp BarWidget.qml OmarchyOverriders.qml Service.qml ShellButton.qml ShellToolTip.qml manifest.json qmldir ~/.config/omarchy/plugins/omarchy-overriders/
mkdir -p ~/.config/omarchy/plugins/zm.osd ~/.config/omarchy/plugins/zm.notifications
cp -r osd-override/. ~/.config/omarchy/plugins/zm.osd/
cp -r notification-override/. ~/.config/omarchy/plugins/zm.notifications/
omarchy-shell shell rescanPlugins
omarchy plugin enable omarchy-overriders
omarchy bar put omarchy-overriders --section right
```

The panel's per-card switches activate the clones and restore Omarchy's built-in
OSD or notifications plugin when turned off. Open it from the command line with:

```sh
omarchy-shell omarchy-overriders toggle
```

## Suggested Hyprland keybindings

Add these to `~/.config/hypr/bindings.lua` to open the panel with **Super+M**
and switch its side with **Super+Alt+M**:

```lua
o.rebind("SUPER + M", "Omarchy Overriders", "omarchy-shell omarchy-overriders toggle")
o.bind("SUPER + ALT + M", "Toggle Omarchy Overriders side", "omarchy-shell omarchy-overriders toggleSide")
```

Press **Escape** or use the × button to close the panel. Use ↹ to move it
between the left and right side of the screen. The **OSD background opacity** slider controls the on-screen display background, defaulting to **69%**. The **Notifications background opacity** slider controls notification cards, defaulting to **100%**. The **Hyprland window gaps** slider sets both inner and outer gaps, defaulting to **5 px** (range 0–30 px).
