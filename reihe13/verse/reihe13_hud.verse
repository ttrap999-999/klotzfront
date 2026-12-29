# REIHE 13 - Anzeige pro Spieler: Aufgabe, Untertitel, Schwarzblende.
using { /Fortnite.com/UI }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /UnrealEngine.com/Temporary/UI }
using { /Verse.org/Colors }
using { /Verse.org/Simulation }

R13Text<localizes>(Inhalt:string):message = "{Inhalt}"

reihe13_hud := class:
    Schwarz:color_block = color_block{DefaultColor := NamedColors.Black, DefaultOpacity := 0.0}
    ZeileAufgabe:text_block = text_block{DefaultTextColor := NamedColors.White}
    ZeileText:text_block = text_block{DefaultTextColor := NamedColors.White, DefaultJustification := text_justification.Center}
    ZeileGross:text_block = text_block{DefaultTextColor := NamedColors.Red, DefaultJustification := text_justification.Center}

    var Deckung:float = 0.0
    var TextNummer:int = 0

    Anzeigen(Spieler:player):void =
        Schwarz.SetVisibility(widget_visibility.Collapsed)
        ZeileText.SetVisibility(widget_visibility.Collapsed)
        ZeileGross.SetVisibility(widget_visibility.Collapsed)
        Null:vector2 = vector2{X := 0.0, Y := 0.0}
        Eins:vector2 = vector2{X := 1.0, Y := 1.0}
        LinksOben:vector2 = vector2{X := 0.03, Y := 0.30}
        Unten:vector2 = vector2{X := 0.5, Y := 0.80}
        Mitte:vector2 = vector2{X := 0.5, Y := 0.45}
        Kein:margin = margin{Left := 0.0, Top := 0.0, Right := 0.0, Bottom := 0.0}
        Flaeche:canvas = canvas:
            Slots := array:
                canvas_slot:
                    Anchors := anchors{Minimum := Null, Maximum := Eins}
                    Offsets := Kein
                    ZOrder := 0
                    Widget := Schwarz
                canvas_slot:
                    Anchors := anchors{Minimum := LinksOben, Maximum := LinksOben}
                    Offsets := Kein
                    Alignment := Null
                    SizeToContent := true
                    ZOrder := 1
                    Widget := ZeileAufgabe
                canvas_slot:
                    Anchors := anchors{Minimum := Unten, Maximum := Unten}
                    Offsets := Kein
                    Alignment := vector2{X := 0.5, Y := 0.5}
                    SizeToContent := true
                    ZOrder := 2
                    Widget := ZeileText
                canvas_slot:
                    Anchors := anchors{Minimum := Mitte, Maximum := Mitte}
                    Offsets := Kein
                    Alignment := vector2{X := 0.5, Y := 0.5}
                    SizeToContent := true
                    ZOrder := 3
                    Widget := ZeileGross
        if (UI := GetPlayerUI[Spieler]):
            UI.AddWidget(Flaeche)

    Aufgabe(Inhalt:string):void =
        ZeileAufgabe.SetText(R13Text(Inhalt))

    Gross(Inhalt:string):void =
        ZeileGross.SetText(R13Text(Inhalt))
        if (Inhalt.Length > 0):
            ZeileGross.SetVisibility(widget_visibility.Visible)
        else:
            ZeileGross.SetVisibility(widget_visibility.Collapsed)

    Untertitel(Inhalt:string, Dauer:float):void =
        set TextNummer += 1
        ZeileText.SetText(R13Text(Inhalt))
        ZeileText.SetVisibility(widget_visibility.Visible)
        spawn{TextAus(TextNummer, Dauer)}

    TextAus(Nummer:int, Dauer:float)<suspends>:void =
        Sleep(Dauer)
        if (Nummer = TextNummer):
            ZeileText.SetVisibility(widget_visibility.Collapsed)

    SetzeSchwarz(Wert:float):void =
        set Deckung = Wert
        Schwarz.SetOpacity(Wert)
        if (Wert > 0.01):
            Schwarz.SetVisibility(widget_visibility.Visible)
        else:
            Schwarz.SetVisibility(widget_visibility.Collapsed)
