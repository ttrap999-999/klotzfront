#pragma once
#include "CoreMinimal.h"
#include "Fonts/FontMeasure.h"
#include "Framework/Application/SlateApplication.h"
#include "Rendering/DrawElements.h"
#include "Rendering/SlateRenderer.h"
#include "Styling/CoreStyle.h"

/** Kleine Zeichenhilfe fuer Instrumente, Anzeige und Weltkarte. Koordinaten in Pixeln des Widgets. */
class FHimStift
{
public:
	FHimStift(const FGeometry& InG, FSlateWindowElementList& InOut, int32& InEbene) : G(InG), Aus(InOut), Ebene(InEbene) {}

	void Hoch() { ++Ebene; }
	void Linie(FVector2D A, FVector2D B, FLinearColor F, float Dicke = 2.f) { Linienzug({A, B}, F, Dicke); }
	void Linienzug(const TArray<FVector2D>& P, FLinearColor F, float Dicke = 2.f)
	{
		TArray<FVector2f> Q;
		Q.Reserve(P.Num());
		for (const FVector2D& X : P) Q.Add(FVector2f(X));
		FSlateDrawElement::MakeLines(Aus, Ebene, G.ToPaintGeometry(), MoveTemp(Q), ESlateDrawEffect::None, F, true, Dicke);
	}
	void Kasten(FVector2D Ort, FVector2D Groesse, FLinearColor F)
	{
		FSlateDrawElement::MakeBox(Aus, Ebene, G.ToPaintGeometry(FVector2f(Groesse), FSlateLayoutTransform(FVector2f(Ort))), FCoreStyle::Get().GetBrush("WhiteBrush"), ESlateDrawEffect::None, F);
	}
	void Bild(const FSlateBrush* B, FVector2D Ort, FVector2D Groesse, FLinearColor F = FLinearColor::White)
	{
		FSlateDrawElement::MakeBox(Aus, Ebene, G.ToPaintGeometry(FVector2f(Groesse), FSlateLayoutTransform(FVector2f(Ort))), B, ESlateDrawEffect::None, F);
	}
	/** Gefuelltes konvexes Vieleck */
	void Flaeche(const TArray<FVector2D>& P, FLinearColor F)
	{
		if (P.Num() < 3) return;
		TArray<FSlateVertex> V;
		TArray<SlateIndex> I;
		const FColor C = F.ToFColor(true);
		for (const FVector2D& X : P) V.Add(FSlateVertex::Make<ESlateVertexRounding::Disabled>(G.GetAccumulatedRenderTransform(), FVector2f(X), FVector2f(0.5f, 0.5f), C));
		for (int32 i = 1; i + 1 < P.Num(); ++i) { I.Add(0); I.Add(static_cast<SlateIndex>(i)); I.Add(static_cast<SlateIndex>(i + 1)); }
		const FSlateResourceHandle H = FSlateApplication::Get().GetRenderer()->GetResourceHandle(*FCoreStyle::Get().GetBrush("WhiteBrush"));
		FSlateDrawElement::MakeCustomVerts(Aus, Ebene, H, V, I, nullptr, 0, 0);
	}
	void Scheibe(FVector2D M, double R, FLinearColor F, int32 Teile = 40)
	{
		TArray<FVector2D> P;
		for (int32 i = 0; i < Teile; ++i) P.Add(Kreis(M, R, 360.0 * i / Teile));
		Flaeche(P, F);
	}
	void Bogen(FVector2D M, double R, double Von, double Bis, FLinearColor F, float Dicke = 2.f)
	{
		const int32 N = FMath::Max(2, FMath::CeilToInt32(FMath::Abs(Bis - Von) / 5.0));
		TArray<FVector2D> P;
		for (int32 i = 0; i <= N; ++i) P.Add(Kreis(M, R, FMath::Lerp(Von, Bis, static_cast<double>(i) / N)));
		Linienzug(P, F, Dicke);
	}
	/** Ausrichtung: 0 links, 0.5 mittig, 1 rechts; senkrecht mittig um Ort */
	void Text(const FString& T, FVector2D Ort, int32 Groesse, FLinearColor F, double Ausrichtung = 0.5, bool bFett = false)
	{
		if (T.IsEmpty()) return;
		const FSlateFontInfo Schrift = FCoreStyle::GetDefaultFontStyle(bFett ? "Bold" : "Regular", Groesse);
		const FVector2D M(FSlateApplication::Get().GetRenderer()->GetFontMeasureService()->Measure(T, Schrift));
		const FVector2D P(Ort.X - M.X * Ausrichtung, Ort.Y - M.Y * 0.5);
		FSlateDrawElement::MakeText(Aus, Ebene, G.ToPaintGeometry(FVector2f(M), FSlateLayoutTransform(FVector2f(P))), T, Schrift, ESlateDrawEffect::None, F);
	}
	static double Breite(const FString& T, int32 Groesse, bool bFett = false)
	{
		return FSlateApplication::Get().GetRenderer()->GetFontMeasureService()->Measure(T, FCoreStyle::GetDefaultFontStyle(bFett ? "Bold" : "Regular", Groesse)).X;
	}
	/** Winkel wie auf der Uhr: 0 = oben, im Uhrzeigersinn */
	static FVector2D Kreis(FVector2D M, double R, double Grad)
	{
		const double W = FMath::DegreesToRadians(Grad);
		return FVector2D(M.X + R * FMath::Sin(W), M.Y - R * FMath::Cos(W));
	}

private:
	const FGeometry& G;
	FSlateWindowElementList& Aus;
	int32& Ebene;
};
