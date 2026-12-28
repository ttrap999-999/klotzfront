#include "HimFlugzeug.h"
#include "HimInstrumente.h"
#include "HimMaterial.h"
#include "HimSpielinstanz.h"
#include "HimTon.h"
#include "HimWelt.h"
#include "HimWetter.h"
#include "Camera/CameraComponent.h"
#include "Camera/PlayerCameraManager.h"
#include "Components/SpotLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Components/WidgetComponent.h"
#include "Engine/StaticMesh.h"
#include "GameFramework/PlayerController.h"
#include "ProceduralMeshComponent.h"

namespace
{
FVector Zu(const hw::Vec3& V) { return FVector(V.x, V.y, V.z); }

struct FSchalterInfo { const TCHAR* Name; double X, Y; };
// Reihenfolge wie EHimSchalter; Ort auf dem Brett (0..1 von links oben)
const FSchalterInfo kSchalter[] = {
	{TEXT("Zündung"), 0.07, 0.88}, {TEXT("Anlasser"), 0.145, 0.88}, {TEXT("Benzin"), 0.22, 0.88}, {TEXT("Licht"), 0.295, 0.88}, {TEXT("Parkbremse"), 0.37, 0.88},
	{TEXT("Klappen"), 0.445, 0.88}, {TEXT("Fahrwerk"), 0.52, 0.88}, {TEXT("Bremsklappen"), 0.595, 0.88},
	{TEXT("Autopilot"), 0.69, 0.88}, {TEXT("Höhe"), 0.765, 0.88}, {TEXT("Kurs"), 0.84, 0.88}, {TEXT("Fahrt"), 0.915, 0.88}, {TEXT("Schub"), 0.0, 0.0}};
static_assert(UE_ARRAY_COUNT(kSchalter) == static_cast<int32>(EHimSchalter::Anzahl));
} // namespace

const TCHAR* AHimFlugzeug::SchalterName(EHimSchalter S) { return kSchalter[static_cast<int32>(S)].Name; }
FVector2D AHimFlugzeug::SchalterOrt(EHimSchalter S) { return FVector2D(kSchalter[static_cast<int32>(S)].X, kSchalter[static_cast<int32>(S)].Y); }

AHimFlugzeug::AHimFlugzeug()
{
	PrimaryActorTick.bCanEverTick = true;
	Modell = MakeUnique<hw::FlightModel>();
	Wurzel = CreateDefaultSubobject<USceneComponent>(TEXT("Wurzel"));
	RootComponent = Wurzel;
	KameraTeil = CreateDefaultSubobject<UCameraComponent>(TEXT("Kamera"));
	KameraTeil->SetupAttachment(Wurzel);
	KameraTeil->SetFieldOfView(80.f);
	Cockpit = CreateDefaultSubobject<USceneComponent>(TEXT("Cockpit"));
	Cockpit->SetupAttachment(Wurzel);
	Scheinwerfer = CreateDefaultSubobject<USpotLightComponent>(TEXT("Scheinwerfer"));
	Scheinwerfer->SetupAttachment(Wurzel);
	Scheinwerfer->SetRelativeLocation(FVector(250, 0, -40));
	Scheinwerfer->SetRelativeRotation(FRotator(-6, 0, 0));
	Scheinwerfer->SetIntensityUnits(ELightUnits::Candelas);
	Scheinwerfer->SetIntensity(60000.f);
	Scheinwerfer->SetAttenuationRadius(40000.f);
	Scheinwerfer->SetOuterConeAngle(24.f);
	Scheinwerfer->SetInnerConeAngle(8.f);
	Scheinwerfer->SetVisibility(false);
}

double AHimFlugzeug::GeoidM() const { return Welt ? Welt->Geoid() : 0.0; }

bool AHimFlugzeug::Laden(const FString& Id, AHimWelt* W, AHimWetter* We, UHimTonComponent* T, FString& Fehler)
{
	Welt = W;
	Wetter = We;
	Ton = T;
	AddTickPrerequisiteActor(Welt); // erst Ursprung versetzen, dann Flugzeug stellen
	const hw::AircraftSpec& S = hw::FindAircraft(ZuStd(Id));
	std::string F;
	if (!Modell->Load(ZuStd(HimDatenOrdner()), S, &F)) { Fehler = ZuFString(F); return false; }
	Modell->controlFilter = [this](const hw::FlightState& Z, const hw::Controls& C, double Dt)
	{
		hw::Controls K = bRealismus ? C : Hilfe.Update(Z, C, Modell->Spec(), Dt);
		if (Autopilot.targets.master) K = Autopilot.Update(Z, K, Modell->Spec(), Dt);
		Gefiltert = K;
		return K;
	};
	ModellBauen();
	CockpitBauen();
	AussenAbstand = S.power == hw::PowerKind::Piston ? 13.f : 17.f;
	Welt->UrsprungVersetzt.AddWeakLambda(this, [this](const FVector2D&)
	{
		// Ein Bild ohne Zeitverrechnung, damit nichts verschmiert
		if (const APlayerController* PC = Cast<APlayerController>(GetController()))
			if (PC->PlayerCameraManager) PC->PlayerCameraManager->SetGameCameraCutThisFrame();
	});
	return true;
}

// ---- Sichtbares Modell ------------------------------------------------------------------

void AHimFlugzeug::ModellBauen()
{
	TMap<hw::MeshMaterial, UMaterialInterface*> M;
	M.Add(hw::MeshMaterial::Paint, FHimMaterial::Neu(this, Lack, 0.25f));
	M.Add(hw::MeshMaterial::Accent, FHimMaterial::Neu(this, Zierfarbe, 0.25f));
	M.Add(hw::MeshMaterial::Dark, FHimMaterial::Neu(this, FLinearColor(0.02f, 0.02f, 0.022f), 0.6f));
	M.Add(hw::MeshMaterial::Metal, FHimMaterial::Neu(this, FLinearColor(0.55f, 0.56f, 0.58f), 0.3f, 1.f));
	M.Add(hw::MeshMaterial::Glass, FHimMaterial::Glas(this, FLinearColor(0.10f, 0.16f, 0.20f), 0.35f));
	M.Add(hw::MeshMaterial::Tire, FHimMaterial::Neu(this, FLinearColor(0.012f, 0.012f, 0.013f), 0.9f));
	M.Add(hw::MeshMaterial::PropDisc, FHimMaterial::Glas(this, FLinearColor(0.12f, 0.12f, 0.13f), 0.13f));
	M.Add(hw::MeshMaterial::Interior, FHimMaterial::Neu(this, FLinearColor(0.09f, 0.09f, 0.1f), 0.85f));

	double Spannweite = 0;
	for (const hw::MeshPart& P : hw::BuildAircraftMesh(Modell->Spec()))
	{
		UProceduralMeshComponent* C = NewObject<UProceduralMeshComponent>(this);
		C->SetupAttachment(Wurzel);
		C->SetMobility(EComponentMobility::Movable);
		C->SetRelativeLocation(Zu(P.pivot) * 100.0);
		TArray<FVector> V, N;
		TArray<int32> I;
		for (const hw::Vec3& X : P.vertices) { V.Add(Zu(X) * 100.0); Spannweite = FMath::Max(Spannweite, FMath::Abs(X.y + P.pivot.y)); }
		for (const hw::Vec3& X : P.normals) N.Add(Zu(X));
		for (const int X : P.indices) I.Add(X);
		if (P.name == "Rumpf")
		{
			// Rumpf im Bereich der Kabine als eigener Abschnitt: im Cockpit wird er ausgeblendet
			// (CockpitBauen stellt dafuer Seitenwaende bis zur Fensterkante hin).
			const hw::AircraftSpec& S = Modell->Spec();
			TArray<int32> Aussen, Kabine;
			for (int32 k = 0; k + 2 < I.Num(); k += 3)
			{
				const FVector Mi = (V[I[k]] + V[I[k + 1]] + V[I[k + 2]]) / 300.0 + Zu(P.pivot);
				const bool bKabine = Mi.X > S.eyeX - 1.3 && Mi.X < S.eyeX + BrettAbstand() + 0.05;
				(bKabine ? Kabine : Aussen).Append({I[k], I[k + 1], I[k + 2]});
			}
			C->CreateMeshSection_LinearColor(1, V, Kabine, N, TArray<FVector2D>(), TArray<FLinearColor>(), TArray<FProcMeshTangent>(), false);
			C->SetMaterial(1, M[P.material]);
			Rumpf = C;
			I = Aussen;
		}
		C->CreateMeshSection_LinearColor(0, V, I, N, TArray<FVector2D>(), TArray<FLinearColor>(), TArray<FProcMeshTangent>(), false);
		C->SetMaterial(0, M[P.material]);
		C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		if (P.material == hw::MeshMaterial::Glass || P.material == hw::MeshMaterial::PropDisc) C->SetCastShadow(false);
		C->RegisterComponent();
		Teile.Add(C);
		Bauplan.Add(P);
	}
	const float FluegelZ = Modell->Spec().power == hw::PowerKind::Piston ? 0.75f : 0.1f;
	const struct { double X, Y, Z; FLinearColor F; } L[] = {{0, -Spannweite, FluegelZ, {1, 0.02f, 0.02f}}, {0, Spannweite, FluegelZ, {0.02f, 1, 0.1f}}, {-4.4, 0, 0.6, {1, 1, 1}}};
	for (const auto& X : L)
	{
		UStaticMeshComponent* C = Koerper(TEXT("Sphere"), FVector(X.X, X.Y, X.Z), FVector(0.1), X.F);
		C->AttachToComponent(Wurzel, FAttachmentTransformRules::KeepRelativeTransform);
		C->SetMaterial(0, FHimMaterial::Neu(this, X.F, 0.5f, 0.f, 8.f));
		C->SetVisibility(false);
		Positionslichter.Add(C);
	}
}

UStaticMeshComponent* AHimFlugzeug::Koerper(const TCHAR* Form, FVector OrtM, FVector MasseM, FLinearColor Farbe, float Rauheit)
{
	UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(this);
	C->SetupAttachment(Cockpit);
	C->SetMobility(EComponentMobility::Movable);
	C->SetStaticMesh(LoadObject<UStaticMesh>(nullptr, *FString::Printf(TEXT("/Engine/BasicShapes/%s.%s"), Form, Form)));
	C->SetRelativeLocation(OrtM * 100.0);
	C->SetRelativeScale3D(MasseM); // Grundkoerper sind 1 m gross
	C->SetMaterial(0, FHimMaterial::Neu(this, Farbe, Rauheit));
	C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	C->SetCastShadow(false);
	C->RegisterComponent();
	return C;
}

double AHimFlugzeug::BrettAbstand() const { return Modell->Spec().power == hw::PowerKind::None ? 0.72 : 0.84; }

void AHimFlugzeug::CockpitBauen()
{
	const hw::AircraftSpec& S = Modell->Spec();
	const FVector Auge(S.eyeX, S.eyeY, S.eyeZ);
	const double Breite = S.power == hw::PowerKind::Piston ? 0.86 : S.power == hw::PowerKind::Jet ? 0.72 : 0.52;
	BrettGroesse = FVector2D(Breite, Breite * 0.47);
	// Oberkante 15 cm unter Augenhoehe: freie Sicht nach vorn, Schalterreihe noch im Bild
	BrettMitte = FVector(S.eyeX + BrettAbstand(), S.eyeY * 0.55, S.eyeZ - 0.15 - BrettGroesse.Y / 2);
	const FLinearColor Grau(0.045f, 0.047f, 0.052f), Schwarz(0.012f, 0.012f, 0.014f);

	USceneComponent* Halter = NewObject<USceneComponent>(this);
	Halter->SetupAttachment(Cockpit);
	Halter->SetRelativeLocation(BrettMitte * 100.0);
	Halter->SetRelativeRotation(FRotator(-BrettNeigung, 0, 0)); // Oberkante vom Piloten weg
	Halter->RegisterComponent();
	const auto AmBrett = [&](UStaticMeshComponent* C) { C->AttachToComponent(Halter, FAttachmentTransformRules::KeepRelativeTransform); return C; };
	AmBrett(Koerper(TEXT("Cube"), FVector(0.045, 0, 0), FVector(0.08, Breite + 0.05, BrettGroesse.Y + 0.04), Grau, 0.8f));
	AmBrett(Koerper(TEXT("Cube"), FVector(-0.01, 0, BrettGroesse.Y / 2 + 0.025), FVector(0.20, Breite + 0.08, 0.018), Schwarz, 0.95f));

	Brett = NewObject<UWidgetComponent>(this);
	Brett->SetupAttachment(Halter);
	const FVector2D Pixel(1536, 722);
	Brett->SetDrawSize(Pixel);
	Brett->SetPivot(FVector2D(0.5, 0.5));
	Brett->SetRelativeScale3D(FVector(Breite * 100.0 / Pixel.X));
	Brett->SetRelativeRotation(FRotator(0, 180, 0)); // Vorderseite zum Piloten
	Brett->SetBlendMode(EWidgetBlendMode::Opaque);
	Brett->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Brett->SetCastShadow(false);
	Brett->SetRedrawTime(1.f / 30.f);
	Brett->SetTickWhenOffscreen(false);
	if (UMaterialInterface* M = FHimMaterial::Basis(TEXT("M_HimAnzeige"))) Brett->SetMaterial(0, M);
	Brett->RegisterComponent();
	Brett->SetSlateWidget(SNew(SHimInstrumente).Flugzeug(this));

	Schalter.SetNum(static_cast<int32>(EHimSchalter::Anzahl));
	for (int32 i = 0; i < static_cast<int32>(EHimSchalter::Schub); ++i)
	{
		const EHimSchalter A = static_cast<EHimSchalter>(i);
		if (A == EHimSchalter::Fahrwerk && !S.retractableGear) continue;
		if (A == EHimSchalter::Bremsklappen && !S.hasSpoiler) continue;
		if (A == EHimSchalter::Klappen && !S.hasFlaps) continue;
		if (A >= EHimSchalter::Autopilot && !S.hasAutopilot) continue;
		if (A <= EHimSchalter::Benzin && S.power == hw::PowerKind::None) continue;
		const FVector2D P = SchalterOrt(A);
		const FVector Ort(-0.012, (P.X - 0.5) * BrettGroesse.X, (0.5 - P.Y) * BrettGroesse.Y);
		const bool bRot = A == EHimSchalter::Anlasser || A == EHimSchalter::Parkbremse;
		const double G = Breite * 0.02;
		Schalter[i] = AmBrett(Koerper(TEXT("Cube"), Ort, FVector(0.03, G, G * 1.9), bRot ? FLinearColor(0.5f, 0.03f, 0.02f) : FLinearColor(0.55f, 0.56f, 0.58f), 0.35f));
	}
	// Steuerknueppel
	Knueppel = NewObject<USceneComponent>(this);
	Knueppel->SetupAttachment(Cockpit);
	Knueppel->SetRelativeLocation((Auge + FVector(0.38, 0, -0.85)) * 100.0);
	Knueppel->RegisterComponent();
	const auto AmKnueppel = [&](UStaticMeshComponent* C) { C->AttachToComponent(Knueppel, FAttachmentTransformRules::KeepRelativeTransform); };
	AmKnueppel(Koerper(TEXT("Cylinder"), FVector(0, 0, 0.17), FVector(0.022, 0.022, 0.34), FLinearColor(0.4f, 0.4f, 0.42f), 0.3f));
	AmKnueppel(Koerper(TEXT("Cylinder"), FVector(0, 0, 0.38), FVector(0.036, 0.036, 0.12), Schwarz, 0.8f));
	// Schubhebel
	if (S.power != hw::PowerKind::None)
	{
		const double Seite = S.power == hw::PowerKind::Jet ? -0.32 : 0.30;
		Schubhebel = NewObject<USceneComponent>(this);
		Schubhebel->SetupAttachment(Cockpit);
		Schubhebel->SetRelativeLocation((Auge + FVector(0.42, Seite, -0.56)) * 100.0);
		Schubhebel->RegisterComponent();
		Koerper(TEXT("Cube"), Auge + FVector(0.42, Seite, -0.62), FVector(0.3, 0.10, 0.14), Grau, 0.8f);
		UStaticMeshComponent* A = Koerper(TEXT("Cylinder"), FVector(0, 0, 0.07), FVector(0.014, 0.014, 0.16), FLinearColor(0.5f, 0.5f, 0.52f), 0.3f);
		UStaticMeshComponent* B = Koerper(TEXT("Sphere"), FVector(0, 0, 0.16), FVector(0.045), Schwarz, 0.5f);
		A->AttachToComponent(Schubhebel, FAttachmentTransformRules::KeepRelativeTransform);
		B->AttachToComponent(Schubhebel, FAttachmentTransformRules::KeepRelativeTransform);
		Schalter[static_cast<int32>(EHimSchalter::Schub)] = B;
	}
	// Boden und Fensterrahmen
	const FLinearColor Dunkel(0.03f, 0.03f, 0.035f);
	const double Hinten = S.eyeX - 0.5, Vorn = BrettMitte.X + 0.12, Tief = S.eyeZ - 1.02, Kante = S.eyeZ - 0.30;
	Koerper(TEXT("Cube"), FVector((Hinten + Vorn) / 2, BrettMitte.Y, Tief), FVector(Vorn - Hinten, Breite + 0.16, 0.02), Dunkel, 0.95f);
	for (const double Seite : {-1.0, 1.0})
	{
		const double Y = BrettMitte.Y + Seite * (Breite / 2 + 0.07);
		Koerper(TEXT("Cube"), FVector((Hinten + Vorn) / 2, Y, (Tief + Kante) / 2), FVector(Vorn - Hinten, 0.02, Kante - Tief), Grau, 0.85f);
		Koerper(TEXT("Cube"), FVector((Hinten + Vorn) / 2, Y, Kante), FVector(Vorn - Hinten, 0.05, 0.025), Schwarz, 0.9f);
	}
	Koerper(TEXT("Cube"), FVector(Vorn, BrettMitte.Y, (Tief + Kante) / 2), FVector(0.02, Breite + 0.16, Kante - Tief), Dunkel, 0.95f);
	if (S.power == hw::PowerKind::Piston)
		for (const double Y : {-0.52, 0.52})
		{
			UStaticMeshComponent* H = Koerper(TEXT("Cylinder"), FVector(S.eyeX + 0.62, Y, S.eyeZ + 0.05), FVector(0.035, 0.035, 0.62), Grau, 0.7f);
			H->SetRelativeRotation(FRotator(38, 0, 0));
		}
}

// ---- Start ------------------------------------------------------------------------------

void AHimFlugzeug::Warten(hw::LatLon Ort, double Hoehe, double Kurs)
{
	bFliegt = false;
	Welt->Verfolge(Ort, Hoehe);
	const FVector P = Welt->NachUnreal(Ort, Hoehe);
	SetActorLocationAndRotation(P, Welt->LageNachUnreal(Kurs, 0, 0, P));
	Sicht = EHimKamera::Cockpit;
	KameraTeil->SetRelativeLocationAndRotation(FVector::ZeroVector, FRotator(-8, 0, 0));
}

bool AHimFlugzeug::Starten(const hw::StartConditions& S, bool bMotorAn)
{
	const UHimSpielinstanz* G = GetGameInstance<UHimSpielinstanz>();
	bRealismus = G && G->Einstellungen.bRealismus;
	hw::StartConditions K = S;
	K.engineRunning = bMotorAn || S.altAglM > 0;
	Pilot = hw::Controls();
	Pilot.ignition = Pilot.fuelValve = K.engineRunning;
	Pilot.throttle = S.altAglM > 0 ? 0.65 : 0.0;
	bParkbremse = S.altAglM <= 0;
	KlappenZiel = 0;
	bAnlassautomatik = false;
	bWarAufgesetzt = S.altAglM <= 0;
	bAbsturzGemeldet = bPause = bMaus = false;
	BodenM = S.terrainM;
	Gefiltert = Pilot;
	Modell->SetControls(Pilot);
	Modell->SetAtmosphere(Wetter->Luft(S.altAglM, S.terrainM));
	Modell->SetTerrainElevation(S.terrainM);
	if (!Modell->Reset(K)) return false;
	Autopilot.targets = hw::AutopilotTargets();
	Autopilot.Reset(Modell->State());
	Hilfe.Reset(Modell->State());
	Blick = FRotator::ZeroRotator;
	AussenGier = 25.f;
	AussenNick = 12.f;
	bLicht = Wetter->SonnenhoeheGrad() < 5.0;
	bFliegt = true;
	bWarInnen = Sicht != EHimKamera::Cockpit; // Umschalten erzwingen
	Bewegen(0.f);
	KameraStellen(0.f);
	return true;
}

// ---- Eingabe ----------------------------------------------------------------------------

bool AHimFlugzeug::Schalterstellung(EHimSchalter S) const
{
	const hw::AutopilotTargets& A = Autopilot.targets;
	switch (S)
	{
	case EHimSchalter::Zuendung: return Pilot.ignition;
	case EHimSchalter::Anlasser: return Pilot.starter;
	case EHimSchalter::Benzin: return Pilot.fuelValve;
	case EHimSchalter::Licht: return bLicht;
	case EHimSchalter::Parkbremse: return bParkbremse;
	case EHimSchalter::Klappen: return KlappenZiel > 0.01f;
	case EHimSchalter::Fahrwerk: return Pilot.gearDown;
	case EHimSchalter::Bremsklappen: return Pilot.spoiler > 0.01;
	case EHimSchalter::Autopilot: return A.master;
	case EHimSchalter::ApHoehe: return A.master && A.altitude;
	case EHimSchalter::ApKurs: return A.master && A.heading;
	case EHimSchalter::ApFahrt: return A.master && A.speed;
	default: return false;
	}
}

void AHimFlugzeug::Betaetige(EHimSchalter S, int32 R)
{
	hw::AutopilotTargets& A = Autopilot.targets;
	const hw::FlightState& Z = Modell->State();
	const hw::AircraftSpec& D = Modell->Spec();
	const bool bKlick = R == 0; // 0 = Klick, +-1 = Mausrad
	const auto KanalAn = [&](bool& Kanal) { if (!A.master) { Autopilot.Engage(Z, true); A.heading = A.altitude = A.speed = false; Kanal = true; } else Kanal = !Kanal; };
	switch (S)
	{
	case EHimSchalter::Zuendung: if (bKlick) { Pilot.ignition = !Pilot.ignition; bAnlassautomatik = false; } break;
	case EHimSchalter::Anlasser: break; // wird gehalten, siehe SchalterBenutzen
	case EHimSchalter::Benzin: if (bKlick) Pilot.fuelValve = !Pilot.fuelValve; break;
	case EHimSchalter::Licht: if (bKlick) bLicht = !bLicht; break;
	case EHimSchalter::Parkbremse: if (bKlick) bParkbremse = !bParkbremse; break;
	case EHimSchalter::Klappen:
		if (!D.hasFlaps) return;
		KlappenZiel = bKlick ? (KlappenZiel > 0.99f ? 0.f : KlappenZiel + 1.f / 3.f) : KlappenZiel - R / 3.f;
		KlappenZiel = FMath::Clamp(FMath::RoundToFloat(KlappenZiel * 3.f) / 3.f, 0.f, 1.f);
		break;
	case EHimSchalter::Fahrwerk:
		if (!D.retractableGear || (Z.onGround && Pilot.gearDown) || !bKlick) return;
		Pilot.gearDown = !Pilot.gearDown;
		if (Ton) Ton->Spiele(hw::UiSound::GearMove, 0.7f);
		return;
	case EHimSchalter::Bremsklappen:
		if (!D.hasSpoiler) return;
		Pilot.spoiler = bKlick ? (Pilot.spoiler > 0.01 ? 0.0 : 1.0) : FMath::Clamp(Pilot.spoiler - R * 0.25, 0.0, 1.0);
		break;
	case EHimSchalter::Autopilot:
		if (!D.hasAutopilot || !bKlick) return;
		Autopilot.Engage(Z, !A.master);
		if (!A.master) Pilot.throttle = Gefiltert.throttle; // Schub stossfrei uebernehmen
		break;
	case EHimSchalter::ApHoehe:
		if (!D.hasAutopilot) return;
		if (bKlick) KanalAn(A.altitude);
		else
		{
			// auf volle 100 Fuss ueber Meer runden
			const double Ft = (A.altitudeM - GeoidM()) * hw::kMToFt;
			A.altitudeM = (FMath::RoundToDouble(Ft / 100.0) + R) * 100.0 * hw::kFtToM + GeoidM();
		}
		break;
	case EHimSchalter::ApKurs:
		if (!D.hasAutopilot) return;
		if (bKlick) KanalAn(A.heading);
		else A.headingDeg = hw::Wrap360(FMath::RoundToDouble(A.headingDeg / 5.0) * 5.0 + R * 5.0);
		break;
	case EHimSchalter::ApFahrt:
		if (!D.hasAutopilot) return;
		if (bKlick) KanalAn(A.speed);
		else A.speedKt = FMath::Clamp(FMath::RoundToDouble(A.speedKt / 5.0) * 5.0 + R * 5.0, D.vs1 * 1.2, D.vne * 0.95);
		break;
	default: return;
	}
	if (Ton) Ton->Spiele(hw::UiSound::Switch, 0.6f);
}

void AHimFlugzeug::SchalterBenutzen(float)
{
	Unter = EHimSchalter::Anzahl;
	Schalterhinweis.Reset();
	APlayerController* PC = Cast<APlayerController>(GetController());
	FVector O, R;
	if (!PC || Sicht != EHimKamera::Cockpit || bMaus || !PC->DeprojectMousePositionToWorld(O, R)) { bSchubZiehen = false; return; }
	double Best = 1e9;
	for (int32 i = 0; i < Schalter.Num(); ++i)
	{
		if (!Schalter[i]) continue;
		const FVector P = Schalter[i]->GetComponentLocation();
		const double Entlang = FVector::DotProduct(P - O, R);
		const double Abstand = FVector::Dist(P, O + R * Entlang);
		const double Radius = i == static_cast<int32>(EHimSchalter::Schub) ? 4.5 : BrettGroesse.X * 3.2; // cm
		if (Entlang > 0 && Abstand < Radius && Abstand < Best) { Best = Abstand; Unter = static_cast<EHimSchalter>(i); }
	}
	const bool bUnten = PC->IsInputKeyDown(EKeys::LeftMouseButton);
	if (bSchubZiehen)
	{
		float X = 0, Y = 0;
		PC->GetInputMouseDelta(X, Y);
		Pilot.throttle = FMath::Clamp(Pilot.throttle + Y * 0.02, 0.0, 1.0);
		bSchubZiehen = bUnten;
		Schalterhinweis = FString::Printf(TEXT("Schub %d %%"), FMath::RoundToInt32(Pilot.throttle * 100));
		return;
	}
	if (Unter == EHimSchalter::Anzahl) return;
	const bool bRad = Unter == EHimSchalter::Klappen || Unter == EHimSchalter::Bremsklappen || (Unter >= EHimSchalter::ApHoehe && Unter <= EHimSchalter::ApFahrt);
	Schalterhinweis = Unter == EHimSchalter::Schub ? FString(TEXT("Schubhebel: ziehen oder Mausrad"))
		: Unter == EHimSchalter::Anlasser ? FString(TEXT("Anlasser: gedrückt halten"))
		: FString(SchalterName(Unter)) + (bRad ? TEXT(": klicken oder Mausrad") : TEXT(": klicken"));
	if (PC->WasInputKeyJustPressed(EKeys::LeftMouseButton))
	{
		if (Unter == EHimSchalter::Schub) bSchubZiehen = true;
		else Betaetige(Unter, 0);
	}
	const int32 Rad = (PC->WasInputKeyJustPressed(EKeys::MouseScrollUp) ? 1 : 0) - (PC->WasInputKeyJustPressed(EKeys::MouseScrollDown) ? 1 : 0);
	if (Rad != 0)
	{
		if (Unter == EHimSchalter::Schub) Pilot.throttle = FMath::Clamp(Pilot.throttle + Rad * 0.05, 0.0, 1.0);
		else if (bRad) Betaetige(Unter, Rad);
	}
}

void AHimFlugzeug::Eingaben(float Dt)
{
	const APlayerController* PC = Cast<APlayerController>(GetController());
	UHimSpielinstanz* G = GetGameInstance<UHimSpielinstanz>();
	if (!PC || !G) return;
	FHimEingabe& E = G->Eingabe;
	const FHimEinstellungen& K = G->Einstellungen;
	using A = EHimAktion;
	const hw::FlightState& Z = Modell->State();

	SchalterBenutzen(Dt);

	Pilot.aileron = E.Achse(PC, A::Querruder, Dt, K);
	Pilot.elevator = E.Achse(PC, A::Hoehenruder, Dt, K);
	Pilot.rudder = E.Achse(PC, A::Seitenruder, Dt, K);
	if (E.Gedrueckt(PC, A::Maussteuerung)) bMaus = !bMaus;
	if (bMaus)
	{
		float X = 0, Y = 0;
		int32 B = 0, H = 0;
		PC->GetViewportSize(B, H);
		if (H > 0 && PC->GetMousePosition(X, Y))
		{
			// Mausweg ab Bildmitte = Knueppelausschlag
			Pilot.aileron = FMath::Clamp(Pilot.aileron + hw::ShapeAxis((X - B * 0.5) / (H * 0.4), 0.04, 0.3, false), -1.0, 1.0);
			Pilot.elevator = FMath::Clamp(Pilot.elevator + hw::ShapeAxis((Y - H * 0.5) / (H * 0.4), 0.04, 0.3, false), -1.0, 1.0);
		}
	}
	Pilot.throttle = FMath::Clamp(Pilot.throttle + E.Achse(PC, A::Schub, Dt, K) * 0.55 * Dt, 0.0, 1.0);
	float Hebelwert = 0;
	if (E.Hebel(PC, A::SchubHebel, K, Hebelwert)) Pilot.throttle = Hebelwert;

	const double Tr = (E.Gehalten(PC, A::TrimmHoch) ? 1.0 : 0.0) - (E.Gehalten(PC, A::TrimmTief) ? 1.0 : 0.0);
	Pilot.elevatorTrim = FMath::Clamp(Pilot.elevatorTrim + Tr * 0.25 * Dt, -1.0, 1.0);

	if (E.Gedrueckt(PC, A::Parkbremse)) Betaetige(EHimSchalter::Parkbremse, 0);
	// Einsteiger: Parkbremse loest sich beim Gasgeben von selbst
	if (!bRealismus && Pilot.throttle > 0.3) bParkbremse = false;
	const bool bBremse = bParkbremse || E.Gehalten(PC, A::Bremse);
	Pilot.brakeLeft = Pilot.brakeRight = bBremse ? 1.0 : 0.0;
	if (E.Gedrueckt(PC, A::KlappenRaus)) Betaetige(EHimSchalter::Klappen, -1);
	if (E.Gedrueckt(PC, A::KlappenRein)) Betaetige(EHimSchalter::Klappen, 1);
	Pilot.flaps = KlappenZiel;
	if (E.Gedrueckt(PC, A::Fahrwerk)) Betaetige(EHimSchalter::Fahrwerk, 0);
	if (Modell->Spec().hasSpoiler)
	{
		if (E.Gedrueckt(PC, A::Bremsklappen)) Pilot.spoiler = 1.0;
		else if (!E.Gehalten(PC, A::Bremsklappen) && PC->WasInputKeyJustReleased(E.Finde(A::Bremsklappen).Plus)) Pilot.spoiler = 0.0;
		else if (E.Finde(A::Bremsklappen).PadPlus.IsValid() && PC->WasInputKeyJustReleased(E.Finde(A::Bremsklappen).PadPlus)) Pilot.spoiler = 0.0;
	}
	if (E.Gedrueckt(PC, A::Licht)) Betaetige(EHimSchalter::Licht, 0);

	// Triebwerk
	if (E.Gedrueckt(PC, A::Triebwerk))
	{
		const bool bAn = !(Z.engineRunning || bAnlassautomatik);
		Pilot.ignition = Pilot.fuelValve = bAn;
		bAnlassautomatik = bAn;
	}
	if (Z.engineRunning) bAnlassautomatik = false;
	const bool bSchalter = Unter == EHimSchalter::Anlasser && PC->IsInputKeyDown(EKeys::LeftMouseButton);
	Pilot.starter = bAnlassautomatik || bSchalter || E.Gehalten(PC, A::Anlasser);

	// Autopilot
	if (E.Gedrueckt(PC, A::Autopilot)) Betaetige(EHimSchalter::Autopilot, 0);
	if (E.Gedrueckt(PC, A::ApHoeheHoch)) Betaetige(EHimSchalter::ApHoehe, 1);
	if (E.Gedrueckt(PC, A::ApHoeheTief)) Betaetige(EHimSchalter::ApHoehe, -1);
	if (E.Gedrueckt(PC, A::ApKursRechts)) Betaetige(EHimSchalter::ApKurs, 1);
	if (E.Gedrueckt(PC, A::ApKursLinks)) Betaetige(EHimSchalter::ApKurs, -1);
	if (E.Gedrueckt(PC, A::ApFahrtHoch)) Betaetige(EHimSchalter::ApFahrt, 1);
	if (E.Gedrueckt(PC, A::ApFahrtTief)) Betaetige(EHimSchalter::ApFahrt, -1);

	if (E.Gedrueckt(PC, A::Kamera)) WechsleKamera();
	if (E.Gedrueckt(PC, A::Anzeige)) bAnzeige = !bAnzeige;
}

void AHimFlugzeug::WechsleKamera()
{
	Sicht = static_cast<EHimKamera>((static_cast<int32>(Sicht) + 1) % 3);
	if (Sicht == EHimKamera::Frei)
	{
		const hw::FlightState& Z = Modell->State();
		FreiOrt = hw::Destination(Z.pos, Z.headingDeg + 150.0, 25.0);
		FreiHoehe = Z.altM + 6.0;
		FreiBlick = FRotator(-10, Z.headingDeg - 30.0, 0); // Gier = Kompasskurs
	}
}

// ---- Ablauf -----------------------------------------------------------------------------

void AHimFlugzeug::Tick(float Dt)
{
	Super::Tick(Dt);
	if (!bFliegt) return;
	if (!bPause)
	{
		Zeit += Dt;
		Eingaben(Dt);
		const hw::FlightState& Z = Modell->State();
		double H = 0;
		if (Welt->Bodenhoehe(Z.pos, Z.altM, H)) BodenM = H;
		Modell->SetTerrainElevation(BodenM);
		Modell->SetAtmosphere(Wetter->Luft(Z.aglM, BodenM));
		Modell->SetControls(Pilot);
		Modell->Advance(FMath::Min(Dt, 0.25f));
		Bewegen(Dt);
	}
	else if (Welt) Bewegen(0.f); // Ursprung kann auch in der Pause wandern
	KameraStellen(Dt);
	Klang();
}

void AHimFlugzeug::Bewegen(float Dt)
{
	const hw::FlightState& Z = Modell->State();
	Welt->Verfolge(Z.pos, Z.altM);
	const FVector P = Welt->NachUnreal(Z.pos, Z.altM);
	SetActorLocationAndRotation(P, Welt->LageNachUnreal(Z.headingDeg, Z.pitchDeg, Z.rollDeg, P));

	// Bewegliche Teile
	const float Drehzahl = static_cast<float>(Z.rpm);
	PropWinkel = FMath::Fmod(PropWinkel + Drehzahl * 6.f * Dt, 360.f);
	const bool bInnen = Sicht == EHimKamera::Cockpit;
	for (int32 i = 0; i < Teile.Num(); ++i)
	{
		const hw::MeshPart& T = Bauplan[i];
		double W = 0;
		bool bZeigen = true;
		switch (T.anim)
		{
		case hw::MeshAnim::AileronL: W = -Z.aileronPos; break;
		case hw::MeshAnim::AileronR: W = Z.aileronPos; break;
		case hw::MeshAnim::Elevator: W = -Z.elevatorPos; break;
		case hw::MeshAnim::Rudder: W = Z.rudderPos; break;
		case hw::MeshAnim::FlapL:
		case hw::MeshAnim::FlapR: W = -35.0 * Z.flapsPos; break;
		case hw::MeshAnim::SpoilerL:
		case hw::MeshAnim::SpoilerR: W = 60.0 * Z.spoilerPos; break;
		case hw::MeshAnim::Propeller: W = PropWinkel; bZeigen = Drehzahl < 500.f || T.name == "Spinner"; break;
		case hw::MeshAnim::PropDisc: bZeigen = Drehzahl >= 500.f; break;
		case hw::MeshAnim::Gear: W = 88.0 * (1.0 - Z.gearPos); bZeigen = Z.gearPos > 0.03; break;
		case hw::MeshAnim::GearSteer: W = Pilot.rudder * 12.0; break;
		default: break;
		}
		if (T.material == hw::MeshMaterial::Glass && bInnen) bZeigen = false;
		if (T.anim != hw::MeshAnim::None) Teile[i]->SetRelativeRotation(FQuat(Zu(T.axis), FMath::DegreesToRadians(W)));
		Teile[i]->SetVisibility(bZeigen);
	}

	// Cockpit
	if (bInnen != bWarInnen)
	{
		bWarInnen = bInnen;
		Cockpit->SetVisibility(bInnen, true);
		if (Rumpf) Rumpf->SetMeshSectionVisible(1, !bInnen);
	}
	if (bInnen)
	{
		for (int32 i = 0; i < static_cast<int32>(EHimSchalter::Schub); ++i)
			if (Schalter[i])
				Schalter[i]->SetRelativeRotation(FRotator(Schalterstellung(static_cast<EHimSchalter>(i)) ? 24 : -24, 0, 0));
		Knueppel->SetRelativeRotation(FRotator(Gefiltert.elevator * 14.0, 0, 0).Quaternion() * FRotator(0, 0, Gefiltert.aileron * 14.0).Quaternion());
		if (Schubhebel) Schubhebel->SetRelativeRotation(FRotator(25.0 - 50.0 * Gefiltert.throttle, 0, 0));
	}
	Scheinwerfer->SetVisibility(bLicht);
	for (int32 i = 0; i < Positionslichter.Num(); ++i)
		Positionslichter[i]->SetVisibility(bLicht && (i < 2 || FMath::Fmod(Zeit, 1.2f) < 0.12f));

	// Ereignisse
	const hw::Touchdown& A = Modell->LastTouchdown();
	if (Z.onGround && !bWarAufgesetzt && A.valid)
	{
		bWarAufgesetzt = true;
		Kopfwackeln = static_cast<float>(FMath::Clamp(FMath::Abs(A.vsFpm) / 400.0, 0.2, 1.5));
		if (Ton) Ton->Spiele(hw::UiSound::Touchdown, static_cast<float>(FMath::Clamp(FMath::Abs(A.vsFpm) / 300.0, 0.3, 1.0)));
		BeiAufsetzen(static_cast<float>(FMath::Abs(A.vsFpm)));
	}
	if (Z.aglM > 2.0) bWarAufgesetzt = false;
	if (Z.crashed && !bAbsturzGemeldet)
	{
		bAbsturzGemeldet = true;
		Kopfwackeln = 3.f;
		BeiAbsturz(ZuFString(Modell->CrashReason()));
	}
}

void AHimFlugzeug::KameraStellen(float Dt)
{
	const APlayerController* PC = Cast<APlayerController>(GetController());
	UHimSpielinstanz* G = GetGameInstance<UHimSpielinstanz>();
	const hw::FlightState& Z = Modell->State();
	float BX = 0, BY = 0;
	bool bZoom = false;
	if (PC && G && !bPause)
	{
		BX = G->Eingabe.Achse(PC, EHimAktion::BlickX, Dt, G->Einstellungen) * 110.f * Dt;
		BY = G->Eingabe.Achse(PC, EHimAktion::BlickY, Dt, G->Einstellungen) * 80.f * Dt;
		if (PC->IsInputKeyDown(EKeys::RightMouseButton))
		{
			float X = 0, Y = 0;
			PC->GetInputMouseDelta(X, Y);
			BX += X * 2.2f;
			BY += Y * 2.2f;
		}
		bZoom = G->Eingabe.Gehalten(PC, EHimAktion::Zoom);
		if (Sicht == EHimKamera::Aussen)
			AussenAbstand = FMath::Clamp(AussenAbstand * (PC->WasInputKeyJustPressed(EKeys::MouseScrollUp) ? 0.9f : PC->WasInputKeyJustPressed(EKeys::MouseScrollDown) ? 1.1f : 1.f), 7.f, 120.f);
	}
	KameraTeil->SetFieldOfView(FMath::FInterpTo(KameraTeil->FieldOfView, bZoom ? 35.f : 80.f, Dt, 8.f));
	Kopfwackeln = FMath::Max(0.f, Kopfwackeln - Dt * 1.6f);

	switch (Sicht)
	{
	case EHimKamera::Cockpit:
	{
		const hw::AircraftSpec& S = Modell->Spec();
		Blick.Yaw = FMath::Clamp(Blick.Yaw + BX, -150.0, 150.0);
		Blick.Pitch = FMath::Clamp(Blick.Pitch + BY, -65.0, 80.0);
		// Kopf folgt leicht den Beschleunigungen, Rollen auf der Bahn ruettelt
		const double Rollen = Z.onGround ? FMath::Clamp(Z.gsKt / 60.0, 0.0, 1.0) * 0.12 : 0.0;
		const double Ruck = Kopfwackeln * 1.6 * FMath::Sin(Zeit * 38.f) + Rollen * FMath::Sin(Zeit * 71.f) + Wetter->Zustand().turbulence * 0.25 * FMath::Sin(Zeit * 17.f);
		const FVector O(S.eyeX * 100.0, S.eyeY * 100.0, S.eyeZ * 100.0 - FMath::Clamp((Z.nz - 1.0) * 0.8, -2.0, 3.0) + Ruck);
		KameraTeil->SetRelativeLocationAndRotation(O, Blick + FRotator(-9, 0, 0));
		break;
	}
	case EHimKamera::Aussen:
	{
		AussenGier = FRotator::NormalizeAxis(AussenGier + BX);
		AussenNick = FMath::Clamp(AussenNick - BY, -20.f, 85.f);
		const FVector Ziel = GetActorLocation() + FVector(0, 0, 40);
		const FRotator R(-AussenNick, Z.headingDeg - 90.0 + AussenGier, 0);
		FVector P = Ziel - R.Vector() * AussenAbstand * 100.0;
		P.Z = FMath::Max(P.Z, GetActorLocation().Z - (Z.aglM - 0.6) * 100.0 - 60.0); // nicht unter den Boden
		KameraTeil->SetWorldLocationAndRotation(P, (Ziel - P).Rotation());
		break;
	}
	case EHimKamera::Frei:
	{
		FreiBlick.Yaw += BX;
		FreiBlick.Pitch = FMath::Clamp(FreiBlick.Pitch + BY, -89.0, 89.0);
		if (PC && G && !bPause)
		{
			FHimEingabe& E = G->Eingabe;
			const double V = 40.0 * Dt * (bZoom ? 0.2 : 1.0);
			const double Vor = E.Achse(PC, EHimAktion::FreiVor, Dt, G->Einstellungen) * V, Seite = E.Achse(PC, EHimAktion::FreiSeite, Dt, G->Einstellungen) * V;
			const double N = FMath::DegreesToRadians(FreiBlick.Pitch);
			if (FMath::Abs(Vor) > 1e-6) FreiOrt = hw::Destination(FreiOrt, FreiBlick.Yaw, Vor * FMath::Cos(N));
			if (FMath::Abs(Seite) > 1e-6) FreiOrt = hw::Destination(FreiOrt, FreiBlick.Yaw + 90.0, Seite);
			FreiHoehe += Vor * FMath::Sin(N) + E.Achse(PC, EHimAktion::FreiHoch, Dt, G->Einstellungen) * V;
		}
		double Boden = 0;
		if (Welt->Bodenhoehe(FreiOrt, FreiHoehe + 50.0, Boden)) FreiHoehe = FMath::Max(FreiHoehe, Boden + 1.0);
		const FVector P = Welt->NachUnreal(FreiOrt, FreiHoehe);
		KameraTeil->SetWorldLocationAndRotation(P, Welt->LageNachUnreal(FreiBlick.Yaw, FreiBlick.Pitch, 0, P));
		break;
	}
	}
	const FVector Tempo(Z.velEastMs, -Z.velNorthMs, Z.vsFpm * hw::kFtToM / 60.0);
	Wetter->Verfolge(Z.pos, Z.altM, Z.aglM, Sicht == EHimKamera::Frei ? FVector::ZeroVector : Tempo);
}

void AHimFlugzeug::Klang()
{
	const UHimSpielinstanz* G = GetGameInstance<UHimSpielinstanz>();
	if (!Ton || !G) return;
	const hw::FlightState& Z = Modell->State();
	const hw::AircraftSpec& S = Modell->Spec();
	hw::AudioInput I;
	I.power = S.power;
	I.rpm = Z.rpm;
	I.n1 = Z.n1;
	I.throttle = Gefiltert.throttle;
	I.engineRunning = Z.engineRunning;
	I.iasKt = Z.iasKt;
	I.vneKt = S.vne;
	const double Vs = FMath::Lerp(S.vs1, S.vs0, Z.flapsPos) * FMath::Sqrt(FMath::Max(1.0, Z.nz));
	I.stallWarning = !Z.onGround && !bPause && (Z.stalled || Z.iasKt < Vs * 1.06);
	I.gearWarning = S.retractableGear && Z.gearPos < 0.9 && Z.aglM < 250 && Z.vsFpm < -100 && !bPause;
	I.groundRoll = Z.onGround ? FMath::Clamp(Z.gsKt / 60.0, 0.0, 1.0) : 0.0;
	I.rain = Wetter->Zustand().rain;
	I.cockpit = Sicht == EHimKamera::Cockpit;
	I.volume = bPause || Z.crashed ? 0.0 : G->Einstellungen.Lautstaerke;
	Ton->Flug(I);
	if (Wetter->HoleDonner()) Ton->Spiele(hw::UiSound::Thunder, 0.8f);
}
