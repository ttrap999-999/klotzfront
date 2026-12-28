// Fliegt die drei Flugzeuge mit dem echten JSBSim und denselben Reglern wie im Spiel.
#include "HwAutopilot.h"
#include "HwGame.h"
#include "HwWeather.h"
#include "pruefen.h"
#include <functional>
using namespace hw;

static std::string g_daten;
static AirportDb g_db;

struct Flug
{
	FlightModel f;
	const AircraftSpec& a;
	Controls c;
	explicit Flug(const std::string& id) : a(FindAircraft(id))
	{
		std::string e;
		if (!f.Load(g_daten, a, &e)) { std::printf("%s\n", e.c_str()); std::exit(2); }
	}
	void Start(double agl, double ias, double hdg = 90, double last = 0)
	{
		StartConditions s;
		s.pos = {50, 8}; s.terrainM = 150; s.altAglM = agl; s.iasKt = ias; s.headingDeg = hdg; s.payloadKg = last;
		c.gearDown = agl < 1;
		c.throttle = agl < 1 ? 0 : 0.6;
		f.SetControls(c);
		f.Reset(s);
	}
	/** Rechnet mit absichtlich ungleichmaessiger Bildrate. */
	bool Lauf(double sek, const std::function<bool(const FlightState&)>& jeBild)
	{
		static const double bild[] = {1 / 60.0, 1 / 47.0, 1 / 75.0, 1 / 31.0};
		int i = 0;
		for (double t = 0; t < sek;)
		{
			const double dt = bild[i++ & 3];
			t += dt;
			if (!jeBild(f.State())) return true;
			f.SetControls(c);
			if (!f.Advance(dt)) return false;
		}
		return true;
	}
};

static void StartUndSteigen(const std::string& id)
{
	Flug x(id);
	x.Start(0, 0, 90, x.a.payloadKg);
	BeginnerAssist hilfe;
	hilfe.Reset(x.f.State());
	x.f.controlFilter = [&](const FlightState& s, const Controls& p, double dt) { return hilfe.Update(s, p, x.a, dt); };
	x.c.brakeLeft = x.c.brakeRight = 1;
	x.Lauf(4, [&](const FlightState&) { return true; });
	x.c.brakeLeft = x.c.brakeRight = 0;
	Pruefe(x.f.State().gsKt < 1 && std::fabs(x.f.State().aglM) < 0.15, (id + ": steht ruhig am Boden (m)").c_str(), x.f.State().aglM);
	double abheben = -1, t50 = -1;
	const LatLon p0 = x.f.State().pos;
	const bool heil = x.Lauf(90, [&](const FlightState& s) {
		x.c.throttle = 1;
		x.c.rudder = s.onGround ? Clamp(AngleDiff(90, s.headingDeg) * 0.08 - s.rDeg * 0.05, -1, 1) : 0;
		x.c.elevator = s.iasKt > x.a.vr ? (s.pitchDeg < (x.a.power == PowerKind::Jet ? 9 : 7) ? 0.6 : 0) : 0;
		if (!s.onGround && abheben < 0) abheben = DistanceM(p0, s.pos);
		if (s.aglM > 30) x.c.gearDown = false;
		if (s.aglM > 50 && t50 < 0) t50 = s.timeS;
		return true;
	});
	const auto& s = x.f.State();
	Pruefe(heil && abheben > 100 && abheben < 1500, (id + ": Startstrecke mit voller Zuladung (m)").c_str(), abheben);
	Pruefe(s.aglM > 250 && std::fabs(s.rollDeg) < 5, (id + ": Hoehe nach 90 s (m)").c_str(), s.aglM);
}

static void AutopilotTest(const std::string& id)
{
	Flug x(id);
	x.Start(1000, x.a.vCruise * 0.95, 80);
	Autopilot ap;
	ap.Reset(x.f.State());
	x.f.controlFilter = [&](const FlightState& s, const Controls& p, double dt) { return ap.Update(s, p, x.a, dt); };
	Atmosphere at;
	at.windFromDeg = 200; at.windKt = 15; at.turbulence = 0.15;
	x.f.SetAtmosphere(at);
	ap.Engage(x.f.State(), true);
	const double z0 = x.f.State().altM;
	ap.targets.altitudeM = z0 + 300;
	ap.targets.headingDeg = 230;
	ap.targets.speedKt = x.a.vCruise * 0.85;
	x.Lauf(180, [](const FlightState&) { return true; });
	double eAlt = 0, eHdg = 0, eSpd = 0, gMax = 0;
	const bool heil = x.Lauf(60, [&](const FlightState& s) {
		eAlt = std::fmax(eAlt, std::fabs(s.altM - z0 - 300)); eHdg = std::fmax(eHdg, std::fabs(AngleDiff(230, s.headingDeg)));
		eSpd = std::fmax(eSpd, std::fabs(s.iasKt - x.a.vCruise * 0.85)); gMax = std::fmax(gMax, std::fabs(s.nz - 1));
		return true;
	});
	Pruefe(heil && eAlt < 25, (id + ": Autopilot Hoehenfehler (m)").c_str(), eAlt);
	Pruefe(eHdg < 5, (id + ": Autopilot Kursfehler (Grad)").c_str(), eHdg);
	Pruefe(eSpd < 9, (id + ": Autopilot Fahrtfehler (kt)").c_str(), eSpd);
	// Sinkflug zurueck
	ap.targets.altitudeM = z0;
	double lo = 1e9;
	x.Lauf(200, [&](const FlightState& s) { lo = std::fmin(lo, s.altM); return true; });
	Pruefe(std::fabs(x.f.State().altM - z0) < 25 && lo > z0 - 40, (id + ": Autopilot Sinkflug, tiefster Punkt (m)").c_str(), lo - z0);
}

static void AbrissTest(const std::string& id)
{
	Flug x(id);
	x.Start(2000, x.a.vClimb * 1.1);
	double vMin = 999, vAbriss = -1, anstell = 0;
	// Realismus-Modus: Leerlauf, Hoehe halten bis die Stroemung abreisst
	double trimm = 0;
	bool heil = x.Lauf(120, [&](const FlightState& s) {
		x.c.throttle = 0;
		trimm = Clamp(trimm + (-s.vsFpm / 600.0 - s.qDeg * 0.08) * 0.02, -1, 1);
		x.c.elevator = trimm;
		x.c.aileron = Clamp(-s.rollDeg * 0.02 - s.pDeg * 0.01, -1, 1);
		vMin = std::fmin(vMin, s.iasKt);
		if (s.stalled && vAbriss < 0) { vAbriss = s.iasKt; anstell = s.alphaDeg; return false; }
		return true;
	});
	Pruefe(heil && vAbriss > 0, (id + ": Stroemungsabriss bei (kt)").c_str(), vAbriss);
	Pruefe(std::fabs(vAbriss - x.a.vs1) < x.a.vs1 * 0.14, (id + ": passt zur angegebenen Abrissfahrt (kt)").c_str(), x.a.vs1);
	(void)anstell;
	// weiterziehen: Hoehenverlust, dann Ausleiten
	const double z = x.f.State().altM;
	x.Lauf(5, [&](const FlightState&) { x.c.elevator = 1; x.c.aileron = 0; return true; });
	Pruefe(x.f.State().vsFpm < -500, (id + ": sackt nach Abriss durch (ft/min)").c_str(), x.f.State().vsFpm);
	heil = x.Lauf(25, [&](const FlightState& s) {
		const bool langsam = s.stalled || s.iasKt < x.a.vClimb * 0.95;
		x.c.throttle = 1;
		x.c.elevator = Clamp((langsam ? -8 - s.pitchDeg : 4 - s.pitchDeg) * 0.03 - s.qDeg * 0.02, -0.6, 0.6);
		x.c.aileron = Clamp(-s.rollDeg * 0.02 - s.pDeg * 0.01, -1, 1);
		x.c.rudder = Clamp(-s.rDeg * 0.05, -1, 1);
		return true;
	});
	const auto& s = x.f.State();
	Pruefe(heil && !s.stalled && std::fabs(s.rollDeg) < 15 && s.iasKt > x.a.vs1 * 1.2, (id + ": Abriss ausgeleitet, Hoehenverlust (m)").c_str(), z - s.altM);
}

static void EinsteigerTest(const std::string& id)
{
	Flug x(id);
	x.Start(1500, x.a.vClimb * 1.2);
	BeginnerAssist h;
	h.Reset(x.f.State());
	x.f.controlFilter = [&](const FlightState& s, const Controls& p, double dt) { return h.Update(s, p, x.a, dt); };
	double bank = 0;
	int abriss = 0;
	const bool heil = x.Lauf(90, [&](const FlightState& s) {
		x.c.throttle = 0; // schlimmster Fall: Leerlauf und voll gezogen, dazu volles Querruder
		x.c.elevator = 1;
		x.c.aileron = std::sin(s.timeS * 0.3) > 0 ? 1 : -1;
		bank = std::fmax(bank, std::fabs(s.rollDeg));
		abriss += s.stalled;
		return true;
	});
	Pruefe(heil && abriss == 0, (id + ": Einsteiger-Modus verhindert Abriss (Bilder im Abriss)").c_str(), abriss);
	Pruefe(bank < 55, (id + ": Einsteiger-Modus begrenzt Schraeglage (Grad)").c_str(), bank);
	x.Lauf(10, [&](const FlightState&) { x.c.elevator = 0; x.c.aileron = 0; x.c.throttle = 0.6; return true; });
	Pruefe(std::fabs(x.f.State().rollDeg) < 5, (id + ": richtet sich losgelassen auf (Grad)").c_str(), x.f.State().rollDeg);
}

/** Anflug auf eine echte Bahn mit Steuerhilfe, Seitenwind und Turbulenz, dann Bewertung. */
static void Landung(const std::string& id, const char* platz, double seitenwind)
{
	Flug x(id);
	const Airport& ap = g_db.Airports()[static_cast<size_t>(g_db.FindByIdent(platz))];
	const Runway& r = g_db.RunwayOf(ap, g_db.LongestRunway(ap));
	const double brg = r.HeadingA(), ziel = r.displacedAM + 200;
	const double gw = x.a.power == PowerKind::None ? 4.0 : 3.0; // Gleitweg
	const double weg = x.a.power == PowerKind::Jet ? 6000 : 3500;
	const LatLon aufsetz = Destination(r.a, brg, ziel);
	StartConditions s0;
	s0.pos = Destination(aufsetz, brg + 180, weg);
	s0.terrainM = ap.elevM; s0.altAglM = weg * std::tan(gw * kDegToRad); s0.headingDeg = brg; s0.iasKt = x.a.vApp * 1.05;
	x.c.gearDown = true; x.c.flaps = 1; x.c.throttle = 0.4;
	x.f.SetControls(x.c);
	x.f.Reset(s0);
	Atmosphere at;
	at.windFromDeg = brg + 90; at.windKt = seitenwind; at.turbulence = 0.1; at.fieldElevationM = ap.elevM;
	x.f.SetAtmosphere(at);
	BeginnerAssist h;
	h.Reset(x.f.State());
	x.f.controlFilter = [&](const FlightState& s, const Controls& p, double dt) { return h.Update(s, p, x.a, dt); };
	double gas = 0.35;
	const bool heil = x.Lauf(400, [&](const FlightState& s) {
		const Vec2 v = ToLocal(aufsetz, s.pos);
		const double br = brg * kDegToRad, laengs = v.x * std::sin(br) + v.y * std::cos(br), quer = v.x * std::cos(br) - v.y * std::sin(br);
		const double spur = std::atan2(s.velEastMs, s.velNorthMs) * kRadToDeg;
		if (!s.onGround)
		{
			// Pilot in Reinform: Kurs ueber Grund zur Mittellinie, Sinkrate zum Gleitweg
			const double sollSpur = brg - Clamp(quer * 0.12, -25, 25);
			x.c.aileron = Clamp(AngleDiff(sollSpur, spur) * 0.06, -1, 1);
			const double sollH = std::fmax(0, -laengs) * std::tan(gw * kDegToRad);
			const double abfang = x.a.power == PowerKind::Jet ? 9 : 5;
			double sollVs = -s.gsKt * 101.27 * std::tan(gw * kDegToRad) + Clamp((sollH - s.aglM) * 25, -400, 400);
			if (s.aglM < abfang) sollVs = -60 - s.aglM / abfang * 260;
			const double jeGrad = std::fmax(s.gsKt, 20) * 1.7675; // ft/min je Grad Bahnwinkel
			x.c.elevator = Clamp((sollVs - s.vsFpm) / jeGrad * (s.aglM < abfang ? 0.22 : 0.11), -1, 1);
			if (x.a.power != PowerKind::None)
			{
				gas = Clamp(gas + (x.a.vApp - s.iasKt) * 0.0008, 0, 1);
				x.c.throttle = s.aglM < abfang ? 0 : Clamp(gas + (x.a.vApp - s.iasKt) * 0.03, 0, 1);
			}
			else x.c.spoiler = s.aglM < abfang ? 0.3 : Clamp(0.45 + (s.aglM - sollH) * 0.05 + (s.iasKt - x.a.vApp) * 0.04, 0, 1);
			x.c.rudder = s.aglM < 4 ? Clamp(AngleDiff(brg, s.headingDeg) * 0.06, -1, 1) : 0;
		}
		else
		{
			x.c.throttle = 0; x.c.elevator = 0; x.c.spoiler = 1; x.c.aileron = 0;
			x.c.rudder = Clamp((AngleDiff(brg, s.headingDeg) - quer * 0.8) * 0.05 - s.rDeg * 0.05, -1, 1);
			x.c.brakeLeft = x.c.brakeRight = 0.5;
			if (s.gsKt < 1) return false;
		}
		return true;
	});
	const auto b = RateLanding(x.f.LastTouchdown(), x.a, g_db, &ap);
	if (!heil) std::printf("        %s\n", x.f.CrashReason().c_str());
	std::printf("        %s in %s: Bahn %s, %.0f ft/min, Mitte %.1f m, %.0f m nach der Schwelle, %d Punkte (%s)\n", x.a.name.c_str(), platz, b.runway.c_str(), b.sinkFpm, b.centerlineM, b.distanceM, b.points, b.grade.c_str());
	Pruefe(heil && b.valid && b.onRunway && x.f.State().gsKt < 2, (id + ": landet und haelt auf der Bahn, Punkte").c_str(), b.points);
	Pruefe(b.points >= 60, (id + ": Landung mindestens 'Gut'").c_str(), b.points);
}

static void Verschiedenes()
{
	{ // Gleitzahl des Segelflugzeugs
		Flug x("stillwind");
		x.Start(1000, 55);
		BeginnerAssist h;
		h.Reset(x.f.State());
		x.f.controlFilter = [&](const FlightState& s, const Controls& p, double dt) { return h.Update(s, p, x.a, dt); };
		x.Lauf(60, [&](const FlightState& s) { x.c.elevator = Clamp((s.iasKt - 55) * 0.05, -0.5, 0.5); return true; });
		const double z = x.f.State().altM; const LatLon p = x.f.State().pos;
		x.Lauf(60, [&](const FlightState& s) { x.c.elevator = Clamp((s.iasKt - 55) * 0.05, -0.5, 0.5); return true; });
		const double gz = DistanceM(p, x.f.State().pos) / (z - x.f.State().altM);
		Pruefe(gz > 28 && gz < 45, "stillwind: Gleitzahl", gz);
		Atmosphere at; at.verticalMs = 3; x.f.SetAtmosphere(at);
		const double z2 = x.f.State().altM;
		x.Lauf(30, [&](const FlightState& s) { x.c.elevator = Clamp((s.iasKt - 55) * 0.05, -0.5, 0.5); return true; });
		Pruefe(x.f.State().altM > z2 + 25, "stillwind: steigt in 3 m/s Aufwind (m)", x.f.State().altM - z2);
	}
	for (const char* id : {"wolkenreiter", "blitzfalk"})
	{ // Triebwerk aus und wieder an, so wie es die Cockpitschalter tun
		Flug x(id);
		x.Start(0, 0);
		x.c.brakeLeft = x.c.brakeRight = 1;
		x.Lauf(2, [](const FlightState&) { return true; });
		Pruefe(x.f.State().engineRunning, (std::string(id) + ": Triebwerk laeuft nach Start").c_str());
		x.c.ignition = false; x.c.fuelValve = false;
		x.Lauf(25, [](const FlightState&) { return true; });
		Pruefe(!x.f.State().engineRunning, (std::string(id) + ": Triebwerk laesst sich abstellen").c_str());
		const bool jet = x.a.power == PowerKind::Jet;
		x.c.ignition = !jet; x.c.fuelValve = !jet; x.c.starter = true; x.c.throttle = 0.1;
		x.Lauf(jet ? 12 : 0.1, [](const FlightState&) { return true; });
		x.c.ignition = x.c.fuelValve = true;
		x.Lauf(40, [&](const FlightState& s) { if (s.engineRunning) x.c.starter = false; return true; });
		Pruefe(x.f.State().engineRunning, (std::string(id) + ": Anlassen aus dem Stand").c_str(), x.f.State().rpm + x.f.State().n1);
	}
	{ // Mission 1 vollstaendig
		Flug x("wolkenreiter");
		x.Start(0, 0);
		MissionRunner m;
		m.Start(*FindMission("schule1"), g_db, x.f.State());
		BeginnerAssist h;
		h.Reset(x.f.State());
		x.f.controlFilter = [&](const FlightState& s, const Controls& p, double dt) { return h.Update(s, p, x.a, dt); };
		x.Lauf(180, [&](const FlightState& s) {
			x.c.throttle = 1;
			x.c.elevator = s.iasKt > 57 && s.pitchDeg < 7 ? 0.6 : 0;
			x.c.rudder = s.onGround ? Clamp(AngleDiff(90, s.headingDeg) * 0.08 - s.rDeg * 0.05, -1, 1) : 0;
			m.Update(s, g_db, 1 / 50.0);
			return m.Status() == MissionStatus::Running;
		});
		Pruefe(m.Status() == MissionStatus::Success, "Flugschule 1 bestanden, Schritte", m.StepIndex());
	}
	{ // Absturz wird erkannt
		Flug x("wolkenreiter");
		x.Start(200, 90);
		const bool heil = x.Lauf(60, [&](const FlightState&) { x.c.elevator = -0.5; x.c.throttle = 1; return true; });
		Pruefe(!heil && x.f.State().crashed && !x.f.CrashReason().empty(), "Absturz wird erkannt");
		StartConditions s;
		s.pos = {50, 8}; s.terrainM = 150;
		x.c = Controls();
		x.f.SetControls(x.c);
		Pruefe(x.f.Reset(s) && !x.f.State().crashed && x.f.Advance(0.1), "Neustart nach Absturz");
	}
}

/** Die sichtbaren Ruder muessen sich richtig herum bewegen (HimFlugzeug::Bewegen verlaesst sich darauf). */
static void Ruderrichtung(const char* id)
{
	Flug x(id);
	x.Start(1500, FindAircraft(id).vCruise);
	x.Lauf(1.0, [&](const FlightState&) { x.c = Controls(); x.c.throttle = 0.6; x.c.aileron = 0.3; x.c.elevator = 0.2; x.c.rudder = 0.3; return true; });
	const FlightState& z = x.f.State();
	Pruefe(z.aileronPos > 1, "Rollen rechts: linkes Querruder nach unten");
	Pruefe(z.elevatorPos < -1, "Ziehen: Hoehenruder nach oben");
	Pruefe(z.rudderPos < -1, "Seitenruder rechts: Vorzeichen");
	Pruefe(z.pDeg > 1, "Rollt nach rechts");
}

/** Zweites Argument waehlt den Teil: wolkenreiter, stillwind, blitzfalk oder verschiedenes (ohne = alles). */
int main(int argc, char** argv)
{
	g_daten = argv[1];
	g_db.Load(Datei(g_daten + "/flughaefen.txt"));
	const std::string teil = argc > 2 ? argv[2] : "";
	const auto an = [&](const char* t) { return teil.empty() || teil == t; };
	for (const char* id : {"wolkenreiter", "stillwind", "blitzfalk"})
	{
		if (!an(id)) continue;
		if (FindAircraft(id).power != PowerKind::None) { StartUndSteigen(id); AutopilotTest(id); }
		AbrissTest(id);
		EinsteigerTest(id);
		Ruderrichtung(id);
	}
	if (an("wolkenreiter")) Landung("wolkenreiter", "EDNY", 6);
	if (an("stillwind")) Landung("stillwind", "EDGS", 3);
	if (an("blitzfalk")) Landung("blitzfalk", "EDDS", 8);
	if (an("verschiedenes")) Verschiedenes();
	return Ergebnis();
}
