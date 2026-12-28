#pragma once
#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "GameFramework/PlayerController.h"
#include "HimEingabe.h"
#include "HimTypen.h"
#include "HwGame.h"
#include "HimSpielmodus.generated.h"

class AHimFlugzeug;
class AHimWelt;
class AHimWetter;
class SHimAnzeige;
class SHimMenue;
class UHimSpielinstanz;
class UHimTonComponent;

enum class EHimPhase : uint8 { Menue, Laedt, Flug, Pause, Ergebnis };

/** Was nach einem Flug auf dem Bildschirm steht. */
struct FHimErgebnis
{
	bool bErfolg = false, bAbsturz = false;
	FString Titel, Text;
	hw::LandingScore Landung;
	hw::Payout Lohn;
	FString Naechste; // Kennung der naechsten Flugstunde
};

UCLASS()
class HIMMELSWEIT_API AHimSteuerung : public APlayerController
{
	GENERATED_BODY()
public:
	AHimSteuerung();
	virtual void PlayerTick(float Dt) override;
	/** Wartet auf die naechste Taste oder Achse; ungueltige Taste = abgebrochen. */
	void Belege(bool bNurAchse, TFunction<void(FKey)> Fertig);
	bool Belegt() const { return static_cast<bool>(Rueckruf); }

private:
	TFunction<void(FKey)> Rueckruf;
	TMap<FKey, float> Ruhe;
	bool bAchse = false;
	float BelegtSeit = 0.f;
};

/** Ablauf des Spiels: Menue, Laden, Flug, Bewertung, Missionen. */
UCLASS(Blueprintable)
class HIMMELSWEIT_API AHimSpielmodus : public AGameModeBase
{
	GENERATED_BODY()
public:
	AHimSpielmodus();
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type Grund) override;
	virtual void Tick(float Dt) override;

	UFUNCTION(BlueprintCallable, Category = "Himmelsweit") void StarteFlug();
	UFUNCTION(BlueprintCallable, Category = "Himmelsweit") void SetzePause(bool bAn);
	UFUNCTION(BlueprintCallable, Category = "Himmelsweit") void ZumMenue();
	UFUNCTION(BlueprintCallable, Category = "Himmelsweit") void Neustart() { StarteFlug(); }
	void EinstellungenGeaendert();
	/** Nach einem neuen Cesium-Schluessel: Gelaende neu aufbauen */
	void SchluesselGeaendert();

	EHimPhase Phase() const { return Jetzt; }
	UHimSpielinstanz* Spiel() const;
	AHimFlugzeug* Flugzeug() const { return Flieger; }
	AHimWelt* Erde() const { return Welt; }
	AHimWetter* Himmel() const { return Wetter; }
	UHimTonComponent* Klang() const { return Ton; }
	const hw::MissionRunner& Mission() const { return Lauf; }
	const FHimErgebnis& Ergebnis() const { return Letztes; }
	float Ladestand() const { return Geladen; }
	const hw::LandingScore& LetzteLandung() const { return Landung; }
	/** Sekunden seit der letzten bewerteten Landung */
	float LandungSeit() const { return LandungVor; }

	/** Eigenes Blueprint-Kind des Flugzeugs; leer = C++-Klasse */
	UPROPERTY(EditDefaultsOnly, BlueprintReadOnly, Category = "Himmelsweit") TSubclassOf<AHimFlugzeug> FlugzeugKlasse;

private:
	void Abheben();
	void BewerteLandung();
	void Beenden(bool bErfolg, const FString& Text);
	void Wechsle(EHimPhase P);

	UPROPERTY() TObjectPtr<AHimWelt> Welt;
	UPROPERTY() TObjectPtr<AHimWetter> Wetter;
	UPROPERTY() TObjectPtr<AHimFlugzeug> Flieger;
	UPROPERTY() TObjectPtr<UHimTonComponent> Ton;
	TSharedPtr<SHimMenue> Menue;
	TSharedPtr<SHimAnzeige> Anzeige;

	EHimPhase Jetzt = EHimPhase::Menue;
	hw::MissionRunner Lauf;
	hw::Mission Auftrag;
	FHimErgebnis Letztes;
	hw::LandingScore Landung;
	hw::LatLon StartOrt;
	double StartKurs = 0, StartAgl = 0, StartFahrt = 0;
	int32 StartPlatz = -1, SchrittVorher = 0;
	hw::LatLon LetzterOrt;
	float Geladen = 0.f, LandungVor = 999.f, SeitLandung = 0.f, SeitAbsturz = 0.f;
	bool bBewertungOffen = false, bMitMission = false;
};
