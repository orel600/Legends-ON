--!nocheck
-- Shared fakes for server services.
local Fakes = {}

-- Records what services send; lets a test play a client request through the real validator.
function Fakes.remotes()
	local handlers, sent = {}, {}
	local remotes = {
		sent = sent,
		onEvent = function(name, validator, handler)
			handlers[name] = { validator = validator, handler = handler }
		end,
		onInvoke = function(name, validator, handler)
			handlers[name] = { validator = validator, handler = handler }
		end,
		fireClient = function(name, player, ...)
			table.insert(sent, { name = name, player = player, args = { ... } })
		end,
		fireAll = function(name, ...)
			table.insert(sent, { name = name, args = { ... } })
		end,
	}
	-- Returns false when the server's validator rejects the arguments (the handler never runs).
	function remotes.client(name, player, ...)
		local entry = handlers[name]
		assert(entry, `no handler for {name}`)
		if not entry.validator(...) then
			return false
		end
		entry.handler(player, ...)
		return true
	end
	-- The last payload of `name` sent to `player`.
	function remotes.last(name, player)
		for i = #sent, 1, -1 do
			if sent[i].name == name and sent[i].player == player then
				return table.unpack(sent[i].args)
			end
		end
		return nil
	end
	return remotes
end

function Fakes.healthService()
	return {
		addDamageModifier = function() end,
		get = function()
			return nil
		end,
	}
end

return Fakes
