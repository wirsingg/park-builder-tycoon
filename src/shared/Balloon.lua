--[[
	Schwebende Luftballons mit echter Physik (nur Server):
	Ballon = lose Kugel (Untermodell "Balloon", PrimaryPart "Chassis") an einer Schnur (RopeConstraint),
	Auftrieb per VectorForce, leichte Luftbremse seitlich -> schwebt, pendelt und wippt natürlich.
]]

local Debris = game:GetService("Debris")

local Balloon = {}

Balloon.COLORS = {
	Color3.fromRGB(239, 71, 76), Color3.fromRGB(255, 214, 72), Color3.fromRGB(66, 150, 245),
	Color3.fromRGB(150, 220, 90), Color3.fromRGB(255, 130, 190), Color3.fromRGB(160, 100, 230),
}

local LIFT = 1.7 -- Auftrieb als Vielfaches des Eigengewichts (>1 = Schnur bleibt gespannt)

local function setupPart(p)
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Anchored = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
end

-- Platzhalter-Ballon als Untermodell bauen (Mitte relativ zu originCF auf Höhe height)
function Balloon.Build(parent, originCF, height, color)
	local model = Instance.new("Model")
	model.Name = "Balloon"
	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Shape = Enum.PartType.Ball
	chassis.Size = Vector3.new(1.8, 1.8, 1.8)
	chassis.Color = color or Balloon.COLORS[math.random(1, #Balloon.COLORS)]
	setupPart(chassis)
	chassis.CFrame = originCF * CFrame.new(0, height, 0)
	chassis.Parent = model
	local knot = Instance.new("Part")
	knot.Name = "Knot"
	knot.Size = Vector3.new(0.3, 0.3, 0.3)
	knot.Color = chassis.Color
	setupPart(knot)
	knot.Massless = true
	knot.CFrame = chassis.CFrame * CFrame.new(0, -0.95, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = chassis
	weld.Part1 = knot
	weld.Parent = knot
	knot.Parent = model
	model.PrimaryPart = chassis
	model.Parent = parent
	return model
end

-- Schnur + Auftrieb anlegen. Erst aufrufen, wenn alles in der Welt ist.
-- anchorPart: Teil, an dem die Schnur hängt (Hand/Griff). owner: Spieler, der die Physik rechnet (oder nil = Server)
function Balloon.Tie(balloonModel, anchorPart, anchorOffset, length, owner)
	local chassis = balloonModel.PrimaryPart
	if not chassis or not anchorPart then
		return
	end
	-- Ballon schwebt anfangs gerade über dem Halter
	local top = anchorPart.CFrame * CFrame.new(anchorOffset or Vector3.zero)
	balloonModel:PivotTo(CFrame.new(top.Position + Vector3.new(0, length + 0.9, 0)))
	for _, p in ipairs(balloonModel:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
			if p ~= chassis then
				p.Massless = true
			end
		end
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "BalloonString0"
	a0.Position = anchorOffset or Vector3.zero
	a0.Parent = anchorPart
	local a1 = Instance.new("Attachment")
	a1.Name = "BalloonString1"
	a1.Position = Vector3.new(0, -0.9, 0)
	a1.Parent = chassis
	local rope = Instance.new("RopeConstraint")
	rope.Name = "String"
	rope.Attachment0 = a0
	rope.Attachment1 = a1
	rope.Length = length
	rope.Visible = true
	rope.Thickness = 0.04
	rope.Color = BrickColor.new("Institutional white")
	rope.Restitution = 0.1
	rope.Parent = chassis
	local center = Instance.new("Attachment")
	center.Name = "BalloonCenter"
	center.Parent = chassis
	local mass = chassis.AssemblyMass
	local lift = Instance.new("VectorForce")
	lift.Name = "Lift"
	lift.Attachment0 = center
	lift.RelativeTo = Enum.ActuatorRelativeTo.World
	lift.ApplyAtCenterOfMass = true
	lift.Force = Vector3.new(0, mass * workspace.Gravity * LIFT, 0)
	lift.Parent = chassis
	-- seitliche Luftbremse: Ballon schwingt nach und kommt sanft zur Ruhe
	local drag = Instance.new("LinearVelocity")
	drag.Name = "Drag"
	drag.Attachment0 = center
	drag.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	drag.PrimaryTangentAxis = Vector3.new(1, 0, 0)
	drag.SecondaryTangentAxis = Vector3.new(0, 0, 1)
	drag.RelativeTo = Enum.ActuatorRelativeTo.World
	drag.PlaneVelocity = Vector2.zero
	drag.MaxForce = mass * workspace.Gravity * 0.25
	drag.Parent = chassis
	-- bleibt ungefähr aufrecht, darf aber kippeln
	local align = Instance.new("AlignOrientation")
	align.Name = "Upright"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = center
	align.CFrame = CFrame.new()
	align.MaxTorque = mass * 40
	align.Responsiveness = 4
	align.Parent = chassis
	pcall(function()
		chassis:SetNetworkOwner(owner)
	end)
	return rope
end

-- Loslassen: Schnur ab, Ballon steigt in den Himmel und verschwindet
function Balloon.Release(balloonModel)
	local chassis = balloonModel and balloonModel.PrimaryPart
	if not chassis then
		return
	end
	balloonModel.Parent = workspace
	for _, d in ipairs(chassis:GetChildren()) do
		if d:IsA("RopeConstraint") then
			d:Destroy()
		elseif d:IsA("VectorForce") then
			d.Force = d.Force * 1.6
		end
	end
	pcall(function()
		chassis:SetNetworkOwner(nil)
	end)
	Debris:AddItem(balloonModel, 8)
end

return Balloon
