#pragma once
#include "CoreMinimal.h"
#include "Widgets/SLeafWidget.h"

class AHimFlugzeug;
class FHimStift;

/** Das Instrumentenbrett: Fahrt, Lage, Hoehe, Kurvenkoordination, Kurs, Steigen, Triebwerk, Autopilot, Schalterreihe. */
class SHimInstrumente : public SLeafWidget
{
public:
	SLATE_BEGIN_ARGS(SHimInstrumente) : _Flugzeug(nullptr) {}
	SLATE_ARGUMENT(AHimFlugzeug*, Flugzeug)
	SLATE_END_ARGS()

	void Construct(const FArguments& A);
	virtual FVector2D ComputeDesiredSize(float) const override { return FVector2D(1536, 722); }
	virtual int32 OnPaint(const FPaintArgs& Args, const FGeometry& G, const FSlateRect& Cull, FSlateWindowElementList& Out, int32 Ebene, const FWidgetStyle& Stil, bool bAn) const override;

private:
	void Fahrtmesser(FHimStift& S, FVector2D M, double R) const;
	void Horizont(FHimStift& S, FVector2D M, double R) const;
	void Hoehenmesser(FHimStift& S, FVector2D M, double R) const;
	void Wendezeiger(FHimStift& S, FVector2D M, double R) const;
	void Kurskreisel(FHimStift& S, FVector2D M, double R) const;
	void Variometer(FHimStift& S, FVector2D M, double R) const;
	void Triebwerk(FHimStift& S, FVector2D O, FVector2D G) const;
	TWeakObjectPtr<AHimFlugzeug> F;
};
