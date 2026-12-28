#include "HimWeltkarte.h"
#include "HimSpielinstanz.h"
#include "HimZeichnen.h"
#include "Engine/Texture2D.h"
#include "ImageUtils.h"

void SHimWeltkarte::Construct(const FArguments& A)
{
	Spiel = A._Spiel;
	BeiFlughafen = A._BeiFlughafen;
	BeiPunkt = A._BeiPunkt;
	SetClipping(EWidgetClipping::ClipToBounds);
	Bild.Reset(FImageUtils::ImportFileAsTexture2D(HimDatenOrdner() / TEXT("weltkarte.jpg")));
	if (Bild.IsValid())
	{
		Pinsel.SetResourceObject(Bild.Get());
		Pinsel.ImageSize = FVector2D(Bild->GetSizeX(), Bild->GetSizeY());
		Pinsel.DrawAs = ESlateBrushDrawType::Image;
	}
}

void SHimWeltkarte::Zeige(hw::LatLon Ort, double Z)
{
	Mitte = Ort;
	Zoom = FMath::Clamp(Z, 1.0, 120.0);
}

FVector2D SHimWeltkarte::NachBild(const FGeometry& G, hw::LatLon P) const
{
	const double S = ProGrad(G);
	return FVector2D(G.GetLocalSize()) / 2 + FVector2D(hw::AngleDiff(P.lon, Mitte.lon) * S, (Mitte.lat - P.lat) * S);
}

hw::LatLon SHimWeltkarte::NachWelt(const FGeometry& G, FVector2D P) const
{
	const double S = ProGrad(G);
	const FVector2D D = (P - FVector2D(G.GetLocalSize()) / 2) / S;
	return {FMath::Clamp(Mitte.lat - D.Y, -89.0, 89.0), hw::Wrap360(Mitte.lon + D.X + 180.0) - 180.0};
}

void SHimWeltkarte::Begrenzen(const FGeometry& G)
{
	const double HalbeHoehe = G.GetLocalSize().Y / 2 / ProGrad(G);
	Mitte.lat = HalbeHoehe >= 90 ? 0.0 : FMath::Clamp(Mitte.lat, -90.0 + HalbeHoehe, 90.0 - HalbeHoehe);
	Mitte.lon = hw::Wrap360(Mitte.lon + 180.0) - 180.0;
}

int32 SHimWeltkarte::Treffer(const FGeometry& G, FVector2D P) const
{
	if (!Spiel.IsValid()) return -1;
	const double Grad = 14.0 / ProGrad(G);
	const hw::LatLon W = NachWelt(G, P);
	int32 Best = -1;
	double Abstand = 14.0;
	const auto& Alle = Spiel->Flughaefen.Airports();
	for (size_t i = 0; i < Alle.size(); ++i)
	{
		if (!Sichtbar(Alle[i].size) || FMath::Abs(Alle[i].pos.lat - W.lat) > Grad) continue;
		const double D = FVector2D::Distance(NachBild(G, Alle[i].pos), P);
		if (D < Abstand) { Abstand = D; Best = static_cast<int32>(i); }
	}
	return Best;
}

int32 SHimWeltkarte::OnPaint(const FPaintArgs&, const FGeometry& G, const FSlateRect&, FSlateWindowElementList& Out, int32 Ebene, const FWidgetStyle&, bool) const
{
	FHimStift S(G, Out, Ebene);
	const FVector2D Gr(G.GetLocalSize());
	S.Kasten(FVector2D::ZeroVector, Gr, FLinearColor(0.01f, 0.035f, 0.07f));
	S.Hoch();
	const double Sk = ProGrad(G);
	const FVector2D Welt(360 * Sk, 180 * Sk);
	const double Links = Gr.X / 2 - (Mitte.lon + 180.0) * Sk, Oben = Gr.Y / 2 - (90.0 - Mitte.lat) * Sk;
	if (Bild.IsValid())
		for (int32 k = -1; k <= 1; ++k) // die Welt wiederholt sich seitlich
		{
			const double X = Links + k * Welt.X;
			if (X < Gr.X && X + Welt.X > 0) S.Bild(&Pinsel, {X, Oben}, Welt);
		}
	S.Hoch();
	if (!Spiel.IsValid()) return Ebene;

	const auto& Alle = Spiel->Flughaefen.Airports();
	int32 Gemalt = 0;
	for (const hw::Airport& A : Alle)
	{
		if (!Sichtbar(A.size)) continue;
		const FVector2D P = NachBild(G, A.pos);
		if (P.X < -5 || P.Y < -5 || P.X > Gr.X + 5 || P.Y > Gr.Y + 5) continue;
		if (++Gemalt > 2500) break;
		const double R = A.size == 'L' ? 4.5 : A.size == 'M' ? 3.5 : 2.5;
		const FLinearColor F = A.size == 'L' ? FLinearColor(1, 0.75f, 0.1f) : A.size == 'M' ? FLinearColor(0.35f, 0.85f, 1) : FLinearColor(0.75f, 0.8f, 0.82f);
		S.Kasten(P - FVector2D(R + 1), FVector2D(2 * R + 2), FLinearColor(0, 0, 0, 0.7f));
		S.Kasten(P - FVector2D(R), FVector2D(2 * R), F);
	}
	S.Hoch();
	if (bMarke)
	{
		const FVector2D P = NachBild(G, Marke);
		S.Bogen(P, 13, 0, 360, FLinearColor(1, 0.25f, 0.1f), 3);
		S.Linie(P - FVector2D(20, 0), P - FVector2D(8, 0), FLinearColor(1, 0.25f, 0.1f), 3);
		S.Linie(P + FVector2D(8, 0), P + FVector2D(20, 0), FLinearColor(1, 0.25f, 0.1f), 3);
	}
	const int32 T = Zeiger.X >= 0 && !bZieht ? Treffer(G, Zeiger) : -1;
	if (T >= 0)
	{
		const hw::Airport& A = Alle[static_cast<size_t>(T)];
		const FString N = ZuFString(A.ident) + TEXT("  ") + ZuFString(A.name);
		const FVector2D P = NachBild(G, A.pos);
		const double B = FHimStift::Breite(N, 12, true) + 20;
		const FVector2D O(FMath::Clamp(P.X - B / 2, 4.0, FMath::Max(4.0, Gr.X - B - 4)), P.Y > 50 ? P.Y - 42 : P.Y + 16);
		S.Kasten(O, {B, 28}, FLinearColor(0.01f, 0.02f, 0.03f, 0.92f));
		S.Hoch();
		S.Text(N, O + FVector2D(10, 14), 12, FLinearColor::White, 0, true);
	}
	return Ebene;
}

FReply SHimWeltkarte::OnMouseButtonDown(const FGeometry& G, const FPointerEvent& E)
{
	if (E.GetEffectingButton() != EKeys::LeftMouseButton) return FReply::Unhandled();
	bZieht = false;
	Gezogen = 0;
	Beginn = FVector2D(G.AbsoluteToLocal(E.GetScreenSpacePosition()));
	return FReply::Handled().CaptureMouse(SharedThis(this));
}

FReply SHimWeltkarte::OnMouseMove(const FGeometry& G, const FPointerEvent& E)
{
	const FVector2D P(G.AbsoluteToLocal(E.GetScreenSpacePosition()));
	if (HasMouseCapture())
	{
		const FVector2D D = P - Beginn;
		Beginn = P;
		Gezogen += D.Size();
		if (Gezogen > 5) bZieht = true;
		if (bZieht)
		{
			const double S = ProGrad(G);
			Mitte.lon -= D.X / S;
			Mitte.lat += D.Y / S;
			Begrenzen(G);
		}
	}
	Zeiger = P;
	return FReply::Handled();
}

FReply SHimWeltkarte::OnMouseButtonUp(const FGeometry& G, const FPointerEvent& E)
{
	if (!HasMouseCapture()) return FReply::Unhandled();
	if (!bZieht)
	{
		const FVector2D P(G.AbsoluteToLocal(E.GetScreenSpacePosition()));
		const int32 T = Treffer(G, P);
		if (T >= 0) BeiFlughafen.ExecuteIfBound(T);
		else BeiPunkt.ExecuteIfBound(NachWelt(G, P));
	}
	bZieht = false;
	return FReply::Handled().ReleaseMouseCapture();
}

FReply SHimWeltkarte::OnMouseWheel(const FGeometry& G, const FPointerEvent& E)
{
	// Punkt unter dem Mauszeiger bleibt stehen
	const FVector2D P(G.AbsoluteToLocal(E.GetScreenSpacePosition()));
	const hw::LatLon Vor = NachWelt(G, P);
	Zoom = FMath::Clamp(Zoom * FMath::Pow(1.25, static_cast<double>(E.GetWheelDelta())), 1.0, 120.0);
	const hw::LatLon Nach = NachWelt(G, P);
	Mitte.lat += Vor.lat - Nach.lat;
	Mitte.lon += hw::AngleDiff(Vor.lon, Nach.lon);
	Begrenzen(G);
	return FReply::Handled();
}
