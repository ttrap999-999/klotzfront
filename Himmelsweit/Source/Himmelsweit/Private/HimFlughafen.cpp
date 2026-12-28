#include "HimFlughafen.h"
#include "HimMaterial.h"
#include "HimSpielinstanz.h"
#include "HimWelt.h"
#include "HimWetter.h"
#include "Cesium3DTileset.h"
#include "CesiumCartographicPolygon.h"
#include "CesiumGlobeAnchorComponent.h"
#include "CesiumSampleHeightResult.h"
#include "Camera/PlayerCameraManager.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "EngineUtils.h"
#include "Kismet/GameplayStatics.h"
#include "ProceduralMeshComponent.h"
#include <limits>

namespace
{
UStaticMesh* Form(const TCHAR* Name)
{
	return LoadObject<UStaticMesh>(nullptr, *FString::Printf(TEXT("/Engine/BasicShapes/%s.%s"), Name, Name));
}
constexpr double kBahnUeberGrund = 0.08; // m, gegen Flimmern zwischen Bahn und Wiese
} // namespace

AHimFlughafen::AHimFlughafen()
{
	PrimaryActorTick.bCanEverTick = true;
	Flaeche = CreateDefaultSubobject<UProceduralMeshComponent>(TEXT("Flaeche"));
	Flaeche->bUseAsyncCooking = true;
	RootComponent = Flaeche;
	Anker = CreateDefaultSubobject<UCesiumGlobeAnchorComponent>(TEXT("Anker"));
}

void AHimFlughafen::Aufbauen(AHimWelt* W, int32 I)
{
	Welt = W;
	Nr = I;
	Db = &GetGameInstance<UHimSpielinstanz>()->Flughaefen;
	Platz = Db->Airports()[static_cast<size_t>(I)];
	Gelaende.Build(*Db, Platz);
	const std::vector<hw::LatLon> Punkte = Gelaende.SamplePoints();
	if (Punkte.empty()) { bFertig = true; return; }
	if (Welt->OhneSchluessel())
	{
		Gelaende.SetSamples(std::vector<double>(Punkte.size(), 0.0));
		Bauen();
		return;
	}
	TArray<FVector> Abtast;
	Abtast.Reserve(static_cast<int32>(Punkte.size()));
	for (const hw::LatLon& P : Punkte) Abtast.Add(FVector(P.lon, P.lat, 0.0));
	Welt->Kacheln()->SampleHeightMostDetailed(Abtast, FCesiumSampleHeightMostDetailedCallback::CreateUObject(this, &AHimFlughafen::HoehenDa));
}

void AHimFlughafen::HoehenDa(ACesium3DTileset*, const TArray<FCesiumSampleHeightResult>& E, const TArray<FString>& Warnungen)
{
	for (const FString& W : Warnungen) UE_LOG(LogHimmelsweit, Warning, TEXT("Hoehen %s: %s"), *ZuFString(Platz.ident), *W);
	std::vector<double> H;
	H.reserve(static_cast<size_t>(E.Num()));
	bool bIrgendeine = false;
	for (const FCesiumSampleHeightResult& R : E)
	{
		H.push_back(R.SampleSuccess ? R.LongitudeLatitudeHeight.Z : std::numeric_limits<double>::quiet_NaN());
		bIrgendeine |= R.SampleSuccess;
	}
	if (!bIrgendeine)
	{
		// Netzfehler: nicht mit falscher Hoehe bauen. Der Platz bleibt unglaettet, das echte Gelaende traegt.
		UE_LOG(LogHimmelsweit, Warning, TEXT("Keine Gelaendehoehen fuer %s"), *ZuFString(Platz.ident));
		bFertig = true;
		return;
	}
	Gelaende.SetSamples(H);
	Bauen();
}

FVector AHimFlughafen::Lokal(hw::Vec2 P, double H) const
{
	const double Kruemmung = (P.x * P.x + P.y * P.y) / (2.0 * 6371000.0);
	return FVector(P.x, -P.y, H - Null - Kruemmung) * 100.0;
}

void AHimFlughafen::Bauen()
{
	Null = Gelaende.PlaneHeight({0, 0});
	Anker->MoveToLongitudeLatitudeHeight(FVector(Platz.pos.lon, Platz.pos.lat, Null));
	Anker->SetEastSouthUpRotation(FQuat::Identity);
	if (!Welt->OhneSchluessel()) Welt->SetzeGeoid(Null - Platz.elevM);
	else Welt->SetzeGeoid(-Platz.elevM);
	BaueGelaende();
	BaueBahnen();
	BaueLichter();
	BaueGebaeude();
	bFertig = true;
}

void AHimFlughafen::BaueGelaende()
{
	UMaterialInterface* Gras = FHimMaterial::Neu(this, FLinearColor(0.075f, 0.115f, 0.04f), 0.95f);
	int32 Abschnitt = 0;
	for (const hw::RunwayPatch& T : Gelaende.Patches())
	{
		TArray<FVector> V, N;
		TArray<FVector2D> UV;
		TArray<int32> I;
		const int32 A = T.nAlong, Q = T.nAcross;
		for (size_t k = 0; k < T.grid.size(); ++k)
		{
			V.Add(Lokal(T.grid[k], T.height[k]));
			N.Add(FVector::UpVector);
			UV.Add(FVector2D(T.grid[k].x, T.grid[k].y) / 20.0);
		}
		// Rand als Schuerze nach unten ziehen, damit zum Cesium-Gelaende keine Ritzen bleiben
		TArray<int32> Rand;
		for (int32 q = 0; q < Q; ++q) Rand.Add(q);
		for (int32 a = 1; a < A; ++a) Rand.Add(a * Q + Q - 1);
		for (int32 q = Q - 2; q >= 0; --q) Rand.Add((A - 1) * Q + q);
		for (int32 a = A - 2; a >= 0; --a) Rand.Add(a * Q);
		const auto Dreieck = [&I](int32 x, int32 y, int32 z) { I.Add(x); I.Add(y); I.Add(z); };
		// Unreal zeigt Dreiecke, deren Kreuzprodukt gegen die Normale zeigt
		for (int32 a = 0; a + 1 < A; ++a)
			for (int32 q = 0; q + 1 < Q; ++q)
			{
				const int32 k = a * Q + q;
				Dreieck(k, k + Q + 1, k + Q);
				Dreieck(k, k + 1, k + Q + 1);
			}
		const int32 Basis = V.Num();
		for (const int32 r : Rand) { V.Add(V[r] - FVector(0, 0, 1500)); N.Add(FVector::UpVector); UV.Add(UV[r]); }
		for (int32 r = 0; r + 1 < Rand.Num(); ++r)
		{
			// beidseitig, die Schuerze ist von beiden Seiten sichtbar
			Dreieck(Rand[r], Rand[r + 1], Basis + r + 1); Dreieck(Rand[r], Basis + r + 1, Basis + r);
			Dreieck(Rand[r], Basis + r + 1, Rand[r + 1]); Dreieck(Rand[r], Basis + r, Basis + r + 1);
		}
		Flaeche->CreateMeshSection_LinearColor(Abschnitt, V, I, N, UV, TArray<FLinearColor>(), TArray<FProcMeshTangent>(), true);
		Flaeche->SetMaterial(Abschnitt++, Gras);

		// Dasselbe Rechteck aus dem Cesium-Gelaende ausschneiden (1 m kleiner, damit sich beides leicht ueberlappt)
		if (Welt->OhneSchluessel()) continue;
		const double L = T.halfLength + T.marginEnd - 1.0, B = T.halfWidth + T.marginSide - 1.0;
		TArray<FVector> Ecken;
		for (const auto& [s, w] : {std::pair<double, double>{-L, -B}, {L, -B}, {L, B}, {-L, B}})
		{
			const hw::LatLon P = hw::FromLocal(Platz.pos, {T.mid.x + T.along.x * s + T.across.x * w, T.mid.y + T.along.y * s + T.across.y * w});
			Ecken.Add(FVector(P.lon, P.lat, Null));
		}
		ACesiumCartographicPolygon* Poly = GetWorld()->SpawnActor<ACesiumCartographicPolygon>();
		Poly->SetPolygonPoints(ECesiumCoordinateReferenceSystem::LongitudeLatitudeHeight, Ecken);
		Ausschnitte.Add(Poly);
		Welt->AusschnittAnmelden(Poly);
	}
}

void AHimFlughafen::Streifen(const hw::Runway& R, double L0, double L1, double Q0, double Q1, double Ueber, TArray<FVector>& V, TArray<int32>& I, TArray<FVector>& N, TArray<FVector2D>& T) const
{
	const hw::Vec2 A = hw::ToLocal(Platz.pos, R.a), B = hw::ToLocal(Platz.pos, R.b);
	const double Len = FMath::Max(1.0, FMath::Sqrt((B.x - A.x) * (B.x - A.x) + (B.y - A.y) * (B.y - A.y)));
	const hw::Vec2 U{(B.x - A.x) / Len, (B.y - A.y) / Len}, W{U.y, -U.x};
	const int32 Teile = FMath::Max(1, FMath::CeilToInt32((L1 - L0) / 60.0)); // folgt der Erdkruemmung
	const int32 Basis = V.Num();
	for (int32 k = 0; k <= Teile; ++k)
	{
		const double s = FMath::Lerp(L0, L1, static_cast<double>(k) / Teile);
		for (const double q : {Q0, Q1})
		{
			const hw::Vec2 P{A.x + U.x * s + W.x * q, A.y + U.y * s + W.y * q};
			V.Add(Lokal(P, Gelaende.PlaneHeight(P) + Ueber));
			N.Add(FVector::UpVector);
			T.Add(FVector2D(s, q) / 10.0);
		}
	}
	for (int32 k = 0; k < Teile; ++k)
	{
		const int32 i = Basis + k * 2;
		I.Append({i, i + 3, i + 2, i, i + 1, i + 3}); // Unreal: Vorderseite im Uhrzeigersinn
	}
}

void AHimFlughafen::BaueBahnen()
{
	struct FTeil { TArray<FVector> V, N; TArray<int32> I; TArray<FVector2D> T; };
	FTeil Belag[3], Weiss; // Asphalt, Gras, Schotter
	for (int32 i = 0; i < Platz.runwayCount; ++i)
	{
		const hw::Runway& R = Db->RunwayOf(Platz, i);
		if (R.surface == hw::Surface::Water) continue;
		FTeil& B = Belag[R.surface == hw::Surface::Paved ? 0 : R.surface == hw::Surface::Grass ? 1 : 2];
		Streifen(R, 0, hw::DistanceM(R.a, R.b), -R.widthM / 2, R.widthM / 2, kBahnUeberGrund, B.V, B.I, B.N, B.T);
		for (const hw::Marking& M : hw::BuildMarkings(R))
			Streifen(R, M.along0, M.along1, M.across0, M.across1, kBahnUeberGrund + 0.04, Weiss.V, Weiss.I, Weiss.N, Weiss.T);
	}
	int32 S = Flaeche->GetNumSections();
	const auto Anlegen = [&](const FTeil& T, UMaterialInterface* M) {
		if (T.V.Num() == 0) return;
		Flaeche->CreateMeshSection_LinearColor(S, T.V, T.I, T.N, T.T, TArray<FLinearColor>(), TArray<FProcMeshTangent>(), false);
		Flaeche->SetMaterial(S++, M);
	};
	Anlegen(Belag[0], FHimMaterial::Neu(this, FLinearColor(0.05f, 0.05f, 0.055f), 0.85f));
	Anlegen(Belag[1], FHimMaterial::Neu(this, FLinearColor(0.13f, 0.19f, 0.06f), 0.95f));
	Anlegen(Belag[2], FHimMaterial::Neu(this, FLinearColor(0.24f, 0.20f, 0.15f), 0.95f));
	Anlegen(Weiss, FHimMaterial::Neu(this, FLinearColor(0.75f, 0.75f, 0.73f), 0.7f));
}

void AHimFlughafen::BaueLichter()
{
	UStaticMesh* Kugel = Form(TEXT("Sphere"));
	static const FLinearColor Farben[] = {FLinearColor(1, 0.93f, 0.75f), FLinearColor(1, 0.75f, 0.2f), FLinearColor(0.1f, 1, 0.35f), FLinearColor(1, 0.08f, 0.04f),
		FLinearColor(1, 0.96f, 0.85f), FLinearColor(1, 0.1f, 0.05f), FLinearColor(0.1f, 0.25f, 1)};
	Lampen.SetNum(UE_ARRAY_COUNT(Farben));
	for (int32 i = 0; i < Platz.runwayCount; ++i)
	{
		const hw::Runway& R = Db->RunwayOf(Platz, i);
		if (R.surface == hw::Surface::Water) continue;
		if (R.lighted || Platz.size == 'L')
			for (const hw::RunwayLight& L : hw::BuildLights(R, Platz.pos))
			{
				const int32 K = static_cast<int32>(L.kind);
				if (!Lampen[K])
				{
					UInstancedStaticMeshComponent* C = NewObject<UInstancedStaticMeshComponent>(this);
					C->SetupAttachment(RootComponent);
					C->SetStaticMesh(Kugel);
					C->SetMaterial(0, FHimMaterial::Neu(this, Farben[K], 0.5f, 0.f, 1.f));
					C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
					C->SetCastShadow(false);
					C->RegisterComponent();
					Lampen[K] = C;
				}
				Lampen[K]->AddInstance(FTransform(FQuat::Identity, Lokal(L.pos, Gelaende.PlaneHeight(L.pos) + 0.35), FVector(0.3)));
			}
		// PAPI links neben beiden Schwellen
		if (R.surface != hw::Surface::Paved || R.LengthM() < 900) continue;
		for (int32 Ende = 0; Ende < 2; ++Ende)
		{
			const double Kurs = R.HeadingA() + (Ende ? 180.0 : 0.0);
			const hw::LatLon Schwelle = hw::Destination(Ende ? R.b : R.a, Kurs, (Ende ? R.displacedBM : R.displacedAM) + 300.0);
			FPapi P;
			P.Erste = PapiLampen.Num();
			P.Bezug = hw::ToLocal(Platz.pos, Schwelle);
			P.Hoehe = Gelaende.PlaneHeight(P.Bezug);
			for (int32 k = 0; k < 4; ++k)
			{
				const hw::Vec2 X = hw::ToLocal(Platz.pos, hw::Destination(Schwelle, Kurs - 90.0, R.widthM / 2 + 15.0 + k * 9.0));
				UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(this);
				C->SetupAttachment(RootComponent);
				C->SetStaticMesh(Kugel);
				C->SetRelativeLocation(Lokal(X, Gelaende.PlaneHeight(X) + 0.6));
				C->SetMaterial(0, FHimMaterial::Neu(this, FLinearColor::Red, 0.5f, 0.f, 3.f));
				C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
				C->SetCastShadow(false);
				C->RegisterComponent();
				PapiLampen.Add(C);
			}
			Papis.Add(P);
		}
	}
}

void AHimFlughafen::BaueGebaeude()
{
	if (Platz.runwayCount == 0) return;
	const hw::Runway& R = Db->RunwayOf(Platz, Db->LongestRunway(Platz));
	const double Kurs = R.HeadingA(), Len = R.LengthM();
	const auto Punkt = [&](double Laengs, double Quer) {
		return hw::ToLocal(Platz.pos, hw::Destination(hw::Destination(R.a, Kurs, Laengs), Kurs + 90.0, Quer));
	};
	const auto Klotz = [&](const TCHAR* F, hw::Vec2 P, FVector Masse, double Hoch, FLinearColor Farbe, float Leuchten = 0.f) {
		UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(this);
		C->SetupAttachment(RootComponent);
		C->SetStaticMesh(Form(F));
		C->SetRelativeLocation(Lokal(P, Gelaende.PlaneHeight(P) + Hoch));
		C->SetRelativeRotation(FRotator(0, Kurs - 90.0, 0));
		C->SetRelativeScale3D(Masse);
		C->SetMaterial(0, FHimMaterial::Neu(this, Farbe, 0.7f, 0.f, Leuchten));
		C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		C->RegisterComponent();
		return C;
	};
	// Nur an Plaetzen ohne eigene Gebaeude in den Kartendaten und nie im Weg einer anderen Bahn
	const auto Frei = [&](hw::Vec2 P) {
		for (int32 i = 0; i < Platz.runwayCount; ++i)
		{
			const hw::Runway& X = Db->RunwayOf(Platz, i);
			const hw::Vec2 A = hw::ToLocal(Platz.pos, X.a), B = hw::ToLocal(Platz.pos, X.b);
			const FVector2D Pt(P.x, P.y);
			if (FVector2D::Distance(Pt, FMath::ClosestPointOnSegment2D(Pt, FVector2D(A.x, A.y), FVector2D(B.x, B.y))) < X.widthM / 2 + 50) return false;
		}
		return true;
	};
	if (Platz.size != 'L' && Welt->Kacheln() && GetGameInstance<UHimSpielinstanz>()->Einstellungen.Gelaende == EHimGelaende::Satellit)
		for (const double Seite : {1.0, -1.0})
		{
			if (!Frei(Punkt(Len / 2, Seite * 85)) || !Frei(Punkt(Len / 2 + 70, Seite * 85)) || !Frei(Punkt(Len / 2 - 45, Seite * 85))) continue;
			Klotz(TEXT("Cylinder"), Punkt(Len / 2 - 45, Seite * 85), FVector(4, 4, 12), 6, FLinearColor(0.62f, 0.62f, 0.6f));
			Klotz(TEXT("Cylinder"), Punkt(Len / 2 - 45, Seite * 85), FVector(6.5, 6.5, 3), 13.5, FLinearColor(0.05f, 0.1f, 0.14f), 0.15f);
			Klotz(TEXT("Cylinder"), Punkt(Len / 2 - 45, Seite * 85), FVector(7, 7, 0.5), 15.2, FLinearColor(0.6f, 0.16f, 0.08f));
			for (int32 k = 0; k < 3; ++k)
			{
				Klotz(TEXT("Cube"), Punkt(Len / 2 + k * 32, Seite * 85), FVector(26, 20, 7), 3.5, FLinearColor(0.42f, 0.46f, 0.5f));
				Klotz(TEXT("Cube"), Punkt(Len / 2 + k * 32, Seite * 85), FVector(27, 21, 0.6), 7.2, FLinearColor(0.25f, 0.28f, 0.31f));
			}
			break;
		}
	const hw::Vec2 W = Punkt(FMath::Min(250.0, Len * 0.3), -(R.widthM / 2 + 28));
	Klotz(TEXT("Cylinder"), W, FVector(0.12, 0.12, 6), 3, FLinearColor(0.7f, 0.7f, 0.7f));
	Windsack = Klotz(TEXT("Cone"), W, FVector(0.8, 0.8, 3.2), 5.9, FLinearColor(1.f, 0.3f, 0.04f));
}

bool AHimFlughafen::Bodenhoehe(hw::LatLon P, double& H) const
{
	if (!Gelaende.HeightAt(P, H)) return false;
	H += kBahnUeberGrund;
	return true;
}

void AHimFlughafen::Tick(float Dt)
{
	Super::Tick(Dt);
	Seit += Dt;
	if (!bFertig || Seit < 0.25f) return;
	Seit = 0.f;
	LichterAnpassen();
}

void AHimFlughafen::LichterAnpassen()
{
	const APlayerCameraManager* K = UGameplayStatics::GetPlayerCameraManager(this, 0);
	if (!K) return;
	const FVector Kamera = GetActorTransform().InverseTransformPosition(K->GetCameraLocation()) / 100.0; // m
	const double Abstand = Kamera.Size();
	const AHimWetter* Wetter = nullptr;
	for (TActorIterator<AHimWetter> It(GetWorld()); It; ++It) { Wetter = *It; break; }

	// Lampen wachsen mit der Entfernung, damit sie nie kleiner als ein Bildpunkt werden
	const float Gr = FMath::Clamp(static_cast<float>(Abstand / 900.0), 0.25f, 9.f);
	const bool bJetztNacht = !Wetter || Wetter->SonnenhoeheGrad() < 6.0 || Wetter->Zustand().visibilityM < 5000;
	if (FMath::Abs(Gr - LampenGroesse) > LampenGroesse * 0.12f || bJetztNacht != bNacht)
	{
		LampenGroesse = Gr;
		bNacht = bJetztNacht;
		for (UInstancedStaticMeshComponent* C : Lampen)
		{
			if (!C) continue;
			C->SetVisibility(bNacht);
			TArray<FTransform> T;
			T.Reserve(C->GetInstanceCount());
			for (int32 i = 0; i < C->GetInstanceCount(); ++i)
			{
				FTransform X;
				C->GetInstanceTransform(i, X);
				X.SetScale3D(FVector(Gr));
				T.Add(X);
			}
			C->BatchUpdateInstancesTransforms(0, T, false, true, true);
		}
		for (UStaticMeshComponent* C : PapiLampen) C->SetRelativeScale3D(FVector(Gr * 1.3f));
	}
	for (const FPapi& P : Papis)
	{
		const FVector D = Kamera - Lokal(P.Bezug, P.Hoehe) / 100.0;
		const int32 Weiss = hw::PapiWhite(FMath::RadiansToDegrees(FMath::Atan2(D.Z, FVector2D(D.X, D.Y).Size())));
		for (int32 k = 0; k < 4; ++k)
			if (UMaterialInstanceDynamic* M = Cast<UMaterialInstanceDynamic>(PapiLampen[P.Erste + k]->GetMaterial(0)))
				M->SetVectorParameterValue(TEXT("Color"), k < 4 - Weiss ? FLinearColor(1, 0.03f, 0.02f) : FLinearColor(1, 0.95f, 0.85f));
	}
	if (Windsack && Wetter)
	{
		// Kegel liegt mit der Spitze in Windrichtung (wohin er weht), haengt bei Flaute
		const double Haengen = FMath::GetMappedRangeValueClamped(FVector2D(0, 15), FVector2D(-80, -5), Wetter->Bericht().windKt);
		Windsack->SetRelativeRotation(FRotationMatrix::MakeFromZ(FRotator(Haengen, Wetter->Bericht().windFromDeg + 180.0 - 90.0, 0).Vector()).Rotator());
	}
}

void AHimFlughafen::EndPlay(const EEndPlayReason::Type Grund)
{
	for (ACesiumCartographicPolygon* P : Ausschnitte)
	{
		if (IsValid(Welt)) Welt->AusschnittAbmelden(P);
		if (IsValid(P)) P->Destroy();
	}
	Ausschnitte.Reset();
	Super::EndPlay(Grund);
}
