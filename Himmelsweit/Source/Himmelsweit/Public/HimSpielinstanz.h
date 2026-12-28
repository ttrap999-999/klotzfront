#pragma once
#include "CoreMinimal.h"
#include "Engine/GameInstance.h"
#include "GameFramework/SaveGame.h"
#include "HimEingabe.h"
#include "HimTypen.h"
#include "HwGame.h"
#include "HimSpielinstanz.generated.h"

UCLASS()
class UHimSpielstand : public USaveGame
{
	GENERATED_BODY()
public:
	UPROPERTY() int32 Version = 1;
	UPROPERTY() FString Name;
	UPROPERTY() int32 Geld = 0;
	UPROPERTY() int32 Erfahrung = 0;
	UPROPERTY() int32 Lizenz = 0;
	UPROPERTY() double Flugsekunden = 0;
	UPROPERTY() double Strecke = 0;
	UPROPERTY() int32 Landungen = 0;
	UPROPERTY() int32 BesteLandung = 0;
	UPROPERTY() int32 Abstuerze = 0;
	UPROPERTY() TArray<FString> Flugzeuge;
	UPROPERTY() TArray<FString> Bestanden;
	UPROPERTY() FString Standort;
	UPROPERTY() FHimEinstellungen Einstellungen;
	UPROPERTY() TMap<FString, FString> Belegung;
	UPROPERTY() FHimFlugplan LetzterPlan;
};

/** Haelt alles, was laenger lebt als ein Flug: Daten, Karriere, Einstellungen, Belegung. */
UCLASS()
class HIMMELSWEIT_API UHimSpielinstanz : public UGameInstance
{
	GENERATED_BODY()
public:
	virtual void Init() override;

	void Speichern();
	void KarriereZuruecksetzen();
	void EinstellungenAnwenden();
	/** Frachtboerse am aktuellen Standort neu auswuerfeln */
	void AuftraegeErneuern();
	/** Feste Mission oder Auftrag aus der Frachtboerse */
	const hw::Mission* FindeMission(const FString& Id) const;

	hw::AirportDb Flughaefen;
	hw::CareerData Karriere;
	TArray<hw::Mission> Auftraege;
	FHimEingabe Eingabe;
	bool bDatenOk = false;

	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") FHimEinstellungen Einstellungen;
	UPROPERTY(BlueprintReadWrite, Category = "Himmelsweit") FHimFlugplan Plan;

private:
	void Laden();
	uint32 Zufall = 0;
};
