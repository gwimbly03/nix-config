local terminal    = "alacritty"
local fileManager = "nautilus"
-- local menu        = "dms ipc call spotlight toggle"
local home = os.getenv("HOME")

-- Autostart applications
hl.on("hyprland.start", function()
  hl.exec_cmd("serpantinumd start")
  hl.exec_cmd("discord-phoenix")
  hl.exec_cmd("steam")
  hl.exec_cmd("feishin")
  hl.exec_cmd("wpctl set-volume 65 15.0")
  hl.exec_cmd("wl-paste --type text --watch cliphist store")
  hl.exec_cmd("wl-paste --type image --watch cliphist store")
  hl.exec_cmd("systemctl --user enable --now easyeffects")
end)
