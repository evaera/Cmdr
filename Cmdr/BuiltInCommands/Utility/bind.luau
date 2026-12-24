const ContextActionService = game:GetService("ContextActionService")
const Players = game:GetService("Players")
const TextChatService = game:GetService("TextChatService")
const UserInputService = game:GetService("UserInputService")

type Keybind = {
	Modifiers: { Enum.KeyCode },
	Input: Enum.UserInputType | Enum.KeyCode,
	Name: string,
}

local hasHelperRan = false

const function runBindHelper(Cmdr)
	Players.PlayerRemoving:Connect(function(player: Player)
		Cmdr.Registry:GetStore("CMDR_Binds")[player] = nil
	end)

	TextChatService.MessageReceived:Connect(function(message: TextChatMessage)
		const senderId = message.TextSource and message.TextSource.UserId
		const player = senderId and Players:GetPlayerByUserId(senderId)
		const playerBind = player and Cmdr.Registry:GetStore("CMDR_Binds")[player]
		if playerBind then
			playerBind(message)
		end
	end)

	hasHelperRan = true
end

return {
	Name = "bind",
	Description = "Binds a command string to a key or mouse input.",
	Group = "DefaultUtil",
	Args = {
		{
			Type = "keybind @ player",
			Name = "Input",
			Description = "The key or input type you'd like to bind the command to. Hold modifiers by joining them with +, e.g. LeftControl+K.",
		},
		{
			Type = "command",
			Name = "Command",
			Description = "The command you want to run on this input.",
		},
		{
			Type = "string",
			Name = "Arguments",
			Description = "The arguments for the command.",
			Default = "",
		},
	},

	ClientRun = function(context: any, bind: Keybind | Player, command: string, arguments: string): string
		if not hasHelperRan then
			runBindHelper(context.Cmdr)
		end

		const binds = context:GetStore("CMDR_Binds")
		const Util = context.Cmdr.Util
		const commandString = `{command} {arguments}`

		if context:GetArgument(1).Type.Name == "keybind" then
			const keybind = bind :: Keybind

			-- Binds are stored under their canonical name (e.g.
			-- "LeftControl+K") so plain and chord binds on the same key
			-- coexist. Before modifier support, plain binds were stored
			-- under the EnumItem itself; clean that up too.
			if type(binds[keybind.Name]) == "string" then
				ContextActionService:UnbindAction(binds[keybind.Name])
			end

			if #keybind.Modifiers == 0 and type(binds[keybind.Input]) == "string" then
				ContextActionService:UnbindAction(binds[keybind.Input])
				binds[keybind.Input] = nil
			end

			const actionName = `evaera/Cmdr/bind_{keybind.Name}`

			const function runCommand()
				context:Reply(
					context.Dispatcher:EvaluateAndRun(Util.RunEmbeddedCommands(context.Dispatcher, commandString))
				)
			end

			ContextActionService:BindActionAtPriority(actionName, function(_, state: Enum.UserInputState)
				if state == Enum.UserInputState.Begin then
					for _, modifier in ipairs(keybind.Modifiers) do
						if not UserInputService:IsKeyDown(modifier) then
							return Enum.ContextActionResult.Pass
						end
					end

					task.spawn(runCommand)
				end

				return Enum.ContextActionResult.Pass
			end, false, Enum.ContextActionPriority.High.Value, keybind.Input)

			binds[keybind.Name] = actionName
		else
			const player = bind :: Player

			binds[player] = function(message: TextChatMessage)
				const chatCommand =
					Util.RunEmbeddedCommands(context.Dispatcher, Util.SubstituteArgs(commandString, { message.Text }))
				const result = context.Dispatcher:EvaluateAndRun(chatCommand)
				context:Reply(`{player.Name} $ {chatCommand} : {result}`, Color3.fromRGB(244, 92, 66))
			end
		end

		return "Bound command to input."
	end,
}
