#pragma once
#include "HwAirports.h"
#include "HwFlightModel.h"
#include <string>
#include <vector>

namespace hw
{
// ---- Landebewertung ---------------------------------------------------------------------
struct LandingScore
{
	bool valid = false;
	int points = 0;   // 0..100
	int stars = 0;    // 0..5
	bool onRunway = false;
	double sinkFpm = 0, centerlineM = 0, distanceM = 0, bankDeg = 0, speedDeltaKt = 0, peakG = 1;
	std::string runway, grade;
	std::vector<std::string> remarks;
};
/** airport darf nullptr sein (Aussenlandung). */
HIMMELSWEITCORE_API LandingScore RateLanding(const Touchdown& t, const AircraftSpec& a, const AirportDb& db, const Airport* airport);

// ---- Missionen --------------------------------------------------------------------------
enum class StepKind
{
	TakeOff,        // mindestens value m ueber Grund
	ClimbTo,        // Hoehe ueber Grund >= value
	HoldAltitude,   // value m ueber Startplatz +-tolerance fuer holdS
	HoldHeading,    // Kurs value +-tolerance fuer holdS
	HoldSpeed,      // IAS value +-tolerance fuer holdS
	HoldBank,       // |Schraeglage| value +-tolerance fuer holdS
	Stall,          // Abriss herbeifuehren
	Recover,        // danach wieder > value kt und Fluegel gerade
	FlyTo,          // Umkreis radius um pos
	LowPass,        // Umkreis radius um pos und hoechstens value m ueber Grund
	LandAt,         // Stillstand am Flughafen dest
	EngineOff
};
struct MissionStep
{
	StepKind kind = StepKind::TakeOff;
	std::string text;
	double value = 0, tolerance = 0, holdS = 0;
	LatLon pos;
	double radiusM = 0;
	std::string dest;
};
enum class MissionType { School, Rescue, Cargo };
struct Mission
{
	std::string id, title, briefing, aircraft = "wolkenreiter";
	MissionType type = MissionType::School;
	std::string start;                 // Kennung des Startplatzes
	double airStartAglM = 0;           // > 0: Start in der Luft
	double timeLimitS = 0, payloadKg = 0, fuel = 0.7;
	double maxG = 0;                   // > 0: empfindliche Ladung/Patient
	int weatherPreset = -1;            // -1 = eingestelltes Wetter, sonst WeatherPreset
	double localHour = -1;             // -1 = eingestellte Uhrzeit
	int reward = 0, xp = 0, requiredLicense = 0, grantsLicense = 0;
	std::string requires_;             // Mission, die vorher bestanden sein muss
	std::vector<MissionStep> steps;
};
HIMMELSWEITCORE_API const std::vector<Mission>& AllMissions();
HIMMELSWEITCORE_API const Mission* FindMission(const std::string& id);
/** Erzeugt einen Frachtauftrag zwischen zwei echten Flughaefen. */
HIMMELSWEITCORE_API Mission MakeCargoJob(const AirportDb& db, int from, unsigned seed, const AircraftSpec& a);

enum class MissionStatus { Idle, Running, Success, Failed };
class HIMMELSWEITCORE_API MissionRunner
{
public:
	void Start(const Mission& m, const AirportDb& db, const FlightState& s);
	void Abort() { status_ = MissionStatus::Idle; }
	void Update(const FlightState& s, const AirportDb& db, double dt);
	MissionStatus Status() const { return status_; }
	const Mission& Current() const { return mission_; }
	int StepIndex() const { return step_; }
	const MissionStep* ActiveStep() const;
	double HoldProgress() const;                 // 0..1
	double TimeLeftS() const;                    // -1 = ohne Zeitlimit
	/** Ziel fuer die Kompassanzeige; false, wenn der Schritt keinen Ort hat. */
	bool TargetPosition(const AirportDb& db, LatLon& out) const;
	const std::string& FailReason() const { return fail_; }

private:
	void Fail(const char* why) { status_ = MissionStatus::Failed; fail_ = why; }
	Mission mission_;
	MissionStatus status_ = MissionStatus::Idle;
	int step_ = 0;
	double hold_ = 0, time_ = 0, startAlt_ = 0, overG_ = 0;
	std::string fail_;
};

// ---- Karriere ---------------------------------------------------------------------------
struct CareerData
{
	std::string pilotName = "Pilot";
	int money = 5000, xp = 0, license = 0;
	double flightSeconds = 0, distanceM = 0;
	int landings = 0, bestLanding = 0, crashes = 0;
	std::vector<std::string> ownedAircraft{"wolkenreiter"};
	std::vector<std::string> completed;
	std::string location = "EDGS";
};
HIMMELSWEITCORE_API int CareerRank(const CareerData& c); // 0..6
HIMMELSWEITCORE_API const char* RankName(int rank);
HIMMELSWEITCORE_API const char* LicenseName(int license);
HIMMELSWEITCORE_API bool Owns(const CareerData& c, const std::string& aircraft);
HIMMELSWEITCORE_API bool HasCompleted(const CareerData& c, const std::string& mission);
/** Leerer Text = erlaubt, sonst der Grund auf Deutsch. */
HIMMELSWEITCORE_API std::string WhyLocked(const CareerData& c, const Mission& m);
HIMMELSWEITCORE_API std::string TryBuy(CareerData& c, const AircraftSpec& a); // leer = gekauft
struct Payout { int money = 0, xp = 0; bool newLicense = false; };
HIMMELSWEITCORE_API Payout ApplySuccess(CareerData& c, const Mission& m, const LandingScore& landing);
HIMMELSWEITCORE_API void ApplyCrash(CareerData& c, const AircraftSpec& a);

// ---- Eingabe ----------------------------------------------------------------------------
/** Totzone und Exponentialkurve fuer eine Achse -1..1. */
HIMMELSWEITCORE_API double ShapeAxis(double raw, double deadzone, double expo, bool invert);
} // namespace hw
