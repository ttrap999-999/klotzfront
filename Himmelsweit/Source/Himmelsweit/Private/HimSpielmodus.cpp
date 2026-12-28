#include "HimSpielmodus.h"
#include "HimAnzeige.h"
#include "HimFlugzeug.h"
#include "HimMenue.h"
#include "HimSpielinstanz.h"
#include "HimTon.h"
#include "HimWelt.h"
#include "HimWetter.h"
#include "Engine/GameViewportClient.h"
#include "Engine/World.h"
#include "Framework/Application/SlateApplication.h"
#include "GameFramework/SpectatorPawn.h"
#include "Misc/PackageName.h"

// ---- Steuerung --------------------------------------------------------------------------

AHimSteuerung::AHimSteuerung()
{
	bShowMouseCursor = true;
	bEnableClickEvents = false;
	PrimaryActorTick.bCanEverTick = true;
	bShouldPerformFullTickWhenPaused = true;
}

void AHimSteuerung::Belege(bool bNurAchse, TFunction<void(FKey)> Fertig)
{
	Rueckruf = MoveTemp(Fertig);
	bAchse = bNurAchse;
	BelegtSeit = 0.f;
	Ruhe.Reset();
	FSlateApplication::Get().SetAllUserFocusToGameViewport();
}

void AHimSteuerung::PlayerTick(float Dt)
{
	Super::PlayerTick(Dt);
	if (!Rueckruf) return;
	BelegtSeit += Dt;
	const auto Ende = [this](FKey K) { TFunction<void(FKey)> R = MoveTemp(Rueckruf); Rueckruf = nullptr; R(K); };
	if (WasInputKeyJustPressed(EKeys::Escape) || BelegtSeit > 10.f) { Ende(FKey()); return; }
	if (BelegtSeit < 0.25f) return; // der Klick auf den Knopf selbst zaehlt nicht
	TArray<FKey> Alle;
	EKeys::GetAllKeys(Alle);
	for (const FKey& K : Alle)
	{
		if (K.IsAxis1D() != bAchse || K.IsAxis2D() || K.IsAxis3D() || K.IsTouch() || K == EKeys::AnyKey) continue;
		if (!bAchse)
		{
			if (WasInputKeyJustPressed(K)) { Ende(K); return; }
			continue;
		}
		if (K == EKeys::MouseX || K == EKeys::MouseY || K == EKeys::MouseWheelAxis) continue;
		const float V = GetInputAnalogKeyState(K);
		const float* R = Ruhe.Find(K);
		if (!R) Ruhe.Add(K, V);
		else if (FMath::Abs(V - *R) > 0.45f) { Ende(K); return; }
	}
}

// ---- Spielmodus -------------------------------------------------------------------------

AHimSpielmodus::AHimSpielmodus()
{
	PrimaryActorTick.bCanEverTick = true;
	PlayerControllerClass = AHimSteuerung::StaticClass();
	DefaultPawnClass = ASpectatorPawn::StaticClass();
	Ton = CreateDefaultSubobject<UHimTonComponent>(TEXT("Ton"));
}

UHimSpielinstanz* AHimSpielmodus::Spiel() const { return GetGameInstance<UHimSpielinstanz>(); }

void AHimSpielmodus::BeginPlay()
{
	Super::BeginPlay();
	if (!FlugzeugKlasse)
	{
		// Blueprint-Kind benutzen, wenn das Einrichtungsskript es angelegt hat
		const TCHAR* Paket = TEXT("/Game/Himmelsweit/Blueprints/BP_HimFlugzeug");
		if (FPackageName::DoesPackageExist(Paket)) FlugzeugKlasse = LoadClass<AHimFlugzeug>(nullptr, TEXT("/Game/Himmelsweit/Blueprints/BP_HimFlugzeug.BP_HimFlugzeug_C"));
		if (!FlugzeugKlasse) FlugzeugKlasse = AHimFlugzeug::StaticClass();
	}
	if (!Spiel())
	{
		UE_LOG(LogHimmelsweit, Error, TEXT("Falsche GameInstance: in den Projekteinstellungen HimSpielinstanz waehlen."));
		return;
	}
	if (UGameViewportClient* V = GetWorld()->GetGameViewport())
	{
		SAssignNew(Anzeige, SHimAnzeige).Modus(this);
		SAssignNew(Menue, SHimMenue).Modus(this);
		V->AddViewportWidgetContent(Anzeige.ToSharedRef(), 5);
		V->AddViewportWidgetContent(Menue.ToSharedRef(), 10);
	}
	Wechsle(EHimPhase::Menue);
}

void AHimSpielmodus::EndPlay(const EEndPlayReason::Type Grund)
{
	if (UGameViewportClient* V = GetWorld()->GetGameViewport())
	{
		if (Anzeige) V->RemoveViewportWidgetContent(Anzeige.ToSharedRef());
		if (Menue) V->RemoveViewportWidgetContent(Menue.ToSharedRef());
	}
	Anzeige.Reset();
	Menue.Reset();
	if (Spiel()) Spiel()->Speichern();
	Super::EndPlay(Grund);
}

void AHimSpielmodus::Wechsle(EHimPhase P)
{
	Jetzt = P;
	if (Menue) Menue->PhaseGewechselt(P);
	if (Flieger) Flieger->SetzePause(P != EHimPhase::Flug);
	if (P == EHimPhase::Menue || P == EHimPhase::Laedt) Ton->Stumm();
	if (APlayerController* PC = GetWorld()->GetFirstPlayerController())
	{
		FInputModeGameAndUI M;
		M.SetHideCursorDuringCapture(false);
		M.SetLockMouseToViewportBehavior(EMouseLockMode::DoNotLock);
		PC->SetInputMode(M);
		PC->SetShowMouseCursor(true);
	}
	if (P == EHimPhase::Flug) FSlateApplication::Get().SetAllUserFocusToGameViewport();
}

void AHimSpielmodus::StarteFlug()
{
	UHimSpielinstanz* G = Spiel();
	if (!G || !G->bDatenOk) return;
	FHimFlugplan& P = G->Plan;

	bMitMission = false;
	if (!P.Mission.IsEmpty())
	{
		const hw::Mission* M = G->FindeMission(P.Mission);
		if (!M) { P.Mission.Empty(); return; }
		if (!hw::WhyLocked(G->Karriere, *M).empty()) return;
		Auftrag = *M; // Kopie: die Frachtboerse kann sich aendern
		bMitMission = true;
	}
	const hw::AirportDb& Db = G->Flughaefen;
	const FString FlugzeugId = bMitMission ? ZuFString(Auftrag.aircraft) : P.Flugzeug;
	const hw::AircraftSpec& Spec = hw::FindAircraft(ZuStd(FlugzeugId));
	StartPlatz = Db.FindByIdent(bMitMission ? Auftrag.start : ZuStd(P.Flughafen));
	StartAgl = bMitMission ? Auftrag.airStartAglM : P.LuftstartHoehe;
	if (Spec.power == hw::PowerKind::None && StartAgl < 300) StartAgl = 700; // Segler nach dem Schlepp
	const bool bFrei = !bMitMission && P.bFreierPunkt;
	if (bFrei || StartPlatz < 0)
	{
		StartPlatz = -1;
		StartOrt = {P.FreierStart.Y, P.FreierStart.X};
		StartKurs = 0;
		StartAgl = FMath::Max(StartAgl, 600.0); // im Gelaende gibt es keine Bahn
	}
	const EHimWetterwahl Wahl = bMitMission && Auftrag.weatherPreset >= 0 ? static_cast<EHimWetterwahl>(Auftrag.weatherPreset + 1) : P.Wetter;
	const float Stunde = bMitMission && Auftrag.localHour >= 0 ? static_cast<float>(Auftrag.localHour) : P.Ortszeit;

	if (!Wetter) Wetter = GetWorld()->SpawnActor<AHimWetter>();
	if (!Welt) Welt = GetWorld()->SpawnActor<AHimWelt>();
	double Hoehe = 300;
	if (StartPlatz >= 0)
	{
		const hw::Airport& A = Db.Airports()[static_cast<size_t>(StartPlatz)];
		const hw::WeatherReport& B = Wetter->Bericht();
		bool bEndeB = false;
		int32 Bahn = hw::BestRunway(Db, A, B.windFromDeg, B.windKt, bEndeB);
		if (!bMitMission && P.Bahnende >= 0 && P.Bahnende / 2 < A.runwayCount) { Bahn = P.Bahnende / 2; bEndeB = P.Bahnende % 2 == 1; }
		const hw::Runway& R = Db.RunwayOf(A, FMath::Max(0, Bahn));
		StartKurs = hw::Wrap360(R.HeadingA() + (bEndeB ? 180.0 : 0.0));
		const hw::LatLon Ende = bEndeB ? R.b : R.a;
		// Am Boden: 25 m hinter dem Bahnanfang. In der Luft: 2 km davor im Anflug.
		StartOrt = StartAgl > 0 ? hw::Destination(Ende, StartKurs + 180.0, 2000.0) : hw::Destination(Ende, StartKurs, 25.0);
		Hoehe = A.elevM + 50;
	}
	StartFahrt = StartAgl > 0 ? (Spec.power == hw::PowerKind::None ? Spec.vCruise : FMath::Lerp(Spec.vApp, Spec.vCruise, 0.7)) : 0.0;

	Welt->SetzeGeoid(0);
	Welt->Aufbauen(StartOrt);
	Wetter->Einrichten(Welt, Wahl, Stunde, StartOrt);

	if (Flieger) { Flieger->Destroy(); Flieger = nullptr; }
	FActorSpawnParameters SP;
	SP.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	Flieger = GetWorld()->SpawnActor<AHimFlugzeug>(FlugzeugKlasse, FTransform::Identity, SP);
	FString Fehler;
	if (!Flieger->Laden(FlugzeugId, Welt, Wetter, Ton, Fehler))
	{
		UE_LOG(LogHimmelsweit, Error, TEXT("Flugzeug: %s"), *Fehler);
		Flieger->Destroy();
		Flieger = nullptr;
		Letztes = FHimErgebnis();
		Letztes.Titel = TEXT("Das Flugzeug konnte nicht geladen werden");
		Letztes.Text = Fehler;
		Wechsle(EHimPhase::Ergebnis);
		return;
	}
	if (APlayerController* PC = GetWorld()->GetFirstPlayerController())
	{
		APawn* Alt = PC->GetPawn();
		PC->Possess(Flieger);
		if (Alt && Alt != Flieger && !Alt->IsA<AHimFlugzeug>()) Alt->Destroy();
	}
	Flieger->Warten(StartOrt, Hoehe + FMath::Max(0.0, StartAgl), StartKurs);
	Lauf.Abort();
	Landung = hw::LandingScore();
	LandungVor = 999.f;
	bBewertungOffen = false;
	SeitAbsturz = 0.f;
	Geladen = 0.f;
	Wechsle(EHimPhase::Laedt);
}

void AHimSpielmodus::Abheben()
{
	const UHimSpielinstanz* G = Spiel();
	hw::StartConditions S;
	S.pos = StartOrt;
	S.headingDeg = StartKurs;
	S.altAglM = StartAgl;
	S.iasKt = StartFahrt;
	S.payloadKg = bMitMission ? Auftrag.payloadKg : 0.0;
	S.fuelFraction = bMitMission ? Auftrag.fuel : 0.7;
	const double Oben = StartPlatz >= 0 ? G->Flughaefen.Airports()[static_cast<size_t>(StartPlatz)].elevM + 1500 : 9000.0;
	double H = 0;
	if (Welt->Bodenhoehe(StartOrt, Oben, H)) S.terrainM = H;
	else S.terrainM = StartPlatz >= 0 ? G->Flughaefen.Airports()[static_cast<size_t>(StartPlatz)].elevM + Welt->Geoid() : 0.0;
	if (!Flieger->Starten(S, bMitMission || G->Plan.bTriebwerkAn))
	{
		Beenden(false, TEXT("Der Flug konnte an diesem Ort nicht gestartet werden."));
		return;
	}
	LetzterOrt = StartOrt;
	SchrittVorher = 0;
	if (bMitMission) Lauf.Start(Auftrag, G->Flughaefen, Flieger->Zustand());
	Wechsle(EHimPhase::Flug);
}

void AHimSpielmodus::Tick(float Dt)
{
	Super::Tick(Dt);
	APlayerController* PC = GetWorld()->GetFirstPlayerController();
	UHimSpielinstanz* G = Spiel();
	if (!PC || !G) return;
	const AHimSteuerung* St = Cast<AHimSteuerung>(PC);
	const bool bPauseTaste = !(St && St->Belegt()) && G->Eingabe.Gedrueckt(PC, EHimAktion::Pause);

	switch (Jetzt)
	{
	case EHimPhase::Laedt:
		Geladen = Welt->Ladestand();
		if (Geladen >= 1.f) Abheben();
		else if (bPauseTaste) ZumMenue();
		return;
	case EHimPhase::Pause:
		if (bPauseTaste) SetzePause(false);
		return;
	case EHimPhase::Flug: break;
	default: return;
	}

	if (bPauseTaste) { SetzePause(true); return; }
	if (G->Eingabe.Gedrueckt(PC, EHimAktion::Neustart)) { StarteFlug(); return; }

	const hw::FlightState& Z = Flieger->Zustand();
	hw::CareerData& K = G->Karriere;
	K.flightSeconds += Dt;
	if (!Z.onGround) K.distanceM += FMath::Min(hw::DistanceM(LetzterOrt, Z.pos), 5000.0);
	LetzterOrt = Z.pos;
	LandungVor += Dt;

	if (Z.crashed)
	{
		if (SeitAbsturz == 0.f)
		{
			hw::ApplyCrash(K, Flieger->Daten());
			Ton->Spiele(hw::UiSound::Fail);
		}
		SeitAbsturz += Dt;
		if (SeitAbsturz > 2.5f)
		{
			Letztes = FHimErgebnis();
			Letztes.bAbsturz = true;
			Letztes.Titel = TEXT("Absturz");
			Letztes.Text = ZuFString(Flieger->Physik().CrashReason());
			Lauf.Abort();
			G->Speichern();
			Wechsle(EHimPhase::Ergebnis);
		}
		return;
	}
	BewerteLandung();

	if (Lauf.Status() == hw::MissionStatus::Running)
	{
		Lauf.Update(Z, G->Flughaefen, Dt);
		if (Lauf.StepIndex() != SchrittVorher)
		{
			SchrittVorher = Lauf.StepIndex();
			if (Lauf.Status() == hw::MissionStatus::Running) Ton->Spiele(hw::UiSound::Success, 0.6f);
		}
		if (Lauf.Status() == hw::MissionStatus::Success) Beenden(true, FString());
		else if (Lauf.Status() == hw::MissionStatus::Failed) Beenden(false, ZuFString(Lauf.FailReason()));
	}
}

void AHimSpielmodus::BewerteLandung()
{
	const hw::FlightState& Z = Flieger->Zustand();
	const hw::Touchdown& T = Flieger->Physik().LastTouchdown();
	if (!T.valid) return;
	// Erst werten, wenn das Flugzeug langsam genug ausgerollt ist
	if (!Z.onGround || Z.gsKt > 25.0) { bBewertungOffen = true; return; }
	if (!bBewertungOffen) return;
	bBewertungOffen = false;
	UHimSpielinstanz* G = Spiel();
	const int32 A = G->Flughaefen.Nearest(T.pos, 8000.0);
	Landung = hw::RateLanding(T, Flieger->Daten(), G->Flughaefen, A >= 0 ? &G->Flughaefen.Airports()[static_cast<size_t>(A)] : nullptr);
	Flieger->Physik().ClearTouchdown();
	if (!Landung.valid) return;
	LandungVor = 0.f;
	G->Karriere.landings++;
	G->Karriere.bestLanding = FMath::Max(G->Karriere.bestLanding, Landung.points);
	G->Speichern();
	Ton->Spiele(Landung.points >= 50 ? hw::UiSound::Success : hw::UiSound::Fail, 0.7f);
}

void AHimSpielmodus::Beenden(bool bErfolg, const FString& Text)
{
	UHimSpielinstanz* G = Spiel();
	Letztes = FHimErgebnis();
	Letztes.bErfolg = bErfolg;
	Letztes.Titel = bErfolg ? ZuFString(Auftrag.title) + TEXT(" - geschafft!") : FString(TEXT("Leider nicht geschafft"));
	Letztes.Text = Text;
	Letztes.Landung = Landung;
	if (bErfolg)
	{
		Letztes.Lohn = hw::ApplySuccess(G->Karriere, Auftrag, Landung);
		if (Letztes.Lohn.newLicense) Letztes.Text = FString(TEXT("Neue Lizenz: ")) + ZuFString(hw::LicenseName(G->Karriere.license));
		for (const hw::Mission& M : hw::AllMissions())
			if (Auftrag.type != hw::MissionType::Cargo && M.requires_ == Auftrag.id && hw::WhyLocked(G->Karriere, M).empty()) { Letztes.Naechste = ZuFString(M.id); break; }
		if (Auftrag.type == hw::MissionType::Cargo) G->AuftraegeErneuern();
	}
	Ton->Spiele(bErfolg ? hw::UiSound::Success : hw::UiSound::Fail);
	Lauf.Abort();
	G->Speichern();
	Wechsle(EHimPhase::Ergebnis);
}

void AHimSpielmodus::SetzePause(bool bAn)
{
	if (bAn && Jetzt == EHimPhase::Flug) Wechsle(EHimPhase::Pause);
	else if (!bAn && Jetzt == EHimPhase::Pause) Wechsle(EHimPhase::Flug);
}

void AHimSpielmodus::ZumMenue()
{
	Lauf.Abort();
	if (Spiel())
	{
		Spiel()->Plan.Mission.Empty();
		Spiel()->Speichern();
	}
	Wechsle(EHimPhase::Menue);
}

void AHimSpielmodus::EinstellungenGeaendert()
{
	UHimSpielinstanz* G = Spiel();
	G->EinstellungenAnwenden();
	if (Welt) Welt->Einstellen(G->Einstellungen);
	G->Speichern();
}

void AHimSpielmodus::SchluesselGeaendert()
{
	if (!Welt) return;
	Welt->Verwerfen();
	if (Jetzt != EHimPhase::Menue) Welt->Einstellen(Spiel()->Einstellungen);
}
