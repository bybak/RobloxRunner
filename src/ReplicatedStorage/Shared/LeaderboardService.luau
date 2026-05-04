local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local STORE_NAME = "RunnerDistance_v1"
local store: OrderedDataStore? = nil

if RunService:IsServer() then
	local okStore, err = pcall(function()
		store = DataStoreService:GetOrderedDataStore(STORE_NAME)
	end)
	if not okStore then
		warn("[Leaderboard] OrderedDataStore недоступен: ", err)
	end
end

local LeaderboardService = {}

function LeaderboardService.Submit(player: Player, meters: number)
	if not store or meters <= 0 then
		return
	end
	local uid = tostring(player.UserId)
	local success, old = pcall(function()
		return store:GetAsync(uid)
	end)
	local prev = if typeof(old) == "number" then old else 0
	if meters > prev then
		pcall(function()
			store:SetAsync(uid, math.floor(meters))
		end)
	end
end

function LeaderboardService.GetTop10(): { { rank: number, userId: number, score: number, name: string } }
	local out: { { rank: number, userId: number, score: number, name: string } } = {}
	if not store then
		return out
	end
	local pages
	local ok, res = pcall(function()
		return store:GetSortedAsync(false, 10)
	end)
	if not ok or not res then
		return out
	end
	pages = res
	local page = pages:GetCurrentPage()
	local rank = 0
	for _, entry in page do
		rank = rank + 1
		local uid = tonumber(entry.key)
		local score = entry.value
		if typeof(score) == "number" and uid then
			local name = "Игрок"
			local nOk, n = pcall(function()
				return Players:GetNameFromUserIdAsync(uid)
			end)
			if nOk and typeof(n) == "string" then
				name = n
			else
				name = "#" .. tostring(uid)
			end
			table.insert(out, { rank = rank, userId = uid, score = math.floor(score), name = name })
		end
	end
	return out
end

return LeaderboardService
