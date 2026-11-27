--!strict
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local LogService = game:GetService("LogService")
local CollectionService = game:GetService("CollectionService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local GUI_ROOT_NAME = "NotepadExecutor"
local ICON_URL = "https://www.iconshock.com/image/Vista/General/notepad"
local ICON_CACHE = "vista_notepad_icon.png"
local CONSOLAS_TTF_URLS = {
	"https://raw.githubusercontent.com/tsenart/sight/master/fonts/Consolas.ttf",
	"https://github.com/tsenart/sight/raw/refs/heads/master/fonts/Consolas.ttf",
}
local CONSOLAS_TTF_CACHE = "Consolas_v2.ttf"
local CONSOLAS_FONT_JSON = "consolas_family_v2.json"

type DynamicCallable = (...any) -> ...any

type FontRenderable = {
	FontFace: Font,
	Parent: Instance?,
}

type WindowMetrics = {
	TitleHeight: number,
	MenuHeight: number,
	StatusHeight: number,
	ScrollbarSize: number,
	DefaultWidth: number,
	DefaultHeight: number,
	MinWidth: number,
	MinHeight: number,
}

type RuntimeFeatureFlags = {
	WordWrap: boolean,
	ShowStatusBar: boolean,
	ShowConsolePanel: boolean,
	SilentMode: boolean,
	ClearConsoleOnExec: boolean,
	CaptureOutputLogs: boolean,
	AutoInspectEnv: boolean,
	AutoFormatOnPaste: boolean,
	AlwaysOnTop: boolean,
	QueueTeleportEnabled: boolean,
}

type ConsoleSeverity = "info" | "warn" | "error" | "success"

type ModalFieldDescriptor = {
	label: string,
	default: string,
	placeholder: string,
}

type ModalActionDescriptor = {
	text: string,
	primary: boolean?,
	callback: ({ string }) -> boolean?,
}

type MenuItemDescriptor = {
	label: string?,
	shortcut: string?,
	disabled: boolean?,
	checked: boolean?,
	separator: boolean?,
	action: (() -> ())?,
}

local METRICS: WindowMetrics = {
	TitleHeight = 29,
	MenuHeight = 19,
	StatusHeight = 22,
	ScrollbarSize = 17,
	DefaultWidth = 780,
	DefaultHeight = 558,
	MinWidth = 360,
	MinHeight = 240,
}

local COLORS = {
	TitleBar = Color3.fromRGB(60, 60, 60),
	TitleText = Color3.fromRGB(242, 242, 242),
	TitleBtnHover = Color3.fromRGB(78, 78, 78),
	CloseHover = Color3.fromRGB(232, 17, 35),
	WindowBorder = Color3.fromRGB(60, 60, 60),
	MenuBar = Color3.fromRGB(255, 255, 255),
	MenuLine = Color3.fromRGB(240, 240, 240),
	MenuHover = Color3.fromRGB(229, 243, 255),
	MenuBorder = Color3.fromRGB(204, 232, 255),
	DropdownBg = Color3.fromRGB(242, 242, 242),
	DropdownBorder = Color3.fromRGB(204, 204, 204),
	DropdownHover = Color3.fromRGB(144, 200, 246),
	Separator = Color3.fromRGB(215, 215, 215),
	EditorBg = Color3.fromRGB(255, 255, 255),
	ConsoleHeaderBg = Color3.fromRGB(245, 245, 245),
	Text = Color3.fromRGB(0, 0, 0),
	MutedText = Color3.fromRGB(105, 105, 105),
	DisabledText = Color3.fromRGB(130, 130, 130),
	LogWarn = Color3.fromRGB(168, 108, 0),
	LogErr = Color3.fromRGB(196, 28, 36),
	LogOk = Color3.fromRGB(18, 122, 54),
	ScrollTrack = Color3.fromRGB(240, 240, 240),
	ScrollThumb = Color3.fromRGB(205, 205, 205),
	ScrollArrow = Color3.fromRGB(145, 145, 145),
	StatusBar = Color3.fromRGB(240, 240, 240),
	StatusSep = Color3.fromRGB(215, 215, 215),
	GripDot = Color3.fromRGB(168, 168, 168),
	GripHighlight = Color3.fromRGB(255, 255, 255),
	DialogBg = Color3.fromRGB(240, 240, 240),
	InputBorder = Color3.fromRGB(173, 173, 173),
	BtnBg = Color3.fromRGB(225, 225, 225),
	AccentBorder = Color3.fromRGB(0, 120, 215),
}

local UI_FONT_FACE = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.Regular, Enum.FontStyle.Normal)
local UI_BOLD_FACE = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
local FALLBACK_MONO_FACE = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Regular, Enum.FontStyle.Normal)

local EnvironmentBridge = {}

function EnvironmentBridge.ResolveFunction(Name: string): DynamicCallable?
	local Ok, Fn = pcall(function(): any
		local Env: any = if type(getfenv) == "function" then getfenv() else nil
		if type(Env) == "table" and type(Env[Name]) == "function" then
			return Env[Name]
		end
		return nil
	end)
	return if Ok and type(Fn) == "function" then (Fn :: DynamicCallable) else nil
end

function EnvironmentBridge.ResolveTableMember(TableName: string, MemberName: string): DynamicCallable?
	local Ok, Fn = pcall(function(): any
		local Env: any = if type(getfenv) == "function" then getfenv() else nil
		local Tbl: any = if type(Env) == "table" then Env[TableName] else nil
		if type(Tbl) == "table" and type(Tbl[MemberName]) == "function" then
			return Tbl[MemberName]
		end
		return nil
	end)
	return if Ok and type(Fn) == "function" then (Fn :: DynamicCallable) else nil
end

function EnvironmentBridge.GetExecutorSignature(): string
	local IdentifyFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("identifyexecutor")
		or EnvironmentBridge.ResolveFunction("getexecutorname")
	if IdentifyFn then
		local Ok, Name, Version = pcall(function(): (any, any)
			return IdentifyFn()
		end)
		if Ok and type(Name) == "string" and Name ~= "" then
			if type(Version) == "string" and Version ~= "" then
				return `{Name} {Version}`
			end
			return Name
		end
	end
	return "executor"
end

function EnvironmentBridge.HttpGetBinary(Url: string): string?
	local RequestFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("request")
		or EnvironmentBridge.ResolveFunction("http_request")
		or EnvironmentBridge.ResolveTableMember("syn", "request")
		or EnvironmentBridge.ResolveTableMember("http", "request")

	if RequestFn then
		local Ok, Response = pcall(function(): any
			return RequestFn({
				Url = Url,
				Method = "GET",
				Headers = { ["User-Agent"] = "Mozilla/5.0" },
			})
		end)
		if Ok and type(Response) == "table" and type(Response.Body) == "string" and #Response.Body > 0 then
			return Response.Body
		end
	end

	local DirectOk, Body = pcall(function(): string
		return game:HttpGet(Url)
	end)
	return if DirectOk and type(Body) == "string" and #Body > 0 then Body else nil
end

function EnvironmentBridge.WriteClipboard(Content: string): boolean
	local ClipFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("setclipboard")
		or EnvironmentBridge.ResolveFunction("toclipboard")
	if not ClipFn then
		return false
	end
	local Ok = pcall(function()
		ClipFn(Content)
	end)
	return Ok
end

function EnvironmentBridge.ReadClipboard(): string?
	local GetClipFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("getclipboard")
	if not GetClipFn then
		return nil
	end
	local Ok, Value = pcall(function(): any
		return GetClipFn()
	end)
	return if Ok and type(Value) == "string" then Value else nil
end

function EnvironmentBridge.QueueTeleport(SourceCode: string): (boolean, string)
	local QueueFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("queue_on_teleport")
		or EnvironmentBridge.ResolveFunction("queueonteleport")
		or EnvironmentBridge.ResolveTableMember("syn", "queue_on_teleport")
	if not QueueFn then
		return false, "queue_on_teleport unavailable"
	end
	local Ok, Err = pcall(function()
		QueueFn(SourceCode)
	end)
	return Ok, if Ok then "queued" else tostring(Err)
end

local AssetFontPipeline = {
	ResolvedConsolas = nil :: Font?,
	LoadDispatched = false,
	Subscribers = {} :: { (Font) -> () },
}

function AssetFontPipeline.ValidateTrueType(Payload: string): boolean
	if #Payload < 256 then
		return false
	end
	local B1, B2, B3, B4 = string.byte(Payload, 1, 4)
	local IsTrueType = (B1 == 0 and B2 == 1 and B3 == 0 and B4 == 0)
	local Signature = string.sub(Payload, 1, 4)
	return IsTrueType or Signature == "OTTO" or Signature == "true" or Signature == "ttcf"
end

function AssetFontPipeline.ValidateImage(Payload: string): boolean
	if #Payload < 32 then
		return false
	end
	if string.sub(Payload, 1, 8) == "\137PNG\13\10\26\10" then
		return true
	end
	local B1, B2 = string.byte(Payload, 1, 2)
	if B1 == 0xFF and B2 == 0xD8 then
		return true
	end
	return string.sub(Payload, 1, 4) == "RIFF" and string.sub(Payload, 9, 12) == "WEBP"
end

function AssetFontPipeline.BindConsolas(TargetInstance: Instance, OnApplied: (() -> ())?)
	local RenderTarget: FontRenderable = TargetInstance :: any
	local ExistingFont = AssetFontPipeline.ResolvedConsolas
	if ExistingFont then
		RenderTarget.FontFace = ExistingFont
		if OnApplied then
			OnApplied()
		end
		return
	end

	table.insert(AssetFontPipeline.Subscribers, function(LoadedFace: Font)
		if RenderTarget.Parent ~= nil then
			RenderTarget.FontFace = LoadedFace
			if OnApplied then
				OnApplied()
			end
		end
	end)

	if AssetFontPipeline.LoadDispatched then
		return
	end
	AssetFontPipeline.LoadDispatched = true

	task.spawn(function()
		local GetAssetFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("getcustomasset")
			or EnvironmentBridge.ResolveFunction("getsynasset")
		local WriteFileFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("writefile")
		local ReadFileFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("readfile")
		local IsFileFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("isfile")

		if not GetAssetFn or not WriteFileFn then
			return
		end

		local Ok, FontResult = pcall(function(): Font?
			local HasValidCache = false
			if IsFileFn and IsFileFn(CONSOLAS_TTF_CACHE) then
				if ReadFileFn then
					local CachedBytes = ReadFileFn(CONSOLAS_TTF_CACHE)
					if type(CachedBytes) == "string" and AssetFontPipeline.ValidateTrueType(CachedBytes) then
						HasValidCache = true
					end
				else
					HasValidCache = true
				end
			end

			if not HasValidCache then
				for _, CandidateUrl in ipairs(CONSOLAS_TTF_URLS) do
					local Fetched = EnvironmentBridge.HttpGetBinary(CandidateUrl)
					if Fetched and AssetFontPipeline.ValidateTrueType(Fetched) then
						WriteFileFn(CONSOLAS_TTF_CACHE, Fetched)
						HasValidCache = true
						break
					end
				end
			end

			if HasValidCache then
				local TtfAssetId = tostring(GetAssetFn(CONSOLAS_TTF_CACHE))
				local ManifestJson = `\{\n\t"name": "Consolas",\n\t"faces": [\n\t\t\{\n\t\t\t"name": "Regular",\n\t\t\t"weight": 400,\n\t\t\t"style": "normal",\n\t\t\t"assetId": "{TtfAssetId}"\n\t\t\}\n\t]\n\}`
				WriteFileFn(CONSOLAS_FONT_JSON, ManifestJson)
				local ManifestAssetId = tostring(GetAssetFn(CONSOLAS_FONT_JSON))
				return Font.new(ManifestAssetId, Enum.FontWeight.Regular, Enum.FontStyle.Normal)
			end
			return nil
		end)

		if Ok and typeof(FontResult) == "Font" then
			AssetFontPipeline.ResolvedConsolas = FontResult
			for _, NotifyFn in ipairs(AssetFontPipeline.Subscribers) do
				NotifyFn(FontResult)
			end
			table.clear(AssetFontPipeline.Subscribers)
		end
	end)
end

function AssetFontPipeline.BindIcon(TargetImage: ImageLabel, FallbackContainer: Frame)
	task.spawn(function()
		local GetAssetFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("getcustomasset")
			or EnvironmentBridge.ResolveFunction("getsynasset")
		local WriteFileFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("writefile")
		local ReadFileFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("readfile")
		local IsFileFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("isfile")

		if GetAssetFn and WriteFileFn then
			local Ok, AssetId = pcall(function(): string?
				local Cached = false
				if IsFileFn and IsFileFn(ICON_CACHE) then
					if ReadFileFn then
						local Existing = ReadFileFn(ICON_CACHE)
						if type(Existing) == "string" and AssetFontPipeline.ValidateImage(Existing) then
							Cached = true
						end
					else
						Cached = true
					end
				end

				if not Cached then
					local RawBytes = EnvironmentBridge.HttpGetBinary(ICON_URL)
					if RawBytes and AssetFontPipeline.ValidateImage(RawBytes) then
						WriteFileFn(ICON_CACHE, RawBytes)
						Cached = true
					end
				end

				if Cached then
					return tostring(GetAssetFn(ICON_CACHE))
				end
				return nil
			end)

			if Ok and type(AssetId) == "string" and AssetId ~= "" then
				TargetImage.Image = AssetId
				TargetImage.Visible = true
				FallbackContainer.Visible = false
				return
			end
		end

		TargetImage.Image = ICON_URL
		task.delay(0.6, function()
			if TargetImage.Parent and TargetImage.IsLoaded then
				TargetImage.Visible = true
				FallbackContainer.Visible = false
			end
		end)
	end)
end

local LuauSourceTransformer = {}

function LuauSourceTransformer.FormatIndentation(Source: string): string
	local FormattedLines: { string } = {}
	local Depth = 0

	for RawLine in string.gmatch(Source .. "\n", "(.-)\n") do
		local Trimmed = string.match(RawLine, "^%s*(.-)%s*$") or ""
		if Trimmed == "" then
			table.insert(FormattedLines, "")
		else
			local DedentBefore = string.match(Trimmed, "^end[%s%)%];,]*$") ~= nil
				or string.match(Trimmed, "^else%f[%A]") ~= nil
				or string.match(Trimmed, "^elseif%f[%A]") ~= nil
				or string.match(Trimmed, "^until%f[%A]") ~= nil
				or string.match(Trimmed, "^[}%])]") ~= nil

			if DedentBefore then
				Depth = math.max(0, Depth - 1)
			end

			table.insert(FormattedLines, string.rep("\t", Depth) .. Trimmed)

			local OpensScope = string.match(Trimmed, "%f[%a]then$") ~= nil
				or string.match(Trimmed, "%f[%a]do$") ~= nil
				or string.match(Trimmed, "%f[%a]repeat$") ~= nil
				or string.match(Trimmed, "%f[%a]else$") ~= nil
				or string.match(Trimmed, "function%s*[%w_%.:]*%s*%b()[^=]*$") ~= nil
				or string.match(Trimmed, "[{(]%s*$") ~= nil

			local ClosesSameLine = string.match(Trimmed, "%f[%a]end[%s%)%];,]*$") ~= nil
				or string.match(Trimmed, "[}%])]%s*,?%s*$") ~= nil

			if OpensScope and not ClosesSameLine then
				Depth += 1
			end
		end
	end

	if #FormattedLines > 0 and FormattedLines[#FormattedLines] == "" then
		table.remove(FormattedLines)
	end

	return table.concat(FormattedLines, "\n")
end

function LuauSourceTransformer.StripComments(Source: string): string
	local WithoutBlockComments = string.gsub(Source, "%-%-%[(=*)%[.-%]%1%]", "")
	local ResultLines: { string } = {}

	for RawLine in string.gmatch(WithoutBlockComments .. "\n", "(.-)\n") do
		local WithoutLineComment = string.gsub(RawLine, "%-%-[^\r\n]*$", "")
		if string.match(WithoutLineComment, "%S") then
			local RightTrimmed = string.gsub(WithoutLineComment, "%s+$", "")
			table.insert(ResultLines, RightTrimmed)
		end
	end

	return table.concat(ResultLines, "\n")
end

function LuauSourceTransformer.Minify(Source: string): string
	local Stripped = LuauSourceTransformer.StripComments(Source)
	local Collapsed = string.gsub(Stripped, "%s+", " ")
	return string.match(Collapsed, "^%s*(.-)%s*$") or ""
end

local UiFactory = {}

function UiFactory.Apply(Target: any, Properties: { [string]: any }?, Parent: Instance?)
	if Properties then
		for Key, Value in pairs(Properties) do
			if Key ~= "Parent" then
				Target[Key] = Value
			end
		end
	end
	if Parent then
		Target.Parent = Parent
	end
end

function UiFactory.Frame(Properties: { [string]: any }?, Parent: Instance?): Frame
	local Inst = Instance.new("Frame")
	UiFactory.Apply(Inst, Properties, Parent)
	return Inst
end

function UiFactory.Button(Properties: { [string]: any }?, Parent: Instance?): TextButton
	local Inst = Instance.new("TextButton")
	UiFactory.Apply(Inst, Properties, Parent)
	return Inst
end

function UiFactory.Label(Properties: { [string]: any }?, Parent: Instance?): TextLabel
	local Inst = Instance.new("TextLabel")
	UiFactory.Apply(Inst, Properties, Parent)
	return Inst
end

function UiFactory.Input(Properties: { [string]: any }?, Parent: Instance?): TextBox
	local Inst = Instance.new("TextBox")
	UiFactory.Apply(Inst, Properties, Parent)
	return Inst
end

function UiFactory.Scroll(Properties: { [string]: any }?, Parent: Instance?): ScrollingFrame
	local Inst = Instance.new("ScrollingFrame")
	UiFactory.Apply(Inst, Properties, Parent)
	return Inst
end

function UiFactory.Stroke(Parent: Instance, Color: Color3, Thickness: number?): UIStroke
	local Inst = Instance.new("UIStroke")
	Inst.Color = Color
	Inst.Thickness = Thickness or 1
	Inst.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	Inst.Parent = Parent
	return Inst
end

function UiFactory.Padding(Parent: Instance, Top: number, Right: number, Bottom: number, Left: number): UIPadding
	local Inst = Instance.new("UIPadding")
	Inst.PaddingTop = UDim.new(0, Top)
	Inst.PaddingRight = UDim.new(0, Right)
	Inst.PaddingBottom = UDim.new(0, Bottom)
	Inst.PaddingLeft = UDim.new(0, Left)
	Inst.Parent = Parent
	return Inst
end

function UiFactory.ListLayout(Parent: Instance, Spacing: number): UIListLayout
	local Inst = Instance.new("UIListLayout")
	Inst.SortOrder = Enum.SortOrder.LayoutOrder
	Inst.Padding = UDim.new(0, Spacing)
	Inst.Parent = Parent
	return Inst
end

function UiFactory.DrawNotepadVectorIcon(Holder: GuiObject): Frame
	local Root = UiFactory.Frame({
		Name = "FallbackVectorIcon",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, Holder)

	UiFactory.Frame({
		Size = UDim2.fromOffset(12, 13),
		Position = UDim2.fromOffset(2, 2),
		BackgroundColor3 = Color3.fromRGB(235, 242, 248),
		BorderSizePixel = 0,
	}, Root)

	local Cover = UiFactory.Frame({
		Size = UDim2.fromOffset(12, 12),
		Position = UDim2.fromOffset(2, 2),
		BackgroundColor3 = Color3.fromRGB(72, 138, 198),
		BorderSizePixel = 0,
	}, Root)
	UiFactory.Stroke(Cover, Color3.fromRGB(43, 88, 134), 1)

	UiFactory.Frame({
		Size = UDim2.fromOffset(12, 3),
		Position = UDim2.fromOffset(2, 2),
		BackgroundColor3 = Color3.fromRGB(45, 92, 138),
		BorderSizePixel = 0,
	}, Root)

	for Index = 0, 3 do
		UiFactory.Frame({
			Size = UDim2.fromOffset(1, 2),
			Position = UDim2.fromOffset(4 + Index * 2, 1),
			BackgroundColor3 = Color3.fromRGB(210, 222, 234),
			BorderSizePixel = 0,
		}, Root)
	end

	UiFactory.Frame({
		Size = UDim2.fromOffset(8, 1),
		Position = UDim2.fromOffset(4, 7),
		BackgroundColor3 = Color3.fromRGB(214, 234, 252),
		BorderSizePixel = 0,
	}, Root)
	UiFactory.Frame({
		Size = UDim2.fromOffset(8, 1),
		Position = UDim2.fromOffset(4, 9),
		BackgroundColor3 = Color3.fromRGB(214, 234, 252),
		BorderSizePixel = 0,
	}, Root)
	UiFactory.Frame({
		Size = UDim2.fromOffset(5, 1),
		Position = UDim2.fromOffset(4, 11),
		BackgroundColor3 = Color3.fromRGB(214, 234, 252),
		BorderSizePixel = 0,
	}, Root)

	return Root
end

function UiFactory.DrawCaptionGlyph(Button: TextButton, Kind: "Minimize" | "Maximize" | "Close")
	if Kind == "Minimize" then
		UiFactory.Frame({
			Size = UDim2.fromOffset(10, 1),
			Position = UDim2.new(0.5, -5, 0.5, 0),
			BackgroundColor3 = COLORS.TitleText,
			BorderSizePixel = 0,
		}, Button)
	elseif Kind == "Maximize" then
		local Box = UiFactory.Frame({
			Size = UDim2.fromOffset(10, 10),
			Position = UDim2.new(0.5, -5, 0.5, -5),
			BackgroundTransparency = 1,
		}, Button)
		UiFactory.Stroke(Box, COLORS.TitleText, 1)
	elseif Kind == "Close" then
		UiFactory.Frame({
			Size = UDim2.fromOffset(12, 1),
			Position = UDim2.new(0.5, -6, 0.5, 0),
			Rotation = 45,
			BackgroundColor3 = COLORS.TitleText,
			BorderSizePixel = 0,
		}, Button)
		UiFactory.Frame({
			Size = UDim2.fromOffset(12, 1),
			Position = UDim2.new(0.5, -6, 0.5, 0),
			Rotation = -45,
			BackgroundColor3 = COLORS.TitleText,
			BorderSizePixel = 0,
		}, Button)
	end
end

function UiFactory.DrawChevron(Parent: GuiObject, Direction: "Up" | "Down" | "Left" | "Right", Tint: Color3)
	if Direction == "Up" then
		for Step = 0, 3 do
			UiFactory.Frame({
				Size = UDim2.fromOffset(1, 2),
				Position = UDim2.fromOffset(8 - Step, 7 + Step),
				BackgroundColor3 = Tint,
				BorderSizePixel = 0,
				ZIndex = 6,
			}, Parent)
			if Step > 0 then
				UiFactory.Frame({
					Size = UDim2.fromOffset(1, 2),
					Position = UDim2.fromOffset(8 + Step, 7 + Step),
					BackgroundColor3 = Tint,
					BorderSizePixel = 0,
					ZIndex = 6,
				}, Parent)
			end
		end
	elseif Direction == "Down" then
		for Step = 0, 3 do
			local Offset = 3 - Step
			UiFactory.Frame({
				Size = UDim2.fromOffset(1, 2),
				Position = UDim2.fromOffset(8 - Offset, 7 + Step),
				BackgroundColor3 = Tint,
				BorderSizePixel = 0,
				ZIndex = 6,
			}, Parent)
			if Offset > 0 then
				UiFactory.Frame({
					Size = UDim2.fromOffset(1, 2),
					Position = UDim2.fromOffset(8 + Offset, 7 + Step),
					BackgroundColor3 = Tint,
					BorderSizePixel = 0,
					ZIndex = 6,
				}, Parent)
			end
		end
	elseif Direction == "Left" then
		for Step = 0, 3 do
			UiFactory.Frame({
				Size = UDim2.fromOffset(2, 1),
				Position = UDim2.fromOffset(7 + Step, 8 - Step),
				BackgroundColor3 = Tint,
				BorderSizePixel = 0,
				ZIndex = 6,
			}, Parent)
			if Step > 0 then
				UiFactory.Frame({
					Size = UDim2.fromOffset(2, 1),
					Position = UDim2.fromOffset(7 + Step, 8 + Step),
					BackgroundColor3 = Tint,
					BorderSizePixel = 0,
					ZIndex = 6,
				}, Parent)
			end
		end
	elseif Direction == "Right" then
		for Step = 0, 3 do
			local Offset = 3 - Step
			UiFactory.Frame({
				Size = UDim2.fromOffset(2, 1),
				Position = UDim2.fromOffset(7 + Step, 8 - Offset),
				BackgroundColor3 = Tint,
				BorderSizePixel = 0,
				ZIndex = 6,
			}, Parent)
			if Offset > 0 then
				UiFactory.Frame({
					Size = UDim2.fromOffset(2, 1),
					Position = UDim2.fromOffset(7 + Step, 8 + Offset),
					BackgroundColor3 = Tint,
					BorderSizePixel = 0,
					ZIndex = 6,
				}, Parent)
			end
		end
	end
end

local function ResolveInstancePath(Target: Instance?): string
	if typeof(Target) ~= "Instance" then
		return "<detached>"
	end
	local Segments: { string } = {}
	local Node: Instance? = Target
	while typeof(Node) == "Instance" do
		table.insert(Segments, 1, Node.Name)
		if Node == game then
			break
		end
		Node = Node.Parent
	end
	return table.concat(Segments, ".")
end

do
	local ExistingGui = PlayerGui:FindFirstChild(GUI_ROOT_NAME)
	if ExistingGui then
		ExistingGui:Destroy()
	end
end

local ScreenGuiRoot = Instance.new("ScreenGui")
ScreenGuiRoot.Name = GUI_ROOT_NAME
ScreenGuiRoot.ResetOnSpawn = false
ScreenGuiRoot.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGuiRoot.IgnoreGuiInset = true
ScreenGuiRoot.DisplayOrder = 0
ScreenGuiRoot.Parent = PlayerGui

local WindowZCounter = 10

local function SpawnNotepadWindow(InitialPosition: UDim2?)
	WindowZCounter += 1

	local Flags: RuntimeFeatureFlags = {
		WordWrap = false,
		ShowStatusBar = true,
		ShowConsolePanel = false,
		SilentMode = false,
		ClearConsoleOnExec = false,
		CaptureOutputLogs = false,
		AutoInspectEnv = false,
		AutoFormatOnPaste = false,
		AlwaysOnTop = false,
		QueueTeleportEnabled = false,
	}

	local CurrentFileName = "Untitled"
	local CurrentFilePath: string? = nil
	local IsDirty = false
	local ConsoleHeight = 132
	local ZoomPercent = 100
	local BaseFontSize = 15
	local UndoHistory: { string } = { "" }
	local SavedSnapshot = ""
	local LastSearchQuery = ""
	local LastSearchIndex = 1
	local InternalClipboard = ""
	local ActiveMenuKey: string? = nil
	local ActiveConnections: { RBXScriptConnection } = {}
	local ExecutorSignature = EnvironmentBridge.GetExecutorSignature()

	local Window = UiFactory.Frame({
		Name = "NotepadWindow",
		Size = UDim2.fromOffset(METRICS.DefaultWidth, METRICS.DefaultHeight),
		Position = InitialPosition
			or UDim2.new(0.5, -math.floor(METRICS.DefaultWidth / 2), 0.5, -math.floor(METRICS.DefaultHeight / 2)),
		BackgroundColor3 = COLORS.EditorBg,
		BorderSizePixel = 0,
		ZIndex = WindowZCounter,
		ClipsDescendants = false,
	}, ScreenGuiRoot)
	UiFactory.Stroke(Window, COLORS.WindowBorder, 1)

	local TitleBar = UiFactory.Frame({
		Name = "TitleBar",
		Size = UDim2.new(1, 0, 0, METRICS.TitleHeight),
		Position = UDim2.fromOffset(0, 0),
		BackgroundColor3 = COLORS.TitleBar,
		BorderSizePixel = 0,
	}, Window)

	local IconHolder = UiFactory.Frame({
		Name = "IconHolder",
		Size = UDim2.fromOffset(16, 16),
		Position = UDim2.fromOffset(8, 6),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, TitleBar)

	local FallbackIcon = UiFactory.DrawNotepadVectorIcon(IconHolder)

	local IconImage = Instance.new("ImageLabel")
	IconImage.Name = "NotepadIcon"
	IconImage.Size = UDim2.fromScale(1, 1)
	IconImage.BackgroundTransparency = 1
	IconImage.ScaleType = Enum.ScaleType.Fit
	IconImage.Visible = false
	IconImage.Image = ""
	IconImage.Parent = IconHolder
	AssetFontPipeline.BindIcon(IconImage, FallbackIcon)

	local TitleLabel = UiFactory.Label({
		Name = "TitleLabel",
		Size = UDim2.new(1, -172, 1, 0),
		Position = UDim2.fromOffset(31, 0),
		BackgroundTransparency = 1,
		TextColor3 = COLORS.TitleText,
		FontFace = UI_FONT_FACE,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "Untitled - Notepad",
	}, TitleBar)

	local function RefreshWindowTitle()
		local DirtyMarker = if IsDirty then "*" else ""
		TitleLabel.Text = `{DirtyMarker}{CurrentFileName} - Notepad`
	end

	local function CreateCaptionButton(
		ButtonName: string,
		RightOffset: number,
		GlyphKind: "Minimize" | "Maximize" | "Close"
	): TextButton
		local Btn = UiFactory.Button({
			Name = ButtonName,
			Size = UDim2.fromOffset(45, METRICS.TitleHeight),
			Position = UDim2.new(1, RightOffset, 0, 0),
			BackgroundColor3 = COLORS.TitleBar,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
		}, TitleBar)

		UiFactory.DrawCaptionGlyph(Btn, GlyphKind)

		Btn.MouseEnter:Connect(function()
			Btn.BackgroundColor3 = if GlyphKind == "Close" then COLORS.CloseHover else COLORS.TitleBtnHover
		end)
		Btn.MouseLeave:Connect(function()
			Btn.BackgroundColor3 = COLORS.TitleBar
		end)
		return Btn
	end

	local MinimizeBtn = CreateCaptionButton("MinimizeBtn", -135, "Minimize")
	local MaximizeBtn = CreateCaptionButton("MaximizeBtn", -90, "Maximize")
	local CloseBtn = CreateCaptionButton("CloseBtn", -45, "Close")

	local MenuBar = UiFactory.Frame({
		Name = "MenuBar",
		Size = UDim2.new(1, 0, 0, METRICS.MenuHeight),
		Position = UDim2.fromOffset(0, METRICS.TitleHeight),
		BackgroundColor3 = COLORS.MenuBar,
		BorderSizePixel = 0,
	}, Window)

	UiFactory.Frame({
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 1, -1),
		BackgroundColor3 = COLORS.MenuLine,
		BorderSizePixel = 0,
	}, MenuBar)

	local TopChromeHeight = METRICS.TitleHeight + METRICS.MenuHeight

	local EditorHost = UiFactory.Frame({
		Name = "EditorHost",
		Size = UDim2.new(1, 0, 1, -(TopChromeHeight + METRICS.StatusHeight)),
		Position = UDim2.fromOffset(0, TopChromeHeight),
		BackgroundColor3 = COLORS.EditorBg,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, Window)

	local VScrollChrome = UiFactory.Frame({
		Name = "VScrollChrome",
		Size = UDim2.new(0, METRICS.ScrollbarSize, 1, -METRICS.ScrollbarSize),
		Position = UDim2.new(1, -METRICS.ScrollbarSize, 0, 0),
		BackgroundColor3 = COLORS.ScrollTrack,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, EditorHost)

	local VUpArrow = UiFactory.Frame({
		Size = UDim2.fromOffset(METRICS.ScrollbarSize, METRICS.ScrollbarSize),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		ZIndex = 5,
	}, VScrollChrome)
	UiFactory.DrawChevron(VUpArrow, "Up", COLORS.ScrollArrow)

	local VDownArrow = UiFactory.Frame({
		Size = UDim2.fromOffset(METRICS.ScrollbarSize, METRICS.ScrollbarSize),
		Position = UDim2.new(0, 0, 1, -METRICS.ScrollbarSize),
		BackgroundTransparency = 1,
		ZIndex = 5,
	}, VScrollChrome)
	UiFactory.DrawChevron(VDownArrow, "Down", COLORS.ScrollArrow)

	local HScrollChrome = UiFactory.Frame({
		Name = "HScrollChrome",
		Size = UDim2.new(1, -METRICS.ScrollbarSize, 0, METRICS.ScrollbarSize),
		Position = UDim2.new(0, 0, 1, -METRICS.ScrollbarSize),
		BackgroundColor3 = COLORS.ScrollTrack,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, EditorHost)

	local HLeftArrow = UiFactory.Frame({
		Size = UDim2.fromOffset(METRICS.ScrollbarSize, METRICS.ScrollbarSize),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		ZIndex = 5,
	}, HScrollChrome)
	UiFactory.DrawChevron(HLeftArrow, "Left", COLORS.ScrollArrow)

	local HRightArrow = UiFactory.Frame({
		Size = UDim2.fromOffset(METRICS.ScrollbarSize, METRICS.ScrollbarSize),
		Position = UDim2.new(1, -METRICS.ScrollbarSize, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 5,
	}, HScrollChrome)
	UiFactory.DrawChevron(HRightArrow, "Right", COLORS.ScrollArrow)

	local ScrollCornerBox = UiFactory.Frame({
		Name = "ScrollCornerBox",
		Size = UDim2.fromOffset(METRICS.ScrollbarSize, METRICS.ScrollbarSize),
		Position = UDim2.new(1, -METRICS.ScrollbarSize, 1, -METRICS.ScrollbarSize),
		BackgroundColor3 = COLORS.ScrollTrack,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, EditorHost)

	local EditorScroll = UiFactory.Scroll({
		Name = "EditorScroll",
		Size = UDim2.new(1, -METRICS.ScrollbarSize, 1, -METRICS.ScrollbarSize),
		Position = UDim2.fromOffset(0, 0),
		BackgroundColor3 = COLORS.EditorBg,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		CanvasSize = UDim2.fromOffset(0, 0),
	}, EditorHost)

	local CodeBox = UiFactory.Input({
		Name = "CodeBox",
		Size = UDim2.new(1, -8, 1, -4),
		Position = UDim2.fromOffset(4, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		MultiLine = true,
		TextWrapped = false,
		RichText = false,
		FontFace = FALLBACK_MONO_FACE,
		TextSize = BaseFontSize,
		TextColor3 = COLORS.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "",
	}, EditorScroll)

	local ConsolePanel = UiFactory.Frame({
		Name = "ConsolePanel",
		Size = UDim2.new(1, 0, 0, ConsoleHeight),
		Position = UDim2.new(0, 0, 1, -(METRICS.StatusHeight + ConsoleHeight)),
		BackgroundColor3 = COLORS.EditorBg,
		BorderSizePixel = 0,
		Visible = false,
		ClipsDescendants = true,
		ZIndex = 6,
	}, Window)

	UiFactory.Frame({
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.fromOffset(0, 0),
		BackgroundColor3 = COLORS.StatusSep,
		BorderSizePixel = 0,
		ZIndex = 7,
	}, ConsolePanel)

	local ConsoleHeader = UiFactory.Frame({
		Name = "ConsoleHeader",
		Size = UDim2.new(1, 0, 0, 21),
		Position = UDim2.fromOffset(0, 1),
		BackgroundColor3 = COLORS.ConsoleHeaderBg,
		BorderSizePixel = 0,
		ZIndex = 7,
	}, ConsolePanel)

	UiFactory.Frame({
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 1, -1),
		BackgroundColor3 = COLORS.StatusSep,
		BorderSizePixel = 0,
		ZIndex = 8,
	}, ConsoleHeader)

	UiFactory.Label({
		Name = "ConsoleTitle",
		Size = UDim2.new(1, -110, 1, 0),
		Position = UDim2.fromOffset(8, 0),
		BackgroundTransparency = 1,
		TextColor3 = COLORS.Text,
		FontFace = UI_BOLD_FACE,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Text = `Output ({ExecutorSignature})`,
		ZIndex = 8,
	}, ConsoleHeader)

	local ClearConsoleBtn = UiFactory.Button({
		Name = "ClearConsoleBtn",
		Size = UDim2.fromOffset(44, 17),
		Position = UDim2.new(1, -68, 0, 2),
		BackgroundColor3 = COLORS.BtnBg,
		BorderSizePixel = 0,
		TextColor3 = COLORS.Text,
		FontFace = UI_FONT_FACE,
		TextSize = 12,
		Text = "Clear",
		AutoButtonColor = false,
		ZIndex = 8,
	}, ConsoleHeader)
	UiFactory.Stroke(ClearConsoleBtn, COLORS.InputBorder, 1)

	local HideConsoleBtn = UiFactory.Button({
		Name = "HideConsoleBtn",
		Size = UDim2.fromOffset(18, 17),
		Position = UDim2.new(1, -21, 0, 2),
		BackgroundColor3 = COLORS.ConsoleHeaderBg,
		BorderSizePixel = 0,
		TextColor3 = COLORS.Text,
		FontFace = UI_FONT_FACE,
		TextSize = 12,
		Text = "x",
		AutoButtonColor = false,
		ZIndex = 8,
	}, ConsoleHeader)

	local ConsoleScroll = UiFactory.Scroll({
		Name = "ConsoleScroll",
		Size = UDim2.new(1, 0, 1, -22),
		Position = UDim2.fromOffset(0, 22),
		BackgroundColor3 = COLORS.EditorBg,
		BorderSizePixel = 0,
		ScrollBarThickness = 12,
		ScrollBarImageColor3 = COLORS.ScrollThumb,
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ZIndex = 7,
	}, ConsolePanel)
	UiFactory.Padding(ConsoleScroll, 3, 8, 4, 8)
	UiFactory.ListLayout(ConsoleScroll, 2)

	local ConsoleSequence = 0

	local function SeverityColor(Level: ConsoleSeverity): Color3
		if Level == "warn" then
			return COLORS.LogWarn
		elseif Level == "error" then
			return COLORS.LogErr
		elseif Level == "success" then
			return COLORS.LogOk
		end
		return COLORS.MutedText
	end

	local function WriteConsoleLine(Message: string, Level: ConsoleSeverity?)
		ConsoleSequence += 1
		local Timestamp = os.date("%H:%M:%S")
		local LineLabel = UiFactory.Label({
			Name = `ConsoleEntry_{ConsoleSequence}`,
			Size = UDim2.new(1, -14, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = ConsoleSequence,
			BackgroundTransparency = 1,
			TextColor3 = SeverityColor(Level or "info"),
			FontFace = AssetFontPipeline.ResolvedConsolas or FALLBACK_MONO_FACE,
			TextSize = 13,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = `[{Timestamp}] {Message}`,
			ZIndex = 8,
		}, ConsoleScroll)
		AssetFontPipeline.BindConsolas(LineLabel, nil)

		task.defer(function()
			if ConsoleScroll.Parent then
				ConsoleScroll.CanvasPosition = Vector2.new(0, math.max(0, ConsoleScroll.AbsoluteCanvasSize.Y))
			end
		end)
	end

	local function ResetConsoleBuffer()
		for _, Child in ipairs(ConsoleScroll:GetChildren()) do
			if Child:IsA("TextLabel") then
				Child:Destroy()
			end
		end
		ConsoleSequence = 0
		WriteConsoleLine(
			`things might not appear here if you have your console being redirected to ({ExecutorSignature})`,
			"info"
		)
	end

	ClearConsoleBtn.MouseButton1Click:Connect(ResetConsoleBuffer)

	table.insert(
		ActiveConnections,
		LogService.MessageOut:Connect(function(Message: string, MessageType: any)
			if not Flags.CaptureOutputLogs or Flags.SilentMode or not Window.Parent then
				return
			end
			if string.find(Message, GUI_ROOT_NAME, 1, true) then
				return
			end
			local TypeLabel = tostring(MessageType)
			local IsError = string.find(TypeLabel, "MessageError", 1, true) ~= nil
			local IsWarning = string.find(TypeLabel, "MessageWarning", 1, true) ~= nil
			local Level: ConsoleSeverity = if IsError then "error" elseif IsWarning then "warn" else "info"
			local Prefix = if IsError then "[ERR]" elseif IsWarning then "[WRN]" else "[OUT]"
			WriteConsoleLine(`{Prefix} {Message}`, Level)
		end)
	)

	local StatusBar = UiFactory.Frame({
		Name = "StatusBar",
		Size = UDim2.new(1, 0, 0, METRICS.StatusHeight),
		Position = UDim2.new(0, 0, 1, -METRICS.StatusHeight),
		BackgroundColor3 = COLORS.StatusBar,
		BorderSizePixel = 0,
	}, Window)

	UiFactory.Frame({
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.fromOffset(0, 0),
		BackgroundColor3 = COLORS.StatusSep,
		BorderSizePixel = 0,
	}, StatusBar)

	local function AddStatusDivider(RightOffset: number)
		UiFactory.Frame({
			Size = UDim2.new(0, 1, 1, -1),
			Position = UDim2.new(1, RightOffset, 0, 1),
			BackgroundColor3 = COLORS.StatusSep,
			BorderSizePixel = 0,
		}, StatusBar)
	end

	local function CreateStatusSegment(Width: number, RightOffset: number, InitialText: string): TextLabel
		AddStatusDivider(RightOffset)
		return UiFactory.Label({
			Size = UDim2.new(0, Width, 1, 0),
			Position = UDim2.new(1, RightOffset + 7, 0, 0),
			BackgroundTransparency = 1,
			TextColor3 = COLORS.Text,
			FontFace = UI_FONT_FACE,
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			Text = InitialText,
		}, StatusBar)
	end

	local CursorStatus = CreateStatusSegment(118, -390, "Ln 1, Col 1")
	local ZoomStatus = CreateStatusSegment(42, -264, "100%")
	CreateStatusSegment(110, -214, "Windows (CRLF)")
	CreateStatusSegment(78, -96, "UTF-8")

	local ResizeGrip = UiFactory.Button({
		Name = "ResizeGrip",
		Size = UDim2.fromOffset(11, 11),
		Position = UDim2.new(1, -11, 1, -11),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 12,
	}, StatusBar)

	do
		local GripDots = {
			{ 8, 0 },
			{ 4, 4 },
			{ 8, 4 },
			{ 0, 8 },
			{ 4, 8 },
			{ 8, 8 },
		}
		for _, Coord in ipairs(GripDots) do
			UiFactory.Frame({
				Size = UDim2.fromOffset(2, 2),
				Position = UDim2.fromOffset(Coord[1] + 1, Coord[2] + 1),
				BackgroundColor3 = COLORS.GripHighlight,
				BorderSizePixel = 0,
				ZIndex = 13,
			}, ResizeGrip)
			UiFactory.Frame({
				Size = UDim2.fromOffset(2, 2),
				Position = UDim2.fromOffset(Coord[1], Coord[2]),
				BackgroundColor3 = COLORS.GripDot,
				BorderSizePixel = 0,
				ZIndex = 14,
			}, ResizeGrip)
		end
	end

	local StatusToast = UiFactory.Label({
		Name = "StatusToast",
		Size = UDim2.new(1, -400, 1, 0),
		Position = UDim2.fromOffset(8, 0),
		BackgroundTransparency = 1,
		TextColor3 = Color3.fromRGB(70, 70, 70),
		FontFace = UI_FONT_FACE,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
	}, StatusBar)

	local ToastToken = 0
	local function PushStatusToast(Message: string)
		if Flags.SilentMode then
			return
		end
		ToastToken += 1
		local CurrentToken = ToastToken
		StatusToast.Text = Message
		task.delay(4, function()
			if ToastToken == CurrentToken and StatusToast.Parent then
				StatusToast.Text = ""
			end
		end)
	end

	local function RecalculateLayout()
		local StatusReserve = if Flags.ShowStatusBar then METRICS.StatusHeight else 0
		local ConsoleReserve = if Flags.ShowConsolePanel then ConsoleHeight else 0
		local BottomReserve = TopChromeHeight + StatusReserve + ConsoleReserve

		EditorHost.Size = UDim2.new(1, 0, 1, -BottomReserve)
		StatusBar.Visible = Flags.ShowStatusBar
		ConsolePanel.Visible = Flags.ShowConsolePanel
		ConsolePanel.Size = UDim2.new(1, 0, 0, ConsoleHeight)
		ConsolePanel.Position = UDim2.new(0, 0, 1, -(StatusReserve + ConsoleHeight))

		HScrollChrome.Visible = not Flags.WordWrap
		ScrollCornerBox.Visible = not Flags.WordWrap
		if Flags.WordWrap then
			VScrollChrome.Size = UDim2.new(0, METRICS.ScrollbarSize, 1, 0)
			EditorScroll.Size = UDim2.new(1, -METRICS.ScrollbarSize, 1, 0)
		else
			VScrollChrome.Size = UDim2.new(0, METRICS.ScrollbarSize, 1, -METRICS.ScrollbarSize)
			EditorScroll.Size = UDim2.new(1, -METRICS.ScrollbarSize, 1, -METRICS.ScrollbarSize)
		end

		local Buffer = CodeBox.Text
		local LineTotal = 1
		for _ in string.gmatch(Buffer, "\n") do
			LineTotal += 1
		end

		local ScaledFontPx = math.max(8, math.floor(BaseFontSize * (ZoomPercent / 100) + 0.5))
		CodeBox.TextSize = ScaledFontPx
		CodeBox.TextWrapped = Flags.WordWrap

		local CanvasHeight = math.max(EditorScroll.AbsoluteSize.Y - 4, LineTotal * (ScaledFontPx + 4) + 24)
		if Flags.WordWrap then
			CodeBox.Size = UDim2.new(1, -8, 0, CanvasHeight)
			EditorScroll.CanvasSize = UDim2.fromOffset(0, CanvasHeight)
		else
			local CanvasWidth = math.max(EditorScroll.AbsoluteSize.X - 8, CodeBox.TextBounds.X + 48)
			CodeBox.Size = UDim2.fromOffset(CanvasWidth, CanvasHeight)
			EditorScroll.CanvasSize = UDim2.fromOffset(CanvasWidth + 8, CanvasHeight + 8)
		end

		local CursorIdx = CodeBox.CursorPosition
		if CursorIdx < 1 then
			CursorIdx = #Buffer + 1
		end
		local BeforeCursor = string.sub(Buffer, 1, math.max(0, CursorIdx - 1))
		local LineNumber = 1
		local LastNewlinePos = 0
		for Index = 1, #BeforeCursor do
			if string.byte(BeforeCursor, Index) == 10 then
				LineNumber += 1
				LastNewlinePos = Index
			end
		end
		local ColumnNumber = (#BeforeCursor - LastNewlinePos) + 1
		CursorStatus.Text = `Ln {LineNumber}, Col {ColumnNumber}`
		ZoomStatus.Text = `{ZoomPercent}%`
	end

	HideConsoleBtn.MouseButton1Click:Connect(function()
		Flags.ShowConsolePanel = false
		RecalculateLayout()
	end)

	AssetFontPipeline.BindConsolas(CodeBox, RecalculateLayout)

	local DropdownLayer = UiFactory.Frame({
		Name = "DropdownLayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 30,
	}, Window)

	local ActiveDropdownContainer: Frame? = nil

	local function DismissDropdowns()
		ActiveMenuKey = nil
		if ActiveDropdownContainer then
			ActiveDropdownContainer:Destroy()
			ActiveDropdownContainer = nil
		end
		for _, Child in ipairs(MenuBar:GetChildren()) do
			if Child:IsA("TextButton") then
				Child.BackgroundColor3 = COLORS.MenuBar
				local Border = Child:FindFirstChildOfClass("UIStroke")
				if Border then
					Border:Destroy()
				end
			end
		end
	end

	local ModalOverlay = UiFactory.Frame({
		Name = "ModalOverlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.85,
		Visible = false,
		ZIndex = 50,
	}, Window)

	local function ShowModalDialog(
		DialogTitle: string,
		FieldSpecs: { ModalFieldDescriptor },
		ActionSpecs: { ModalActionDescriptor }
	)
		DismissDropdowns()
		for _, Child in ipairs(ModalOverlay:GetChildren()) do
			Child:Destroy()
		end
		ModalOverlay.Visible = true

		local DialogHeight = 74 + (#FieldSpecs * 36)
		local DialogBox = UiFactory.Frame({
			Name = "DialogBox",
			Size = UDim2.fromOffset(370, DialogHeight),
			Position = UDim2.new(0.5, -185, 0.5, -math.floor(DialogHeight / 2)),
			BackgroundColor3 = COLORS.DialogBg,
			BorderSizePixel = 0,
			ZIndex = 51,
		}, ModalOverlay)
		UiFactory.Stroke(DialogBox, Color3.fromRGB(112, 112, 112), 1)

		local DialogHeader = UiFactory.Frame({
			Size = UDim2.new(1, 0, 0, 28),
			BackgroundColor3 = COLORS.MenuBar,
			BorderSizePixel = 0,
			ZIndex = 52,
		}, DialogBox)

		UiFactory.Label({
			Size = UDim2.new(1, -34, 1, 0),
			Position = UDim2.fromOffset(10, 0),
			BackgroundTransparency = 1,
			TextColor3 = COLORS.Text,
			FontFace = UI_FONT_FACE,
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = DialogTitle,
			ZIndex = 53,
		}, DialogHeader)

		local DismissBtn = UiFactory.Button({
			Size = UDim2.fromOffset(28, 28),
			Position = UDim2.new(1, -28, 0, 0),
			BackgroundTransparency = 1,
			TextColor3 = COLORS.Text,
			FontFace = UI_FONT_FACE,
			TextSize = 14,
			Text = "X",
			ZIndex = 53,
		}, DialogHeader)
		DismissBtn.MouseButton1Click:Connect(function()
			ModalOverlay.Visible = false
		end)

		local FieldInputs: { TextBox } = {}
		for Index, Spec in ipairs(FieldSpecs) do
			local OffsetY = 36 + (Index - 1) * 36
			UiFactory.Label({
				Size = UDim2.fromOffset(92, 24),
				Position = UDim2.fromOffset(12, OffsetY),
				BackgroundTransparency = 1,
				TextColor3 = COLORS.Text,
				FontFace = UI_FONT_FACE,
				TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = Spec.label,
				ZIndex = 52,
			}, DialogBox)

			local InputBox = UiFactory.Input({
				Size = UDim2.new(1, -118, 0, 24),
				Position = UDim2.fromOffset(106, OffsetY),
				BackgroundColor3 = COLORS.EditorBg,
				TextColor3 = COLORS.Text,
				PlaceholderText = Spec.placeholder,
				PlaceholderColor3 = COLORS.DisabledText,
				FontFace = UI_FONT_FACE,
				TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left,
				ClearTextOnFocus = false,
				Text = Spec.default,
				ZIndex = 52,
			}, DialogBox)
			UiFactory.Stroke(InputBox, COLORS.AccentBorder, 1)
			UiFactory.Padding(InputBox, 0, 6, 0, 6)
			table.insert(FieldInputs, InputBox)
		end

		local ActionCount = #ActionSpecs
		for Index, Spec in ipairs(ActionSpecs) do
			local RightEdge = -12 - ((ActionCount - Index) * 86)
			local ActionButton = UiFactory.Button({
				Size = UDim2.fromOffset(78, 24),
				Position = UDim2.new(1, RightEdge - 78, 1, -34),
				BackgroundColor3 = COLORS.BtnBg,
				TextColor3 = COLORS.Text,
				FontFace = UI_FONT_FACE,
				TextSize = 14,
				Text = Spec.text,
				ZIndex = 52,
			}, DialogBox)
			UiFactory.Stroke(ActionButton, if Spec.primary then COLORS.AccentBorder else COLORS.InputBorder, 1)

			ActionButton.MouseEnter:Connect(function()
				ActionButton.BackgroundColor3 = COLORS.MenuHover
			end)
			ActionButton.MouseLeave:Connect(function()
				ActionButton.BackgroundColor3 = COLORS.BtnBg
			end)

			ActionButton.MouseButton1Click:Connect(function()
				local Values: { string } = {}
				for _, InputBox in ipairs(FieldInputs) do
					table.insert(Values, InputBox.Text)
				end
				local KeepVisible = Spec.callback(Values)
				if not KeepVisible then
					ModalOverlay.Visible = false
				end
			end)
		end

		if FieldInputs[1] then
			task.defer(function()
				if FieldInputs[1].Parent then
					FieldInputs[1]:CaptureFocus()
				end
			end)
		end
	end

	local function EmitEnvironmentDiagnostic()
		local SelfScript: any = script
		local IsScriptInstance = typeof(SelfScript) == "Instance"
		local ParentInstance: any = if IsScriptInstance then SelfScript.Parent else nil
		local HasParentInstance = typeof(ParentInstance) == "Instance"
		local TagCount = if IsScriptInstance then #CollectionService:GetTags(SelfScript) else 0
		local HasLoadstring = EnvironmentBridge.ResolveFunction("loadstring") ~= nil
		local HasFilesystem = (EnvironmentBridge.ResolveFunction("isfile") ~= nil)
			and (EnvironmentBridge.ResolveFunction("writefile") ~= nil)
			and (EnvironmentBridge.ResolveFunction("readfile") ~= nil)

		WriteConsoleLine(
			`Env: executor={ExecutorSignature} | loadstring={tostring(HasLoadstring)} | fs={tostring(HasFilesystem)}`,
			"info"
		)
		WriteConsoleLine(
			`Env: script={if IsScriptInstance then ResolveInstancePath(SelfScript) else tostring(type(SelfScript))} | parent={if HasParentInstance then ResolveInstancePath(ParentInstance) else "Detached"} | tags={TagCount}`,
			"info"
		)
	end

	local function ExecuteBuffer(ForceQuiet: boolean?)
		local SourceCode = CodeBox.Text
		local Quiet = (ForceQuiet == true) or Flags.SilentMode

		if string.match(SourceCode, "^%s*$") then
			if not Quiet then
				PushStatusToast("Nothing to execute.")
				WriteConsoleLine("Nothing in editor to execute.", "warn")
			end
			return
		end

		if Flags.ClearConsoleOnExec and not Quiet then
			ResetConsoleBuffer()
		end

		if Flags.QueueTeleportEnabled then
			EnvironmentBridge.QueueTeleport(SourceCode)
		end

		local CompilerFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("loadstring")
		if not CompilerFn then
			if not Quiet then
				PushStatusToast("loadstring() unavailable in this environment.")
				WriteConsoleLine("loadstring() unavailable in this environment.", "error")
			end
			return
		end

		local CompileResults: { any } = table.pack(pcall(function(): any
			return CompilerFn(SourceCode, `@{CurrentFileName}`)
		end))
		if CompileResults[1] ~= true or type(CompileResults[2]) ~= "function" then
			local CompileError = tostring(CompileResults[2])
			if not Quiet then
				PushStatusToast(`Compile error: {CompileError}`)
				WriteConsoleLine(`Compile error: {CompileError}`, "error")
			end
			return
		end

		local CompiledChunk: () -> ...any = CompileResults[2]
		local StartClock = os.clock()
		local RunResults: { any } = table.pack(pcall(function(): ...any
			return CompiledChunk()
		end))
		local DurationMs = string.format("%.2f", (os.clock() - StartClock) * 1000)

		if RunResults[1] == true then
			local ReturnSuffix = if RunResults[2] ~= nil then ` -> {tostring(RunResults[2])}` else ""
			if not Quiet then
				PushStatusToast(`Executed {CurrentFileName} in {DurationMs} ms{ReturnSuffix}`)
				WriteConsoleLine(`Executed {CurrentFileName} in {DurationMs} ms{ReturnSuffix}`, "success")
			end
		else
			local RuntimeError = tostring(RunResults[2])
			if not Quiet then
				PushStatusToast(`Runtime error: {RuntimeError}`)
				WriteConsoleLine(`Runtime error: {RuntimeError}`, "error")
			end
		end
	end

	local function PersistBufferToDisk(FileName: string, Content: string)
		local CleanName = string.match(FileName, "^%s*(.-)%s*$") or ""
		if CleanName == "" then
			CleanName = "script.luau"
		end
		CurrentFileName = CleanName
		CurrentFilePath = CleanName
		IsDirty = false
		SavedSnapshot = Content
		RefreshWindowTitle()

		local WriteFileFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("writefile")
		if WriteFileFn then
			local SavePack: { any } = table.pack(pcall(function()
				WriteFileFn(CleanName, Content)
			end))
			if SavePack[1] == true then
				PushStatusToast(`Saved {CleanName}`)
				WriteConsoleLine(`Saved file '{CleanName}' ({#Content} bytes).`, "success")
			else
				PushStatusToast(`Save error: {tostring(SavePack[2])}`)
				WriteConsoleLine(`Save error: {tostring(SavePack[2])}`, "error")
			end
		else
			PushStatusToast(`Saved buffer as {CleanName}`)
		end
	end

	local function PromptOpenFile()
		ShowModalDialog(
			"Open File",
			{
				{
					label = "File name:",
					default = if CurrentFilePath then CurrentFilePath else "script.luau",
					placeholder = "script.luau",
				},
			},
			{
				{
					text = "Open",
					primary = true,
					callback = function(Values)
						local TargetPath = string.match(Values[1], "^%s*(.-)%s*$") or ""
						if TargetPath == "" then
							return true
						end
						local ReadFileFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("readfile")
						local IsFileFn: DynamicCallable? = EnvironmentBridge.ResolveFunction("isfile")
						if not ReadFileFn then
							PushStatusToast("readfile() unavailable.")
							return false
						end
						if IsFileFn and not IsFileFn(TargetPath) then
							PushStatusToast(`File not found: {TargetPath}`)
							WriteConsoleLine(`File not found: {TargetPath}`, "error")
							return true
						end
						local Ok, FileContent = pcall(function(): any
							return ReadFileFn(TargetPath)
						end)
						if Ok and type(FileContent) == "string" then
							CodeBox.Text = FileContent
							CurrentFileName = TargetPath
							CurrentFilePath = TargetPath
							IsDirty = false
							SavedSnapshot = FileContent
							UndoHistory = { FileContent }
							RefreshWindowTitle()
							RecalculateLayout()
							PushStatusToast(`Loaded {TargetPath}`)
							WriteConsoleLine(`Loaded '{TargetPath}' ({#FileContent} bytes).`, "success")
						else
							PushStatusToast(`Read error: {tostring(FileContent)}`)
						end
						return false
					end,
				},
				{
					text = "Cancel",
					callback = function()
						return false
					end,
				},
			}
		)
	end

	local function PromptSaveAs()
		ShowModalDialog(
			"Save As",
			{
				{
					label = "File name:",
					default = if CurrentFilePath then CurrentFilePath else "script.luau",
					placeholder = "script.luau",
				},
			},
			{
				{
					text = "Save",
					primary = true,
					callback = function(Values)
						PersistBufferToDisk(Values[1], CodeBox.Text)
						return false
					end,
				},
				{
					text = "Cancel",
					callback = function()
						return false
					end,
				},
			}
		)
	end

	local function SaveCurrentFile()
		if CurrentFilePath and CurrentFilePath ~= "" then
			PersistBufferToDisk(CurrentFilePath, CodeBox.Text)
		else
			PromptSaveAs()
		end
	end

	local function ResetEditorBuffer()
		CodeBox.Text = ""
		CurrentFileName = "Untitled"
		CurrentFilePath = nil
		IsDirty = false
		SavedSnapshot = ""
		UndoHistory = { "" }
		RefreshWindowTitle()
		RecalculateLayout()
		PushStatusToast("Cleared editor.")
	end

	local function GetSelectionBounds(): (number, number)
		local TotalLen = #CodeBox.Text
		local CursorIdx = CodeBox.CursorPosition
		local SelectionIdx = CodeBox.SelectionStart
		if CursorIdx < 1 then
			return 1, TotalLen + 1
		end
		if SelectionIdx > 0 and SelectionIdx ~= CursorIdx then
			return math.min(SelectionIdx, CursorIdx), math.max(SelectionIdx, CursorIdx)
		end
		return 1, TotalLen + 1
	end

	local function PerformUndo()
		if #UndoHistory > 1 then
			table.remove(UndoHistory)
			local PreviousState = UndoHistory[#UndoHistory] or ""
			CodeBox.Text = PreviousState
			RecalculateLayout()
		end
	end

	local function PerformCopy()
		local StartIdx, EndIdx = GetSelectionBounds()
		InternalClipboard = string.sub(CodeBox.Text, StartIdx, EndIdx - 1)
		EnvironmentBridge.WriteClipboard(InternalClipboard)
		PushStatusToast(`Copied {#InternalClipboard} characters.`)
	end

	local function PerformCut()
		local StartIdx, EndIdx = GetSelectionBounds()
		InternalClipboard = string.sub(CodeBox.Text, StartIdx, EndIdx - 1)
		EnvironmentBridge.WriteClipboard(InternalClipboard)
		local Buffer = CodeBox.Text
		CodeBox.Text = string.sub(Buffer, 1, StartIdx - 1) .. string.sub(Buffer, EndIdx)
		CodeBox.CursorPosition = StartIdx
		RecalculateLayout()
	end

	local function PerformPaste()
		local Incoming = EnvironmentBridge.ReadClipboard() or InternalClipboard
		if Incoming == "" then
			return
		end
		if Flags.AutoFormatOnPaste then
			Incoming = LuauSourceTransformer.FormatIndentation(Incoming)
		end
		local Buffer = CodeBox.Text
		local CursorIdx = CodeBox.CursorPosition
		local SelectionIdx = CodeBox.SelectionStart
		if CursorIdx < 1 then
			CodeBox.Text = Buffer .. Incoming
			CodeBox.CursorPosition = #CodeBox.Text + 1
		elseif SelectionIdx > 0 and SelectionIdx ~= CursorIdx then
			local StartIdx = math.min(SelectionIdx, CursorIdx)
			local EndIdx = math.max(SelectionIdx, CursorIdx)
			CodeBox.Text = string.sub(Buffer, 1, StartIdx - 1) .. Incoming .. string.sub(Buffer, EndIdx)
			CodeBox.CursorPosition = StartIdx + #Incoming
		else
			CodeBox.Text = string.sub(Buffer, 1, CursorIdx - 1) .. Incoming .. string.sub(Buffer, CursorIdx)
			CodeBox.CursorPosition = CursorIdx + #Incoming
		end
		RecalculateLayout()
	end

	local function PerformDelete()
		local Buffer = CodeBox.Text
		local CursorIdx = CodeBox.CursorPosition
		local SelectionIdx = CodeBox.SelectionStart
		if SelectionIdx > 0 and SelectionIdx ~= CursorIdx and CursorIdx > 0 then
			local StartIdx = math.min(SelectionIdx, CursorIdx)
			local EndIdx = math.max(SelectionIdx, CursorIdx)
			CodeBox.Text = string.sub(Buffer, 1, StartIdx - 1) .. string.sub(Buffer, EndIdx)
			CodeBox.CursorPosition = StartIdx
		elseif CursorIdx > 0 and CursorIdx <= #Buffer then
			CodeBox.Text = string.sub(Buffer, 1, CursorIdx - 1) .. string.sub(Buffer, CursorIdx + 1)
			CodeBox.CursorPosition = CursorIdx
		end
		RecalculateLayout()
	end

	local function PerformSelectAll()
		CodeBox:CaptureFocus()
		CodeBox.SelectionStart = 1
		CodeBox.CursorPosition = #CodeBox.Text + 1
	end

	local function InsertTimestamp()
		local Timestamp = os.date("%I:%M %p %m/%d/%Y")
		local Buffer = CodeBox.Text
		local CursorIdx = CodeBox.CursorPosition
		if CursorIdx < 1 then
			CodeBox.Text = Buffer .. Timestamp
			CodeBox.CursorPosition = #CodeBox.Text + 1
		else
			CodeBox.Text = string.sub(Buffer, 1, CursorIdx - 1) .. Timestamp .. string.sub(Buffer, CursorIdx)
			CodeBox.CursorPosition = CursorIdx + #Timestamp
		end
		RecalculateLayout()
	end

	local function SearchSelectionWithBing()
		local StartIdx, EndIdx = GetSelectionBounds()
		local SelectedText = string.sub(CodeBox.Text, StartIdx, EndIdx - 1)
		if SelectedText == "" then
			PushStatusToast("Select text first to search.")
			return
		end
		local EncodedQuery = string.gsub(SelectedText, "([^%w%-_%.~])", function(Char: string): string
			return string.format("%%%02X", string.byte(Char))
		end)
		local SearchUrl = `https://www.bing.com/search?q={EncodedQuery}`
		if EnvironmentBridge.WriteClipboard(SearchUrl) then
			PushStatusToast("Copied Bing search URL to clipboard.")
		else
			PushStatusToast(SearchUrl)
		end
	end

	local function ExecuteTextSearch(Query: string, SearchBackwards: boolean)
		if Query == "" then
			return
		end
		LastSearchQuery = Query
		local LowerBuffer = string.lower(CodeBox.Text)
		local LowerNeedle = string.lower(Query)

		if SearchBackwards then
			local UpperBound = math.max(1, LastSearchIndex - 1)
			local MatchStart: number? = nil
			local MatchEnd: number? = nil
			local Cursor = 1
			while Cursor <= UpperBound do
				local FoundS, FoundE = string.find(LowerBuffer, LowerNeedle, Cursor, true)
				if FoundS and FoundS < UpperBound then
					MatchStart = FoundS
					MatchEnd = FoundE
					Cursor = FoundS + 1
				else
					break
				end
			end
			if MatchStart and MatchEnd then
				LastSearchIndex = MatchStart
				CodeBox:CaptureFocus()
				CodeBox.SelectionStart = MatchStart
				CodeBox.CursorPosition = MatchEnd + 1
				PushStatusToast(`Found "{Query}"`)
			else
				PushStatusToast(`Cannot find "{Query}"`)
			end
		else
			local FoundS, FoundE = string.find(LowerBuffer, LowerNeedle, LastSearchIndex, true)
			if not FoundS then
				FoundS, FoundE = string.find(LowerBuffer, LowerNeedle, 1, true)
			end
			if FoundS and FoundE then
				LastSearchIndex = FoundE + 1
				CodeBox:CaptureFocus()
				CodeBox.SelectionStart = FoundS
				CodeBox.CursorPosition = FoundE + 1
				PushStatusToast(`Found "{Query}"`)
			else
				PushStatusToast(`Cannot find "{Query}"`)
			end
		end
	end

	local function PromptFindDialog()
		ShowModalDialog(
			"Find",
			{
				{ label = "Find what:", default = LastSearchQuery, placeholder = "Search text..." },
			},
			{
				{
					text = "Find Next",
					primary = true,
					callback = function(Values)
						ExecuteTextSearch(Values[1], false)
						return true
					end,
				},
				{
					text = "Cancel",
					callback = function()
						return false
					end,
				},
			}
		)
	end

	local function PromptReplaceDialog()
		ShowModalDialog(
			"Replace",
			{
				{ label = "Find what:", default = LastSearchQuery, placeholder = "Search text..." },
				{ label = "Replace with:", default = "", placeholder = "Replacement..." },
			},
			{
				{
					text = "Find Next",
					callback = function(Values)
						ExecuteTextSearch(Values[1], false)
						return true
					end,
				},
				{
					text = "Replace All",
					primary = true,
					callback = function(Values)
						local Needle = Values[1]
						local Replacement = Values[2]
						if Needle == "" then
							return true
						end
						local EscapedPattern = string.gsub(Needle, "([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
						local SafeReplacement = string.gsub(Replacement, "%%", "%%%%")
						local ReplacedText, ReplacementCount = string.gsub(CodeBox.Text, EscapedPattern, SafeReplacement)
						CodeBox.Text = ReplacedText
						RecalculateLayout()
						PushStatusToast(`Replaced {ReplacementCount} occurrence(s).`)
						return false
					end,
				},
				{
					text = "Cancel",
					callback = function()
						return false
					end,
				},
			}
		)
	end

	local function PromptGoToLineDialog()
		ShowModalDialog(
			"Go To Line",
			{
				{ label = "Line number:", default = "1", placeholder = "1" },
			},
			{
				{
					text = "Go To",
					primary = true,
					callback = function(Values)
						local DesiredLine = math.max(1, math.floor(tonumber(Values[1]) or 1))
						local Buffer = CodeBox.Text
						local LineCursor = 1
						local ByteOffset = 1
						for Index = 1, #Buffer do
							if LineCursor == DesiredLine then
								ByteOffset = Index
								break
							end
							if string.byte(Buffer, Index) == 10 then
								LineCursor += 1
								ByteOffset = Index + 1
							end
						end
						CodeBox:CaptureFocus()
						CodeBox.SelectionStart = -1
						CodeBox.CursorPosition = ByteOffset
						RecalculateLayout()
						return false
					end,
				},
				{
					text = "Cancel",
					callback = function()
						return false
					end,
				},
			}
		)
	end

	local function BuildMenuSpecification(MenuKey: string): { MenuItemDescriptor }
		if MenuKey == "File" then
			return {
				{
					label = "New Window",
					shortcut = "Ctrl+Shift+N",
					action = function()
						SpawnNotepadWindow(
							UDim2.new(
								Window.Position.X.Scale,
								Window.Position.X.Offset + 26,
								Window.Position.Y.Scale,
								Window.Position.Y.Offset + 26
							)
						)
					end,
				},
				{ label = "Open...", shortcut = "Ctrl+O", action = PromptOpenFile },
				{ label = "Clear", shortcut = "Ctrl+N", action = ResetEditorBuffer },
				{ separator = true },
				{
					label = "Execute",
					shortcut = "F6",
					action = function()
						ExecuteBuffer(false)
					end,
				},
				{
					label = "Silent Execute",
					shortcut = "Ctrl+Enter",
					action = function()
						ExecuteBuffer(true)
					end,
				},
				{ separator = true },
				{ label = "Save", shortcut = "Ctrl+S", action = SaveCurrentFile },
				{ label = "Save As...", shortcut = "Ctrl+Shift+S", action = PromptSaveAs },
				{ separator = true },
				{
					label = "Queue on Teleport",
					checked = Flags.QueueTeleportEnabled,
					action = function()
						Flags.QueueTeleportEnabled = not Flags.QueueTeleportEnabled
						PushStatusToast(`Queue on Teleport: {if Flags.QueueTeleportEnabled then "ON" else "OFF"}`)
					end,
				},
				{
					label = "Silent Mode",
					checked = Flags.SilentMode,
					action = function()
						Flags.SilentMode = not Flags.SilentMode
						if not Flags.SilentMode then
							PushStatusToast("Silent Mode: OFF")
						end
					end,
				},
				{ separator = true },
				{
					label = "Exit",
					action = function()
						for _, Conn in ipairs(ActiveConnections) do
							Conn:Disconnect()
						end
						Window:Destroy()
					end,
				},
			}
		elseif MenuKey == "Edit" then
			local HasContent = #CodeBox.Text > 0
			local CanUndo = #UndoHistory > 1
			return {
				{ label = "Undo", shortcut = "Ctrl+Z", disabled = not CanUndo, action = PerformUndo },
				{ separator = true },
				{ label = "Cut", shortcut = "Ctrl+X", disabled = not HasContent, action = PerformCut },
				{ label = "Copy", shortcut = "Ctrl+C", disabled = not HasContent, action = PerformCopy },
				{ label = "Paste", shortcut = "Ctrl+V", action = PerformPaste },
				{ label = "Delete", shortcut = "Del", disabled = not HasContent, action = PerformDelete },
				{ separator = true },
				{ label = "Search with Bing...", shortcut = "Ctrl+E", disabled = not HasContent, action = SearchSelectionWithBing },
				{ label = "Find...", shortcut = "Ctrl+F", disabled = not HasContent, action = PromptFindDialog },
				{
					label = "Find Next",
					shortcut = "F3",
					disabled = LastSearchQuery == "",
					action = function()
						ExecuteTextSearch(LastSearchQuery, false)
					end,
				},
				{
					label = "Find Previous",
					shortcut = "Shift+F3",
					disabled = LastSearchQuery == "",
					action = function()
						ExecuteTextSearch(LastSearchQuery, true)
					end,
				},
				{ label = "Replace...", shortcut = "Ctrl+H", action = PromptReplaceDialog },
				{ label = "Go To...", shortcut = "Ctrl+G", action = PromptGoToLineDialog },
				{ separator = true },
				{
					label = "Format Luau",
					shortcut = "Ctrl+Shift+I",
					disabled = not HasContent,
					action = function()
						CodeBox.Text = LuauSourceTransformer.FormatIndentation(CodeBox.Text)
						RecalculateLayout()
						PushStatusToast("Formatted Luau indentation.")
					end,
				},
				{
					label = "Auto-Format on Paste",
					checked = Flags.AutoFormatOnPaste,
					action = function()
						Flags.AutoFormatOnPaste = not Flags.AutoFormatOnPaste
					end,
				},
				{
					label = "Strip Comments",
					disabled = not HasContent,
					action = function()
						CodeBox.Text = LuauSourceTransformer.StripComments(CodeBox.Text)
						RecalculateLayout()
						PushStatusToast("Stripped comments.")
					end,
				},
				{
					label = "Copy Compact",
					disabled = not HasContent,
					action = function()
						local CompactCode = LuauSourceTransformer.Minify(CodeBox.Text)
						EnvironmentBridge.WriteClipboard(CompactCode)
						PushStatusToast(`Copied compact ({#CompactCode} chars).`)
					end,
				},
				{ separator = true },
				{ label = "Select All", shortcut = "Ctrl+A", action = PerformSelectAll },
				{ label = "Time/Date", shortcut = "F5", action = InsertTimestamp },
			}
		elseif MenuKey == "Format" then
			return {
				{
					label = "Word Wrap",
					checked = Flags.WordWrap,
					action = function()
						Flags.WordWrap = not Flags.WordWrap
						RecalculateLayout()
					end,
				},
				{
					label = "Font Size +",
					action = function()
						BaseFontSize = math.min(32, BaseFontSize + 2)
						RecalculateLayout()
					end,
				},
				{
					label = "Font Size -",
					action = function()
						BaseFontSize = math.max(10, BaseFontSize - 2)
						RecalculateLayout()
					end,
				},
			}
		elseif MenuKey == "View" then
			return {
				{
					label = "Zoom In",
					shortcut = "Ctrl+Plus",
					action = function()
						ZoomPercent = math.min(500, ZoomPercent + 10)
						RecalculateLayout()
					end,
				},
				{
					label = "Zoom Out",
					shortcut = "Ctrl+Minus",
					action = function()
						ZoomPercent = math.max(10, ZoomPercent - 10)
						RecalculateLayout()
					end,
				},
				{
					label = "Restore Default Zoom",
					shortcut = "Ctrl+0",
					action = function()
						ZoomPercent = 100
						RecalculateLayout()
					end,
				},
				{ separator = true },
				{
					label = "Status Bar",
					checked = Flags.ShowStatusBar,
					action = function()
						Flags.ShowStatusBar = not Flags.ShowStatusBar
						RecalculateLayout()
					end,
				},
				{
					label = "Output Console",
					shortcut = "Ctrl+Shift+O",
					checked = Flags.ShowConsolePanel,
					action = function()
						Flags.ShowConsolePanel = not Flags.ShowConsolePanel
						if Flags.ShowConsolePanel and ConsoleSequence == 0 then
							ResetConsoleBuffer()
							if Flags.AutoInspectEnv then
								EmitEnvironmentDiagnostic()
							end
						end
						RecalculateLayout()
					end,
				},
				{
					label = "Capture Output Logs",
					checked = Flags.CaptureOutputLogs,
					action = function()
						Flags.CaptureOutputLogs = not Flags.CaptureOutputLogs
					end,
				},
				{
					label = "Clear Console on Exec",
					checked = Flags.ClearConsoleOnExec,
					action = function()
						Flags.ClearConsoleOnExec = not Flags.ClearConsoleOnExec
					end,
				},
				{
					label = "Always on Top",
					checked = Flags.AlwaysOnTop,
					action = function()
						Flags.AlwaysOnTop = not Flags.AlwaysOnTop
						ScreenGuiRoot.DisplayOrder = if Flags.AlwaysOnTop then 999999 else 0
					end,
				},
			}
		else
			return {
				{
					label = "Inspect Environment",
					action = function()
						Flags.ShowConsolePanel = true
						if ConsoleSequence == 0 then
							ResetConsoleBuffer()
						end
						RecalculateLayout()
						EmitEnvironmentDiagnostic()
					end,
				},
				{ separator = true },
				{
					label = "About Notepad",
					action = function()
						ShowModalDialog(
							"About Notepad",
							{
								{ label = "Version:", default = "Windows 10 Notepad (Luau Executor)", placeholder = "" },
							},
							{
								{
									text = "OK",
									primary = true,
									callback = function()
										return false
									end,
								},
							}
						)
					end,
				},
			}
		end
	end

	local MenuButtons: { [string]: TextButton } = {}
	local MenuDefinitions = {
		{ key = "File", width = 31 },
		{ key = "Edit", width = 32 },
		{ key = "Format", width = 49 },
		{ key = "View", width = 37 },
		{ key = "Help", width = 37 },
	}

	local function OpenDropdownMenu(MenuKey: string, AnchorButton: TextButton)
		DismissDropdowns()
		ActiveMenuKey = MenuKey
		AnchorButton.BackgroundColor3 = COLORS.MenuHover
		UiFactory.Stroke(AnchorButton, COLORS.MenuBorder, 1)

		local Entries = BuildMenuSpecification(MenuKey)
		local PanelHeight = 6
		for _, Entry in ipairs(Entries) do
			PanelHeight += if Entry.separator then 7 else 22
		end

		local DropdownFrame = UiFactory.Frame({
			Name = `Dropdown_{MenuKey}`,
			Size = UDim2.fromOffset(238, PanelHeight),
			Position = UDim2.fromOffset(AnchorButton.Position.X.Offset, TopChromeHeight),
			BackgroundColor3 = COLORS.DropdownBg,
			BorderSizePixel = 0,
			ZIndex = 35,
		}, DropdownLayer)
		UiFactory.Stroke(DropdownFrame, COLORS.DropdownBorder, 1)
		ActiveDropdownContainer = DropdownFrame

		local CursorY = 3
		for _, Entry in ipairs(Entries) do
			if Entry.separator then
				UiFactory.Frame({
					Size = UDim2.new(1, -30, 0, 1),
					Position = UDim2.fromOffset(26, CursorY + 3),
					BackgroundColor3 = COLORS.Separator,
					BorderSizePixel = 0,
					ZIndex = 36,
				}, DropdownFrame)
				CursorY += 7
			else
				local RowButton = UiFactory.Button({
					Size = UDim2.new(1, -4, 0, 22),
					Position = UDim2.fromOffset(2, CursorY),
					BackgroundColor3 = COLORS.DropdownBg,
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Text = "",
					AutoButtonColor = false,
					ZIndex = 36,
				}, DropdownFrame)

				if Entry.checked then
					UiFactory.Label({
						Size = UDim2.fromOffset(20, 22),
						Position = UDim2.fromOffset(4, 0),
						BackgroundTransparency = 1,
						TextColor3 = COLORS.Text,
						FontFace = UI_BOLD_FACE,
						TextSize = 14,
						Text = "✓",
						ZIndex = 37,
					}, RowButton)
				end

				local LabelColor = if Entry.disabled then COLORS.DisabledText else COLORS.Text

				UiFactory.Label({
					Size = UDim2.new(1, -104, 1, 0),
					Position = UDim2.fromOffset(26, 0),
					BackgroundTransparency = 1,
					TextColor3 = LabelColor,
					FontFace = UI_FONT_FACE,
					TextSize = 14,
					TextXAlignment = Enum.TextXAlignment.Left,
					Text = Entry.label or "",
					ZIndex = 37,
				}, RowButton)

				if Entry.shortcut then
					UiFactory.Label({
						Size = UDim2.fromOffset(88, 22),
						Position = UDim2.new(1, -96, 0, 0),
						BackgroundTransparency = 1,
						TextColor3 = LabelColor,
						FontFace = UI_FONT_FACE,
						TextSize = 14,
						TextXAlignment = Enum.TextXAlignment.Right,
						Text = Entry.shortcut,
						ZIndex = 37,
					}, RowButton)
				end

				if not Entry.disabled then
					RowButton.MouseEnter:Connect(function()
						RowButton.BackgroundTransparency = 0
						RowButton.BackgroundColor3 = COLORS.DropdownHover
					end)
					RowButton.MouseLeave:Connect(function()
						RowButton.BackgroundTransparency = 1
					end)
					RowButton.MouseButton1Click:Connect(function()
						DismissDropdowns()
						if Entry.action then
							Entry.action()
						end
					end)
				end

				CursorY += 22
			end
		end
	end

	local MenuCursorX = 5
	for _, Definition in ipairs(MenuDefinitions) do
		local MenuButton = UiFactory.Button({
			Name = `Menu_{Definition.key}`,
			Size = UDim2.fromOffset(Definition.width, 18),
			Position = UDim2.fromOffset(MenuCursorX, 0),
			BackgroundColor3 = COLORS.MenuBar,
			BorderSizePixel = 0,
			TextColor3 = COLORS.Text,
			FontFace = UI_FONT_FACE,
			TextSize = 14,
			Text = Definition.key,
			AutoButtonColor = false,
		}, MenuBar)
		MenuButtons[Definition.key] = MenuButton
		MenuCursorX += Definition.width

		MenuButton.MouseEnter:Connect(function()
			if ActiveMenuKey and ActiveMenuKey ~= Definition.key then
				OpenDropdownMenu(Definition.key, MenuButton)
			elseif not ActiveMenuKey then
				MenuButton.BackgroundColor3 = COLORS.MenuHover
			end
		end)

		MenuButton.MouseLeave:Connect(function()
			if ActiveMenuKey ~= Definition.key then
				MenuButton.BackgroundColor3 = COLORS.MenuBar
			end
		end)

		MenuButton.MouseButton1Click:Connect(function()
			if ActiveMenuKey == Definition.key then
				DismissDropdowns()
			else
				OpenDropdownMenu(Definition.key, MenuButton)
			end
		end)
	end

	CodeBox.Focused:Connect(DismissDropdowns)

	local IsDraggingWindow = false
	local DragStartCursor = Vector2.zero
	local DragStartPosition = UDim2.new()

	local IsResizingWindow = false
	local ResizeStartCursor = Vector2.zero
	local ResizeStartDimensions = Vector2.zero

	TitleBar.InputBegan:Connect(function(Input: InputObject)
		if
			Input.UserInputType == Enum.UserInputType.MouseButton1
			or Input.UserInputType == Enum.UserInputType.Touch
		then
			WindowZCounter += 1
			Window.ZIndex = WindowZCounter
			DismissDropdowns()
			IsDraggingWindow = true
			DragStartCursor = Vector2.new(Input.Position.X, Input.Position.Y)
			DragStartPosition = Window.Position
		end
	end)

	ResizeGrip.InputBegan:Connect(function(Input: InputObject)
		if
			Input.UserInputType == Enum.UserInputType.MouseButton1
			or Input.UserInputType == Enum.UserInputType.Touch
		then
			WindowZCounter += 1
			Window.ZIndex = WindowZCounter
			DismissDropdowns()
			IsResizingWindow = true
			ResizeStartCursor = Vector2.new(Input.Position.X, Input.Position.Y)
			ResizeStartDimensions = Window.AbsoluteSize
		end
	end)

	table.insert(
		ActiveConnections,
		UserInputService.InputChanged:Connect(function(Input: InputObject)
			if
				Input.UserInputType == Enum.UserInputType.MouseMovement
				or Input.UserInputType == Enum.UserInputType.Touch
			then
				local Pointer = Vector2.new(Input.Position.X, Input.Position.Y)
				if IsDraggingWindow then
					local Delta = Pointer - DragStartCursor
					Window.Position = UDim2.new(
						DragStartPosition.X.Scale,
						DragStartPosition.X.Offset + Delta.X,
						DragStartPosition.Y.Scale,
						DragStartPosition.Y.Offset + Delta.Y
					)
				elseif IsResizingWindow then
					local Delta = Pointer - ResizeStartCursor
					local TargetWidth = math.max(METRICS.MinWidth, math.floor(ResizeStartDimensions.X + Delta.X))
					local TargetHeight = math.max(METRICS.MinHeight, math.floor(ResizeStartDimensions.Y + Delta.Y))
					Window.Size = UDim2.fromOffset(TargetWidth, TargetHeight)
					RecalculateLayout()
				end
			end
		end)
	)

	table.insert(
		ActiveConnections,
		UserInputService.InputEnded:Connect(function(Input: InputObject)
			if
				Input.UserInputType == Enum.UserInputType.MouseButton1
				or Input.UserInputType == Enum.UserInputType.Touch
			then
				IsDraggingWindow = false
				IsResizingWindow = false
			end
		end)
	)

	table.insert(
		ActiveConnections,
		UserInputService.InputBegan:Connect(function(Input: InputObject, GameProcessed: boolean)
			if not Window.Parent or not Window.Visible then
				return
			end
			if Input.KeyCode == Enum.KeyCode.F6 then
				ExecuteBuffer(false)
			elseif Input.KeyCode == Enum.KeyCode.F5 and not GameProcessed then
				InsertTimestamp()
			elseif Input.KeyCode == Enum.KeyCode.F3 then
				local ShiftHeld = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
					or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
				ExecuteTextSearch(LastSearchQuery, ShiftHeld)
			elseif
				UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
				or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
			then
				local ShiftHeld = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
					or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
				if Input.KeyCode == Enum.KeyCode.Return then
					ExecuteBuffer(true)
				elseif Input.KeyCode == Enum.KeyCode.S then
					if ShiftHeld then
						PromptSaveAs()
					else
						SaveCurrentFile()
					end
				elseif Input.KeyCode == Enum.KeyCode.O then
					if ShiftHeld then
						Flags.ShowConsolePanel = not Flags.ShowConsolePanel
						if Flags.ShowConsolePanel and ConsoleSequence == 0 then
							ResetConsoleBuffer()
						end
						RecalculateLayout()
					else
						PromptOpenFile()
					end
				elseif Input.KeyCode == Enum.KeyCode.I and ShiftHeld then
					CodeBox.Text = LuauSourceTransformer.FormatIndentation(CodeBox.Text)
					RecalculateLayout()
				elseif Input.KeyCode == Enum.KeyCode.N then
					if ShiftHeld then
						SpawnNotepadWindow(
							UDim2.new(
								Window.Position.X.Scale,
								Window.Position.X.Offset + 26,
								Window.Position.Y.Scale,
								Window.Position.Y.Offset + 26
							)
						)
					else
						ResetEditorBuffer()
					end
				elseif Input.KeyCode == Enum.KeyCode.F then
					PromptFindDialog()
				elseif Input.KeyCode == Enum.KeyCode.H then
					PromptReplaceDialog()
				elseif Input.KeyCode == Enum.KeyCode.G then
					PromptGoToLineDialog()
				elseif Input.KeyCode == Enum.KeyCode.E then
					SearchSelectionWithBing()
				elseif Input.KeyCode == Enum.KeyCode.Zero then
					ZoomPercent = 100
					RecalculateLayout()
				end
			end
		end)
	)

	local IsMaximized = false
	local IsMinimized = false
	local RestoredSize = Window.Size
	local RestoredPosition = Window.Position

	MaximizeBtn.MouseButton1Click:Connect(function()
		DismissDropdowns()
		if IsMinimized then
			IsMinimized = false
			EditorHost.Visible = true
			MenuBar.Visible = true
			ConsolePanel.Visible = Flags.ShowConsolePanel
			StatusBar.Visible = Flags.ShowStatusBar
			Window.Size = RestoredSize
			RecalculateLayout()
			return
		end
		if not IsMaximized then
			RestoredSize = Window.Size
			RestoredPosition = Window.Position
			local Inset = GuiService:GetGuiInset()
			Window.Position = UDim2.fromOffset(0, Inset.Y)
			Window.Size = UDim2.new(1, 0, 1, -Inset.Y)
			IsMaximized = true
		else
			Window.Size = RestoredSize
			Window.Position = RestoredPosition
			IsMaximized = false
		end
		task.defer(RecalculateLayout)
	end)

	MinimizeBtn.MouseButton1Click:Connect(function()
		DismissDropdowns()
		IsMinimized = not IsMinimized
		if IsMinimized then
			if not IsMaximized then
				RestoredSize = Window.Size
			end
			EditorHost.Visible = false
			MenuBar.Visible = false
			ConsolePanel.Visible = false
			StatusBar.Visible = false
			Window.Size = UDim2.fromOffset(260, METRICS.TitleHeight)
		else
			EditorHost.Visible = true
			MenuBar.Visible = true
			ConsolePanel.Visible = Flags.ShowConsolePanel
			StatusBar.Visible = Flags.ShowStatusBar
			Window.Size = RestoredSize
			RecalculateLayout()
		end
	end)

	CloseBtn.MouseButton1Click:Connect(function()
		for _, Conn in ipairs(ActiveConnections) do
			Conn:Disconnect()
		end
		Window:Destroy()
	end)

	CodeBox:GetPropertyChangedSignal("Text"):Connect(function()
		local CurrentBuffer = CodeBox.Text
		if UndoHistory[#UndoHistory] ~= CurrentBuffer then
			table.insert(UndoHistory, CurrentBuffer)
			if #UndoHistory > 60 then
				table.remove(UndoHistory, 1)
			end
		end
		IsDirty = (CurrentBuffer ~= SavedSnapshot)
		RefreshWindowTitle()
		RecalculateLayout()
	end)

	CodeBox:GetPropertyChangedSignal("CursorPosition"):Connect(RecalculateLayout)

	RecalculateLayout()
	RunService.Heartbeat:Once(RecalculateLayout)
end

SpawnNotepadWindow()
