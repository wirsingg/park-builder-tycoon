--[[
	Park Builder Tycoon - Client-Einstieg
]]

local ControllersFolder = script.Parent:WaitForChild("Controllers")

local State = require(ControllersFolder.State)
local UI = require(ControllersFolder.UIController)
local BuildController = require(ControllersFolder.BuildController)
local RideController = require(ControllersFolder.RideController)
local SoundController = require(ControllersFolder.SoundController)

local Controllers = {
	State = State,
	UI = UI,
	BuildController = BuildController,
	RideController = RideController,
	Sound = SoundController,
}

State.Init()
task.spawn(SoundController.Init)
UI.Init(Controllers)
BuildController.Init(Controllers)
RideController.Init(Controllers)
