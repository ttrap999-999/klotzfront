#pragma once
#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "HimTypen.h"
#include "HwAirports.h"
#include "HimFlughafen.generated.h"

class ACesium3DTileset;
class ACesiumCartographicPolygon;
class AHimWelt;
class UCesiumGlobeAnchorComponent;
class UInstancedStaticMeshComponent;
class UProceduralMeshComponent;
struct FCesiumSampleHeightResult;

/** Ein echter Flughafen: glattet das Gelaende, baut Bahnen, Markierungen, Befeuerung, PAPI und kleine Gebaeude. */
UCLASS()
class HIMMELSWEIT_API AHimFlughafen : public AActor
{
	GENERATED_BODY()
public:
	AHimFlughafen();
	virtual void Tick(float Dt) override;
	virtual void EndPlay(const EEndPlayReason::Type Grund) override;

	void Aufbauen(AHimWelt* InWelt, int32 InIndex);
	int32 Index() const { return Nr; }
	hw::LatLon Ort() const { return Platz.pos; }
	bool Fertig() const { return bFertig; }
	bool Bodenhoehe(hw::LatLon P, double& H) const;

private:
	void HoehenDa(ACesium3DTileset* T, const TArray<FCesiumSampleHeightResult>& E, const TArray<FString>& Warnungen);
	void Bauen();
	void BaueGelaende();
	void BaueBahnen();
	void BaueLichter();
	void BaueGebaeude();
	void LichterAnpassen();
	/** Meter um den Platz -> Unreal, inklusive Erdkruemmung */
	FVector Lokal(hw::Vec2 P, double Hoehe) const;
	void Streifen(const hw::Runway& R, double L0, double L1, double Q0, double Q1, double Ueber, TArray<FVector>& V, TArray<int32>& I, TArray<FVector>& N, TArray<FVector2D>& T) const;

	UPROPERTY() TObjectPtr<AHimWelt> Welt;
	UPROPERTY() TObjectPtr<UCesiumGlobeAnchorComponent> Anker;
	UPROPERTY() TObjectPtr<UProceduralMeshComponent> Flaeche;
	UPROPERTY() TArray<TObjectPtr<UInstancedStaticMeshComponent>> Lampen;
	UPROPERTY() TArray<TObjectPtr<ACesiumCartographicPolygon>> Ausschnitte;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> PapiLampen;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Windsack;

	struct FPapi { FVector Ort; hw::Vec2 Bezug; double Hoehe = 0; int32 Erste = 0; };
	TArray<FPapi> Papis;
	hw::AirfieldTerrain Gelaende;
	hw::Airport Platz;
	const hw::AirportDb* Db = nullptr;
	double Null = 0;
	int32 Nr = -1;
	float Seit = 0.f, LampenGroesse = 0.f;
	bool bFertig = false, bNacht = false;
};
