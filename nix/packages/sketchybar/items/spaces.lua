local colors = require("colors")
local icons = require("icons")
local settings = require("settings")
local style = require("style")
local app_icons = require("helpers.app_icons")

local spaces = {}
local space_brackets = {}
local space_paddings = {}

local function build_icon_line(apps)
	if not apps or not next(apps) then
		return " —"
	end
	local parts = {}
	for _, app in ipairs(apps) do
		table.insert(parts, app_icons[app] or app_icons["default"])
	end
	return " " .. table.concat(parts, " ")
end

local function set_space_highlight(i, focused)
	spaces[i]:set({
		icon = {
			highlight = focused,
			padding_left = focused and style.spaces.focused.icon_padding.left or style.spaces.icon_padding.left,
			padding_right = focused and style.spaces.focused.icon_padding.right or style.spaces.icon_padding.right,
		},
		label = {
			highlight = focused,
			padding_right = focused and style.spaces.focused.label_padding_right or style.spaces.label_padding_right,
		},
		background = {
			color = focused and colors[style.color_keys.focused_bg] or colors[style.color_keys.space_bg],
			border_color = colors[style.color_keys.focused_border],
			height = focused and style.spaces.focused.bg_height or style.spaces.bg_height,
		},
	})
	space_brackets[i]:set({
		background = { border_color = colors[style.color_keys.bracket_border] },
	})
end

for i = 1, 10 do
	local space_type = is_aerospace and "item" or "space"
	local space_config = {
		space = not is_aerospace and i or nil,
		icon = {
			font = { family = settings.font.numbers },
			string = i,
			padding_left = style.spaces.icon_padding.left,
			padding_right = style.spaces.icon_padding.right,
			color = colors[style.color_keys.icon],
			highlight_color = colors[style.color_keys.icon_highlight],
		},
		label = {
			padding_right = style.spaces.label_padding_right,
			color = colors.grey,
			highlight_color = colors[style.color_keys.label_highlight],
			font = "sketchybar-app-font:Regular:16.0",
			y_offset = -1,
		},
		padding_right = 1,
		padding_left = 1,
		background = {
			color = colors[style.color_keys.space_bg],
			border_width = style.spaces.border_width,
			height = style.spaces.bg_height,
			border_color = colors[style.color_keys.space_border],
		},
		popup = { background = { border_width = 5, border_color = colors.black } },
	}

	local space = sbar.add(space_type, "space." .. i, space_config)
	spaces[i] = space

	space_brackets[i] = sbar.add("bracket", { space.name }, {
		background = {
			color = colors.transparent,
			border_color = colors[style.color_keys.bracket_border],
			height = style.background.height,
			border_width = style.spaces.bracket_border_width,
		},
	})

	local padding_config = { script = "", width = settings.group_paddings }
	if not is_aerospace then
		padding_config.space = i
	end
	space_paddings[i] = sbar.add(space_type, "space.padding." .. i, padding_config)

	local space_popup = sbar.add("item", {
		position = "popup." .. space.name,
		padding_left = 5,
		padding_right = 0,
		background = {
			drawing = true,
			image = {
				corner_radius = style.background.corner_radius,
				scale = 0.2,
			},
		},
	})

	if is_aerospace then
		space:subscribe("mouse.clicked", function(_)
			sbar.exec("aerospace workspace " .. i)
		end)
	else
		space:subscribe("space_change", function(env)
			set_space_highlight(i, env.SELECTED == "true")
		end)

		space:subscribe("mouse.clicked", function(env)
			if env.BUTTON == "other" then
				space_popup:set({ background = { image = "space." .. env.SID } })
				space:set({ popup = { drawing = "toggle" } })
			else
				local op = (env.BUTTON == "right") and "--destroy" or "--focus"
				sbar.exec("yabai -m space " .. op .. " " .. env.SID)
			end
		end)
	end

	space:subscribe("mouse.exited", function(_)
		space:set({ popup = { drawing = false } })
	end)
end

if is_aerospace then
	local focused_ws = nil
	local update_gen = 0

	local function update_aerospace(env)
		if env and env.FOCUSED_WORKSPACE then
			focused_ws = tonumber(env.FOCUSED_WORKSPACE)
		end
		local focused = focused_ws
		update_gen = update_gen + 1
		local gen = update_gen

		sbar.exec("aerospace list-apps --format '%{app-name}'", function(apps_result)
			if gen ~= update_gen then
				return
			end
			local running = {}
			for app in apps_result:gmatch("[^\r\n]+") do
				running[app] = true
			end

			sbar.exec(
				"aerospace list-windows --all --format '%{app-name}|%{workspace}|%{window-title}'",
				function(result)
					if gen ~= update_gen then
						return
					end
					local workspace_apps = {}
					local workspace_seen = {}
					for line in result:gmatch("[^\r\n]+") do
						local app, ws, title = line:match("([^|]+)|([^|]+)|(.*)")
						if app and ws and running[app] and title ~= "" then
							local ws_num = tonumber(ws)
							if ws_num then
								if not workspace_apps[ws_num] then
									workspace_apps[ws_num] = {}
									workspace_seen[ws_num] = {}
								end
								if not workspace_seen[ws_num][app] then
									workspace_seen[ws_num][app] = true
									table.insert(workspace_apps[ws_num], app)
								end
							end
						end
					end

					sbar.begin_config()
					for ws = 1, 10 do
						local has_windows = workspace_apps[ws] ~= nil
						local is_focused = ws == focused
						local visible = has_windows or is_focused

						spaces[ws]:set({ drawing = visible, label = build_icon_line(workspace_apps[ws]) })
						space_brackets[ws]:set({ drawing = visible })
						space_paddings[ws]:set({ drawing = visible })

						if focused then
							set_space_highlight(ws, is_focused)
						end
					end
					sbar.end_config()
				end
			)
		end)
	end

	local window_observer = sbar.add("item", { drawing = false, updates = true, update_freq = 5 })
	window_observer:subscribe({ "aerospace_workspace_change", "front_app_switched", "routine" }, update_aerospace)

	update_aerospace()
else
	local space_window_observer = sbar.add("item", {
		drawing = false,
		updates = true,
	})

	space_window_observer:subscribe("space_windows_change", function(env)
		local apps = {}
		for app, _ in pairs(env.INFO.apps) do
			table.insert(apps, app)
		end
		spaces[env.INFO.space]:set({ label = build_icon_line(apps) })
	end)
end

local spaces_indicator = sbar.add("item", {
	padding_left = -3,
	padding_right = 0,
	icon = {
		padding_left = 8,
		padding_right = 9,
		color = colors.grey,
		string = icons.switch.on,
	},
	label = {
		width = 0,
		padding_left = 0,
		padding_right = 8,
		string = "Spaces",
		color = colors.bg1,
	},
	background = {
		color = colors.with_alpha(colors.grey, 0.0),
		border_color = colors.with_alpha(colors.bg1, 0.0),
	},
})

spaces_indicator:subscribe("swap_menus_and_spaces", function(_)
	local currently_on = spaces_indicator:query().icon.value == icons.switch.on
	spaces_indicator:set({
		icon = currently_on and icons.switch.off or icons.switch.on,
	})
end)

spaces_indicator:subscribe("mouse.entered", function(_)
	sbar.animate("tanh", 30, function()
		spaces_indicator:set({
			background = {
				color = { alpha = 1.0 },
				border_color = { alpha = 1.0 },
			},
			icon = { color = colors.bg1 },
			label = { width = "dynamic" },
		})
	end)
end)

spaces_indicator:subscribe("mouse.exited", function(_)
	sbar.animate("tanh", 30, function()
		spaces_indicator:set({
			background = {
				color = { alpha = 0.0 },
				border_color = { alpha = 0.0 },
			},
			icon = { color = colors.grey },
			label = { width = 0 },
		})
	end)
end)

spaces_indicator:subscribe("mouse.clicked", function(_)
	sbar.trigger("swap_menus_and_spaces")
end)
