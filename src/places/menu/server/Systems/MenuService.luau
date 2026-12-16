--!strict
-- The Menu place is the game's front door. Players don't walk around here;
-- the client shows the menu over a scenic camera shot.

local Players = game:GetService("Players")

local MenuService = {}

function MenuService.init()
	Players.CharacterAutoLoads = false
end

return MenuService
