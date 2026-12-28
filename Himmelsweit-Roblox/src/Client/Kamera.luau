--!strict
-- Cockpit-, Aussen-, Fluegel- und Turmkamera mit weichen Bewegungen
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Konfig = require(Gemeinsam.Konfig)
local Welt = require(Gemeinsam.Welt)
local Steuerung = require(script.Parent.Steuerung)
local S = Konfig.STUD
local M = {}
M.ART = { "Cockpit", "Außen", "Flügel", "Turm" }
M.art = 2
M.bewegung = true -- Kopfbewegung
M.drehtempo = 0 -- fuer die Bewegungsunschaerfe

local gier, nick, weite, sicht = 0, 0, 1, 70
local kopf = Vector3.zero
local vAlt = Vector3.zero
local folge = CFrame.identity
local letzter = Vector3.zAxis

function M.wechseln()
	M.art = M.art % #M.ART + 1
	gier, nick, weite, sicht = 0, if M.art == 2 then -0.18 else 0, 1, 70
	return M.ART[M.art]
end
function M.setze(i: number)
	M.art = i
	gier, nick, weite, sicht = 0, if i == 2 then -0.18 else 0, 1, 70
end
function M.innen(): boolean
	return M.art == 1
end

function M.schritt(dt: number, wurzel: BasePart, d: any, mitflieger: boolean?): (CFrame, CFrame)
	local k = workspace.CurrentCamera
	k.CameraType = Enum.CameraType.Scriptable
	local lage = wurzel.CFrame
	local b = Steuerung.blick
	Steuerung.blick = Vector2.zero
	local e = 0.0042 * (sicht / 70)
	gier -= b.X * e
	nick = math.clamp(nick - b.Y * e, -1.45, 1.45)
	local c = d.form.cockpit
	local auge = lage * CFrame.new((if mitflieger then -c.x else c.x) * S, c.y * S, c.z * S)
	local v = wurzel.AssemblyLinearVelocity
	local cf: CFrame
	if M.art == 1 then
		sicht = math.clamp(sicht + Steuerung.zoom * 4, 22, 95)
		gier = math.clamp(gier, -2.7, 2.7)
		-- Traegheit des Kopfes
		local a = lage:VectorToObjectSpace((v - vAlt) / math.max(dt, 1 / 240)) / S
		vAlt = v
		local ziel = if M.bewegung then Vector3.new(math.clamp(-a.X * 0.006, -0.05, 0.05), math.clamp(-a.Y * 0.005, -0.05, 0.05), math.clamp(-a.Z * 0.008, -0.07, 0.07)) * S else Vector3.zero
		if a.Magnitude > 200 then
			ziel = Vector3.zero
		end
		kopf = kopf:Lerp(ziel, 1 - math.exp(-dt * 5))
		cf = auge * CFrame.new(kopf) * CFrame.Angles(0, gier, 0) * CFrame.Angles(nick - 0.12, 0, 0)
	else
		weite = math.clamp(weite * (1 + Steuerung.zoom * 0.09), 0.45, 4)
		sicht += (70 - sicht) * math.min(dt * 5, 1)
		local r = math.max(d.laenge, d.spannweite) * S * 0.95 * weite
		if M.art == 2 then
			-- folgt der Flugrichtung, ohne jede Rolle mitzumachen
			local _, y = lage:ToOrientation()
			folge = folge:Lerp(CFrame.Angles(0, y, 0), 1 - math.exp(-dt * 2.6))
			local dreh = folge * CFrame.Angles(0, gier, 0) * CFrame.Angles(nick, 0, 0)
			local ort = lage.Position + Vector3.new(0, d.form.hoehe * S, 0) - dreh.LookVector * r
			local g = Welt.boden(ort.X, ort.Z) + 3
			if ort.Y < g then
				ort = Vector3.new(ort.X, g, ort.Z)
			end
			cf = CFrame.lookAt(ort, lage.Position + Vector3.new(0, d.form.hoehe * S * 0.6, 0))
		elseif M.art == 3 then
			cf = lage * CFrame.new(-(d.form.radius + 0.6) * S, (d.form.hoehe * 0.9) * S, d.laenge * 0.22 * S) * CFrame.Angles(0, 0.42 + gier, 0) * CFrame.Angles(nick - 0.08, 0, 0)
		else
			local fern, best = nil :: Vector3?, math.huge
			for _, f in Welt.Flughaefen do
				local t = (Welt.rahmen(f) * CFrame.new(1180, 185, -980)).Position
				local w = (t - lage.Position).Magnitude
				if w < best then
					fern, best = t, w
				end
			end
			cf = CFrame.lookAt((fern :: Vector3) + Vector3.new(0, 32, 0), lage.Position)
			sicht = math.clamp(math.deg(2 * math.atan(r * 0.8 / best)), 3, 70)
		end
	end
	Steuerung.zoom = 0
	M.drehtempo = math.acos(math.clamp(cf.LookVector:Dot(letzter), -1, 1)) / math.max(dt, 1 / 240)
	letzter = cf.LookVector
	k.FieldOfView = sicht
	k.CFrame = cf
	k.Focus = lage
	return cf, auge
end

return M
