const combinedInputEnums: { EnumItem } = {}
for _, enum: Enum.UserInputType in ipairs(Enum.UserInputType:GetEnumItems()) do
	combinedInputEnums[#combinedInputEnums + 1] = enum
end

for _, enum: Enum.KeyCode in ipairs(Enum.KeyCode:GetEnumItems()) do
	combinedInputEnums[#combinedInputEnums + 1] = enum
end

-- KeyCodes that may be held as modifiers in a keybind chord, e.g. LeftControl+K.
-- Looked up by name so a missing enum member doesn't error at load time.
const MODIFIER_KEY_NAMES = {
	LeftControl = true,
	RightControl = true,
	LeftShift = true,
	RightShift = true,
	LeftAlt = true,
	RightAlt = true,
	LeftMeta = true,
	RightMeta = true,
}

const modifierKeys: { [Enum.KeyCode]: boolean } = {}
for _, enum: Enum.KeyCode in ipairs(Enum.KeyCode:GetEnumItems()) do
	if MODIFIER_KEY_NAMES[enum.Name] then
		modifierKeys[enum] = true
	end
end

return function(registry: any)
	const userInputType = {
		Transform = function(text: string): { EnumItem }
			const findEnum = registry.Cmdr.Util.MakeFuzzyFinder(combinedInputEnums)
			return findEnum(text)
		end,

		Validate = function(enums: { EnumItem }): (boolean, string?)
			return #enums > 0
		end,

		Autocomplete = function(enums: { EnumItem }): { string }
			return registry.Cmdr.Util.GetNames(enums)
		end,

		Parse = function(enums: { EnumItem }): EnumItem?
			return enums[1]
		end,
	}

	registry:RegisterType("userInput", userInputType)
	registry:RegisterType("userInputs", registry.Cmdr.Util.MakeListableType(userInputType))

	-- A single key or input type, optionally preceded by modifier keys joined
	-- with "+", e.g. "K", "MouseButton1", or "LeftControl+LeftShift+K". The
	-- last segment is the input that triggers the bind; every segment before
	-- it must be a modifier key. Segments are fuzzy-matched like userInput.
	const keybindType = {
		Transform = function(text: string): { [string]: any }
			const Util = registry.Cmdr.Util
			const findEnum = Util.MakeFuzzyFinder(combinedInputEnums)
			const segments = text:split("+")

			const modifiers: { Enum.KeyCode } = {}
			local input: EnumItem? = nil
			local matches: { EnumItem } = {}
			local errorText: string? = nil

			for index, rawSegment in ipairs(segments) do
				const segment = Util.TrimString(rawSegment)
				const isLast = index == #segments

				if isLast then
					matches = findEnum(segment)
					input = matches[1]

					if segment == "" then
						if #segments > 1 then
							errorText = errorText or 'Keybind is missing a key after the last "+".'
						end
					elseif not input then
						errorText = errorText or `"{segment}" is not a valid key or input type.`
					end
				elseif segment == "" then
					errorText = errorText or "Keybind segments can't be empty. Use e.g. LeftControl+K."
				else
					const modifier = findEnum(segment, true)

					if not modifier then
						errorText = errorText or `"{segment}" is not a valid modifier key.`
					elseif not modifierKeys[modifier :: Enum.KeyCode] then
						errorText = errorText
							or `"{modifier.Name}" is not a modifier key. Modifiers must be LeftControl, RightControl, LeftShift, RightShift, LeftAlt, RightAlt, LeftMeta, or RightMeta.`
					elseif table.find(modifiers, modifier :: Enum.KeyCode) then
						errorText = errorText or `Duplicate modifier "{modifier.Name}" in keybind.`
					else
						modifiers[#modifiers + 1] = modifier :: Enum.KeyCode
					end
				end
			end

			if input and table.find(modifiers, input :: Enum.KeyCode) then
				errorText = errorText or `Duplicate key "{input.Name}" in keybind.`
			end

			-- Canonical form: modifiers sorted by name, then the input. This
			-- makes LeftShift+LeftControl+K and LeftControl+LeftShift+K the
			-- same bind, so re-binding and unbind match either spelling.
			const modifierNames: { string } = {}
			for _, modifier in ipairs(modifiers) do
				modifierNames[#modifierNames + 1] = modifier.Name
			end
			table.sort(modifierNames)

			const modifierPrefix = if #modifierNames > 0 then `{table.concat(modifierNames, "+")}+` else ""

			return {
				Modifiers = modifiers,
				Input = input,
				Name = if input then `{modifierPrefix}{input.Name}` else text,
				Error = errorText,
				Matches = matches,
				ModifierPrefix = modifierPrefix,
			}
		end,

		Validate = function(transformed: { [string]: any }): (boolean, string?)
			if transformed.Error then
				return false, transformed.Error
			end

			return transformed.Input ~= nil, "Invalid keybind."
		end,

		Autocomplete = function(transformed: { [string]: any }): { string }
			const names = registry.Cmdr.Util.GetNames(transformed.Matches)

			if transformed.ModifierPrefix ~= "" then
				for index, name in ipairs(names) do
					names[index] = `{transformed.ModifierPrefix}{name}`
				end
			end

			return names
		end,

		Parse = function(
			transformed: { [string]: any }
		): { Modifiers: { Enum.KeyCode }, Input: EnumItem, Name: string }
			return {
				Modifiers = transformed.Modifiers,
				Input = transformed.Input,
				Name = transformed.Name,
			}
		end,
	}

	registry:RegisterType("keybind", keybindType)
	registry:RegisterType("keybinds", registry.Cmdr.Util.MakeListableType(keybindType))
end
