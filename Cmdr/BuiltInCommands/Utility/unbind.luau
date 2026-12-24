const ContextActionService = game:GetService("ContextActionService")

type Keybind = {
	Modifiers: { Enum.KeyCode },
	Input: Enum.UserInputType | Enum.KeyCode,
	Name: string,
}

return {
	Name = "unbind",
	Description = "Unbinds an input previously bound with Bind.",
	Group = "DefaultUtil",
	Args = {
		{
			Type = "keybind @ player",
			Name = "Input/Key",
			Description = "The key or input type you'd like to unbind. Include any modifiers, e.g. LeftControl+K.",
		},
	},

	ClientRun = function(context: any, bind: Keybind | Player): string
		const binds = context:GetStore("CMDR_Binds")

		local storeKey: any = bind
		if context:GetArgument(1).Type.Name == "keybind" then
			const keybind = bind :: Keybind
			storeKey = keybind.Name

			-- Before modifier support, plain binds were stored under the
			-- EnumItem itself rather than its canonical name.
			if not binds[storeKey] and #keybind.Modifiers == 0 and binds[keybind.Input] then
				storeKey = keybind.Input
			end
		end

		const existingBind = binds[storeKey]

		if not existingBind then
			return "That input wasn't bound."
		end

		if type(existingBind) == "string" then
			ContextActionService:UnbindAction(existingBind)
		end

		binds[storeKey] = nil
		return "Unbound command from input."
	end,
}
