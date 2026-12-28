#include "HimMenue.h"
#include "HimGrafik.h"
#include "HimSchluessel.h"
#include "HimSpielinstanz.h"
#include "HimTon.h"
#include "HimWeltkarte.h"
#include "Framework/Application/SlateApplication.h"
#include "Kismet/KismetSystemLibrary.h"
#include "Styling/CoreStyle.h"
#include "Widgets/Images/SImage.h"
#include "Widgets/Input/SButton.h"
#include "Widgets/Input/SEditableTextBox.h"
#include "Widgets/Input/SSlider.h"
#include "Widgets/Layout/SBorder.h"
#include "Widgets/Layout/SBox.h"
#include "Widgets/Layout/SScaleBox.h"
#include "Widgets/Layout/SScrollBox.h"
#include "Widgets/Layout/SSpacer.h"
#include "Widgets/Layout/SWrapBox.h"
#include "Widgets/Notifications/SProgressBar.h"
#include "Widgets/SBoxPanel.h"
#include "Widgets/SOverlay.h"
#include "Widgets/Text/STextBlock.h"

namespace
{
const FLinearColor kGrund(0.006f, 0.018f, 0.032f), kKachel(0.018f, 0.042f, 0.066f, 0.96f), kHell(0.93f, 0.95f, 0.96f), kMatt(0.45f, 0.56f, 0.63f), kAkzent(1.f, 0.52f, 0.06f), kGut(0.2f, 0.85f, 0.4f), kWarn(1.f, 0.25f, 0.12f);
const FSlateBrush* Weiss() { return FCoreStyle::Get().GetBrush("WhiteBrush"); }
FSlateFontInfo Schrift(int32 G, bool bFett = false) { return FCoreStyle::GetDefaultFontStyle(bFett ? "Bold" : "Regular", G); }

/** Knopfstil ohne Bilder, nur Flaechen */
const FButtonStyle& Stil(bool bBetont)
{
	static const auto Neu = [](FLinearColor N, FLinearColor H)
	{
		FButtonStyle S;
		const auto Fl = [](FLinearColor F) { return FSlateRoundedBoxBrush(F, 5.f); };
		S.SetNormal(Fl(N)).SetHovered(Fl(H)).SetPressed(Fl(H * 0.75f)).SetDisabled(Fl(FLinearColor(0.02f, 0.03f, 0.04f))).SetNormalPadding(FMargin(0)).SetPressedPadding(FMargin(0, 1, 0, -1));
		return S;
	};
	static const FButtonStyle A = Neu(FLinearColor(0.03f, 0.075f, 0.115f), FLinearColor(0.06f, 0.15f, 0.22f)), B = Neu(FLinearColor(0.75f, 0.30f, 0.02f), FLinearColor(1.f, 0.46f, 0.05f));
	return bBetont ? B : A;
}
FString Geld(int32 G)
{
	FString Z = FString::FromInt(FMath::Abs(G));
	for (int32 i = Z.Len() - 3; i > 0; i -= 3) Z.InsertAt(i, TEXT("."));
	return (G < 0 ? TEXT("-") : TEXT("")) + Z + TEXT(" Taler");
}
} // namespace

void SHimMenue::Construct(const FArguments& A)
{
	Modus = A._Modus;
	ChildSlot[SAssignNew(Rahmen, SBox)];
	Aufbauen();
}

void SHimMenue::PhaseGewechselt(EHimPhase P)
{
	Phase = P;
	bEinstellungenInPause = false;
	bResetFragen = false;
	WartetAuf = -1;
	Aufbauen();
}

void SHimMenue::Aufbauen()
{
	TArray<float> Stand;
	for (const TSharedPtr<SScrollBox>& R : Rollen) Stand.Add(R->GetScrollOffset());
	Rollen.Reset();
	Karte.Reset();
	Trefferliste.Reset();
	if (!Spiel() || Phase == EHimPhase::Flug)
	{
		SetVisibility(EVisibility::Collapsed);
		Rahmen->SetContent(SNullWidget::NullWidget);
		return;
	}
	SetVisibility(EVisibility::SelfHitTestInvisible);
	TSharedRef<SWidget> I = SNullWidget::NullWidget;
	switch (Phase)
	{
	case EHimPhase::Laedt: I = SeiteLaden(); break;
	case EHimPhase::Pause: I = bEinstellungenInPause ? SeiteEinstellungen() : SeitePause(); break;
	case EHimPhase::Ergebnis: I = SeiteErgebnis(); break;
	default: I = Hauptmenue(); break;
	}
	// Entwurf in 1920 x 1080, passt sich an jede Aufloesung an
	const bool bVoll = Phase == EHimPhase::Menue || Phase == EHimPhase::Laedt;
	Rahmen->SetContent(
		SNew(SBorder).BorderImage(Weiss()).BorderBackgroundColor(bVoll ? kGrund : FLinearColor(0, 0.01f, 0.02f, 0.62f)).Padding(0)
		[
			SNew(SScaleBox).Stretch(EStretch::ScaleToFit)
			[
				SNew(SBox).WidthOverride(1920.f).HeightOverride(1080.f)[I]
			]
		]);
	const FString Neu = FString::Printf(TEXT("%d/%d/%d"), static_cast<int32>(Phase), static_cast<int32>(Seite), bEinstellungenInPause ? 1 : 0);
	if (Neu == RollSeite)
		for (int32 i = 0; i < FMath::Min(Stand.Num(), Rollen.Num()); ++i) Rollen[i]->SetScrollOffset(Stand[i]);
	RollSeite = Neu;
}

// ---- Bausteine --------------------------------------------------------------------------

TSharedRef<SWidget> SHimMenue::Text(const FString& T, int32 G, FLinearColor F, bool bFett, bool bUmbruch)
{
	return SNew(STextBlock).Text(FText::FromString(T)).Font(Schrift(G, bFett)).ColorAndOpacity(F).AutoWrapText(bUmbruch);
}

TSharedRef<SWidget> SHimMenue::Knopf(const FString& T, TFunction<void()> Tu, bool bBetont, bool bAn, int32 G)
{
	return SNew(SButton)
		.ButtonStyle(&Stil(bBetont))
		.IsFocusable(false) // Tasten gehen weiter ans Spiel
		.IsEnabled(bAn)
		.ContentPadding(FMargin(18, 9))
		.HAlign(HAlign_Center)
		.VAlign(VAlign_Center)
		.OnClicked_Lambda([this, Tu]
		{
			if (Modus.IsValid()) Modus->Klang()->Spiele(hw::UiSound::Click, 0.6f);
			Tu(); // kann das Menue neu aufbauen
			return FReply::Handled();
		})
		[
			SNew(STextBlock).Text(FText::FromString(T)).Font(Schrift(G, bBetont)).ColorAndOpacity(bAn ? kHell : kMatt)
		];
}

TSharedRef<SScrollBox> SHimMenue::Rolle()
{
	TSharedRef<SScrollBox> R = SNew(SScrollBox);
	Rollen.Add(R);
	return R;
}

TSharedRef<SWidget> SHimMenue::Kachel(TSharedRef<SWidget> I)
{
	return SNew(SBorder).BorderImage(Weiss()).BorderBackgroundColor(kKachel).Padding(FMargin(22, 18))[I];
}

TSharedRef<SWidget> SHimMenue::Auswahl(const FString& Titel, const TArray<FString>& Werte, int32 Aktiv, TFunction<void(int32)> Tu)
{
	TSharedRef<SWrapBox> K = SNew(SWrapBox).UseAllottedSize(true).InnerSlotPadding(FVector2D(6, 6));
	for (int32 i = 0; i < Werte.Num(); ++i) K->AddSlot()[Knopf(Werte[i], [Tu, i] { Tu(i); }, i == Aktiv, true, 13)];
	return SNew(SVerticalBox)
		+ SVerticalBox::Slot().AutoHeight().Padding(0, 12, 0, 5)[Text(Titel, 12, kMatt, true)]
		+ SVerticalBox::Slot().AutoHeight()[K];
}

TSharedRef<SWidget> SHimMenue::Regler(const FString& Titel, float Wert, float Von, float Bis, TFunction<FString(float)> Zeige, TFunction<void(float)> Tu)
{
	TSharedRef<STextBlock> Anzeige = SNew(STextBlock).Text(FText::FromString(Zeige(Wert))).Font(Schrift(14, true)).ColorAndOpacity(kHell);
	return SNew(SVerticalBox)
		+ SVerticalBox::Slot().AutoHeight().Padding(0, 12, 0, 3)
		[
			SNew(SHorizontalBox)
			+ SHorizontalBox::Slot().FillWidth(1)[Text(Titel, 12, kMatt, true)]
			+ SHorizontalBox::Slot().AutoWidth()[Anzeige]
		]
		+ SVerticalBox::Slot().AutoHeight()
		[
			SNew(SBox).HeightOverride(26.f)
			[
				SNew(SSlider).IsFocusable(false).MinValue(Von).MaxValue(Bis).Value(Wert)
				.SliderBarColor(FLinearColor(0.1f, 0.2f, 0.28f)).SliderHandleColor(kAkzent)
				.OnValueChanged_Lambda([Anzeige, Zeige, Tu](float W) { Anzeige->SetText(FText::FromString(Zeige(W))); Tu(W); })
			]
		];
}

// ---- Hauptmenue -------------------------------------------------------------------------

TSharedRef<SWidget> SHimMenue::Hauptmenue()
{
	const hw::CareerData& K = Spiel()->Karriere;
	static const TCHAR* Namen[] = {TEXT("Freier Flug"), TEXT("Flugschule"), TEXT("Missionen"), TEXT("Karriere"), TEXT("Einstellungen")};
	TSharedRef<SHorizontalBox> Leiste = SNew(SHorizontalBox);
	Leiste->AddSlot().AutoWidth().VAlign(VAlign_Center).Padding(0, 0, 46, 0)[Text(TEXT("HIMMELSWEIT"), 34, kHell, true, false)];
	for (int32 i = 0; i < 5; ++i)
		Leiste->AddSlot().AutoWidth().VAlign(VAlign_Center).Padding(0, 0, 8, 0)[Knopf(Namen[i], [this, i] { Seite = static_cast<ESeite>(i); bResetFragen = false; Aufbauen(); }, static_cast<int32>(Seite) == i, true, 17)];
	Leiste->AddSlot().FillWidth(1)[SNew(SSpacer)];
	Leiste->AddSlot().AutoWidth().VAlign(VAlign_Center).Padding(0, 0, 18, 0)[Text(ZuFString(hw::RankName(hw::CareerRank(K))) + TEXT("   ") + Geld(K.money), 15, kAkzent, true, false)];
	Leiste->AddSlot().AutoWidth().VAlign(VAlign_Center)[Knopf(TEXT("Beenden"), [this] { Spiel()->Speichern(); UKismetSystemLibrary::QuitGame(Modus.Get(), nullptr, EQuitPreference::Quit, false); })];

	TSharedRef<SWidget> I = SNullWidget::NullWidget;
	switch (Seite)
	{
	case ESeite::Start: I = SeiteStart(); break;
	case ESeite::Schule: I = SeiteSchule(); break;
	case ESeite::Missionen: I = SeiteMissionen(); break;
	case ESeite::Karriere: I = SeiteKarriere(); break;
	case ESeite::Einstellungen: I = SeiteEinstellungen(); break;
	}
	TSharedRef<SVerticalBox> V = SNew(SVerticalBox);
	V->AddSlot().AutoHeight().Padding(48, 28, 48, 18)[Leiste];
	if (!Spiel()->bDatenOk) V->AddSlot().AutoHeight().Padding(48, 0, 48, 12)[Text(TEXT("Die Flughafendaten fehlen (Content/Flugdaten/flughaefen.txt). Ohne sie kann kein Flug starten."), 16, kWarn, true)];
	else if (!FHimSchluessel::Vorhanden(HIM_CESIUM_SCHLUESSEL)) V->AddSlot().AutoHeight().Padding(48, 0, 48, 12)[Text(TEXT("Für echtes Gelände und Satellitenbilder fehlt noch dein Cesium-Schlüssel. Trage ihn unter Einstellungen ein. Bis dahin fliegst du über eine glatte Erde."), 15, kAkzent, true)];
	V->AddSlot().FillHeight(1).Padding(48, 0, 48, 40)[I];
	return V;
}

void SHimMenue::FlughafenGewaehlt(int32 Index)
{
	const hw::Airport& A = Spiel()->Flughaefen.Airports()[static_cast<size_t>(Index)];
	FHimFlugplan& P = Spiel()->Plan;
	P.Flughafen = ZuFString(A.ident);
	P.Bahnende = -1;
	P.bFreierPunkt = false;
	Aufbauen();
}

void SHimMenue::Suche(const FString& T)
{
	if (!Trefferliste) return;
	Trefferliste->ClearChildren();
	const hw::AirportDb& Db = Spiel()->Flughaefen;
	for (const int I : Db.Search(ZuStd(T), 7))
	{
		const hw::Airport& A = Db.Airports()[static_cast<size_t>(I)];
		Trefferliste->AddSlot().AutoHeight().Padding(0, 4, 0, 0)[Knopf(ZuFString(A.ident) + TEXT("  ") + ZuFString(A.name) + (A.city.empty() ? FString() : TEXT(", ") + ZuFString(A.city)), [this, I] { FlughafenGewaehlt(I); }, false, true, 12)];
	}
}

TSharedRef<SWidget> SHimMenue::SeiteStart()
{
	UHimSpielinstanz* G = Spiel();
	FHimFlugplan& P = G->Plan;
	const hw::AirportDb& Db = G->Flughaefen;
	int32 Platz = Db.FindByIdent(ZuStd(P.Flughafen));
	if (Platz < 0 && !Db.Airports().empty()) { Platz = FMath::Max(0, Db.FindByIdent("EDGS")); P.Flughafen = ZuFString(Db.Airports()[static_cast<size_t>(Platz)].ident); }
	const hw::Airport* A = Platz >= 0 ? &Db.Airports()[static_cast<size_t>(Platz)] : nullptr;
	const hw::LatLon Ort = P.bFreierPunkt ? hw::LatLon{P.FreierStart.Y, P.FreierStart.X} : A ? A->pos : hw::LatLon{50, 8};

	SAssignNew(Karte, SHimWeltkarte).Spiel(G)
		.BeiFlughafen_Lambda([this](int32 I) { FlughafenGewaehlt(I); })
		.BeiPunkt_Lambda([this](hw::LatLon W)
		{
			FHimFlugplan& Q = Spiel()->Plan;
			Q.bFreierPunkt = true;
			Q.FreierStart = FVector2D(W.lon, W.lat);
			if (Q.LuftstartHoehe < 600) Q.LuftstartHoehe = 1000;
			Aufbauen();
		});
	Karte->Zeige(Ort, 14.0);
	Karte->Markiere(Ort);

	// ---- rechte Spalte ----
	TSharedRef<SScrollBox> R = Rolle();
	const auto Dazu = [&R](TSharedRef<SWidget> W) { R->AddSlot()[W]; };
	if (P.bFreierPunkt) Dazu(Text(FString::Printf(TEXT("Freier Punkt  %.3f° %s  %.3f° %s"), FMath::Abs(Ort.lat), Ort.lat >= 0 ? TEXT("N") : TEXT("S"), FMath::Abs(Ort.lon), Ort.lon >= 0 ? TEXT("O") : TEXT("W")), 20, kHell, true));
	else if (A)
	{
		Dazu(Text(ZuFString(A->name), 22, kHell, true));
		Dazu(Text(ZuFString(A->ident) + (A->city.empty() ? FString() : TEXT("  -  ") + ZuFString(A->city)) + FString::Printf(TEXT("  -  %.0f m über dem Meer"), A->elevM), 13, kMatt));
	}
	SAssignNew(Trefferliste, SVerticalBox);
	Dazu(SNew(SBox).Padding(FMargin(0, 12, 0, 0))
		[
			SNew(SEditableTextBox).HintText(FText::FromString(TEXT("Flughafen suchen: Name, Ort oder Kürzel"))).Font(Schrift(14))
			.OnTextChanged_Lambda([this](const FText& T) { Suche(T.ToString()); })
		]);
	Dazu(Trefferliste.ToSharedRef());

	TArray<FString> Namen;
	const std::vector<hw::AircraftSpec>& Alle = hw::AllAircraft();
	int32 Aktiv = 0;
	for (size_t i = 0; i < Alle.size(); ++i)
	{
		Namen.Add(ZuFString(Alle[i].name));
		if (ZuFString(Alle[i].id) == P.Flugzeug) Aktiv = static_cast<int32>(i);
	}
	Dazu(Auswahl(TEXT("FLUGZEUG"), Namen, Aktiv, [this](int32 i) { Spiel()->Plan.Flugzeug = ZuFString(hw::AllAircraft()[static_cast<size_t>(i)].id); Aufbauen(); }));
	const hw::AircraftSpec& F = Alle[static_cast<size_t>(Aktiv)];
	Dazu(SNew(SBox).Padding(FMargin(0, 6, 0, 0))[Text(ZuFString(F.description), 13, kMatt)]);

	const bool bSegler = F.power == hw::PowerKind::None;
	if (!P.bFreierPunkt && A)
	{
		TArray<FString> Bahnen{TEXT("nach Wind")};
		for (int32 i = 0; i < A->runwayCount; ++i)
		{
			const hw::Runway& B = Db.RunwayOf(*A, i);
			Bahnen.Add(ZuFString(B.nameA));
			Bahnen.Add(ZuFString(B.nameB));
		}
		Dazu(Auswahl(TEXT("STARTBAHN"), Bahnen, P.Bahnende + 1, [this](int32 i) { Spiel()->Plan.Bahnende = i - 1; Aufbauen(); }));
		if (P.Bahnende >= 0 && P.Bahnende / 2 < A->runwayCount)
		{
			const hw::Runway& B = Db.RunwayOf(*A, P.Bahnende / 2);
			const TCHAR* Belag = B.surface == hw::Surface::Paved ? TEXT("befestigt") : B.surface == hw::Surface::Grass ? TEXT("Gras") : B.surface == hw::Surface::Gravel ? TEXT("Schotter") : TEXT("Wasser");
			Dazu(SNew(SBox).Padding(FMargin(0, 6, 0, 0))[Text(FString::Printf(TEXT("%.0f m lang, %.0f m breit, %s%s"), B.LengthM(), B.widthM, Belag, B.lighted ? TEXT(", beleuchtet") : TEXT("")), 13, kMatt)]);
		}
	}
	static const float Hoehen[] = {0, 300, 1000, 3000};
	int32 H = 0;
	for (int32 i = 0; i < 4; ++i) if (P.LuftstartHoehe >= Hoehen[i]) H = i;
	if (bSegler || P.bFreierPunkt) H = FMath::Max(H, 2);
	if (bSegler || P.bFreierPunkt) Dazu(Auswahl(TEXT("START"), {TEXT("1000 m hoch"), TEXT("3000 m hoch")}, H - 2, [this](int32 i) { Spiel()->Plan.LuftstartHoehe = i ? 3000 : 1000; Aufbauen(); }));
	else Dazu(Auswahl(TEXT("START"), {TEXT("auf der Bahn"), TEXT("300 m hoch"), TEXT("1000 m hoch"), TEXT("3000 m hoch")}, H, [this](int32 i) { static const float Q[] = {0, 300, 1000, 3000}; Spiel()->Plan.LuftstartHoehe = Q[i]; Aufbauen(); }));
	if (!bSegler && H == 0) Dazu(Auswahl(TEXT("TRIEBWERK BEIM START"), {TEXT("läuft schon"), TEXT("selbst anlassen")}, P.bTriebwerkAn ? 0 : 1, [this](int32 i) { Spiel()->Plan.bTriebwerkAn = i == 0; Aufbauen(); }));
	Dazu(Auswahl(TEXT("WETTER"), {TEXT("Echt"), TEXT("Klar"), TEXT("Heiter"), TEXT("Bedeckt"), TEXT("Regen"), TEXT("Schnee"), TEXT("Gewitter")}, static_cast<int32>(P.Wetter), [this](int32 i) { Spiel()->Plan.Wetter = static_cast<EHimWetterwahl>(i); Aufbauen(); }));
	static const float Stunden[] = {-1, 6.5f, 9, 13, 18, 21, 0.5f};
	int32 Z = 0;
	for (int32 i = 1; i < 7; ++i) if (P.Ortszeit >= 0 && FMath::IsNearlyEqual(P.Ortszeit, Stunden[i], 0.01f)) Z = i;
	Dazu(Auswahl(TEXT("UHRZEIT"), {TEXT("Echt"), TEXT("Früh"), TEXT("Morgen"), TEXT("Mittag"), TEXT("Abend"), TEXT("21 Uhr"), TEXT("Nacht")}, Z, [this](int32 i) { static const float Q[] = {-1, 6.5f, 9, 13, 18, 21, 0.5f}; Spiel()->Plan.Ortszeit = Q[i]; Aufbauen(); }));
	Dazu(Auswahl(TEXT("MODUS"), {TEXT("Einsteiger"), TEXT("Realismus")}, G->Einstellungen.bRealismus ? 1 : 0, [this](int32 i) { Spiel()->Einstellungen.bRealismus = i == 1; Aufbauen(); }));

	return SNew(SHorizontalBox)
		+ SHorizontalBox::Slot().FillWidth(1).Padding(0, 0, 24, 0)
		[
			SNew(SVerticalBox)
			+ SVerticalBox::Slot().FillHeight(1)[Karte.ToSharedRef()]
			+ SVerticalBox::Slot().AutoHeight().Padding(0, 8, 0, 0)[Text(TEXT("Karte ziehen, mit dem Mausrad zoomen. Flughafen anklicken oder einen freien Punkt für einen Start in der Luft."), 13, kMatt)]
		]
		+ SHorizontalBox::Slot().AutoWidth()
		[
			SNew(SBox).WidthOverride(560.f)
			[
				SNew(SVerticalBox)
				+ SVerticalBox::Slot().FillHeight(1)[Kachel(R)]
				+ SVerticalBox::Slot().AutoHeight().Padding(0, 12, 0, 0)[Knopf(TEXT("ABHEBEN"), [this] { Spiel()->Plan.Mission.Empty(); Modus->StarteFlug(); }, true, G->bDatenOk, 24)]
			]
		];
}

TSharedRef<SWidget> SHimMenue::MissionsKarte(const hw::Mission& M, const FString& Id)
{
	const hw::CareerData& K = Spiel()->Karriere;
	const std::string Sperre = hw::WhyLocked(K, M);
	const bool bFertig = M.type != hw::MissionType::Cargo && hw::HasCompleted(K, M.id);
	FString Fuss = ZuFString(hw::FindAircraft(M.aircraft).name) + TEXT("   ") + Geld(M.reward) + FString::Printf(TEXT("   %d Erfahrung"), M.xp);
	if (M.timeLimitS > 0) Fuss += FString::Printf(TEXT("   Zeit: %d min"), FMath::RoundToInt32(M.timeLimitS / 60.0));
	return SNew(SBox).WidthOverride(590.f).HeightOverride(268.f)
	[
		Kachel(SNew(SVerticalBox)
			+ SVerticalBox::Slot().AutoHeight()
			[
				SNew(SHorizontalBox)
				+ SHorizontalBox::Slot().FillWidth(1)[Text(ZuFString(M.title), 18, kHell, true)]
				+ SHorizontalBox::Slot().AutoWidth()[Text(bFertig ? TEXT("bestanden") : TEXT(""), 13, kGut, true, false)]
			]
			+ SVerticalBox::Slot().FillHeight(1).Padding(0, 8)[Text(ZuFString(M.briefing), 13, FLinearColor(0.7f, 0.77f, 0.81f))]
			+ SVerticalBox::Slot().AutoHeight().Padding(0, 0, 0, 10)[Text(Fuss, 12, kMatt)]
			+ SVerticalBox::Slot().AutoHeight()
			[
				Sperre.empty() ? Knopf(bFertig ? TEXT("Noch einmal fliegen") : TEXT("Starten"), [this, Id] { Spiel()->Plan.Mission = Id; Modus->StarteFlug(); }, !bFertig)
				               : Text(ZuFString(Sperre), 13, kAkzent, true)
			])
	];
}

TSharedRef<SWidget> SHimMenue::SeiteSchule()
{
	TSharedRef<SWrapBox> W = SNew(SWrapBox).UseAllottedSize(true).InnerSlotPadding(FVector2D(18, 18));
	for (const hw::Mission& M : hw::AllMissions())
		if (M.type == hw::MissionType::School) W->AddSlot()[MissionsKarte(M, ZuFString(M.id))];
	return SNew(SVerticalBox)
		+ SVerticalBox::Slot().AutoHeight().Padding(0, 0, 0, 14)[Text(TEXT("Lerne Schritt für Schritt fliegen. Die Anweisungen erscheinen während des Flugs oben links."), 16, kMatt)]
		+ SVerticalBox::Slot().FillHeight(1)[SNew(SScrollBox) + SScrollBox::Slot()[W]];
}

TSharedRef<SWidget> SHimMenue::SeiteMissionen()
{
	const auto Kopf = [this](const TCHAR* T) { return SNew(SBox).Padding(FMargin(0, 10, 0, 12))[Text(T, 20, kHell, true)]; };
	const auto Reihe = [this](hw::MissionType T)
	{
		TSharedRef<SWrapBox> W = SNew(SWrapBox).UseAllottedSize(true).InnerSlotPadding(FVector2D(18, 18));
		for (const hw::Mission& M : hw::AllMissions())
			if (M.type == T) W->AddSlot()[MissionsKarte(M, ZuFString(M.id))];
		return W;
	};
	TSharedRef<SWrapBox> Boerse = SNew(SWrapBox).UseAllottedSize(true).InnerSlotPadding(FVector2D(18, 18));
	const TArray<hw::Mission>& Auf = Spiel()->Auftraege;
	for (int32 i = 0; i < Auf.Num(); ++i) Boerse->AddSlot()[MissionsKarte(Auf[i], FString::Printf(TEXT("auftrag:%d"), i))];
	return SNew(SScrollBox)
		+ SScrollBox::Slot()[Kopf(TEXT("Rettung"))] + SScrollBox::Slot()[Reihe(hw::MissionType::Rescue)]
		+ SScrollBox::Slot()[Kopf(TEXT("Fracht"))] + SScrollBox::Slot()[Reihe(hw::MissionType::Cargo)]
		+ SScrollBox::Slot()
		[
			SNew(SHorizontalBox)
			+ SHorizontalBox::Slot().FillWidth(1)[Kopf(*(FString(TEXT("Frachtbörse in ")) + ZuFString(Spiel()->Karriere.location)))]
			+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)[Knopf(TEXT("Neue Aufträge"), [this] { Spiel()->AuftraegeErneuern(); Aufbauen(); })]
		]
		+ SScrollBox::Slot()[Boerse];
}

TSharedRef<SWidget> SHimMenue::SeiteKarriere()
{
	const hw::CareerData& K = Spiel()->Karriere;
	TSharedRef<SVerticalBox> L = SNew(SVerticalBox);
	const auto Zeile = [&](const TCHAR* N, const FString& W)
	{
		L->AddSlot().AutoHeight().Padding(0, 7)
		[
			SNew(SHorizontalBox)
			+ SHorizontalBox::Slot().FillWidth(1)[Text(N, 15, kMatt)]
			+ SHorizontalBox::Slot().AutoWidth()[Text(W, 15, kHell, true, false)]
		];
	};
	L->AddSlot().AutoHeight().Padding(0, 0, 0, 4)[Text(TEXT("PILOTENNAME"), 12, kMatt, true)];
	L->AddSlot().AutoHeight().Padding(0, 0, 0, 14)[SNew(SEditableTextBox).Text(ZuFText(K.pilotName)).Font(Schrift(18, true)).OnTextCommitted_Lambda([this](const FText& T, ETextCommit::Type)
	{
		const FString N = T.ToString().TrimStartAndEnd().Left(24);
		if (N.IsEmpty() || !Spiel()) return;
		Spiel()->Karriere.pilotName = ZuStd(N);
		Spiel()->Speichern();
	})];
	Zeile(TEXT("Rang"), ZuFString(hw::RankName(hw::CareerRank(K))));
	Zeile(TEXT("Lizenz"), ZuFString(hw::LicenseName(K.license)));
	Zeile(TEXT("Konto"), Geld(K.money));
	Zeile(TEXT("Erfahrung"), FString::FromInt(K.xp));
	Zeile(TEXT("Standort"), ZuFString(K.location));
	Zeile(TEXT("Flugzeit"), FString::Printf(TEXT("%.1f Stunden"), K.flightSeconds / 3600.0));
	Zeile(TEXT("Strecke"), FString::Printf(TEXT("%.0f km"), K.distanceM / 1000.0));
	Zeile(TEXT("Landungen"), FString::FromInt(K.landings));
	Zeile(TEXT("Beste Landung"), FString::Printf(TEXT("%d Punkte"), K.bestLanding));
	Zeile(TEXT("Abstürze"), FString::FromInt(K.crashes));
	L->AddSlot().FillHeight(1)[SNew(SSpacer)];
	L->AddSlot().AutoHeight()[bResetFragen
		? Knopf(TEXT("Wirklich alles löschen?"), [this] { Spiel()->KarriereZuruecksetzen(); bResetFragen = false; Aufbauen(); }, true)
		: Knopf(TEXT("Karriere neu beginnen"), [this] { bResetFragen = true; Aufbauen(); })];

	TSharedRef<SVerticalBox> H = SNew(SVerticalBox);
	for (const hw::AircraftSpec& A : hw::AllAircraft())
	{
		const bool bMein = hw::Owns(K, A.id);
		FString Kauf = TEXT("Kaufen: ") + Geld(A.price);
		if (A.requiredLicense > K.license) Kauf = FString(TEXT("Braucht: ")) + ZuFString(hw::LicenseName(A.requiredLicense));
		H->AddSlot().AutoHeight().Padding(0, 0, 0, 16)
		[
			Kachel(SNew(SHorizontalBox)
				+ SHorizontalBox::Slot().FillWidth(1)
				[
					SNew(SVerticalBox)
					+ SVerticalBox::Slot().AutoHeight()[Text(ZuFString(A.name), 20, kHell, true)]
					+ SVerticalBox::Slot().AutoHeight().Padding(0, 6)[Text(ZuFString(A.description), 14, FLinearColor(0.7f, 0.77f, 0.81f))]
					+ SVerticalBox::Slot().AutoHeight()[Text(FString::Printf(TEXT("Reise %.0f kt   Höchstens %.0f kt   Zuladung %.0f kg"), A.vCruise, A.vne, A.payloadKg), 13, kMatt)]
				]
				+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(24, 0, 0, 0)
				[
					bMein ? Text(TEXT("gehört dir"), 15, kGut, true, false)
					      : Knopf(Kauf, [this, Id = A.id]
					      {
						      const std::string Grund = hw::TryBuy(Spiel()->Karriere, hw::FindAircraft(Id));
						      Modus->Klang()->Spiele(Grund.empty() ? hw::UiSound::Success : hw::UiSound::Fail);
						      if (Grund.empty()) { Spiel()->AuftraegeErneuern(); Spiel()->Speichern(); }
						      Aufbauen();
					      }, true, A.requiredLicense <= K.license && K.money >= A.price)
				])
		];
	}
	return SNew(SHorizontalBox)
		+ SHorizontalBox::Slot().AutoWidth().Padding(0, 0, 24, 0)[SNew(SBox).WidthOverride(560.f)[Kachel(L)]]
		+ SHorizontalBox::Slot().FillWidth(1)
		[
			SNew(SVerticalBox)
			+ SVerticalBox::Slot().AutoHeight().Padding(0, 0, 0, 12)[Text(TEXT("Hangar"), 22, kHell, true)]
			+ SVerticalBox::Slot().AutoHeight()[H]
			+ SVerticalBox::Slot().AutoHeight()[Text(TEXT("Im freien Flug kannst du jedes Flugzeug ausprobieren. Für Aufträge der Karriere brauchst du ein eigenes."), 14, kMatt)]
		];
}

// ---- Einstellungen ----------------------------------------------------------------------

void SHimMenue::Einstellung()
{
	Modus->EinstellungenGeaendert();
	Aufbauen();
}

TSharedRef<SWidget> SHimMenue::SeiteEinstellungen()
{
	FHimEinstellungen& E = Spiel()->Einstellungen;
	TSharedRef<SScrollBox> L = Rolle();
	const auto Dazu = [&L](TSharedRef<SWidget> W) { L->AddSlot()[W]; };
	Dazu(Text(TEXT("Grafik"), 20, kHell, true));
	Dazu(Auswahl(TEXT("QUALITÄT"), {TEXT("Niedrig"), TEXT("Mittel"), TEXT("Hoch"), TEXT("Ultra")}, static_cast<int32>(E.Qualitaet), [this](int32 i) { Spiel()->Einstellungen.Qualitaet = static_cast<EHimQualitaet>(i); Einstellung(); }));
	TArray<FString> Hoch{TEXT("TSR")};
	if (FHimGrafik::DlssVorhanden()) Hoch.Add(TEXT("DLSS"));
	Dazu(Auswahl(TEXT("HOCHSKALIERUNG"), Hoch, static_cast<int32>(E.Hochskalierung), [this](int32 i) { Spiel()->Einstellungen.Hochskalierung = static_cast<EHimHochskalierung>(i); Einstellung(); }));
	static const int32 Fps[] = {30, 60, 120, 0};
	int32 F = 3;
	for (int32 i = 0; i < 3; ++i) if (E.BilderProSekunde == Fps[i]) F = i;
	Dazu(Auswahl(TEXT("BILDER PRO SEKUNDE"), {TEXT("30"), TEXT("60"), TEXT("120"), TEXT("unbegrenzt")}, F, [this](int32 i) { static const int32 Q[] = {30, 60, 120, 0}; Spiel()->Einstellungen.BilderProSekunde = Q[i]; Einstellung(); }));
	Dazu(Auswahl(TEXT("FENSTER"), {TEXT("Vollbild"), TEXT("Fenster")}, E.bVollbild ? 0 : 1, [this](int32 i) { Spiel()->Einstellungen.bVollbild = i == 0; Einstellung(); }));

	Dazu(SNew(SBox).Padding(FMargin(0, 26, 0, 0))[Text(TEXT("Landschaft"), 20, kHell, true)]);
	Dazu(Auswahl(TEXT("QUELLE"), {TEXT("Satellitenbilder"), TEXT("Google 3D-Städte")}, static_cast<int32>(E.Gelaende), [this](int32 i) { Spiel()->Einstellungen.Gelaende = static_cast<EHimGelaende>(i); Einstellung(); }));
	const bool bDa = FHimSchluessel::Vorhanden(HIM_CESIUM_SCHLUESSEL);
	Dazu(SNew(SBox).Padding(FMargin(0, 14, 0, 4))[Text(bDa ? TEXT("CESIUM-SCHLÜSSEL: gespeichert") : TEXT("CESIUM-SCHLÜSSEL: fehlt noch"), 12, bDa ? kGut : kAkzent, true)]);
	Dazu(SNew(SHorizontalBox)
		+ SHorizontalBox::Slot().FillWidth(1).VAlign(VAlign_Center)
		[
			SNew(SEditableTextBox).IsPassword(true).Font(Schrift(14)).HintText(FText::FromString(TEXT("Schlüssel hier einfügen (Strg+V)")))
			.OnTextChanged_Lambda([this](const FText& T) { Schluesseltext = T.ToString(); })
		]
		+ SHorizontalBox::Slot().AutoWidth().Padding(8, 0, 0, 0)
		[
			Knopf(TEXT("Speichern"), [this]
			{
				if (Schluesseltext.TrimStartAndEnd().IsEmpty()) return;
				const bool bOk = FHimSchluessel::Schreibe(HIM_CESIUM_SCHLUESSEL, Schluesseltext);
				Schluesseltext.Empty();
				SchluesselMeldung = bOk ? TEXT("Gespeichert. Er gilt ab dem nächsten Flug.") : TEXT("Konnte nicht gespeichert werden.");
				if (bOk) Modus->SchluesselGeaendert();
				Aufbauen();
			}, true)
		]);
	Dazu(SNew(SBox).Padding(FMargin(0, 6, 0, 0))[Text(SchluesselMeldung.IsEmpty() ? FString(TEXT("Der Schlüssel liegt nur in deinem Windows-Benutzerordner, nie im Spiel oder Projekt.")) : SchluesselMeldung, 12, kMatt)]);

	Dazu(SNew(SBox).Padding(FMargin(0, 26, 0, 0))[Text(TEXT("Fliegen und Ton"), 20, kHell, true)]);
	Dazu(Auswahl(TEXT("MODUS (ab dem nächsten Flug)"), {TEXT("Einsteiger: mit Steuerhilfe"), TEXT("Realismus")}, E.bRealismus ? 1 : 0, [this](int32 i) { Spiel()->Einstellungen.bRealismus = i == 1; Einstellung(); }));
	const auto Prozent = [](float W) { return FString::Printf(TEXT("%d %%"), FMath::RoundToInt32(W * 100)); };
	Dazu(Regler(TEXT("LAUTSTÄRKE"), E.Lautstaerke, 0, 1, Prozent, [this](float W) { Spiel()->Einstellungen.Lautstaerke = W; }));
	Dazu(Regler(TEXT("TOTZONE (gegen zitternde Knüppel)"), E.Totzone, 0, 0.4f, Prozent, [this](float W) { Spiel()->Einstellungen.Totzone = W; }));
	Dazu(Regler(TEXT("FEINFÜHLIGKEIT UM DIE MITTE"), E.Kennlinie, 0, 1, Prozent, [this](float W) { Spiel()->Einstellungen.Kennlinie = W; }));
	Dazu(Auswahl(TEXT("JOYSTICK-ACHSEN"), {TEXT("Mitte ist 50 %"), TEXT("Mitte ist 0 %")}, E.bJoystickNullBisEins ? 0 : 1, [this](int32 i) { Spiel()->Einstellungen.bJoystickNullBisEins = i == 0; Einstellung(); }));
	Dazu(SNew(SBox).Padding(FMargin(0, 26, 0, 0))[Text(TEXT("Daten: Cesium ion und Bildanbieter (Einblendung im Flug), Google, OurAirports, Natural Earth, Wetter von Open-Meteo.com (CC BY 4.0). Flugphysik: JSBSim (LGPL)."), 12, kMatt)]);

	TSharedRef<SHorizontalBox> H = SNew(SHorizontalBox)
		+ SHorizontalBox::Slot().FillWidth(0.42f).Padding(0, 0, 24, 0)[Kachel(L)]
		+ SHorizontalBox::Slot().FillWidth(0.58f)[Kachel(Belegung())];
	if (Phase != EHimPhase::Pause) return H;
	return SNew(SVerticalBox)
		+ SVerticalBox::Slot().AutoHeight().HAlign(HAlign_Left).Padding(48, 32, 48, 18)[Knopf(TEXT("Zurück"), [this] { Spiel()->Speichern(); bEinstellungenInPause = false; Aufbauen(); }, true, true, 18)]
		+ SVerticalBox::Slot().FillHeight(1).Padding(48, 0, 48, 40)[H];
}

TSharedRef<SWidget> SHimMenue::Belegung()
{
	const auto Name = [](const FKey& K) { return K.IsValid() ? K.GetDisplayName().ToString() : FString(TEXT("-")); };
	const auto Feld = [this, Name](FHimBindung& B, FKey FHimBindung::*Teil, bool bAchse, int32 Nr)
	{
		const int32 Kennung = static_cast<int32>(B.Aktion) * 8 + Nr;
		const EHimAktion A = B.Aktion;
		return SNew(SBox).WidthOverride(148.f).Padding(FMargin(3, 0))
		[
			Knopf(WartetAuf == Kennung ? (bAchse ? TEXT("Achse bewegen") : TEXT("Taste drücken")) : Name(B.*Teil), [this, A, Teil, bAchse, Kennung]
			{
				AHimSteuerung* PC = Cast<AHimSteuerung>(Modus->GetWorld()->GetFirstPlayerController());
				if (!PC || PC->Belegt()) return;
				WartetAuf = Kennung;
				TWeakPtr<SHimMenue> Ich = StaticCastSharedRef<SHimMenue>(AsShared());
				PC->Belege(bAchse, [Ich, A, Teil](FKey K)
				{
					const TSharedPtr<SHimMenue> M = Ich.Pin();
					if (!M || !M->Spiel()) return;
					M->WartetAuf = -1;
					// Escape oder Zeitablauf lassen alles beim Alten; Entf leert das Feld
					if (K.IsValid()) M->Spiel()->Eingabe.Finde(A).*Teil = K == EKeys::Delete ? FKey() : K;
					M->Spiel()->Speichern();
					M->Aufbauen();
				});
				Aufbauen();
			}, WartetAuf == Kennung, true, 11)
		];
	};
	TSharedRef<SScrollBox> L = Rolle();
	for (FHimBindung& B : Spiel()->Eingabe.Alle())
	{
		TSharedRef<SHorizontalBox> Z = SNew(SHorizontalBox);
		Z->AddSlot().FillWidth(1).VAlign(VAlign_Center)[Text(B.Titel, 13, kHell)];
		if (B.Aktion != EHimAktion::SchubHebel)
		{
			Z->AddSlot().AutoWidth()[Feld(B, &FHimBindung::Plus, false, 0)];
			if (B.bAchse) Z->AddSlot().AutoWidth()[Feld(B, &FHimBindung::Minus, false, 1)];
			Z->AddSlot().AutoWidth()[Feld(B, &FHimBindung::PadPlus, false, 2)];
		}
		if (B.bAchse && B.Aktion != EHimAktion::SchubHebel) Z->AddSlot().AutoWidth()[Feld(B, &FHimBindung::PadMinus, false, 3)];
		if (B.bAchse)
		{
			const EHimAktion A = B.Aktion;
			Z->AddSlot().AutoWidth()[Feld(B, &FHimBindung::Achse, true, 4)];
			Z->AddSlot().AutoWidth()[SNew(SBox).WidthOverride(44.f)[Knopf(TEXT("±"), [this, A] { FHimBindung& X = Spiel()->Eingabe.Finde(A); X.bUmkehren = !X.bUmkehren; Spiel()->Speichern(); Aufbauen(); }, B.bUmkehren, true, 11)]];
		}
		L->AddSlot().Padding(0, 3)[Z];
	}
	return SNew(SVerticalBox)
		+ SVerticalBox::Slot().AutoHeight()
		[
			SNew(SHorizontalBox)
			+ SHorizontalBox::Slot().FillWidth(1)[Text(TEXT("Steuerung"), 20, kHell, true)]
			+ SHorizontalBox::Slot().AutoWidth()[Knopf(TEXT("Alles auf Standard"), [this] { Spiel()->Eingabe.Standard(); Spiel()->Speichern(); Aufbauen(); }, false, true, 12)]
		]
		+ SVerticalBox::Slot().AutoHeight().Padding(0, 6, 0, 10)[Text(TEXT("Feld anklicken, dann Taste, Knopf oder Achse benutzen. Reihenfolge: Taste +, Taste -, Knopf +, Knopf -, Achse, ± kehrt die Achse um. Esc bricht ab, Entf leert."), 12, kMatt)]
		+ SVerticalBox::Slot().FillHeight(1)[L];
}

// ---- Pause, Laden, Ergebnis -------------------------------------------------------------

TSharedRef<SWidget> SHimMenue::SeitePause()
{
	const auto P = FMargin(0, 6);
	return SNew(SBox).HAlign(HAlign_Center).VAlign(VAlign_Center)
	[
		SNew(SBox).WidthOverride(460.f)
		[
			Kachel(SNew(SVerticalBox)
				+ SVerticalBox::Slot().AutoHeight().HAlign(HAlign_Center).Padding(0, 0, 0, 14)[Text(TEXT("Pause"), 30, kHell, true, false)]
				+ SVerticalBox::Slot().AutoHeight().Padding(P)[Knopf(TEXT("Weiterfliegen"), [this] { Modus->SetzePause(false); }, true, true, 18)]
				+ SVerticalBox::Slot().AutoHeight().Padding(P)[Knopf(TEXT("Neu starten"), [this] { Modus->Neustart(); }, false, true, 18)]
				+ SVerticalBox::Slot().AutoHeight().Padding(P)[Knopf(TEXT("Einstellungen"), [this] { bEinstellungenInPause = true; Aufbauen(); }, false, true, 18)]
				+ SVerticalBox::Slot().AutoHeight().Padding(P)[Knopf(TEXT("Hauptmenü"), [this] { Modus->ZumMenue(); }, false, true, 18)])
		]
	];
}

TSharedRef<SWidget> SHimMenue::SeiteLaden()
{
	const FHimFlugplan& P = Spiel()->Plan;
	const hw::Mission* M = P.Mission.IsEmpty() ? nullptr : Spiel()->FindeMission(P.Mission);
	return SNew(SBox).HAlign(HAlign_Center).VAlign(VAlign_Center)
	[
		SNew(SBox).WidthOverride(900.f)
		[
			SNew(SVerticalBox)
			+ SVerticalBox::Slot().AutoHeight().Padding(0, 0, 0, 12)[Text(M ? ZuFString(M->title) : FString(TEXT("Die Landschaft wird geladen")), 32, kHell, true)]
			+ SVerticalBox::Slot().AutoHeight().Padding(0, 0, 0, 28)[Text(M ? ZuFString(M->briefing) : FString(TEXT("Esc bricht ab.")), 17, kMatt)]
			+ SVerticalBox::Slot().AutoHeight()[SNew(SBox).HeightOverride(10.f)[SNew(SProgressBar).FillColorAndOpacity(kAkzent).Percent_Lambda([this]() -> TOptional<float> { return Modus.IsValid() ? Modus->Ladestand() : 0.f; })]]
		]
	];
}

TSharedRef<SWidget> SHimMenue::SeiteErgebnis()
{
	const FHimErgebnis& E = Modus->Ergebnis();
	TSharedRef<SVerticalBox> V = SNew(SVerticalBox);
	const auto Dazu = [&V](TSharedRef<SWidget> W, float Unten = 12) { V->AddSlot().AutoHeight().Padding(0, 0, 0, Unten)[W]; };
	Dazu(Text(E.Titel, 28, E.bErfolg ? kGut : kAkzent, true));
	if (!E.Text.IsEmpty()) Dazu(Text(E.Text, 17, kHell));
	if (E.bErfolg)
	{
		if (E.Landung.valid) Dazu(Text(FString::Printf(TEXT("Landung: %s, %d Punkte"), *ZuFString(E.Landung.grade), E.Landung.points), 16, kHell));
		Dazu(Text(FString::Printf(TEXT("+ %s     + %d Erfahrung"), *Geld(E.Lohn.money), E.Lohn.xp), 20, kAkzent, true));
	}
	V->AddSlot().AutoHeight().Padding(0, 14, 0, 0)[SNew(SSpacer)];
	if (!E.Naechste.IsEmpty()) Dazu(Knopf(TEXT("Nächster Auftrag"), [this, N = E.Naechste] { Spiel()->Plan.Mission = N; Modus->StarteFlug(); }, true, true, 18), 8);
	if (!(E.bErfolg && Spiel()->Plan.Mission.StartsWith(TEXT("auftrag:")))) Dazu(Knopf(TEXT("Noch einmal"), [this] { Modus->Neustart(); }, E.Naechste.IsEmpty(), true, 18), 8);
	Dazu(Knopf(TEXT("Hauptmenü"), [this] { Modus->ZumMenue(); }, false, true, 18), 0);
	return SNew(SBox).HAlign(HAlign_Center).VAlign(VAlign_Center)[SNew(SBox).WidthOverride(620.f)[Kachel(V)]];
}
