--!strict
-- Minimal typed signal for module-to-module events (no BindableEvents, so
-- tables pass by reference and no serialization happens).

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Signal<T...> = {
	Connect: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	Once: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	Fire: (self: Signal<T...>, T...) -> (),
	DisconnectAll: (self: Signal<T...>) -> (),
}

local Signal = {}

function Signal.new<T...>(): Signal<T...>
	local handlers: { [Connection]: (T...) -> () } = {}
	local self = {} :: Signal<T...>

	function self.Connect(_: Signal<T...>, fn: (T...) -> ()): Connection
		local connection = {} :: Connection
		connection.Connected = true
		function connection.Disconnect(c: Connection)
			c.Connected = false
			handlers[c] = nil
		end
		handlers[connection] = fn
		return connection
	end

	function self.Once(signal: Signal<T...>, fn: (T...) -> ()): Connection
		local connection: Connection
		connection = signal:Connect(function(...: T...)
			connection:Disconnect()
			fn(...)
		end)
		return connection
	end

	function self.Fire(_: Signal<T...>, ...: T...)
		-- Snapshot so handlers may disconnect while firing.
		local snapshot = {}
		for _, fn in handlers do
			table.insert(snapshot, fn)
		end
		for _, fn in snapshot do
			task.spawn(fn, ...)
		end
	end

	function self.DisconnectAll(_: Signal<T...>)
		for connection in handlers do
			connection.Connected = false
		end
		table.clear(handlers)
	end

	return self
end

return Signal
