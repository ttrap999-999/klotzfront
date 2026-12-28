--!strict
--!native
-- Laedt die echten Flugzeugmodelle (Ordner Modelle) und liefert dieselben Stuecke wie FlugzeugForm.
-- Quelle und Lizenz der Modelle: LIZENZEN.md
local G = require(script.Parent.Geometrie)
local Flugzeuge = require(script.Parent.Flugzeuge)
local FlugzeugForm = require(script.Parent.FlugzeugForm)
local Konfig = require(script.Parent.Konfig)
local Modelle: any = script.Parent.Modelle

local M = {}
M.SEITE = 1024 -- Kantenlaenge einer Bildseite
local EINS = CFrame.identity
local u8 = buffer.readu8

-- Setzt die Textstuecke eines Pakets zusammen und entpackt sie
local function paket(ordner: any, name: string): buffer
	local teile: { string }, i = {}, 1
	while ordner:FindFirstChild(name .. "_" .. i) do
		teile[i] = (require :: any)(ordner[name .. "_" .. i]) :: string
		i += 1
	end
	assert(#teile > 0, "Paket fehlt: " .. name)
	local E = game:GetService("EncodingService")
	return E:DecompressBuffer(E:Base64Decode(buffer.fromstring(table.concat(teile))), Enum.CompressionAlgorithm.Zstd)
end

-- Spalte aus 16-Bit-Werten: Unterschiede im Zickzack, erst alle unteren, dann alle oberen Bytes
local function spalte(b: buffer, o: number, n: number): { number }
	local l = table.create(n, 0)
	local w = 0
	for i = 0, n - 1 do
		local d = u8(b, o + i) + u8(b, o + n + i) * 256
		w = (w + (if d % 2 == 0 then d // 2 else -(d + 1) // 2)) % 65536
		l[i + 1] = w
	end
	return l
end

local function bytes(b: buffer, o: number, n: number): { number }
	local l = table.create(n, 0)
	local w = 0
	for i = 0, n - 1 do
		w = (w + u8(b, o + i)) % 256
		l[i + 1] = (if w > 127 then w - 256 else w) / 127
	end
	return l
end

function M.hat(d: Flugzeuge.Daten): boolean
	return Modelle:FindFirstChild(d.id) ~= nil
end

-- Farbseite als RGBA-Puffer (SEITE x SEITE)
function M.bild(id: string, seite: number, pause: (() -> ())?): buffer
	local q = paket(Modelle[id], "S" .. seite)
	local n = M.SEITE * M.SEITE
	assert(buffer.len(q) == 768 + n, "Bildseite hat falsche Groesse")
	local farbe = table.create(256, 0)
	for i = 0, 255 do
		farbe[i + 1] = bit32.bor(u8(q, i * 3), bit32.lshift(u8(q, i * 3 + 1), 8), bit32.lshift(u8(q, i * 3 + 2), 16), 0xFF000000)
	end
	local z = buffer.create(n * 4)
	for i = 0, n - 1 do
		buffer.writeu32(z, i * 4, farbe[u8(q, 768 + i) + 1])
		if pause and i % 131072 == 131071 then
			pause()
		end
	end
	return z
end

-- Alle sichtbaren Teile des echten Modells; fein < 0.9 nimmt die groben Netze
function M.baue(d: Flugzeuge.Daten, fein: number, pause: (() -> ())?): { any }
	local ordner = Modelle[d.id]
	local kopf = (require :: any)(ordner)
	local b = paket(ordner, "N")
	local s: { any } = {}
	local o = 0
	for _, k in kopf.netze do
		local art, seite, nr, bild, extra = k[2], k[3], k[4], k[5], k[6]
		local g, lo, gr = k[7], k[8], k[9]
		local nE, nF, nG = k[10], k[11], k[12]
		local px, py, pz = spalte(b, o, nE), spalte(b, o + nE * 2, nE), spalte(b, o + nE * 4, nE)
		o += nE * 6
		local nx, ny, nz = bytes(b, o, nE), bytes(b, o + nE, nE), bytes(b, o + nE * 2, nE)
		o += nE * 3
		local tu, tv = spalte(b, o, nE), spalte(b, o + nE * 2, nE)
		o += nE * 4
		local grob = fein < 0.9
		local n = if grob then nG else nF
		local ot = if grob then o + nF * 6 else o
		local ta, tb, tc = spalte(b, ot, n), spalte(b, ot + n * 2, n), spalte(b, ot + n * 4, n)
		o += (nF + nG) * 6
		-- nur benutzte Ecken uebernehmen
		local neu = table.create(nE, 0)
		local netz: G.Netz = G.neu()
		local v, nn, uv, t = netz.v, netz.n, netz.uv, netz.t
		local sx, sy, sz = gr[1] / 65535, gr[2] / 65535, gr[3] / 65535
		local function ecke(i: number): number
			i += 1
			local e = neu[i]
			if e == 0 then
				e = #v + 1
				neu[i] = e
				v[e] = Vector3.new(lo[1] + px[i] * sx, lo[2] + py[i] * sy, lo[3] + pz[i] * sz)
				local w = Vector3.new(nx[i], ny[i], nz[i])
				nn[e] = if w.Magnitude > 0.01 then w.Unit else Vector3.yAxis
				uv[e] = Vector2.new(tu[i] / 65535, if Konfig.BILD_KOPFUEBER then 1 - tv[i] / 65535 else tv[i] / 65535)
			end
			return e
		end
		for i = 1, n do
			t[i] = { ecke(ta[i]), ecke(tb[i]), ecke(tc[i]) }
		end
		local glas = extra ~= ""
		table.insert(s, {
			teil = k[1], netz = netz, farbe = k[13], stoff = if glas then "Glass" else "SmoothPlastic", glanz = if glas then 0.4 else 0.06,
			durch = if extra == "glas" then 0.55 else 0, pbr = bild >= 0, bild = if bild >= 0 then bild else nil,
			art = if art ~= "" then art else nil, seite = seite, nr = nr,
			gelenk = CFrame.fromMatrix(Vector3.new(g[1], g[2], g[3]), Vector3.new(g[4], g[5], g[6]), Vector3.new(g[7], g[8], g[9]), Vector3.new(g[10], g[11], g[12])),
		})
		if pause then
			pause()
		end
	end
	for _, l in kopf.lichter do
		table.insert(s, {
			teil = l[1], netz = G.quader(EINS, Vector3.new(l[5][1], l[5][2], l[5][3])), farbe = l[6], stoff = "Neon", glanz = 0, durch = 0, pbr = false,
			art = "licht", nr = l[2], seite = l[3], gelenk = CFrame.new(l[4][1], l[4][2], l[4][3]),
		})
	end
	-- Unschaerfescheibe des laufenden Propellers
	if d.propeller then
		local da: { [number]: boolean } = {}
		for _, x in table.clone(s) do
			if x.art == "propeller" and not da[x.nr] then
				da[x.nr] = true
				local r = d.motoren[x.nr].d / 2
				table.insert(s, {
					teil = x.teil, netz = G.drehen({ { -0.01, r * 0.1 }, { -0.01, r } }, 32), farbe = { 0.55, 0.55, 0.57 }, stoff = "SmoothPlastic", glanz = 0, durch = 0.82, pbr = false,
					art = "scheibe", nr = x.nr, seite = 0, gelenk = x.gelenk,
				})
			end
		end
	end
	if not kopf.fahrwerk then
		for _, x in FlugzeugForm.fahrwerk(d) do
			table.insert(s, x)
		end
	end
	return s
end

return M
