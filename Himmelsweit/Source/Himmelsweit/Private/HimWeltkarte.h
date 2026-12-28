#pragma once
#include "CoreMinimal.h"
#include "HwGeo.h"
#include "Styling/SlateBrush.h"
#include "UObject/StrongObjectPtr.h"
#include "Widgets/SLeafWidget.h"

class UHimSpielinstanz;
class UTexture2D;

DECLARE_DELEGATE_OneParam(FHimKartenwahl, int32 /*Flughafen*/);
DECLARE_DELEGATE_OneParam(FHimPunktwahl, hw::LatLon);

/** Weltkarte: ziehen, mit dem Mausrad zoomen, Flughafen oder freien Punkt anklicken. */
class SHimWeltkarte : public SLeafWidget
{
public:
	SLATE_BEGIN_ARGS(SHimWeltkarte) : _Spiel(nullptr) {}
	SLATE_ARGUMENT(UHimSpielinstanz*, Spiel)
	SLATE_EVENT(FHimKartenwahl, BeiFlughafen)
	SLATE_EVENT(FHimPunktwahl, BeiPunkt)
	SLATE_END_ARGS()

	void Construct(const FArguments& A);
	void Zeige(hw::LatLon Ort, double InZoom);
	void Markiere(hw::LatLon Ort) { Marke = Ort; bMarke = true; }

	virtual FVector2D ComputeDesiredSize(float) const override { return FVector2D(900, 450); }
	virtual int32 OnPaint(const FPaintArgs& Args, const FGeometry& G, const FSlateRect& Cull, FSlateWindowElementList& Out, int32 Ebene, const FWidgetStyle& Stil, bool bAn) const override;
	virtual FReply OnMouseButtonDown(const FGeometry& G, const FPointerEvent& E) override;
	virtual FReply OnMouseButtonUp(const FGeometry& G, const FPointerEvent& E) override;
	virtual FReply OnMouseMove(const FGeometry& G, const FPointerEvent& E) override;
	virtual FReply OnMouseWheel(const FGeometry& G, const FPointerEvent& E) override;

private:
	double ProGrad(const FGeometry& G) const { return G.GetLocalSize().X / 360.0 * Zoom; }
	FVector2D NachBild(const FGeometry& G, hw::LatLon P) const;
	hw::LatLon NachWelt(const FGeometry& G, FVector2D P) const;
	bool Sichtbar(char Groesse) const { return Groesse == 'L' || (Groesse == 'M' && Zoom >= 6) || Zoom >= 18; }
	int32 Treffer(const FGeometry& G, FVector2D P) const;
	void Begrenzen(const FGeometry& G);

	TWeakObjectPtr<UHimSpielinstanz> Spiel;
	TStrongObjectPtr<UTexture2D> Bild;
	FSlateBrush Pinsel;
	FHimKartenwahl BeiFlughafen;
	FHimPunktwahl BeiPunkt;
	hw::LatLon Mitte{25, 10}, Marke;
	double Zoom = 1.0;
	bool bMarke = false, bZieht = false;
	FVector2D Zeiger = FVector2D(-1, -1), Beginn = FVector2D::ZeroVector;
	double Gezogen = 0;
};
