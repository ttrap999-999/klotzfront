#include "HimSpielinstanz.h"
#include "HimGrafik.h"
#include "Kismet/GameplayStatics.h"
#include "Misc/FileHelper.h"
#include "Misc/DateTime.h"

namespace { const TCHAR* Slot = TEXT("Himmelsweit"); }

void UHimSpielinstanz::Init()
{
	Super::Init();
	FString Text;
	const FString Datei = HimDatenOrdner() / TEXT("flughaefen.txt");
	bDatenOk = FFileHelper::LoadFileToString(Text, *Datei) && Flughaefen.Load(ZuStd(Text));
	if (!bDatenOk) UE_LOG(LogHimmelsweit, Error, TEXT("Flughafendaten fehlen: %s"), *Datei);
	Zufall = static_cast<uint32>(FDateTime::UtcNow().ToUnixTimestamp() / 3600);
	Laden();
	AuftraegeErneuern();
	EinstellungenAnwenden();
}

void UHimSpielinstanz::Laden()
{
	const UHimSpielstand* S = Cast<UHimSpielstand>(UGameplayStatics::LoadGameFromSlot(Slot, 0));
	if (!S) return;
	Karriere.pilotName = ZuStd(S->Name);
	Karriere.money = S->Geld;
	Karriere.xp = S->Erfahrung;
	Karriere.license = S->Lizenz;
	Karriere.flightSeconds = S->Flugsekunden;
	Karriere.distanceM = S->Strecke;
	Karriere.landings = S->Landungen;
	Karriere.bestLanding = S->BesteLandung;
	Karriere.crashes = S->Abstuerze;
	if (S->Flugzeuge.Num() > 0)
	{
		Karriere.ownedAircraft.clear();
		for (const FString& F : S->Flugzeuge) Karriere.ownedAircraft.push_back(ZuStd(F));
	}
	Karriere.completed.clear();
	for (const FString& F : S->Bestanden) Karriere.completed.push_back(ZuStd(F));
	if (Flughaefen.FindByIdent(ZuStd(S->Standort)) >= 0) Karriere.location = ZuStd(S->Standort);
	Einstellungen = S->Einstellungen;
	Eingabe.Laden(S->Belegung);
	Plan = S->LetzterPlan;
	Plan.Mission.Empty();
}

void UHimSpielinstanz::Speichern()
{
	UHimSpielstand* S = Cast<UHimSpielstand>(UGameplayStatics::CreateSaveGameObject(UHimSpielstand::StaticClass()));
	S->Name = ZuFString(Karriere.pilotName);
	S->Geld = Karriere.money;
	S->Erfahrung = Karriere.xp;
	S->Lizenz = Karriere.license;
	S->Flugsekunden = Karriere.flightSeconds;
	S->Strecke = Karriere.distanceM;
	S->Landungen = Karriere.landings;
	S->BesteLandung = Karriere.bestLanding;
	S->Abstuerze = Karriere.crashes;
	for (const auto& F : Karriere.ownedAircraft) S->Flugzeuge.Add(ZuFString(F));
	for (const auto& F : Karriere.completed) S->Bestanden.Add(ZuFString(F));
	S->Standort = ZuFString(Karriere.location);
	S->Einstellungen = Einstellungen;
	S->Belegung = Eingabe.Speichern();
	S->LetzterPlan = Plan;
	// Asynchron, damit das Spiel beim Speichern nicht ruckelt
	UGameplayStatics::AsyncSaveGameToSlot(S, Slot, 0);
}

void UHimSpielinstanz::KarriereZuruecksetzen()
{
	Karriere = hw::CareerData();
	AuftraegeErneuern();
	Speichern();
}

void UHimSpielinstanz::EinstellungenAnwenden() { FHimGrafik::Anwenden(Einstellungen); }

void UHimSpielinstanz::AuftraegeErneuern()
{
	Auftraege.Reset();
	const int32 Ort = Flughaefen.FindByIdent(Karriere.location);
	if (Ort < 0) return;
	++Zufall;
	for (int32 i = 0; i < 6; ++i)
	{
		const auto& Besitz = Karriere.ownedAircraft;
		const hw::AircraftSpec* F = nullptr;
		for (size_t k = 0; k < Besitz.size(); ++k)
		{
			const hw::AircraftSpec& A = hw::FindAircraft(Besitz[(k + static_cast<size_t>(i)) % Besitz.size()]);
			if (A.power != hw::PowerKind::None) { F = &A; break; }
		}
		if (!F) return;
		hw::Mission M = hw::MakeCargoJob(Flughaefen, Ort, Zufall * 31u + static_cast<uint32>(i) * 977u, *F);
		if (M.id.empty()) continue;
		// Eindeutige Nummer in der Oberflaeche; die Regeln pruefen auf "auftrag"
		Auftraege.Add(MoveTemp(M));
	}
}

const hw::Mission* UHimSpielinstanz::FindeMission(const FString& Id) const
{
	FString Nummer;
	if (Id.Split(TEXT("auftrag:"), nullptr, &Nummer))
	{
		const int32 i = FCString::Atoi(*Nummer);
		return Auftraege.IsValidIndex(i) ? &Auftraege[i] : nullptr;
	}
	return hw::FindMission(ZuStd(Id));
}
