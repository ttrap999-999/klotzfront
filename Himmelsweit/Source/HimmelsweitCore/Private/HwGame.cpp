#include "HwGame.h"
#include <algorithm>
#include <cmath>
#include <cstdio>

namespace hw
{
// ---- Landebewertung ---------------------------------------------------------------------
LandingScore RateLanding(const Touchdown& t, const AircraftSpec& a, const AirportDb& db, const Airport* ap)
{
	LandingScore r;
	if (!t.valid) return r;
	r.valid = true;
	r.sinkFpm = -t.vsFpm;
	r.bankDeg = t.rollDeg;
	r.speedDeltaKt = t.iasKt - a.vApp * 0.88; // Aufsetzen etwas langsamer als Anflug
	r.peakG = t.peakG;
	double pts = 100;
	// Sinkrate: bis 120 ft/min perfekt, ab 600 keine Punkte dafuer
	pts -= 45 * SmoothStep(100, 600, r.sinkFpm);
	pts -= 10 * SmoothStep(2, 10, std::fabs(r.bankDeg));
	pts -= 10 * SmoothStep(8, 30, std::fabs(r.speedDeltaKt));
	if (r.sinkFpm > 400) r.remarks.push_back("Sehr hart aufgesetzt - früher abfangen.");
	else if (r.sinkFpm > 250) r.remarks.push_back("Etwas hart. Kurz vor dem Boden sanfter ziehen.");
	else if (r.sinkFpm < 120) r.remarks.push_back("Butterweich aufgesetzt!");
	if (std::fabs(r.bankDeg) > 4) r.remarks.push_back("Flügel beim Aufsetzen gerade halten.");
	if (r.speedDeltaKt > 12) r.remarks.push_back("Zu schnell. Anfluggeschwindigkeit genauer halten.");
	if (r.speedDeltaKt < -12) r.remarks.push_back("Sehr langsam - Vorsicht vor dem Strömungsabriss.");

	if (ap)
	{
		double bestW = 1e9;
		for (int i = 0; i < ap->runwayCount; ++i)
		{
			const Runway& w = db.RunwayOf(*ap, i);
			const Vec2 b = ToLocal(w.a, w.b), p = ToLocal(w.a, t.pos);
			const double len = std::sqrt(b.x * b.x + b.y * b.y);
			if (len < 1) continue;
			const double along = (p.x * b.x + p.y * b.y) / len, across = (p.x * b.y - p.y * b.x) / len;
			if (along < 0 || along > len || std::fabs(across) > w.widthM / 2 + 2 || std::fabs(across) > bestW) continue;
			bestW = std::fabs(across);
			const bool fromB = std::fabs(AngleDiff(w.HeadingA(), t.headingDeg)) > 90;
			r.onRunway = true;
			r.centerlineM = fromB ? -across : across;
			r.distanceM = fromB ? len - along - w.displacedBM : along - w.displacedAM;
			r.runway = fromB ? w.nameB : w.nameA;
		}
	}
	if (r.onRunway)
	{
		pts -= 15 * SmoothStep(1.5, 12, std::fabs(r.centerlineM));
		pts -= 15 * SmoothStep(450, 1200, r.distanceM);
		if (std::fabs(r.centerlineM) > 5) r.remarks.push_back("Näher an der Mittellinie aufsetzen.");
		if (r.distanceM > 700) r.remarks.push_back("Weit in die Bahn hinein aufgesetzt.");
	}
	else
	{
		pts -= 40;
		r.remarks.push_back("Neben der Bahn gelandet.");
	}
	r.points = static_cast<int>(std::round(Clamp(pts, 0, 100)));
	r.stars = r.points >= 90 ? 5 : r.points >= 75 ? 4 : r.points >= 60 ? 3 : r.points >= 40 ? 2 : r.points >= 20 ? 1 : 0;
	static const char* grades[] = {"Mangelhaft", "Ausreichend", "Befriedigend", "Gut", "Sehr gut", "Hervorragend"};
	r.grade = grades[r.stars];
	return r;
}

// ---- Missionen --------------------------------------------------------------------------
namespace
{
MissionStep S(StepKind k, const char* text, double v = 0, double tol = 0, double hold = 0)
{
	MissionStep s;
	s.kind = k; s.text = text; s.value = v; s.tolerance = tol; s.holdS = hold;
	return s;
}
MissionStep Go(StepKind k, const char* text, LatLon p, double radius, double v = 0, double hold = 0)
{
	MissionStep s = S(k, text, v, 0, hold);
	s.pos = p; s.radiusM = radius;
	return s;
}
MissionStep Land(const char* text, const char* dest)
{
	MissionStep s = S(StepKind::LandAt, text);
	s.dest = dest;
	return s;
}
Mission M(const char* id, MissionType t, const char* title, const char* brief, const char* start, int reward, int xp)
{
	Mission m;
	m.id = id; m.type = t; m.title = title; m.briefing = brief; m.start = start; m.reward = reward; m.xp = xp;
	return m;
}
} // namespace

const std::vector<Mission>& AllMissions()
{
	static const std::vector<Mission> list = [] {
		std::vector<Mission> v;
		using K = StepKind;
		// Flugschule (Siegerland)
		{
			auto m = M("schule1", MissionType::School, "1. Erster Start",
				"Vollgas geben, mit den Seitenrudern auf der Mittellinie bleiben. Bei 55 Knoten sanft ziehen und geradeaus steigen.", "EDGS", 200, 100);
			m.weatherPreset = 0; m.localHour = 10;
			m.steps = {S(K::TakeOff, "Starte und steige auf 50 m über Grund", 50), S(K::ClimbTo, "Steige weiter auf 300 m über Grund", 300)};
			v.push_back(m);
		}
		{
			auto m = M("schule2", MissionType::School, "2. Geradeaus und Kurven",
				"Halte Höhe und Kurs, dann fliege Kurven mit gleichbleibender Schräglage.", "EDGS", 250, 120);
			m.airStartAglM = 600; m.weatherPreset = 0; m.localHour = 11; m.requires_ = "schule1";
			m.steps = {S(K::HoldAltitude, "Halte 600 m Höhe über dem Platz (±40 m) für 20 Sekunden", 600, 40, 20),
				S(K::HoldBank, "Fliege 15 Sekunden mit 30° Schräglage (±8°)", 30, 8, 15),
				S(K::HoldHeading, "Fliege 15 Sekunden genau nach Norden (±6°)", 0, 6, 15)};
			v.push_back(m);
		}
		{
			auto m = M("schule3", MissionType::School, "3. Langsamflug und Strömungsabriss",
				"Gas heraus und Höhe halten, bis die Strömung abreißt. Dann Nase senken, Vollgas, Flügel gerade. Diese Übung läuft im Realismus-Modus.", "EDGS", 350, 180);
			m.airStartAglM = 1200; m.weatherPreset = 0; m.localHour = 11; m.requires_ = "schule2";
			m.steps = {S(K::HoldSpeed, "Halte 65 Knoten (±6) für 10 Sekunden", 65, 6, 10), S(K::Stall, "Ziehe weiter, bis die Strömung abreißt"),
				S(K::Recover, "Nase senken und Vollgas: über 75 Knoten mit geraden Flügeln", 75)};
			v.push_back(m);
		}
		{
			auto m = M("schule4", MissionType::School, "4. Landen",
				"Fliege den Platz an: 65 Knoten, Klappen voll. Die vier Lampen neben der Bahn zeigen den Gleitweg - zwei weiße und zwei rote sind richtig.", "EDDK", 400, 250);
			m.airStartAglM = 350; m.weatherPreset = 0; m.localHour = 10; m.requires_ = "schule3";
			m.steps = {Land("Lande auf dem Flughafen Köln/Bonn und halte an", "EDDK")};
			v.push_back(m);
		}
		{
			auto m = M("schule5", MissionType::School, "5. Überlandflug (Privatpilotenprüfung)",
				"Fliege selbstständig von Siegerland nach Köln/Bonn. Bestehst du, bekommst du deine Privatpilotenlizenz.", "EDGS", 1000, 500);
			m.weatherPreset = 1; m.localHour = 14; m.requires_ = "schule4"; m.grantsLicense = 1;
			m.steps = {S(K::TakeOff, "Starte in Siegerland", 60), Go(K::FlyTo, "Überfliege das Siebengebirge", {50.6650, 7.2480}, 2000),
				Land("Lande in Köln/Bonn und halte an", "EDDK")};
			v.push_back(m);
		}
		{
			auto m = M("schule6", MissionType::School, "6. Schlechtwetter (Berufspilotenprüfung)",
				"Wolken, Regen und Seitenwind. Fliege nach Instrumenten nach Frankfurt.", "EDDK", 4000, 1200);
			m.weatherPreset = 3; m.localHour = 17; m.requires_ = "schule5"; m.requiredLicense = 1; m.grantsLicense = 2;
			m.steps = {S(K::TakeOff, "Starte in Köln/Bonn", 60), S(K::HoldAltitude, "Halte 900 m über dem Startplatz (±60 m) für 60 Sekunden", 900, 60, 60),
				Land("Lande in Frankfurt und halte an", "EDDF")};
			v.push_back(m);
		}
		// Rettung
		{
			auto m = M("rettung1", MissionType::Rescue, "Medikamente für die Insel",
				"Eine Insel ist vom Festland abgeschnitten. Wirf das Paket im Tiefflug über dem Hafen von Norderney ab.", "EDWI", 2500, 400);
			m.timeLimitS = 1800; m.payloadKg = 60; m.weatherPreset = 2; m.localHour = 15; m.requiredLicense = 1;
			m.steps = {S(K::TakeOff, "Starte in Wilhelmshaven", 50), Go(K::LowPass, "Überfliege den Hafen von Norderney unter 150 m", {53.6980, 7.1620}, 700, 150),
				Land("Kehre nach Wilhelmshaven zurück", "EDWI")};
			v.push_back(m);
		}
		{
			auto m = M("rettung2", MissionType::Rescue, "Vermisste Wanderer",
				"Im Karwendel werden Wanderer vermisst. Suche das Tal ab und melde die Position. Vorsicht, hohe Berge!", "LOWI", 3500, 600);
			m.timeLimitS = 2400; m.weatherPreset = 1; m.localHour = 16; m.requiredLicense = 1;
			m.steps = {S(K::TakeOff, "Starte in Innsbruck", 80), Go(K::FlyTo, "Suche bei Seefeld", {47.3300, 11.1880}, 1500),
				Go(K::LowPass, "Rauchzeichen im Hinterautal! Überfliege es unter 400 m Höhe", {47.3920, 11.3300}, 1200, 400), Land("Kehre nach Innsbruck zurück", "LOWI")};
			v.push_back(m);
		}
		{
			auto m = M("rettung3", MissionType::Rescue, "Organtransport bei Nacht",
				"Ein Spenderorgan muss sofort von München nach Stuttgart. Flieg ruhig: über 2 g wird die Ladung beschädigt.", "EDDM", 12000, 1000);
			m.aircraft = "blitzfalk"; m.timeLimitS = 2700; m.payloadKg = 30; m.maxG = 2.0; m.localHour = 23; m.requiredLicense = 2;
			m.steps = {S(K::TakeOff, "Starte in München", 80), Land("Lande in Stuttgart und halte an", "EDDS")};
			v.push_back(m);
		}
		// Fracht
		{
			auto m = M("fracht1", MissionType::Cargo, "Ersatzteile nach Friedrichshafen",
				"200 kg Ersatzteile werden dringend am Bodensee gebraucht.", "EDDS", 2200, 300);
			m.payloadKg = 200; m.requiredLicense = 1; m.timeLimitS = 5400;
			m.steps = {S(K::TakeOff, "Starte in Stuttgart", 60), Land("Lande in Friedrichshafen und halte an", "EDNY")};
			v.push_back(m);
		}
		{
			auto m = M("fracht2", MissionType::Cargo, "Zerbrechliche Ware",
				"Glaskunst für eine Ausstellung in Salzburg. Mehr als 2,2 g und alles ist Scherben.", "EDDM", 3200, 450);
			m.payloadKg = 120; m.maxG = 2.2; m.requiredLicense = 1; m.timeLimitS = 5400;
			m.steps = {S(K::TakeOff, "Starte in München", 60), Land("Lande in Salzburg und halte an", "LOWS")};
			v.push_back(m);
		}
		{
			auto m = M("fracht3", MissionType::Cargo, "Express über die Alpen",
				"Eilfracht von Zürich nach Innsbruck. Im Winter bei Schneefall.", "LSZH", 14000, 900);
			m.aircraft = "blitzfalk"; m.payloadKg = 350; m.weatherPreset = 4; m.localHour = 9; m.requiredLicense = 2; m.timeLimitS = 3000;
			m.steps = {S(K::TakeOff, "Starte in Zürich", 80), Land("Lande in Innsbruck und halte an", "LOWI")};
			v.push_back(m);
		}
		return v;
	}();
	return list;
}

const Mission* FindMission(const std::string& id)
{
	for (const auto& m : AllMissions())
		if (m.id == id) return &m;
	return nullptr;
}

Mission MakeCargoJob(const AirportDb& db, int from, unsigned seed, const AircraftSpec& a)
{
	const Airport& f = db.Airports()[static_cast<size_t>(from)];
	const bool jet = a.power == PowerKind::Jet;
	const double minM = jet ? 120000 : 40000, maxM = jet ? 600000 : 200000, need = jet ? 1500 : 700;
	std::vector<int> options;
	for (int i : db.InRange(f.pos, maxM))
	{
		const Airport& d = db.Airports()[static_cast<size_t>(i)];
		if (i == from || (d.size == 'S' && jet) || DistanceM(f.pos, d.pos) < minM) continue;
		if (db.RunwayOf(d, db.LongestRunway(d)).LengthM() >= need) options.push_back(i);
	}
	Mission m;
	if (options.empty()) return m; // leere Kennung = kein Auftrag moeglich
	const unsigned h = seed * 2654435761u ^ (seed >> 7);
	const Airport& d = db.Airports()[static_cast<size_t>(options[h % options.size()])];
	static const char* goods[] = {"Post", "Ersatzteile", "Laborproben", "Blumen", "Werkzeug", "Messgeräte", "Bücher", "Käse"};
	const double km = DistanceM(f.pos, d.pos) / 1000;
	m.id = "auftrag";
	m.type = MissionType::Cargo;
	m.aircraft = a.id;
	m.start = f.ident;
	m.payloadKg = std::round(a.payloadKg * (0.3 + 0.6 * ((h >> 8) % 100) / 100.0));
	const char* g = goods[(h >> 16) % 8];
	m.title = std::string(g) + " nach " + (d.city.empty() ? d.name : d.city);
	char b[256];
	std::snprintf(b, sizeof b, "%.0f kg %s, Entfernung %.0f km. Startplatz: ", m.payloadKg, g, km);
	m.briefing = std::string(b) + f.name + ". Ziel: " + d.name + " (" + d.ident + ").";
	m.reward = static_cast<int>(std::round((300 + km * (jet ? 22 : 11) * (0.6 + m.payloadKg / a.payloadKg)) / 50) * 50);
	m.xp = static_cast<int>(80 + km * 1.5);
	m.requiredLicense = std::max(1, a.requiredLicense);
	m.timeLimitS = std::round(km / (a.vCruise * 1.852) * 3600 * 1.8 + 900);
	MissionStep t = S(StepKind::TakeOff, "Starte mit der Fracht", 60);
	MissionStep l = Land("", d.ident.c_str());
	l.text = "Lande in " + d.name + " (" + d.ident + ") und halte an";
	m.steps = {t, l};
	return m;
}

void MissionRunner::Start(const Mission& m, const AirportDb& db, const FlightState& s)
{
	mission_ = m;
	step_ = 0;
	hold_ = time_ = overG_ = 0;
	fail_.clear();
	startAlt_ = s.altM - s.aglM;
	(void)db;
	status_ = m.steps.empty() ? MissionStatus::Success : MissionStatus::Running;
}

const MissionStep* MissionRunner::ActiveStep() const
{
	if (status_ != MissionStatus::Running || step_ >= static_cast<int>(mission_.steps.size())) return nullptr;
	return &mission_.steps[static_cast<size_t>(step_)];
}

double MissionRunner::HoldProgress() const
{
	const auto* s = ActiveStep();
	return s && s->holdS > 0 ? Clamp(hold_ / s->holdS, 0, 1) : 0;
}

double MissionRunner::TimeLeftS() const { return mission_.timeLimitS > 0 ? std::fmax(0.0, mission_.timeLimitS - time_) : -1; }

bool MissionRunner::TargetPosition(const AirportDb& db, LatLon& out) const
{
	const auto* s = ActiveStep();
	if (!s) return false;
	if (s->kind == StepKind::FlyTo || s->kind == StepKind::LowPass) { out = s->pos; return true; }
	if (s->kind == StepKind::LandAt)
	{
		const int i = db.FindByIdent(s->dest);
		if (i < 0) return false;
		out = db.Airports()[static_cast<size_t>(i)].pos;
		return true;
	}
	return false;
}

void MissionRunner::Update(const FlightState& s, const AirportDb& db, double dt)
{
	if (status_ != MissionStatus::Running) return;
	time_ += dt;
	if (s.crashed) return Fail("Das Flugzeug wurde zerstört.");
	if (mission_.timeLimitS > 0 && time_ > mission_.timeLimitS) return Fail("Die Zeit ist abgelaufen.");
	if (mission_.maxG > 0 && time_ > 3)
	{
		overG_ = s.nz > mission_.maxG ? overG_ + dt : 0;
		if (overG_ > 0.15) return Fail("Die empfindliche Ladung wurde beschädigt.");
	}
	const MissionStep& t = mission_.steps[static_cast<size_t>(step_)];
	bool done = false, holding = false;
	switch (t.kind)
	{
	case StepKind::TakeOff:
	case StepKind::ClimbTo: done = !s.onGround && s.aglM >= t.value; break;
	case StepKind::HoldAltitude: holding = std::fabs(s.altM - startAlt_ - t.value) <= t.tolerance; break;
	case StepKind::HoldHeading: holding = !s.onGround && std::fabs(AngleDiff(t.value, s.headingDeg)) <= t.tolerance; break;
	case StepKind::HoldSpeed: holding = !s.onGround && std::fabs(s.iasKt - t.value) <= t.tolerance; break;
	case StepKind::HoldBank: holding = !s.onGround && std::fabs(std::fabs(s.rollDeg) - t.value) <= t.tolerance; break;
	case StepKind::Stall: done = s.stalled; break;
	case StepKind::Recover: done = !s.stalled && !s.onGround && s.iasKt > t.value && std::fabs(s.rollDeg) < 12; break;
	case StepKind::FlyTo: done = DistanceM(s.pos, t.pos) <= t.radiusM; break;
	case StepKind::LowPass: done = !s.onGround && s.aglM <= t.value && DistanceM(s.pos, t.pos) <= t.radiusM; break;
	case StepKind::LandAt:
	{
		if (!s.onGround || s.gsKt > 2) break;
		const int i = db.FindByIdent(t.dest);
		if (i < 0) return Fail("Zielflughafen nicht in der Datenbank.");
		done = DistanceM(s.pos, db.Airports()[static_cast<size_t>(i)].pos) < 4500;
		break;
	}
	case StepKind::EngineOff: done = s.onGround && !s.engineRunning; break;
	}
	if (t.holdS > 0)
	{
		hold_ = holding ? hold_ + dt : std::fmax(0.0, hold_ - dt * 0.5);
		done = hold_ >= t.holdS;
	}
	if (done)
	{
		hold_ = 0;
		if (++step_ >= static_cast<int>(mission_.steps.size())) status_ = MissionStatus::Success;
	}
}

// ---- Karriere ---------------------------------------------------------------------------
namespace { const int kRankXp[] = {0, 500, 1500, 4000, 9000, 18000, 35000}; }
int CareerRank(const CareerData& c)
{
	int r = 0;
	for (int i = 0; i < 7; ++i)
		if (c.xp >= kRankXp[i]) r = i;
	return r;
}
const char* RankName(int r)
{
	static const char* n[] = {"Flugschüler", "Hobbyflieger", "Copilot", "Pilot", "Erster Offizier", "Kapitän", "Himmelslegende"};
	return n[r < 0 ? 0 : r > 6 ? 6 : r];
}
const char* LicenseName(int l) { return l >= 2 ? "Berufspilotenlizenz" : l == 1 ? "Privatpilotenlizenz" : "Keine Lizenz"; }
bool Owns(const CareerData& c, const std::string& a) { return std::find(c.ownedAircraft.begin(), c.ownedAircraft.end(), a) != c.ownedAircraft.end(); }
bool HasCompleted(const CareerData& c, const std::string& m) { return std::find(c.completed.begin(), c.completed.end(), m) != c.completed.end(); }

std::string WhyLocked(const CareerData& c, const Mission& m)
{
	if (!m.requires_.empty() && !HasCompleted(c, m.requires_))
	{
		const Mission* r = FindMission(m.requires_);
		return "Bestehe zuerst: " + (r ? r->title : m.requires_);
	}
	if (c.license < m.requiredLicense) return std::string("Du brauchst: ") + LicenseName(m.requiredLicense);
	if (m.type != MissionType::School && !Owns(c, m.aircraft)) return "Du brauchst das Flugzeug " + FindAircraft(m.aircraft).name;
	return "";
}

std::string TryBuy(CareerData& c, const AircraftSpec& a)
{
	if (Owns(c, a.id)) return "Gehört dir schon.";
	if (c.license < a.requiredLicense) return std::string("Du brauchst: ") + LicenseName(a.requiredLicense);
	if (c.money < a.price) return "Nicht genug Geld.";
	c.money -= a.price;
	c.ownedAircraft.push_back(a.id);
	return "";
}

Payout ApplySuccess(CareerData& c, const Mission& m, const LandingScore& l)
{
	Payout p;
	// Bereits bestandene feste Missionen bringen beim Wiederholen nur noch ein Viertel
	const double again = m.id != "auftrag" && HasCompleted(c, m.id) ? 0.25 : 1.0;
	const double bonus = l.valid ? 1.0 + (l.points - 50) / 200.0 : 1.0; // 0,75 .. 1,25
	p.money = static_cast<int>(std::round(m.reward * again * bonus / 10) * 10);
	p.xp = static_cast<int>(std::round(m.xp * again * bonus));
	c.money += p.money;
	c.xp += p.xp;
	if (m.grantsLicense > c.license) { c.license = m.grantsLicense; p.newLicense = true; }
	if (m.id != "auftrag" && !HasCompleted(c, m.id)) c.completed.push_back(m.id);
	if (!m.steps.empty() && m.steps.back().kind == StepKind::LandAt) c.location = m.steps.back().dest;
	return p;
}

void ApplyCrash(CareerData& c, const AircraftSpec& a)
{
	c.crashes++;
	c.money = std::max(0, c.money - std::max(500, a.price / 20)); // Selbstbeteiligung
}

double ShapeAxis(double raw, double dead, double expo, bool invert)
{
	double v = Clamp(raw, -1, 1);
	const double m = std::fabs(v);
	if (m <= dead) return 0;
	const double n = (m - dead) / (1 - dead);
	const double out = Lerp(n, n * n * n, Clamp(expo, 0, 1));
	return (v < 0 ? -out : out) * (invert ? -1 : 1);
}
} // namespace hw
