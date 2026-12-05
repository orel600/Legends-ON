--!nocheck
-- UI feel pass (4.12.2026, from Kat's UI research). Phone UI audit: run in the CLIENT window
-- (execute_luau, "Client", solo Play, device emulation at a phone size such as 844x390), once per
-- screen you open (HUD, then each menu). It prints one line per problem it finds on screen now:
--   SMALL TAP  a visible button whose shorter side is under 44 px (Apple HIG / WCAG ~9 mm)
--   TINY TEXT  visible text drawn under 9 px (TextSize x every UIScale above it, or TextScaled
--              with TextBounds height under 9)
--   TOP BAR    a button inside the top 58 px left/right corners (Roblox menu / chat buttons)
--   THUMB      a button in the bottom-left thumbstick zone (x < 30 %, y > 55 % of the screen)
--   NO FEEL    a button ButtonFeel skipped (own UIScale) - check it still reacts to a tap
-- and a summary line. Nothing is changed. Paste the output into the PR.

local Players = game:GetService("Players")

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local view = workspace.CurrentCamera.ViewportSize
local MIN_TAP, MIN_TEXT, TOP_BAR, CORNER_W = 44, 9, 58, 180

local function shown(object)
	local node = object
	while node and node ~= playerGui do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		if node:IsA("ScreenGui") and not node.Enabled then
			return false
		end
		node = node.Parent
	end
	return true
end

local function scaleOf(object)
	local s = 1
	local node = object
	while node and node ~= playerGui do
		local ui = node:FindFirstChildOfClass("UIScale")
		if ui then
			s *= ui.Scale
		end
		node = node.Parent
	end
	return s
end

local function name(object)
	return object:GetFullName():gsub("^.-PlayerGui%.", "")
end

local counts = { buttons = 0, problems = 0 }
local function flag(kind, object, detail)
	counts.problems += 1
	print(string.format("%-9s %s  (%s)", kind, name(object), detail))
end

for _, object in playerGui:GetDescendants() do
	if not object:IsA("GuiObject") or not shown(object) then
		continue
	end
	local pos, size = object.AbsolutePosition, object.AbsoluteSize
	if object:IsA("GuiButton") then
		counts.buttons += 1
		local short = math.min(size.X, size.Y)
		if short > 0 and short < MIN_TAP then
			flag("SMALL TAP", object, string.format("%dx%d", size.X, size.Y))
		end
		local inset = object:FindFirstAncestorOfClass("ScreenGui")
		local topY = pos.Y + (if inset and not inset.IgnoreGuiInset then TOP_BAR else 0)
		if topY < TOP_BAR and (pos.X < CORNER_W or pos.X + size.X > view.X - CORNER_W) then
			flag("TOP BAR", object, string.format("at %d,%d", pos.X, topY))
		end
		if pos.X < view.X * 0.3 and pos.Y + size.Y > view.Y * 0.55 and not object:GetAttribute("NoFeel") then
			flag("THUMB", object, string.format("at %d,%d", pos.X, pos.Y))
		end
		if not object:GetAttribute("NoFeel") and not object:FindFirstChild("FeelScale") then
			flag("NO FEEL", object, "own UIScale")
		end
	end
	if (object:IsA("TextLabel") or object:IsA("TextButton")) and object.Text ~= "" then
		local px = if object.TextScaled then object.TextBounds.Y else object.TextSize * scaleOf(object)
		if px > 0 and px < MIN_TEXT then
			flag("TINY TEXT", object, string.format("%.1f px: %q", px, object.Text:sub(1, 24)))
		end
	end
end
print(
	string.format(
		"[ui-audit] %dx%d: %d buttons on screen, %d problems",
		view.X,
		view.Y,
		counts.buttons,
		counts.problems
	)
)
