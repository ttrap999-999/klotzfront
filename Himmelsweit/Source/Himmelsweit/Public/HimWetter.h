#pragma once
#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "HimTypen.h"
#include "HwWeather.h"
#include "HimWetter.generated.h"

class ACesiumSunSky;
class AHimWelt;
class UDirectionalLightComponent;
class UExponentialHeightFogComponent;
class UInstancedStaticMeshComponent;
class UMaterialInstanceDynamic;
class UPostProcessComponent;
class UVolumetricCloudComponent;

/** Himmel, Tageszeit, Wolken, Nebel, Niederschlag, Gewitter und das echte Wetter von Open-Meteo. */
UCLASS()
class HIMMELSWEIT_API AHimWetter : public AActor
{
	GENERATED_BODY()
public:
	AHimWetter();
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;

	void Einrichten(AHimWelt* InWelt, EHimWetterwahl Wahl, float Ortszeit, hw::LatLon Ort);
	void SetzeWahl(EHimWetterwahl Wahl);
	/** < 0 = echte Uhrzeit */
	void SetzeOrtszeit(float Stunden);
	/** Lage und Geschwindigkeit des Beobachters (Unreal, m/s) fuer Regen und Schnee */
	void Verfolge(hw::LatLon Ort, double HoeheM, double UeberGrundM, const FVector& TempoMs) { Position = Ort; Hoehe = HoeheM; Agl = UeberGrundM; Tempo = TempoMs; }

	const hw::WeatherReport& Bericht() const { return Meldung; }
	const hw::WeatherState& Zustand() const { return Jetzt; }
	hw::Atmosphere Luft(double AglM, double PlatzhoeheM) const;
	double SonnenhoeheGrad() const { return Sonne.elevationDeg; }
	FString Quelle() const { return QuelleText; }
	FString Uhrzeit() const;
	/** Sekunden bis zum Donner nach einem Blitz; wird vom Ton abgeholt. */
	bool HoleDonner();

private:
	void Abrufen();
	void SonneStellen();
	void Himmel(float Dt);
	void Niederschlag(float Dt);
	void Blitz(float Dt);
	double UnixJetzt() const;

	UPROPERTY() TObjectPtr<AHimWelt> Welt;
	UPROPERTY() TObjectPtr<ACesiumSunSky> SonneHimmel;
	UPROPERTY() TObjectPtr<UDirectionalLightComponent> Sonnenlicht;
	UPROPERTY() TObjectPtr<UDirectionalLightComponent> Mondlicht;
	UPROPERTY() TObjectPtr<UDirectionalLightComponent> Blitzlicht;
	UPROPERTY() TObjectPtr<UExponentialHeightFogComponent> Nebel;
	UPROPERTY() TObjectPtr<UVolumetricCloudComponent> Wolken;
	UPROPERTY() TObjectPtr<UPostProcessComponent> Belichtung;
	UPROPERTY() TObjectPtr<UInstancedStaticMeshComponent> Tropfen;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> WolkenMaterial;

	hw::WeatherReport Meldung;
	hw::WeatherState Jetzt, Ziel;
	hw::SunPosition Sonne;
	hw::LatLon Position, LetzterAbruf;
	FVector Tempo = FVector::ZeroVector;
	FVector2D WolkenVersatz = FVector2D::ZeroVector;
	TArray<FVector> Teile;
	EHimWetterwahl Auswahl = EHimWetterwahl::Echt;
	FString QuelleText;
	double Hoehe = 0, Agl = 0, StartUnix = 0, StartZeit = 0, NaechsterAbruf = 0;
	float SonneSeit = 99.f, BlitzIn = 5.f, BlitzRest = 0.f, DonnerIn = -1.f;
	bool bErstesWetter = true, bDonner = false;
};
