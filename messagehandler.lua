print("Worked.")

local ChatEvent = game.ReplicatedStorage.Remotes.LetterChatEvent
local TextService = game:GetService("TextService")
local traitshandler = require(game.ReplicatedStorage.Modules.TraitsHandler)
local EffectReplicator = require(game.ReplicatedStorage.Modules.effectreplicator) 
local moodhandler = require(game.ReplicatedStorage.Modules.Stats.MoodHandler)

local allincantations = {

	['"Lets not leak obtainments"'] = {
		Reqs =  {"Sunblessed"},
		Output = "FireSwordSummon"



	},
	['"Big Kick!"'] = {
		Reqs =  {"Sunblessed"},
		Output = "BigKick"



	}
}
local incantations = game.ServerScriptService.Modules.Incantations
local loudness = {
	Whisper = 15,
	Talk = 30,
	Shout = 64,
}
local voicevolume = {
	Whisper = 0.5,
	Talk = 1,
	Shout = 2,
}
function splitByComma(inputString)
	local result = {}
	for item in string.gmatch(inputString, "([^,%s]+)") do
		table.insert(result, item)
	end
	return result
end


local ChatMessageEvent = game.ReplicatedStorage.Remotes:WaitForChild("ChatMessageEvent")
local messageBuffer = {}
local MAX_MESSAGES = 40

local bannedWords = {
	-- Swears
	["fuck"] = true,
	["fucking"] = true,
	["shit"] = true,
	["bitch"] = true,
	["asshole"] = true,
	["motherfucker"] = true,
	["cunt"] = true,
	["dick"] = true,
	["cock"] = true,
	["pussy"] = true,


}
local function customFilter(text)
	for banned in pairs(bannedWords) do
		local pattern = banned:gsub("(%W)", "%%%1"):lower()

		text = text:gsub("([%a%d%p%s]+)", function(word)
			local lowerWord = word:lower()
			local startPos, endPos = lowerWord:find(pattern,1,true)

			--[[if word:lower():find(pattern, 1, true) then
				return word:lower():gsub(pattern, function(match) 
					return string.rep("#", #match) 
				end)
			end]]

			if startPos then
				word = word:sub(1,startPos - 1) .. string.rep("#", endPos - startPos + 1) .. word:sub(endPos + 1)
			end

			return word
		end)
	end
	return text
end
local TextService = game:GetService("TextService")

local function customFilte2r(text, fromPlayer)
	local success, result = pcall(function()
		local filterResult = TextService:FilterStringAsync(text, fromPlayer.UserId)
		return filterResult:GetNonChatStringForBroadcastAsync()
	end)

	if success then
		return result
	else
		warn("Filter failed: " .. tostring(result))
		-- Fail closed: never return unfiltered text if the filter errors
		return string.rep("#", #text)
	end
end


local function postMessages()
	if #messageBuffer == 0 then return end

	local content = table.concat(messageBuffer, "\n")
	local embedColor = Color3.fromRGB(102, 77, 189)
	shared.PostDiscordMessage("Message", content, embedColor)
	table.clear(messageBuffer)
end

ChatEvent.OnServerEvent:Connect(function(player, message,distance,languagespeakingin)

	if typeof(message) ~= "string" or message == "" then
		return
	end

	local filtered
	local getrank = player:GetRankInGroup(35758733)

	local success, err = pcall(function()
		if getrank >= 9 then

			filtered = message


		else
			local filter = TextService:FilterStringAsync(message, player.UserId)
			filtered = filter:GetNonChatStringForBroadcastAsync()

		end

	end)

	if not success then
		filtered = "[Filtered]"
	else
		if getrank >= 9 then
			filtered = customFilter(filtered)
		end
	end

	local pdata = game.ServerStorage.PlayerData:FindFirstChild(player.Name)
	if not pdata then
		return
	end

	local knownlanguages = splitByComma(
		pdata.Char_KnownLanguages.Value
	)


	if not languagespeakingin then
		languagespeakingin = "English"

	end

	if not table.find(knownlanguages,languagespeakingin) then

		return false
	end
	distance = distance or "Talk"
	local voicevolumes = voicevolume[distance]

	distance = loudness[distance]
	for name, data in pairs(allincantations) do
		if filtered:lower() == name:lower() then
			local hasReqs = true

			for _, req in ipairs(data.Reqs) do

				if not traitshandler.HasTrait(player,req) then
					hasReqs = false
					break
				end
			end

			if hasReqs then
				task.spawn(function()
					local incantation = incantations[data.Output]
					if incantation then
						if not EffectReplicator.HasEffectName(player,incantation) then
							local incantationuse = require(incantation)
							incantationuse.Activate(player)


						end
					end

				end)




			end

		end
	end
	--print(voicevolumes)


	ChatEvent:FireAllClients(player, filtered,distance,voicevolumes,languagespeakingin)
	local sadtalk = false
	if player.Character then
		if traitshandler.HasTrait(player,"SadTalk") then
			sadtalk = true
		end
	end

	for quoted in message:gmatch('"(.-)"') do
		local textlength = #quoted

		if sadtalk then
			moodhandler.changemood(player, -textlength * 2)
		end

		local totalPleasentness = 0 

		for _, otherPlayer in pairs(game.Players:GetPlayers()) do
			if otherPlayer ~= player and otherPlayer.Character and otherPlayer.Character:FindFirstChild("HumanoidRootPart") then
				local distance = (player.Character.HumanoidRootPart.Position - otherPlayer.Character.HumanoidRootPart.Position).Magnitude
				if distance <= 10 then

					local mood = otherPlayer.Character:GetAttribute("Mood")
					local basePleasentness = otherPlayer.Character:GetAttribute("Pleasentness") or 0

					local effectivePleasentness = basePleasentness
					if mood and basePleasentness >= 0 then
						local moodFactor = math.clamp(mood / 100, -0.5, 1)
						effectivePleasentness = basePleasentness * moodFactor
					end

					totalPleasentness += effectivePleasentness

					moodhandler.changemood(otherPlayer, effectivePleasentness * 0.5)
				end
			end
		end

		moodhandler.changemood(player, totalPleasentness)
	end

	local firstQuoted = message:match('"(.-)"')
	local output = firstQuoted or message

	local formatted = ("%s (%d) said: `%s`"):format(player.Name, player.UserId, output)
	table.insert(messageBuffer, formatted)

	if #messageBuffer >= MAX_MESSAGES then
		postMessages()
	end
end)
