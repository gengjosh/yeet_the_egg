--!strict
-- UILuck: the Lucky Meter, the next goal bar, and the popups for bounces and the meteor bonus.
return function(ui: any, screen: ScreenGui)
	-- Called with the player's numbers whenever one changes (see ui.refresh).
	function ui.refreshLuck(data: any)
	end
	-- The egg bounced: `added` metres further. `index` is 1 to 4.
	function ui.showBounce(index: number, added: number, mega: boolean)
	end
	-- On from the moment a meteor shower launch flies until it lands.
	function ui.showMeteorBonus(visible: boolean)
	end
end
