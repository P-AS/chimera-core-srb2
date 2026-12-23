-- sliding.lua - an add-on for the test script's test of turning in a slide: from
-- leveltime 40 the player is marked as sliding in a water current after every
-- tic, as a current marks him, so what the controls do there can be checked on
-- Greenflower's dry land.
addHook("PostThinkFrame", function()
	for player in players.iterate do
		if leveltime >= 40 then
			player.pflags = $ | PF_SLIDING
		end
	end
end)
