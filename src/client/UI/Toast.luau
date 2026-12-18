--!strict
-- Tiny indirection so screens can show local toasts without requiring the
-- NotifyController (which would create a require cycle). NotifyController
-- installs the real implementation in its init().

local Toast = {}

Toast.handler = nil :: ((text: string, kind: string?) -> ())?

function Toast.show(text: string, kind: string?)
	local handler = Toast.handler
	if handler then
		handler(text, kind)
	else
		print(`[Toast] {text}`)
	end
end

return Toast
