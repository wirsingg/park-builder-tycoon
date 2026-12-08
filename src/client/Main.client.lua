--[[
	Park Builder Tycoon - Client-Einstieg
]]

local ControllersFolder = script.Parent:WaitForChild("Controllers")

local State = require(ControllersFolder.State)
local UI = require(ControllersFolder.UIController)
local BuildController = require(ControllersFolder.BuildController)
local RideController = require(ControllersFolder.RideController)

local Controllers = {
	State = State,
	UI = UI,
	BuildController = BuildController,
	RideController = RideController,
}

State.Init()
UI.Init(Controllers)
BuildController.Init(Controllers)
RideController.Init(Controllers)
