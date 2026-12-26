-- Monster TD Hub — Universal Public Loader (PC / Delta iOS / Android / Tablet)
local BASE_URL = "https://raw.githubusercontent.com/RandomUsername161/--x7q9-zm4k-ffff--/main/"

local LOBBY_PLACE_ID = 9035888777
local GAME_PLACE_ID = 9181976110
local FACTORY_PLACE_ID = 11938115366

local genv = (typeof(getgenv) == "function" and getgenv()) or _G

-- 0. Встроенный перехватчик дисконнектов (Error 277/279 / "Lost connection" / зависание загрузки)
if not genv.__mtdAutoReconnectWatcher then
	genv.__mtdAutoReconnectWatcher = true

	local function isAfkEnabled(): boolean
		if typeof(isfile) ~= "function" or typeof(readfile) ~= "function" then
			return false
		end
		if not isfile("MonsterTD_AFK/config.json") then
			return false
		end
		local ok, raw = pcall(readfile, "MonsterTD_AFK/config.json")
		if not ok or type(raw) ~= "string" then
			return false
		end
		local okD, cfg = pcall(function()
			return game:GetService("HttpService"):JSONDecode(raw)
		end)
		return okD and type(cfg) == "table" and cfg.enabled == true
	end

	local lastDisconnectLog = 0
	local function logDisconnectEvent(reason: string)
		local now = os.clock()
		if now - lastDisconnectLog < 20 then
			return
		end
		lastDisconnectLog = now
		pcall(function()
			if typeof(isfolder) == "function" and typeof(makefolder) == "function" and not isfolder("MonsterTD_AFK") then
				makefolder("MonsterTD_AFK")
			end
			local hs = game:GetService("HttpService")
			local line = hs:JSONEncode({
				ts = os.time(),
				type = "disconnect",
				msg = tostring(reason):sub(1, 240),
			}) .. "\n"
			if typeof(appendfile) == "function" then
				appendfile("MonsterTD_AFK/events.jsonl", line)
			elseif typeof(writefile) == "function" then
				local prev = ""
				if typeof(isfile) == "function" and typeof(readfile) == "function" and isfile("MonsterTD_AFK/events.jsonl") then
					local okR, content = pcall(readfile, "MonsterTD_AFK/events.jsonl")
					if okR and type(content) == "string" then
						prev = content
					end
				end
				writefile("MonsterTD_AFK/events.jsonl", prev .. line)
			end
		end)
	end

	local reconnecting = false
	local function tryClickPromptReconnect(promptObj: Instance?)
		if not promptObj then
			return
		end
		local fs = (typeof(firesignal) == "function" and firesignal) or nil
		if not fs then
			return
		end
		pcall(function()
			for _, desc in ipairs(promptObj:GetDescendants()) do
				if desc:IsA("TextButton") or desc:IsA("ImageButton") then
					local nm = desc.Name:lower()
					local txt = ""
					pcall(function()
						if desc:IsA("TextButton") then
							txt = desc.Text:lower()
						else
							local lbl = desc:FindFirstChildWhichIsA("TextLabel", true)
							if lbl then
								txt = lbl.Text:lower()
							end
						end
					end)
					if nm:find("reconnect", 1, true)
						or txt:find("reconnect", 1, true)
						or txt:find("переподкл", 1, true)
						or nm == "confirmbutton"
					then
						pcall(fs, desc.MouseButton1Click)
						pcall(fs, desc.Activated)
					end
				end
			end
		end)
	end

	local function triggerReconnect(reason: string, promptObj: Instance?)
		local lower = tostring(reason):lower()
		if lower:find("disconnectclientinitiated", 1, true) then
			return
		end
		logDisconnectEvent(reason)
		if not isAfkEnabled() then
			return
		end
		if reconnecting then
			return
		end
		reconnecting = true
		task.spawn(function()
			local tp = game:GetService("TeleportService")
			local players = game:GetService("Players")
			for _ = 1, 6 do
				tryClickPromptReconnect(promptObj)
				local lp = players.LocalPlayer
				local okTp = pcall(function()
					if lp then
						tp:Teleport(LOBBY_PLACE_ID, lp)
					else
						tp:Teleport(LOBBY_PLACE_ID)
					end
				end)
				if not okTp then
					pcall(function()
						tp:Teleport(LOBBY_PLACE_ID)
					end)
				end
				task.wait(4.5)
			end
			reconnecting = false
		end)
	end

	task.spawn(function()
		local okCg, coreGui = pcall(function()
			return game:GetService("CoreGui")
		end)
		if not okCg or not coreGui then
			return
		end
		local promptGui = coreGui:WaitForChild("RobloxPromptGui", 20)
		if not promptGui then
			return
		end
		local overlay = promptGui:WaitForChild("promptOverlay", 20)
		if not overlay then
			return
		end
		local function inspectPrompt(child: Instance)
			if child.Name ~= "ErrorPrompt" then
				return
			end
			task.delay(0.35, function()
				local msg = "ErrorPrompt (Disconnected)"
				pcall(function()
					for _, d in ipairs(child:GetDescendants()) do
						if d:IsA("TextLabel") and (d.Name == "ErrorMessage" or #d.Text > 12) then
							if d.Text ~= "" and d.Text ~= "Disconnected" then
								msg = d.Text
								break
							end
						end
					end
				end)
				triggerReconnect(msg, child)
			end)
		end
		overlay.ChildAdded:Connect(inspectPrompt)
		for _, existing in ipairs(overlay:GetChildren()) do
			inspectPrompt(existing)
		end
		task.spawn(function()
			while true do
				task.wait(5)
				local ep = overlay:FindFirstChild("ErrorPrompt")
				if ep and (not ep:IsA("GuiObject") or ep.Visible) then
					inspectPrompt(ep)
				end
			end
		end)
	end)

	task.spawn(function()
		local okGs, guiService = pcall(function()
			return game:GetService("GuiService")
		end)
		if okGs and guiService then
			guiService.ErrorMessageChanged:Connect(function(errMsg)
				if type(errMsg) ~= "string" or errMsg == "" then
					return
				end
				local lower = errMsg:lower()
				if lower:find("disconnectclientinitiated", 1, true) or lower:find("teleport", 1, true) then
					return
				end
				triggerReconnect("GuiService: " .. errMsg, nil)
			end)
		end
	end)

	task.spawn(function()
		task.wait(45)
		if not isAfkEnabled() then
			return
		end
		local hubRunning = (genv.__mtdLobbyHubCleanup ~= nil) or (genv.__mtdMatchCleanup ~= nil) or (genv.__mtdFactoryHubCleanup ~= nil)
		if (not game:IsLoaded()) or ((game.PlaceId == LOBBY_PLACE_ID or game.PlaceId == GAME_PLACE_ID or game.PlaceId == FACTORY_PLACE_ID) and not hubRunning) then
			triggerReconnect("Loading screen stuck >45s — rejoining lobby", nil)
		end
	end)
end

if not game:IsLoaded() then
	game.Loaded:Wait()
end

if game.PlaceId ~= LOBBY_PLACE_ID and game.PlaceId ~= GAME_PLACE_ID and game.PlaceId ~= FACTORY_PLACE_ID then
	warn("[Monster TD Hub] Этот скрипт работает в Monster TD (Лобби / Матч / Фабрика).")
	return
end

-- 1. Автоматически создаём папки MonsterTD_AFK и custom_skins, сохраняем URL лоадера и докачиваем кастомные скины!
pcall(function()
	if typeof(isfolder) == "function" and typeof(makefolder) == "function" then
		if not isfolder("MonsterTD_AFK") then makefolder("MonsterTD_AFK") end
		if not isfolder("MonsterTD_AFK/custom_skins") then makefolder("MonsterTD_AFK/custom_skins") end
	end
	if typeof(writefile) == "function" then
		writefile("MonsterTD_AFK/loader_url.txt", BASE_URL .. "loader.luau")
	end
	local customSkins = { "Karatist_FrostEmpress.rbxm" }
	for _, sFile in ipairs(customSkins) do
		local sPath = "MonsterTD_AFK/custom_skins/" .. sFile
		if typeof(isfile) == "function" and not isfile(sPath) and typeof(writefile) == "function" then
			local okS, bin = pcall(function() return game:HttpGet(BASE_URL .. sFile) end)
			if okS and type(bin) == "string" and #bin > 500 then
				pcall(writefile, sPath, bin)
			end
		end
	end
end)

-- 2. Кэшируем ОБА файла (lobby + match) в workspace в фоне, чтобы AFK-ферма на Delta работала без лагов и без ручной настройки!
local function fetchAndCache(remoteFile: string, localPath: string): string?
	local ok, src = pcall(function()
		return game:HttpGet(BASE_URL .. remoteFile)
	end)
	if ok and type(src) == "string" and #src > 200 then
		pcall(function()
			if typeof(writefile) == "function" then
				writefile(localPath, src)
			end
		end)
		return src
	end
	if typeof(isfile) == "function" and typeof(readfile) == "function" and isfile(localPath) then
		local okR, cached = pcall(readfile, localPath)
		if okR and type(cached) == "string" and #cached > 200 then
			return cached
		end
	end
	return nil
end

-- 3. Кросс-экзекьюторный queue_on_teleport (Delta iOS/Android, Real, Wave, Solara, Fluxus, Xeno)
local qfn = (typeof(queue_on_teleport) == "function" and queue_on_teleport)
	or (typeof(queueonteleport) == "function" and queueonteleport)
	or (type(syn) == "table" and typeof(syn.queue_on_teleport) == "function" and syn.queue_on_teleport)
	or (type(fluxus) == "table" and typeof(fluxus.queue_on_teleport) == "function" and fluxus.queue_on_teleport)
if qfn and not genv.__mtdPublicQueueBound then
	genv.__mtdPublicQueueBound = true
	pcall(qfn, string.format('loadstring(game:HttpGet(%q))()', BASE_URL .. "loader.luau"))
end

local isMatch = (game.PlaceId == GAME_PLACE_ID)
local isFactory = (game.PlaceId == FACTORY_PLACE_ID)
local curRemote = if isMatch then "match.luau" elseif isFactory then "factory.luau" else "lobby.luau"
local curLocal = if isMatch then "MonsterTD_AFK/mtd_match.luau" elseif isFactory then "MonsterTD_AFK/mtd_factory.luau" else "MonsterTD_AFK/monster_td_lobby_hub.luau"
local otherRemote = if isMatch then "lobby.luau" else "match.luau"
local otherLocal = if isMatch then "MonsterTD_AFK/monster_td_lobby_hub.luau" else "MonsterTD_AFK/mtd_match.luau"

-- В фоне докэшируем второй скрипт (чтобы при телепорте в матч/лобби он уже лежал локально)
task.spawn(function()
	fetchAndCache(otherRemote, otherLocal)
end)

local src = fetchAndCache(curRemote, curLocal)
if not src then
	warn("[Monster TD Hub] Не удалось загрузить " .. curRemote)
	return
end

local fn, err = loadstring(src)
if not fn then
	warn("[Monster TD Hub] Ошибка компиляции: " .. tostring(err))
	return
end
fn()
