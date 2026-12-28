#pragma once
#include "HwGeo.h"
#include <functional>
#include <string>
#include <vector>

namespace hw
{
enum class Surface { Paved, Grass, Gravel, Water };
struct Runway
{
	std::string nameA, nameB;
	LatLon a, b;                    // Bahnenden (befestigter Beginn)
	double elevAM = 0, elevBM = 0;  // ueber Meeresspiegel
	double widthM = 30, displacedAM = 0, displacedBM = 0;
	Surface surface = Surface::Paved;
	bool lighted = false;
	double LengthM() const { return DistanceM(a, b); }
	double HeadingA() const { return BearingDeg(a, b); } // Richtung beim Start von Ende A
};
struct Airport
{
	std::string ident, name, city, country;
	char size = 'S'; // L, M, S
	LatLon pos;
	double elevM = 0;
	int firstRunway = 0, runwayCount = 0;
};

class HIMMELSWEITCORE_API AirportDb
{
public:
	/** Liest das kompakte Format aus Werkzeuge/flughaefen_bauen.py. */
	bool Load(const std::string& text);
	const std::vector<Airport>& Airports() const { return airports_; }
	const Runway& RunwayOf(const Airport& a, int i) const { return runways_[static_cast<size_t>(a.firstRunway + i)]; }
	int FindByIdent(const std::string& ident) const; // -1 = nicht gefunden
	int LongestRunway(const Airport& a) const;
	int Nearest(LatLon p, double maxM, char minSize = 'S') const;
	std::vector<int> InRange(LatLon p, double maxM) const;
	/** Sucht Kennung, Name und Ort, beste Treffer zuerst. */
	std::vector<int> Search(const std::string& text, int limit) const;
	size_t RunwayCount() const { return runways_.size(); }

private:
	std::vector<Airport> airports_;
	std::vector<Runway> runways_;
	std::vector<std::vector<int>> grid_; // 1-Grad-Raster
};

// ---- Gelaende an den Bahnen -------------------------------------------------------------

/** Ein Raster rund um eine Bahn. Lokale Koordinaten: Ost/Nord in Metern um Airport::pos. */
struct RunwayPatch
{
	Vec2 mid, along, across; // Einheitsvektoren
	double halfLength = 0, halfWidth = 0;
	double marginEnd = 0, marginSide = 0;
	int nAlong = 0, nAcross = 0;
	std::vector<Vec2> grid;       // nAlong * nAcross
	std::vector<double> terrain;  // abgetastete Gelaendehoehe
	std::vector<double> height;   // geglaettete Hoehe
};

/** Glaettet das Gelaende aller Bahnen eines Flughafens auf eine gemeinsame, leicht geneigte Ebene. */
class HIMMELSWEITCORE_API AirfieldTerrain
{
public:
	static constexpr double kFlatSide = 100.0;  // bis hierhin exakt eben (ab Bahnmitte)
	static constexpr double kFlatEnd = 90.0;    // ueber das Bahnende hinaus
	static constexpr double kBlend = 90.0;      // Uebergang zum echten Gelaende
	static constexpr double kMaxSlope = 0.015;

	void Build(const AirportDb& db, const Airport& a);
	/** Punkte (lat/lon), an denen das echte Gelaende abgetastet werden muss. */
	std::vector<LatLon> SamplePoints() const;
	/** Hoehen in derselben Reihenfolge; fehlende Werte als NaN uebergeben. */
	void SetSamples(const std::vector<double>& heights);
	bool Ready() const { return ready_; }
	const std::vector<RunwayPatch>& Patches() const { return patches_; }
	double PlaneHeight(Vec2 p) const { return planeZ_ + planeX_ * p.x + planeY_ * p.y; }
	/** Bodenhoehe innerhalb der geglaetteten Flaeche; false ausserhalb. */
	bool HeightAt(LatLon p, double& outM) const;
	/** 0 = auf der Ebene, 1 = echtes Gelaende. */
	double BlendAt(Vec2 p) const;
	LatLon Origin() const { return origin_; }

private:
	LatLon origin_;
	std::vector<RunwayPatch> patches_;
	double planeZ_ = 0, planeX_ = 0, planeY_ = 0;
	double fallback_ = 0;
	bool ready_ = false;
};

// ---- Befeuerung und Markierungen --------------------------------------------------------

enum class LightKind { EdgeWhite, EdgeYellow, ThresholdGreen, EndRed, ApproachWhite, ApproachRed, TaxiBlue };
struct RunwayLight { Vec2 pos; LightKind kind; };
HIMMELSWEITCORE_API std::vector<RunwayLight> BuildLights(const Runway& r, LatLon origin);
/** Rechteck auf der Bahn in Bahnkoordinaten (laengs ab Ende A, quer nach rechts). */
struct Marking { double along0, along1, across0, across1; };
HIMMELSWEITCORE_API std::vector<Marking> BuildMarkings(const Runway& r);
/** PAPI: Anzahl weisser Lampen 0..4 bei 3 Grad Sollgleitweg. */
HIMMELSWEITCORE_API int PapiWhite(double glideAngleDeg);
/** Bahn und Richtung mit dem meisten Gegenwind; endB = Start/Landung von Ende B. */
HIMMELSWEITCORE_API int BestRunway(const AirportDb& db, const Airport& a, double windFromDeg, double windKt, bool& endB);
} // namespace hw
