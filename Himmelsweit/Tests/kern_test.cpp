#include "HwAudio.h"
#include "HwGame.h"
#include "HwMesh.h"
#include "HwWeather.h"
#include "pruefen.h"
#include <set>
using namespace hw;

int main(int, char** argv)
{
	const std::string daten = argv[1];
	// --- Geometrie auf der Erde
	const LatLon ber{52.52, 13.405}, muc{48.137, 11.575};
	Pruefe(std::fabs(DistanceM(ber, muc) - 504000) < 3000, "Entfernung Berlin-Muenchen (km)", DistanceM(ber, muc) / 1000);
	const LatLon d = Destination(ber, 90, 10000);
	Pruefe(std::fabs(DistanceM(ber, d) - 10000) < 1 && std::fabs(BearingDeg(ber, d) - 90) < 0.1, "Zielpunkt 10 km Ost");
	const LatLon back = FromLocal(muc, ToLocal(muc, {48.2, 11.7}));
	Pruefe(std::fabs(back.lat - 48.2) < 1e-9 && std::fabs(back.lon - 11.7) < 1e-9, "Lokale Koordinaten hin und zurueck");
	Pruefe(std::fabs(AngleDiff(10, 350) - 20) < 1e-9 && std::fabs(AngleDiff(350, 10) + 20) < 1e-9, "Winkeldifferenz ueber Nord");
	const LatLon dl = Destination({0, 179.95}, 90, 20000);
	Pruefe(dl.lon < -179.8 && std::fabs(ToLocal({0, 179.95}, dl).x - 20000) < 100, "Datumsgrenze");

	// --- Flughaefen
	AirportDb db;
	Pruefe(db.Load(Datei(daten + "/flughaefen.txt")), "Flughafendaten geladen", static_cast<double>(db.Airports().size()));
	Pruefe(db.Airports().size() > 10000, "mehr als 10000 Flughaefen");
	std::set<std::string> ids;
	for (const auto& a : db.Airports()) ids.insert(a.ident);
	Pruefe(ids.size() == db.Airports().size(), "Kennungen eindeutig");
	const int fra = db.FindByIdent("EDDF");
	Pruefe(fra >= 0 && db.Airports()[static_cast<size_t>(fra)].runwayCount == 4, "Frankfurt hat 4 Bahnen");
	Pruefe(db.Nearest({50.03, 8.56}, 20000, 'L') == fra, "Naechster Grossflughafen bei Frankfurt");
	Pruefe(!db.InRange({-17.0, 179.99}, 300000).empty(), "Umkreissuche ueber die Datumsgrenze");
	auto s = db.Search("münchen", 5);
	auto s2 = db.Search("munich", 5);
	Pruefe(!s2.empty() && db.Airports()[static_cast<size_t>(s2[0])].ident == "EDDM", "Suche 'munich'");
	Pruefe(!db.Search("KÖLN", 5).empty() && db.Airports()[static_cast<size_t>(db.Search("KÖLN", 5)[0])].ident == "EDDK", "Suche mit Umlaut, gross/klein");
	Pruefe(db.Search("eddf", 1).at(0) == fra, "Suche nach Kennung");

	// --- Gelaende glaetten: schiefer, welliger Hang mit Ausreissern und Luecken
	for (const char* id : {"EDDF", "EDGS", "LOWI", "EDNY"})
	{
		const Airport& a = db.Airports()[static_cast<size_t>(db.FindByIdent(id))];
		AirfieldTerrain t;
		t.Build(db, a);
		const auto pts = t.SamplePoints();
		std::vector<double> h;
		const auto boden = [&](LatLon p) { const Vec2 v = ToLocal(a.pos, p); return 300 + 0.006 * v.x - 0.004 * v.y + 4 * std::sin(v.x / 130) * std::cos(v.y / 90); };
		for (size_t i = 0; i < pts.size(); ++i) h.push_back(i % 97 == 0 ? NAN : i % 53 == 0 ? boden(pts[i]) + 45 : boden(pts[i]));
		t.SetSamples(h);
		double maxStep = 0, maxDiff = 0;
		bool inside = true;
		for (int i = 0; i < a.runwayCount; ++i)
		{
			const Runway& r = db.RunwayOf(a, i);
			const double len = r.LengthM(), brg = r.HeadingA();
			double prev = 0;
			for (double x = -50; x <= len + 50; x += 10)
			{
				const LatLon p = Destination(r.a, x < 0 ? brg + 180 : brg, std::fabs(x));
				double z = 0;
				inside = inside && t.HeightAt(p, z);
				if (x > -50) maxStep = std::fmax(maxStep, std::fabs(z - prev));
				prev = z;
				maxDiff = std::fmax(maxDiff, std::fabs(z - boden(p)));
			}
		}
		std::printf("        %s: %zu Messpunkte, Abweichung vom Gelaende max %.1f m\n", id, pts.size(), maxDiff);
		Pruefe(inside && maxStep <= 0.16, "Bahn eben (Stufe je 10 m)", maxStep);
		// Uebergang: am Aussenrand muss die Hoehe exakt dem Gelaende entsprechen
		double rand = 0;
		for (const auto& q : t.Patches())
			for (int u = 0; u < q.nAlong; ++u)
				if (t.BlendAt(q.grid[static_cast<size_t>(u * q.nAcross)]) >= 1)
					rand = std::fmax(rand, std::fabs(q.height[static_cast<size_t>(u * q.nAcross)] - q.terrain[static_cast<size_t>(u * q.nAcross)]));
		Pruefe(rand < 1e-9, "Rand schliesst ohne Stufe an");
	}
	bool endB = false;
	const Airport& ny = db.Airports()[static_cast<size_t>(db.FindByIdent("EDNY"))];
	BestRunway(db, ny, 240, 20, endB);
	Pruefe(endB, "Bahnwahl gegen den Wind (240 Grad -> Bahn 24)");
	Pruefe(PapiWhite(3.0) == 2 && PapiWhite(2.0) == 0 && PapiWhite(4.0) == 4, "PAPI");
	Pruefe(BuildLights(db.RunwayOf(ny, 0), ny.pos).size() > 80 && BuildMarkings(db.RunwayOf(ny, 0)).size() > 20, "Befeuerung und Markierungen");

	// --- Wetter
	WeatherReport r;
	const std::string js = R"({"utc_offset_seconds":3600,"current_units":{"temperature_2m":"C","wind_speed_10m":"kn"},"current":{"time":"2026-12-28T10:00","temperature_2m":-2.5,"dew_point_2m":-4.0,"precipitation":0.80,"weather_code":73,"cloud_cover":100,"pressure_msl":1003.2,"wind_speed_10m":12.4,"wind_direction_10m":310,"wind_gusts_10m":24.1,"visibility":1800.00}})";
	Pruefe(ParseOpenMeteo(js, r) && r.temperatureC == -2.5 && r.windFromDeg == 310 && r.code == 73 && r.utcOffsetH == 1, "Wetterantwort gelesen");
	const auto w = Interpret(r);
	Pruefe(w.snow > 0 && w.rain == 0 && w.text.find("Schnee") != std::string::npos, "Schneefall erkannt");
	WeatherReport unv = r;
	Pruefe(!ParseOpenMeteo("{\"error\":true}", unv) && !ParseOpenMeteo("", unv) && !ParseOpenMeteo("{\"current\":{\"temperature_2m\":null}}", unv) && unv.code == 73, "Fehlerantworten aendern nichts");
	Pruefe(Interpret(MakePreset(WeatherPreset::Storm)).thunder && Interpret(MakePreset(WeatherPreset::Rain)).rain > 0.2 && Interpret(MakePreset(WeatherPreset::Clear)).text == "Klar", "Wettervorlagen");
	double upMax = -9, upMin = 9;
	const auto fair = MakePreset(WeatherPreset::Fair);
	for (int i = 0; i < 4000; ++i)
	{
		const auto at = AtmosphereAt(fair, Interpret(fair), 600, 100, {48 + i * 0.0001, 11}, 0, 45);
		upMax = std::fmax(upMax, at.verticalMs); upMin = std::fmin(upMin, at.verticalMs);
	}
	Pruefe(upMax > 1 && upMax < 6 && upMin < 0, "Thermik: staerkster Aufwind (m/s)", upMax);

	// --- Sonne: 21.06.2026 12:00 UTC in Greenwich: 62 Grad; 28.12. Mitternacht: unter dem Horizont
	auto sun = ComputeSun(1782043200, {51.4779, 0});
	Pruefe(std::fabs(sun.elevationDeg - 61.95) < 0.3 && std::fabs(sun.azimuthDeg - 179) < 2.5, "Sonnenstand Mittsommer", sun.elevationDeg);
	Pruefe(ComputeSun(1798416000, {51, 7}).elevationDeg < -50, "Mitternacht im Dezember");

	// --- Landebewertung
	const Runway& rw = db.RunwayOf(ny, 0);
	Touchdown td;
	td.valid = true; td.vsFpm = -90; td.iasKt = 57; td.headingDeg = rw.HeadingA();
	td.pos = Destination(rw.a, rw.HeadingA(), rw.displacedAM + 300);
	const auto& w1 = FindAircraft("wolkenreiter");
	auto ls = RateLanding(td, w1, db, &ny);
	Pruefe(ls.stars == 5 && ls.onRunway && ls.runway == "06" && std::fabs(ls.distanceM - 300) < 3, "Perfekte Landung = 5 Sterne", ls.points);
	td.vsFpm = -520; td.rollDeg = 7; td.pos = Destination(rw.a, rw.HeadingA() + 90, 200);
	ls = RateLanding(td, w1, db, &ny);
	Pruefe(ls.stars <= 1 && !ls.onRunway, "Harte Landung neben der Bahn", ls.points);

	// --- Missionen: alle Orte vorhanden, Abhaengigkeiten gueltig, Lizenzkette erreichbar
	bool ok = true;
	for (const auto& m : AllMissions())
	{
		if (db.FindByIdent(m.start) < 0) { ok = false; std::printf("        Start fehlt: %s\n", m.start.c_str()); }
		for (const auto& st : m.steps)
			if (st.kind == StepKind::LandAt && db.FindByIdent(st.dest) < 0) { ok = false; std::printf("        Ziel fehlt: %s\n", st.dest.c_str()); }
		if (!m.requires_.empty() && !FindMission(m.requires_)) ok = false;
		if (FindAircraft(m.aircraft).id != m.aircraft) ok = false;
		if (FindAircraft(m.aircraft).payloadKg < m.payloadKg) { ok = false; std::printf("        zu schwer: %s\n", m.id.c_str()); }
	}
	Pruefe(ok, "Alle Missionen pruefbar", static_cast<double>(AllMissions().size()));
	CareerData c;
	int runden = 0;
	LandingScore gut; gut.valid = true; gut.points = 80;
	for (; runden < 400 && c.ownedAircraft.size() < 3; ++runden)
	{
		bool neu = false;
		for (const auto& m : AllMissions())
			if (!HasCompleted(c, m.id) && WhyLocked(c, m).empty()) { ApplySuccess(c, m, gut); neu = true; break; }
		if (!neu) ApplySuccess(c, MakeCargoJob(db, fra, static_cast<unsigned>(runden), w1), gut);
		for (const auto& a : AllAircraft()) TryBuy(c, a);
	}
	Pruefe(c.ownedAircraft.size() == 3 && c.license == 2, "Karriere bis zum Jet spielbar (Missionen)", runden);
	Pruefe(runden > 15 && runden < 150, "Karrieredauer angemessen");
	Pruefe(!WhyLocked(CareerData(), *FindMission("rettung3")).empty(), "Sperren greifen");
	bool jobs = true;
	for (unsigned i = 0; i < 50; ++i)
	{
		const auto m = MakeCargoJob(db, fra, i, w1);
		const double km = DistanceM(db.Airports()[static_cast<size_t>(fra)].pos, db.Airports()[static_cast<size_t>(db.FindByIdent(m.steps.back().dest))].pos) / 1000;
		jobs = jobs && km >= 40 && km <= 200 && m.reward > 200 && m.payloadKg <= w1.payloadKg;
	}
	Pruefe(jobs, "50 Frachtauftraege plausibel");

	// --- Ton
	for (const auto& a : AllAircraft())
	{
		FlightSynth syn;
		AudioInput in;
		in.power = a.power; in.engineRunning = true; in.rpm = 2400; in.n1 = 90; in.throttle = 0.9; in.iasKt = a.vCruise; in.vneKt = a.vne;
		in.stallWarning = in.gearWarning = true; in.rain = 1; in.groundRoll = 1;
		syn.SetInput(in);
		std::vector<float> buf(96000);
		syn.Render(buf.data(), 96000);
		double sum = 0, peak = 0;
		for (size_t i = 48000; i < buf.size(); ++i) { sum += buf[i] * buf[i]; peak = std::fmax(peak, std::fabs(buf[i])); }
		const double rms = std::sqrt(sum / 48000);
		Pruefe(rms > 0.02 && peak <= 1.0 && std::isfinite(sum), ("Klang " + a.id + " (Pegel)").c_str(), rms);
	}
	bool ui = true;
	for (int i = 0; i <= static_cast<int>(UiSound::GearMove); ++i)
	{
		const auto b = RenderUiSound(static_cast<UiSound>(i));
		double p = 0;
		for (float v : b) p = std::fmax(p, std::fabs(v));
		ui = ui && p > 0.03 && p <= 1 && std::fabs(b.back()) < 0.02;
	}
	Pruefe(ui, "Kurztoene hoerbar und ohne Knacken am Ende");

	// --- Geometrie der Flugzeuge
	for (const auto& a : AllAircraft())
	{
		bool gut2 = true;
		size_t tris = 0;
		for (const auto& p : BuildAircraftMesh(a))
		{
			gut2 = gut2 && p.vertices.size() == p.normals.size() && !p.indices.empty();
			for (size_t i = 0; i + 2 < p.indices.size(); i += 3, ++tris)
			{
				const auto& A = p.vertices[static_cast<size_t>(p.indices[i])];
				const auto& B = p.vertices[static_cast<size_t>(p.indices[i + 1])];
				const auto& C = p.vertices[static_cast<size_t>(p.indices[i + 2])];
				gut2 = gut2 && std::isfinite(A.x + B.y + C.z);
			}
		}
		Pruefe(gut2, ("Modell " + a.id + " (Dreiecke)").c_str(), static_cast<double>(tris));
	}
	Pruefe(ShapeAxis(0.05, 0.1, 0.5, false) == 0 && ShapeAxis(-1, 0.1, 0.5, false) == -1 && ShapeAxis(1, 0.1, 1, true) == -1, "Achsenkennlinie");
	return Ergebnis();
}
