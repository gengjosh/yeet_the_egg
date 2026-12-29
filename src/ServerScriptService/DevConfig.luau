--!strict
-- DevConfig: who may use the dev panel. This file stays on the server, so
-- players can't read or change it.
return {
	AllowedUserIds = {
		-- >>> PUT YOUR USERID ON THE NEXT LINE, for example: 123456789, <<<

	} :: { number },

	-- What the panel offers. The server refuses anything that isn't listed.
	MoneyAmounts = { 1_000, 100_000, 10_000_000 },
	LuckAmounts = { 2, 5, 10, 100 },
}
