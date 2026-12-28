#pragma once
#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "HimTypen.h"
#include "HimWelt.generated.h"

class ACesium3DTileset;
class ACesiumCartographicPolygon;
class ACesiumGeoreference;
class UCesiumIonServer;
class UCesiumPolygonRasterOverlay;
class AHimFlughafen;
class UHimSpielinstanz;

/**
 * Die Erde: Cesium-Gelaende mit Satellitenbildern oder Googles 3D-Kacheln, Georeferenzierung,
 * mitwandernder Ursprung (Origin Rebasing) und das Nachladen der Flughaefen.
 */
UCLASS()
class HIMMELSWEIT_API AHimWelt : public AActor
{
	GENERATED_BODY()
public:
	AHimWelt();
	virtual void Tick(float Dt) override;

	void Aufbauen(hw::LatLon Start);
	/** Position des Flugzeugs (oder der Kamera); steuert Ursprung und Flughaefen. */
	void Verfolge(hw::LatLon Ort, double Hoehe) { Beobachter = Ort; BeobachterHoehe = Hoehe; }
	void Einstellen(const FHimEinstellungen& E);
	/** Kacheln und Flughaefen wegwerfen (z. B. nach einem neuen Schluessel); Einstellen() baut neu auf. */
	void Verwerfen();

	FVector NachUnreal(hw::LatLon P, double HoeheM) const;
	FRotator LageNachUnreal(double Kurs, double Nick, double Roll, const FVector& Ort) const;
	/** Bodenhoehe (Ellipsoid, m). false, solange dort noch nichts geladen ist. */
	bool Bodenhoehe(hw::LatLon P, double VonHoehe, double& Hoehe) const;

	AHimFlughafen* FindeFlughafen(int32 Index) const;
	/** 0..1; 1 = Startflughafen und Umgebung sind da */
	float Ladestand() const;
	/** Unterschied Ellipsoid zu Meereshoehe am naechsten Flughafen (Geoid) */
	double Geoid() const { return GeoidM; }
	void SetzeGeoid(double M) { GeoidM = M; }
	bool OhneSchluessel() const { return bOhneSchluessel; }
	ACesium3DTileset* Kacheln() const { return Aktiv; }
	void AusschnittAnmelden(ACesiumCartographicPolygon* P);
	void AusschnittAbmelden(ACesiumCartographicPolygon* P);

	/** Wird bei jedem Versatz gerufen; Verschiebung in Unreal-Einheiten (fuer die Wolken). */
	TMulticastDelegate<void(const FVector2D&)> UrsprungVersetzt;

private:
	ACesium3DTileset* ErzeugeKacheln(int64 AssetId, bool bSatellitenbild);
	void FlughaefenNachladen();
	void AusschnitteErneuern();

	UPROPERTY() TObjectPtr<ACesiumGeoreference> Georeferenz;
	UPROPERTY() TObjectPtr<UCesiumIonServer> Server;
	UPROPERTY() TObjectPtr<ACesium3DTileset> Aktiv;
	UPROPERTY() TArray<TObjectPtr<AHimFlughafen>> Plaetze;
	UPROPERTY() TArray<TObjectPtr<ACesiumCartographicPolygon>> Ausschnitte;
	UPROPERTY() TObjectPtr<UCesiumPolygonRasterOverlay> AusschnittEbene;

	hw::LatLon Beobachter, Ursprung;
	double BeobachterHoehe = 0, GeoidM = 0;
	float Seit = 0.f;
	double Aufgebaut = 0;
	FHimEinstellungen Aktuell;
	bool bOhneSchluessel = false, bAusschnitteNeu = false, bBereit = false;
};
