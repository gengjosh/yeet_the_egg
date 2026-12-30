--!strict
-- IntroSound: music and sounds of the intro.
local IntroSound = {}

-- Fetches the sounds during the loading screen. It may yield.
function IntroSound.build() end
function IntroSound.event(_name: string, _index: number, _late: boolean) end
function IntroSound.step(_dt: number, _time: number) end
-- Silences everything at once and gives the game its own music back.
function IntroSound.stop() end

return IntroSound
