#pragma once
#include "CoreMinimal.h"
#include "GameFramework/Pawn.h"
#include "HimEingabe.h"
#include "HimTypen.h"
#include "HwAutopilot.h"
#include "HwFlightModel.h"
#include "HwMesh.h"
#include "HimFlugzeug.generated.h"

class AHimWelt;
class AHimWetter;
class SHimInstrumente;
class UCameraComponent;
class UHimTonComponent;
class UMaterialInstanceDynamic;
class UProceduralMeshComponent;
class USpotLightComponent;
class UStaticMeshComponent;
class UWidgetComponent;

/** Schalter und Hebel im Cockpit (mit der Maus bedienbar). */
enum class EHimSchalter : uint8 { Zuendung, Anlasser, Benzin, Licht, Parkbremse, Klappen, Fahrwerk, Bremsklappen, Autopilot, ApHoehe, ApKurs, ApFahrt, Schub, Anzahl };

/** Das steuerbare Flugzeug: JSBSim-Flugphysik, sichtbares Modell, Cockpit, Kameras und Ton. */
UCLASS(Blueprintable)
class HIMMELSWEIT_API AHimFlugzeug : public APawn
{
	GENERATED_BODY()
public:
	AHimFlugzeug();
	virtual void Tick(float Dt) override;

	bool Laden(const FString& Id, AHimWelt* InWelt, AHimWetter* InWetter, UHimTonComponent* InTon, FString& Fehler);
	/** Kamera schon an den Startort stellen, damit dort geladen wird. */
	void Warten(hw::LatLon Ort, double Hoehe, double Kurs);
	bool Starten(const hw::StartConditions& S, bool bMotorAn);
	void SetzePause(bool b) { bPause = b; }
	bool Aktiv() const { return bFliegt && !bPause; }

	const hw::FlightState& Zustand() const { return Modell->State(); }
	const hw::AircraftSpec& Daten() const { return Modell->Spec(); }
	hw::FlightModel& Physik() { return *Modell; }
	const hw::Controls& Steuerung() const { return Gefiltert; }
	const hw::AutopilotTargets& ApZiele() const { return Autopilot.targets; }
	double GeoidM() const;
	EHimKamera Kamera() const { return Sicht; }
	bool Mausmodus() const { return bMaus; }
	bool AnzeigeAn() const { return bAnzeige; }
	bool Schalterstellung(EHimSchalter S) const;
	FString Hinweis() const { return Schalterhinweis; }
	static const TCHAR* SchalterName(EHimSchalter S);
	/** Position des Schalters auf dem Instrumentenbrett, 0..1 */
	static FVector2D SchalterOrt(EHimSchalter S);

	// ---- fuer Blueprints ----
	UFUNCTION(BlueprintPure, Category = "Himmelsweit") float FahrtKnoten() const { return static_cast<float>(Modell->State().iasKt); }
	UFUNCTION(BlueprintPure, Category = "Himmelsweit") float HoeheUeberMeerM() const { return static_cast<float>(Modell->State().altM - GeoidM()); }
	UFUNCTION(BlueprintPure, Category = "Himmelsweit") float HoeheUeberGrundM() const { return static_cast<float>(Modell->State().aglM); }
	UFUNCTION(BlueprintPure, Category = "Himmelsweit") float KursGrad() const { return static_cast<float>(Modell->State().headingDeg); }
	UFUNCTION(BlueprintPure, Category = "Himmelsweit") bool AmBoden() const { return Modell->State().onGround; }
	UFUNCTION(BlueprintCallable, Category = "Himmelsweit") void WechsleKamera();
	UFUNCTION(BlueprintImplementableEvent, Category = "Himmelsweit") void BeiAufsetzen(float SinkrateFpm);
	UFUNCTION(BlueprintImplementableEvent, Category = "Himmelsweit") void BeiAbsturz(const FString& Grund);

	/** Farben des Flugzeugs, in einem Blueprint-Kind aenderbar */
	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Himmelsweit") FLinearColor Lack = FLinearColor(0.86f, 0.87f, 0.88f);
	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Himmelsweit") FLinearColor Zierfarbe = FLinearColor(0.02f, 0.16f, 0.42f);

private:
	void ModellBauen();
	void CockpitBauen();
	void Eingaben(float Dt);
	void SchalterBenutzen(float Dt);
	void Betaetige(EHimSchalter S, int32 Richtung);
	void Bewegen(float Dt);
	void KameraStellen(float Dt);
	void Klang();
	double BrettAbstand() const;
	UStaticMeshComponent* Koerper(const TCHAR* Form, FVector OrtM, FVector MasseM, FLinearColor Farbe, float Rauheit = 0.6f);

	TUniquePtr<hw::FlightModel> Modell;
	hw::Autopilot Autopilot;
	hw::BeginnerAssist Hilfe;
	hw::Controls Pilot, Gefiltert;

	UPROPERTY() TObjectPtr<AHimWelt> Welt;
	UPROPERTY() TObjectPtr<AHimWetter> Wetter;
	UPROPERTY() TObjectPtr<UHimTonComponent> Ton;
	UPROPERTY() TObjectPtr<USceneComponent> Wurzel;
	UPROPERTY() TObjectPtr<UCameraComponent> KameraTeil;
	UPROPERTY() TArray<TObjectPtr<UProceduralMeshComponent>> Teile;
	UPROPERTY() TObjectPtr<UProceduralMeshComponent> Rumpf;
	UPROPERTY() TObjectPtr<USceneComponent> Cockpit;
	UPROPERTY() TObjectPtr<UWidgetComponent> Brett;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Schalter;
	UPROPERTY() TObjectPtr<USceneComponent> Knueppel;
	UPROPERTY() TObjectPtr<USceneComponent> Schubhebel;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Positionslichter;
	UPROPERTY() TObjectPtr<USpotLightComponent> Scheinwerfer;
	TArray<hw::MeshPart> Bauplan;
	FVector BrettMitte = FVector::ZeroVector;
	FVector2D BrettGroesse = FVector2D(1.0, 0.47);
	float BrettNeigung = 12.f;

	EHimKamera Sicht = EHimKamera::Cockpit;
	FRotator Blick = FRotator::ZeroRotator;
	float AussenAbstand = 14.f, AussenGier = 20.f, AussenNick = 12.f, Kopfwackeln = 0.f;
	hw::LatLon FreiOrt;
	double FreiHoehe = 0;
	FRotator FreiBlick = FRotator::ZeroRotator;
	float Zeit = 0.f, PropWinkel = 0.f, KlappenZiel = 0.f;
	double BodenM = 0;
	EHimSchalter Unter = EHimSchalter::Anzahl;
	FString Schalterhinweis;
	bool bFliegt = false, bPause = false, bLicht = false, bParkbremse = false, bAnlassautomatik = false, bMaus = false, bAnzeige = true;
	bool bWarAufgesetzt = false, bAbsturzGemeldet = false, bRealismus = false, bSchubZiehen = false, bWarInnen = false;
};
