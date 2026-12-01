--!strict
-- Reward boosts: other systems (pets today) register a provider that returns an extra share for a
-- player and a kind ("Coins", "Xp", "Gather"). RewardService / LevelService / GatherService call
-- Boosts.apply on what they hand out. No requires back into those services, so no loops.

local Boosts = {}

type Provider = (player: Player, kind: string) -> number

local providers: { Provider } = {}

function Boosts.register(provider: Provider)
	table.insert(providers, provider)
end

-- 1 + every provider's extra share (0.1 = +10%).
function Boosts.multiplier(player: Player, kind: string): number
	local m = 1
	for _, provider in providers do
		local ok, extra = pcall(provider, player, kind)
		if ok and type(extra) == "number" and extra == extra and extra > 0 then
			m += extra
		end
	end
	return m
end

-- `amount` with the boost, rounded so small amounts still gain on average (2 * 1.15 = 2 or 3).
function Boosts.apply(player: Player, kind: string, amount: number): number
	local m = Boosts.multiplier(player, kind)
	if m == 1 or amount <= 0 then
		return amount
	end
	local boosted = amount * m
	local whole = math.floor(boosted)
	if math.random() < boosted - whole then
		whole += 1
	end
	return whole
end

return Boosts
