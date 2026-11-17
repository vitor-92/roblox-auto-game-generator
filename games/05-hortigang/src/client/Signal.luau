--!nocheck
-- Minimal signal: connect(fn) -> disconnect function; fire(...).
local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({ handlers = {} }, Signal)
end

function Signal:connect(fn)
	table.insert(self.handlers, fn)
	return function()
		local i = table.find(self.handlers, fn)
		if i then
			table.remove(self.handlers, i)
		end
	end
end

function Signal:fire(...)
	for _, fn in table.clone(self.handlers) do
		task.spawn(fn, ...)
	end
end

return Signal
