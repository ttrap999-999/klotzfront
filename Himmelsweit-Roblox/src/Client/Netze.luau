--!strict
-- Macht aus berechneten Netzen echte MeshParts (EditableMesh). Gleiche Netze teilen sich einen Speicherplatz:
-- Roblox zeichnet Kopien mit gleichem Netz, gleichem Material und gleicher Textur in einem Rutsch (GPU-Instancing).
local AssetService = game:GetService("AssetService")
local Gemeinsam = game:GetService("ReplicatedStorage"):WaitForChild("Himmelsweit")
local Geometrie = require(Gemeinsam.Geometrie)

local M = {}
M.moeglich = true
local vorrat: { [string]: { teil: BasePart, mitte: Vector3 } | false } = {}
local inArbeit: { [string]: boolean } = {}
local halten = {} -- EditableMesh-Objekte, die sichtbar bleiben muessen

local function erzeuge(netz: Geometrie.Netz, mass: number, uvMass: number, farben: { Color3 }?): (MeshPart?, Vector3)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in netz.v do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local mitte = (lo + hi) / 2
	local em = AssetService:CreateEditableMesh()
	if not em then
		return nil, mitte
	end
	local n = #netz.v
	local ecken, uvs = table.create(n), table.create(n)
	for i = 1, n do
		ecken[i] = (netz.v[i] - mitte) * mass
		uvs[i] = netz.uv[i] * uvMass
	end
	local vid = em:BatchAdd(Enum.MeshAttribute.Vertex, ecken)
	local nid = em:BatchAdd(Enum.MeshAttribute.Normal, netz.n)
	local uid = em:BatchAdd(Enum.MeshAttribute.UV, uvs)
	local m = #netz.t
	local fv, fn, fu = table.create(m), table.create(m), table.create(m)
	for i, t in netz.t do
		local a, b, c = t[1], t[2], t[3]
		fv[i], fn[i], fu[i] = { vid[a], vid[b], vid[c] }, { nid[a], nid[b], nid[c] }, { uid[a], uid[b], uid[c] }
	end
	local fid = em:BatchAdd(Enum.MeshAttribute.Face, fv)
	em:BatchSetFaceAttributes(fid, fn)
	em:BatchSetFaceAttributes(fid, fu)
	if farben then
		local cid = table.create(n)
		for i = 1, n do
			cid[i] = em:AddColor(farben[i], 1)
		end
		local fc = table.create(m)
		for i, t in netz.t do
			fc[i] = { cid[t[1]], cid[t[2]], cid[t[3]] }
		end
		em:BatchSetFaceAttributes(fid, fc)
	end
	local inhalt = Content.fromObject(em)
	-- unveraenderliche Fassung braucht viel weniger Speicher
	local ok, erg, fest = pcall(function()
		return AssetService:CreateDataModelContentAsync(inhalt)
	end)
	if ok and erg == Enum.CreateContentResult.Success and fest then
		local ok2, teil = pcall(function()
			return AssetService:CreateMeshPartAsync(fest, { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if ok2 and teil then
			em:Destroy()
			return teil, mitte
		end
	end
	local teil = AssetService:CreateMeshPartAsync(inhalt, { CollisionFidelity = Enum.CollisionFidelity.Box })
	table.insert(halten, em)
	return teil, mitte
end

-- Liefert eine Vorlage (nicht veraendern, nur klonen) und den Versatz der Netzmitte in Studs. Kann warten.
function M.vorlage(schluessel: string, bauen: () -> Geometrie.Netz?, mass: number, uvMass: number?, faerben: ((Geometrie.Netz) -> { Color3 })?): (BasePart?, Vector3)
	while inArbeit[schluessel] do
		task.wait()
	end
	local da = vorrat[schluessel]
	if da then
		return da.teil, da.mitte
	elseif da == false or not M.moeglich then
		return nil, Vector3.zero
	end
	inArbeit[schluessel] = true
	local leer = false
	local ok, teil, mitte = pcall(function(): (MeshPart?, Vector3)
		local netz = bauen()
		if not netz then
			leer = true
			return nil, Vector3.zero
		end
		return erzeuge(netz, mass, uvMass or 1, faerben and faerben(netz) or nil)
	end)
	inArbeit[schluessel] = nil
	if ok and teil then
		teil.Anchored = true
		teil.CanCollide, teil.CanTouch, teil.CanQuery = false, false, false
		teil.Name = "Netz"
		vorrat[schluessel] = { teil = teil, mitte = mitte * mass }
		return teil, mitte * mass
	end
	vorrat[schluessel] = false
	if not leer and next(halten) == nil then
		local erstes = true
		for _, v in vorrat do
			if v then
				erstes = false
			end
		end
		if erstes and M.moeglich then
			M.moeglich = false
			warn("Himmelsweit: Netze sind gesperrt, einfache Modelle werden benutzt. Freischalten: Experience Settings > Security > Allow Mesh / Image APIs. (" .. tostring(teil) .. ")")
		end
	end
	return nil, Vector3.zero
end

return M
